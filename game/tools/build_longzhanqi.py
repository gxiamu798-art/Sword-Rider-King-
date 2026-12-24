"""龙战骑 3D 模型构建脚本（Blender 4.2 Python）。
坐标约定：Blender X=宽, Y=长（车头 +Y）, Z=上；glTF 导出后 Godot 车头为 -Z。
造型依据见 docs/longzhanqi_reference.md：红车身/金色4片战刃/龙形车头为画面推断级，
具体曲面与分件为游戏原创补充，待官方截图采集后修正。
运行: blender -b --factory-startup -noaudio --python build_longzhanqi.py
"""
import bpy, bmesh, math, os
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "vehicles")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'

# ---------- 材质 ----------
def mat(name, color, metallic=0.1, roughness=0.5, emission=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return m

RED    = mat("Paint_Red",    (0.62, 0.035, 0.03), 0.35, 0.32)
DARKRED= mat("Paint_DarkRed",(0.30, 0.02, 0.02),  0.35, 0.42)
GOLD   = mat("Metal_Gold",   (0.85, 0.55, 0.12),  0.95, 0.28)
SILVER = mat("Metal_Silver", (0.62, 0.65, 0.70),  0.95, 0.32)
BLACK  = mat("Trim_Black",   (0.03, 0.03, 0.04),  0.20, 0.62)
RUBBER = mat("Tire_Rubber",  (0.015,0.015,0.018), 0.0,  0.92)
GLASS  = mat("Canopy_Glass", (0.02, 0.05, 0.09),  0.85, 0.12)
EYE    = mat("Light_Eye",    (1.0, 0.72, 0.15),   0.0,  0.4, emission=2.2)
TAIL   = mat("Light_Tail",   (1.0, 0.08, 0.05),   0.0,  0.4, emission=1.8)
CREAM  = mat("Teeth_Cream",  (0.92, 0.88, 0.78),  0.05, 0.5)

def finish(obj, material=None, smooth=True, bevel=0.0):
    if material:
        obj.data.materials.append(material)
    if smooth and obj.type == 'MESH':
        for p in obj.data.polygons:
            p.use_smooth = True
    if bevel > 0 and obj.type == 'MESH':
        mod = obj.modifiers.new("bev", 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = 'ANGLE'
    return obj

def apply_mods(obj):
    bpy.context.view_layer.objects.active = obj
    for m in list(obj.modifiers):
        try:
            bpy.ops.object.modifier_apply(modifier=m.name)
        except Exception:
            obj.modifiers.remove(m)

def join_objs(objs, name):
    objs = [o for o in objs if o and o.type == 'MESH']
    for o in objs:
        apply_mods(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    return joined

def set_origin(obj, loc):
    bpy.context.scene.cursor.location = loc
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')

# ---------- 几何工具 ----------
def loft(name, sections, material, ring_pts=22, cap=True):
    """sections: [(y, half_width, z_center, half_height, power)] 超椭圆截面放样。"""
    verts, faces = [], []
    for (y, hw, zc, hh, pw) in sections:
        for i in range(ring_pts):
            a = 2 * math.pi * i / ring_pts
            c, s = math.cos(a), math.sin(a)
            x = hw * math.copysign(abs(c) ** pw, c)
            z = zc + hh * math.copysign(abs(s) ** pw, s)
            verts.append((x, y, z))
    n = ring_pts
    for j in range(len(sections) - 1):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n
            faces.append((a, b, b + n, a + n))
    if cap:
        for j, flip in ((0, True), (len(sections) - 1, False)):
            y, hw, zc, hh, pw = sections[j]
            ci = len(verts)
            verts.append((0, y, zc))
            for i in range(n):
                a, b = j * n + i, j * n + (i + 1) % n
                faces.append((ci, b, a) if flip else (ci, a, b))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return finish(obj, material)

def tube(name, points, radius, material, taper=0.0):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = radius
    cu.bevel_resolution = 4
    cu.resolution_u = 24
    sp = cu.splines.new('BEZIER')
    sp.bezier_points.add(len(points) - 1)
    for bp, p in zip(sp.bezier_points, points):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = 'AUTO'
    obj = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target='MESH')
    obj = bpy.context.active_object
    obj.name = name
    if taper:
        # 沿 Y 方向线性收细（角/爪类）
        ys = [v.co.y for v in obj.data.vertices]
        ymin, ymax = min(ys), max(ys)
        for v in obj.data.vertices:
            t = (v.co.y - ymin) / max(ymax - ymin, 1e-6)
            s = 1.0 - taper * t
            v.co.x *= s
            v.co.z = v.co.z * s + (1 - s) * 0.0
    return finish(obj, material)

def rbox(name, loc, size, material, rot=(0, 0, 0), bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=tuple(math.radians(r) for r in rot))
    o = bpy.context.active_object
    o.name = name
    o.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, material, bevel=min(bevel, min(size) * 0.45))

def ellipsoid(name, loc, scale, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=loc,
                                         rotation=tuple(math.radians(r) for r in rot))
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, material)

def cylinder(name, loc, radius, depth, material, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth,
                                        location=loc, rotation=tuple(math.radians(r) for r in rot))
    o = bpy.context.active_object
    o.name = name
    return finish(o, material, bevel=0.012)

def cone(name, loc, r1, r2, depth, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=r1, radius2=r2, depth=depth,
                                    location=loc, rotation=tuple(math.radians(r) for r in rot))
    o = bpy.context.active_object
    o.name = name
    return finish(o, material)

def extrude_xz(name, outline, y_center, thickness, material, bevel=0.015):
    """outline: [(x,z)...] 在 XZ 平面拉伸 Y 厚度。"""
    n = len(outline)
    verts = [(x, y_center - thickness / 2, z) for x, z in outline] + \
            [(x, y_center + thickness / 2, z) for x, z in outline]
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, j + n, i + n))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return finish(obj, material, bevel=bevel)

def extrude_yz(name, outline, x_center, thickness, material, bevel=0.012):
    """outline: [(y,z)...] 在 YZ 平面拉伸 X 厚度。"""
    n = len(outline)
    verts = [(x_center - thickness / 2, y, z) for y, z in outline] + \
            [(x_center + thickness / 2, y, z) for y, z in outline]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, i + n, j + n, j))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return finish(obj, material, bevel=bevel)

# ================= 车身主体（放样曲面） =================
body_parts = []
# 主壳体：尾(-Y) -> 头(+Y)，宽约2.0，高峰在驾驶舱后
body_parts.append(loft("BodyShell", [
    (-1.98, 0.72, 0.62, 0.30, 0.75),
    (-1.80, 0.95, 0.64, 0.38, 0.70),
    (-1.30, 1.02, 0.66, 0.42, 0.68),
    (-0.60, 1.00, 0.68, 0.44, 0.68),
    ( 0.10, 0.96, 0.68, 0.44, 0.70),
    ( 0.75, 0.90, 0.66, 0.40, 0.72),
    ( 1.25, 0.82, 0.62, 0.34, 0.75),
    ( 1.65, 0.70, 0.58, 0.28, 0.80),
], RED))
# 底盘下裙（深色）
body_parts.append(loft("Chassis", [
    (-1.90, 0.88, 0.34, 0.20, 0.65),
    (-1.20, 1.00, 0.32, 0.22, 0.62),
    (-0.20, 0.99, 0.32, 0.22, 0.62),
    ( 0.80, 0.92, 0.33, 0.21, 0.65),
    ( 1.55, 0.78, 0.36, 0.18, 0.70),
    ( 1.95, 0.55, 0.40, 0.14, 0.80),
], BLACK))
# 车顶脊线装甲（深红，驾驶舱后）
body_parts.append(loft("RoofArmor", [
    (-1.75, 0.42, 1.00, 0.16, 0.8),
    (-1.10, 0.52, 1.06, 0.20, 0.8),
    (-0.45, 0.50, 1.08, 0.20, 0.8),
    ( 0.05, 0.40, 1.04, 0.16, 0.85),
], DARKRED))

# ---------- 龙头车头 ----------
head_parts = []
head_parts.append(loft("DragonHead", [
    (1.35, 0.72, 0.64, 0.34, 0.75),
    (1.70, 0.66, 0.66, 0.33, 0.78),
    (2.00, 0.54, 0.64, 0.29, 0.82),
    (2.22, 0.40, 0.60, 0.23, 0.88),
    (2.36, 0.26, 0.57, 0.17, 0.95),
], RED))
# 下颌
head_parts.append(loft("DragonJaw", [
    (1.55, 0.52, 0.40, 0.13, 0.8),
    (1.90, 0.44, 0.38, 0.12, 0.85),
    (2.20, 0.30, 0.40, 0.10, 0.9),
    (2.38, 0.18, 0.44, 0.08, 0.95),
], DARKRED))
# 眉骨与鼻梁金饰
for sx in (-1, 1):
    head_parts.append(ellipsoid("Brow", (sx * 0.34, 1.98, 0.86), (0.30, 0.34, 0.13), DARKRED,
                                rot=(18, 0, sx * -16)))
    # 眼睛
    head_parts.append(ellipsoid("Eye", (sx * 0.36, 2.10, 0.74), (0.13, 0.17, 0.10), EYE,
                                rot=(0, sx * 24, 0)))
    # 龙角：向后弯曲的锥管
    head_parts.append(tube("Horn", [
        (sx * 0.44, 1.82, 0.94), (sx * 0.66, 1.58, 1.22),
        (sx * 0.78, 1.24, 1.38), (sx * 0.80, 0.94, 1.44)], 0.075, GOLD, taper=0.0))
    # 侧鳃鳍
    head_parts.append(extrude_yz("CheekFin", [
        (1.95, 0.62), (1.55, 0.78), (1.28, 0.66), (1.60, 0.50)], sx * 0.66, 0.05, GOLD))
    # 獠牙
    head_parts.append(cone("Fang", (sx * 0.24, 2.30, 0.46), 0.045, 0.0, 0.22, CREAM,
                           rot=(168, 0, sx * 8)))
    head_parts.append(cone("Fang2", (sx * 0.40, 2.12, 0.48), 0.035, 0.0, 0.16, CREAM,
                           rot=(172, 0, sx * 10)))
head_parts.append(tube("NoseRidge", [(0, 2.34, 0.72), (0, 2.05, 0.88), (0, 1.70, 0.97)], 0.055, GOLD))
# 鼻孔
for sx in (-1, 1):
    head_parts.append(ellipsoid("Nostril", (sx * 0.14, 2.36, 0.62), (0.06, 0.05, 0.045), BLACK))

# ---------- 驾驶舱 ----------
cockpit_parts = []
cockpit_parts.append(ellipsoid("Canopy", (0, 0.38, 1.02), (0.52, 0.86, 0.42), GLASS, rot=(-7, 0, 0)))
cockpit_parts.append(loft("CockpitFrame", [
    (-0.55, 0.58, 0.92, 0.26, 0.75),
    (-0.10, 0.62, 0.94, 0.28, 0.75),
    ( 0.45, 0.58, 0.92, 0.26, 0.78),
    ( 0.95, 0.46, 0.86, 0.20, 0.85),
], DARKRED))
# 舱盖金色中梁
cockpit_parts.append(tube("CanopySpine", [(0, 1.18, 1.06), (0, 0.55, 1.40), (0, -0.15, 1.38), (0, -0.55, 1.18)], 0.045, GOLD))

# ---------- 侧装甲 / 裙边 / 轮眉 ----------
armor_parts = []
for sx in (-1, 1):
    armor_parts.append(rbox("SideArmor", (sx * 1.00, -0.15, 0.62), (0.20, 2.15, 0.52), DARKRED,
                            rot=(0, 0, sx * 4), bevel=0.08))
    armor_parts.append(tube("GoldTrim", [
        (sx * 1.10, 1.15, 0.78), (sx * 1.12, 0.30, 0.88),
        (sx * 1.12, -0.70, 0.88), (sx * 1.06, -1.55, 0.76)], 0.04, GOLD))
    armor_parts.append(rbox("SideSkirt", (sx * 0.99, -0.05, 0.30), (0.16, 1.55, 0.30), BLACK, bevel=0.06))
    # 轮眉弧（管沿弧线）
    for wy in (1.28, -1.32):
        pts = []
        for i in range(9):
            a = math.radians(195 - i * 26.25)
            pts.append((sx * 1.04, wy + 0.56 * math.cos(a), 0.42 + 0.56 * math.sin(a)))
        armor_parts.append(tube("Fender", pts, 0.10, RED))
    # 进气口
    armor_parts.append(rbox("Intake", (sx * 1.06, -0.95, 0.78), (0.12, 0.62, 0.30), BLACK,
                            rot=(0, 0, sx * 4), bevel=0.05))
    for k in range(3):
        armor_parts.append(rbox("IntakeSlat", (sx * 1.13, -1.12 + k * 0.18, 0.78),
                                (0.04, 0.07, 0.24), SILVER, bevel=0.015))

# ---------- 背鳍 / 尾翼 / 尾部 ----------
rear_parts = []
for i, (yy, hh) in enumerate([(-0.75, 0.30), (-1.15, 0.38), (-1.55, 0.44)]):
    rear_parts.append(extrude_yz("DorsalFin", [
        (yy + 0.28, 1.06), (yy - 0.05, 1.06 + hh), (yy - 0.30, 1.04)], 0, 0.07, GOLD))
for sx in (-1, 1):
    rear_parts.append(rbox("WingStrut", (sx * 0.68, -1.86, 1.02), (0.13, 0.42, 0.62), BLACK,
                           rot=(-12, 0, sx * 6), bevel=0.05))
    rear_parts.append(cylinder("Exhaust", (sx * 0.42, -2.02, 0.52), 0.11, 0.30, SILVER, rot=(90, 0, 0)))
    rear_parts.append(cylinder("ExhaustHole", (sx * 0.42, -2.16, 0.52), 0.075, 0.04, BLACK, rot=(90, 0, 0)))
# 尾翼曲面翼板（网格弯曲）
def wing_plate():
    seg_x, seg_y = 16, 4
    verts, faces = [], []
    for j in range(seg_y + 1):
        for i in range(seg_x + 1):
            x = -1.05 + 2.10 * i / seg_x
            t = j / seg_y
            y = -1.78 - 0.52 * t
            z = 1.34 + 0.10 * t + 0.14 * (abs(x) / 1.05) ** 2  # 翼尖上翘
            verts.append((x, y, z))
    for j in range(seg_y):
        for i in range(seg_x):
            a = j * (seg_x + 1) + i
            faces.append((a, a + 1, a + seg_x + 2, a + seg_x + 1))
    me = bpy.data.meshes.new("RearWing")
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new("RearWing", me)
    bpy.context.collection.objects.link(o)
    sol = o.modifiers.new("sol", 'SOLIDIFY')
    sol.thickness = 0.055
    return finish(o, RED)
rear_parts.append(wing_plate())
rear_parts.append(rbox("TailLight", (0, -2.00, 0.80), (1.25, 0.07, 0.15), TAIL, bevel=0.03))
for i in range(5):
    rear_parts.append(rbox("DiffuserFin", (-0.6 + i * 0.3, -1.98, 0.30), (0.05, 0.42, 0.34), BLACK,
                           rot=(14, 0, 0), bevel=0.02))

body = join_objs(body_parts, "Body")
head = join_objs(head_parts, "DragonHead")
cockpit = join_objs(cockpit_parts, "Cockpit")
armor = join_objs(armor_parts, "SideArmor")
rear = join_objs(rear_parts, "RearWing")

# ================= 车轮（独立节点，可旋转/转向） =================
def build_wheel(name, loc):
    parts = []
    # 轮胎：环面 + 侧壁圆柱
    bpy.ops.mesh.primitive_torus_add(major_radius=0.305, minor_radius=0.125,
                                     major_segments=28, minor_segments=10,
                                     location=loc, rotation=(0, math.radians(90), 0))
    tire = bpy.context.active_object
    tire.name = "Tire"
    parts.append(finish(tire, RUBBER))
    parts.append(cylinder("Sidewall", loc, 0.335, 0.27, RUBBER, rot=(0, 90, 0), verts=24))
    # 胎纹块
    for i in range(16):
        a = 2 * math.pi * i / 16
        p = (loc[0], loc[1] + 0.425 * math.cos(a), loc[2] + 0.425 * math.sin(a))
        parts.append(rbox("Tread", p, (0.30, 0.13, 0.045), RUBBER,
                          rot=(math.degrees(a) - 90, 0, 0), bevel=0.015))
    # 轮毂：金色五辐
    parts.append(cylinder("HubRing", loc, 0.235, 0.30, GOLD, rot=(0, 90, 0), verts=24))
    parts.append(cylinder("HubCap", loc, 0.10, 0.34, DARKRED, rot=(0, 90, 0), verts=20))
    for i in range(5):
        a = 2 * math.pi * i / 5
        p = (loc[0], loc[1] + 0.145 * math.cos(a), loc[2] + 0.145 * math.sin(a))
        parts.append(rbox("Spoke", p, (0.315, 0.24, 0.10), GOLD,
                          rot=(math.degrees(a), 0, 0), bevel=0.03))
    wheel = join_objs(parts, name)
    set_origin(wheel, loc)
    return wheel

wheel_defs = [("WheelFL", (-1.02, 1.28, 0.42), True), ("WheelFR", (1.02, 1.28, 0.42), True),
              ("WheelRL", (-1.02, -1.32, 0.42), False), ("WheelRR", (1.02, -1.32, 0.42), False)]
for wname, loc, front in wheel_defs:
    wheel = build_wheel(wname, loc)
    if front:
        pivot = bpy.data.objects.new(wname + "_Pivot", None)
        bpy.context.collection.objects.link(pivot)
        pivot.location = loc
        bpy.context.view_layer.update()
        wheel.parent = pivot
        wheel.matrix_parent_inverse = pivot.matrix_world.inverted()

# ================= 战刃组（独立旋转轴） =================
BLADE_POS = (0, 2.52, 0.72)
# 旋转机构：传动轴 + 支撑臂（静止部分）
mech_parts = []
mech_parts.append(cylinder("BladeShaft", (0, 2.30, 0.72), 0.09, 0.55, SILVER, rot=(90, 0, 0)))
mech_parts.append(cylinder("ShaftCollar", (0, 2.14, 0.72), 0.16, 0.16, DARKRED, rot=(90, 0, 0)))
for sx in (-1, 1):
    mech_parts.append(tube("BladeArm", [
        (sx * 0.48, 1.95, 0.55), (sx * 0.34, 2.25, 0.62), (sx * 0.10, 2.46, 0.70)], 0.055, BLACK))
mech = join_objs(mech_parts, "BladeMechanism")

# 四片龙牙刃：弯曲爪形轮廓拉伸
def claw_outline():
    pts = []
    # 外缘（弯曲的爪背）
    for i in range(9):
        t = i / 8
        r = 0.28 + 0.72 * t
        ang = math.radians(38 * t * t)          # 向旋转方向弯曲
        pts.append((r * math.sin(ang) + 0.16 * (1 - t), r * math.cos(ang)))
    # 爪尖回内缘
    for i in range(8, -1, -1):
        t = i / 8
        r = 0.28 + 0.66 * t
        ang = math.radians(38 * t * t)
        pts.append((r * math.sin(ang) - 0.17 * (1 - t * 0.55), r * math.cos(ang)))
    return pts

blade_parts = []
outline = claw_outline()
for k in range(4):
    claw = extrude_xz("Claw", [(x + BLADE_POS[0], z + BLADE_POS[2]) for x, z in outline],
                      BLADE_POS[1], 0.085, GOLD, bevel=0.02)
    for pol in claw.data.polygons:
        pol.use_smooth = False
    # 绕战刃轴（Y 轴，过 BLADE_POS）旋转 k*90°
    bpy.context.scene.cursor.location = BLADE_POS
    bpy.ops.object.select_all(action='DESELECT')
    claw.select_set(True)
    bpy.context.view_layer.objects.active = claw
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    claw.rotation_euler = (0, math.radians(k * 90), 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    blade_parts.append(claw)
# 中心毂 + 红宝石盖 + 齿环
blade_parts.append(cylinder("BladeHub", BLADE_POS, 0.30, 0.24, DARKRED, rot=(90, 0, 0), verts=24))
blade_parts.append(cylinder("BladeRing", (0, BLADE_POS[1] - 0.10, BLADE_POS[2]), 0.42, 0.07, GOLD,
                            rot=(90, 0, 0), verts=24))
blade_parts.append(ellipsoid("BladeGem", (0, BLADE_POS[1] + 0.14, BLADE_POS[2]), (0.16, 0.10, 0.16), EYE))
for i in range(12):
    a = 2 * math.pi * i / 12
    p = (0.46 * math.sin(a), BLADE_POS[1] - 0.10, BLADE_POS[2] + 0.46 * math.cos(a))
    blade_parts.append(rbox("RingTooth", p, (0.09, 0.07, 0.13), GOLD,
                            rot=(0, math.degrees(a), 0), bevel=0.02))
blade = join_objs(blade_parts, "BladeRotor")
set_origin(blade, BLADE_POS)
pivot = bpy.data.objects.new("BladePivot", None)
bpy.context.collection.objects.link(pivot)
pivot.location = BLADE_POS
bpy.context.view_layer.update()
blade.parent = pivot
blade.matrix_parent_inverse = pivot.matrix_world.inverted()

# 根节点
root = bpy.data.objects.new("LongZhanQi", None)
bpy.context.collection.objects.link(root)
for o in list(bpy.context.scene.objects):
    if o is not root and o.parent is None:
        o.parent = root

# ---------- 统计 / 保存 / 导出 ----------
bpy.context.view_layer.update()
tris = 0
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
mats = {m.name for o in bpy.context.scene.objects if o.type == 'MESH' for m in o.data.materials if m}
print(f"MODEL_STATS tris={tris} materials={len(mats)} objects={len(bpy.context.scene.objects)}")
print("MATERIALS", sorted(mats))
for o in bpy.context.scene.objects:
    print("NODE", o.name, o.type, tuple(round(v, 3) for v in o.location))

src_dir = os.path.join(ROOT, "assets", "source")
os.makedirs(src_dir, exist_ok=True)
open(os.path.join(src_dir, ".gdignore"), "w").close()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(src_dir, "longzhanqi.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "longzhanqi.glb"),
                          export_format='GLB', export_apply=True, export_yup=True)
print("EXPORTED", os.path.join(OUT_DIR, "longzhanqi.glb"),
      os.path.getsize(os.path.join(OUT_DIR, "longzhanqi.glb")))
