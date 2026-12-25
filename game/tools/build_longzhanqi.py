import bpy, math, os
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
OUT="/home/hatch/workspace/qirenwang-research/game"
MATS={}
def mat(name,rgb,metal=0.35,rough=0.35):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=(*rgb,1)
    b.inputs["Metallic"].default_value=metal
    b.inputs["Roughness"].default_value=rough
    MATS[name]=m; return m
RED=mat("RedArmor",(0.72,0.02,0.02),0.25,0.28)
DRED=mat("DarkRed",(0.42,0.01,0.01),0.25,0.35)
GOLD=mat("Gold",(0.95,0.62,0.05),0.85,0.25)
SILVER=mat("Silver",(0.78,0.80,0.84),0.9,0.22)
WHITE=mat("WhiteArmor",(0.92,0.93,0.95),0.4,0.3)
DARK=mat("DarkChassis",(0.08,0.09,0.10),0.3,0.6)
BLACK=mat("Black",(0.02,0.02,0.02),0.2,0.5)
BLUE=mat("BlueWheel",(0.02,0.10,0.85),0.2,0.4)
YELLOW=mat("YellowPlate",(0.98,0.78,0.04),0.5,0.3)

def finish(o,m,bevel=0.0):
    if m: o.data.materials.append(m)
    if bevel>0:
        mod=o.modifiers.new("bev","BEVEL"); mod.width=bevel; mod.segments=2
        bpy.context.view_layer.objects.active=o
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o
def box(name,loc,size,m,rot=(0,0,0),bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(location=loc,rotation=tuple(math.radians(r) for r in rot))
    o=bpy.context.object; o.name=name; o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,m,bevel)
def cyl(name,loc,r,depth,m,rot=(0,0,0),verts=28):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=depth,location=loc,
        rotation=tuple(math.radians(x) for x in rot))
    o=bpy.context.object; o.name=name; return finish(o,m)
def cone(name,loc,r1,r2,depth,m,rot=(0,0,0),verts=20):
    bpy.ops.mesh.primitive_cone_add(vertices=verts,radius1=r1,radius2=r2,depth=depth,location=loc,
        rotation=tuple(math.radians(x) for x in rot))
    o=bpy.context.object; o.name=name; return finish(o,m)
def prism_yz(name,pts,xc,thick,m):
    # pts: (y,z) profile, extruded along x
    n=len(pts); verts=[]
    for x in (xc-thick/2,xc+thick/2):
        verts+=[(x,y,z) for y,z in pts]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    for i in range(n):
        j=(i+1)%n; faces.append((i,j,n+j,n+i))
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    return finish(o,m,0.012)
def prism_xy(name,pts,zc,thick,m):
    n=len(pts); verts=[]
    for z in (zc-thick/2,zc+thick/2):
        verts+=[(x,y,z) for x,y in pts]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    for i in range(n):
        j=(i+1)%n; faces.append((i,j,n+j,n+i))
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    return finish(o,m,0.012)
def join(parts,name):
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join(); o=bpy.context.object; o.name=name
    return o

# ---------- 下层底盘 ----------
ch=[]
ch.append(prism_xy("ChassisMain",[(-0.82,1.85),(0.82,1.85),(0.98,0.6),(0.98,-1.7),(0.8,-2.15),(-0.8,-2.15),(-0.98,-1.7),(-0.98,0.6)],0.45,0.42,DARK))
for sx in (-1,1):
    ch.append(box("SideBox",(sx*0.92,-0.15,0.42),(0.24,1.5,0.5),DARK,bevel=0.04))
    for i in range(4):
        ch.append(box("Vent",(sx*1.05,-0.45+i*0.22,0.42),(0.03,0.09,0.3),BLACK,bevel=0.005))
    ch.append(cyl("SideDial",(sx*1.05,0.45,0.42),0.13,0.04,DARK,rot=(0,90,0)))
# 前下红色钻头鼻（参考侧面图下层前端）
ch.append(cone("NoseDrill",(0,2.28,0.40),0.20,0.02,0.62,RED,rot=(-90,0,0)))
ch.append(cyl("NoseRing1",(0,2.02,0.40),0.24,0.16,SILVER,rot=(90,0,0)))
ch.append(cyl("NoseRing2",(0,1.84,0.40),0.27,0.18,RED,rot=(90,0,0)))
ch.append(box("FrontBumper",(0,1.62,0.40),(1.7,0.35,0.34),RED,bevel=0.08))
for sx in (-1,1):
    ch.append(box("BumperStripe",(sx*0.72,1.80,0.44),(0.34,0.06,0.16),WHITE,rot=(0,0,sx*18),bevel=0.02))
# 尾部红爪包围
ch.append(box("RearBumper",(0,-2.18,0.45),(1.75,0.32,0.4),RED,bevel=0.07))
for sx in (-1,1):
    ch.append(cone("RearClaw",(sx*0.82,-2.38,0.42),0.13,0.02,0.4,DRED,rot=(90,0,0)))
# 底盘细化：管线、格栅、螺栓、散热片
for sx in (-1,1):
    for i in range(6):
        ch.append(box("GrilleSlat",(sx*1.06,-0.62+i*0.16,0.42),(0.025,0.07,0.34),DARK,bevel=0.004))
    ch.append(cyl("SidePipe",(sx*1.02,-1.55,0.34),0.07,0.9,DARK,rot=(90,0,0),verts=14))
    ch.append(cyl("PipeBend",(sx*1.02,-1.08,0.42),0.07,0.34,DARK,rot=(45,0,0),verts=14))
    ch.append(cyl("PipeJoint",(sx*1.02,-1.95,0.34),0.09,0.14,SILVER,rot=(90,0,0),verts=14))
    for yy in (1.25,0.75,-1.75):
        ch.append(cyl("Bolt",(sx*1.06,yy,0.55),0.035,0.03,SILVER,rot=(0,90,0),verts=10))
    ch.append(box("ChassisStripe",(sx*1.0,1.05,0.60),(0.05,0.85,0.07),GOLD,bevel=0.01))
    # 前下红爪獠牙
    for dx in (0.28,0.55):
        ch.append(cone("FrontFang",(sx*dx,1.86,0.30),0.05,0.01,0.22,WHITE,rot=(180,0,0),verts=10))
join(ch,"Chassis")

# ---------- 战刃圆盘（水平旋转，独立节点） ----------
bl=[]
bl.append(cyl("Disc",(0,0,0),1.24,0.18,SILVER,verts=36))
bl.append(cyl("DiscTop",(0,0,0.10),0.92,0.06,SILVER,verts=36))
bl.append(cyl("DiscHub",(0,0,0.13),0.34,0.10,RED,verts=24))
bl.append(cyl("DiscCore",(0,0,0.19),0.16,0.06,GOLD,verts=20))
for k in range(12):
    a=math.radians(k*30)
    bl.append(box("DiscTooth",(math.sin(a)*1.16,math.cos(a)*1.16,0),(0.30,0.22,0.19),SILVER,rot=(0,0,-math.degrees(a)),bevel=0.02))
    bl.append(box("DiscGroove",(math.sin(a+0.13)*0.95,math.cos(a+0.13)*0.95,0.10),(0.05,0.4,0.03),DARK,rot=(0,0,-math.degrees(a)),bevel=0.005))
# 圆盘刃口分段：16段交替银/深灰 + 尖齿
for k in range(16):
    a=math.radians(k*22.5)
    bl.append(box("RimSeg",(math.sin(a)*1.22,math.cos(a)*1.22,0),(0.42,0.14,0.20),SILVER if k%2==0 else DARK,rot=(0,0,-math.degrees(a)),bevel=0.015))
    bl.append(cone("RimTooth",(math.sin(a+0.196)*1.30,math.cos(a+0.196)*1.30,0),0.07,0.01,0.18,SILVER,rot=(0,90,-math.degrees(a)),verts=4))
bl.append(cyl("DiscRing",(0,0,0.115),0.68,0.025,DARK,verts=36))
blade=join(bl,"BladeRotor"); blade.location=(0,0.50,0.78)

# ---------- 上层装甲 ----------
up=[]
# 主甲板
up.append(prism_xy("Deck",[(-0.78,1.55),(0.78,1.55),(0.95,0.4),(0.95,-1.85),(0.72,-2.12),(-0.72,-2.12),(-0.95,-1.85),(-0.95,0.4)],1.02,0.22,RED))
up.append(prism_xy("DeckGold",[(-0.6,1.5),(0.6,1.5),(0.78,0.5),(0.6,-0.4),(-0.6,-0.4),(-0.78,0.5)],1.16,0.10,GOLD))
# 中央龙头（金红，黑眼）
up.append(prism_yz("DragonHead",[(2.02,1.08),(1.72,1.34),(1.25,1.46),(0.95,1.34),(0.95,1.10),(1.55,1.02)],0,0.52,GOLD))
up.append(prism_yz("DragonSnout",[(2.10,1.02),(1.80,1.20),(1.45,1.22),(1.45,1.02)],0,0.34,RED))
for sx in (-1,1):
    up.append(box("Eye",(sx*0.19,1.66,1.34),(0.13,0.26,0.05),BLACK,rot=(24,0,sx*-18),bevel=0.015))
    # 两侧红色长角（指向前方）
    up.append(cone("SideHorn",(sx*1.02,1.15,1.22),0.17,0.02,1.15,RED,rot=(-96,0,sx*6)))
    up.append(cyl("HornBase",(sx*1.02,0.62,1.22),0.21,0.22,RED,rot=(0,90,0)))
    up.append(cyl("HornStripe",(sx*1.02,1.52,1.24),0.09,0.09,WHITE,rot=(90,0,0)))
    # 银白大龙爪车头（双片刃）
    up.append(prism_yz("ClawOuter",[(2.32,1.02),(2.05,1.30),(1.45,1.52),(1.02,1.44),(1.28,1.14),(1.95,0.98)],sx*0.62,0.13,WHITE))
    up.append(prism_yz("ClawInner",[(2.22,0.98),(1.95,1.20),(1.45,1.34),(1.12,1.28),(1.40,1.04)],sx*0.40,0.10,SILVER))
    up.append(box("ClawStripe",(sx*0.62,1.78,1.36),(0.15,0.5,0.06),BLACK,rot=(-24,0,0),bevel=0.01))
    # 直立银金鳍片（驾驶舱两侧）
    up.append(prism_yz("FinSilver",[(0.95,1.15),(0.78,1.86),(0.55,1.92),(0.42,1.18)],sx*0.48,0.09,WHITE))
    up.append(prism_yz("FinGold",[(0.88,1.15),(0.72,1.72),(0.56,1.76),(0.48,1.16)],sx*0.58,0.07,GOLD))
    # 黄色侧板（尾部）
    up.append(prism_xy("SidePlate",[(sx*0.55,-0.95),(sx*1.12,-1.15),(sx*1.12,-2.05),(sx*0.62,-2.12)],1.04,0.14,YELLOW))
    # 尾部银排气管组（每侧双管）
    for dx in (0.30,0.62):
        up.append(cyl("Exhaust",(sx*dx,-1.92,1.28),0.14,0.62,SILVER,rot=(90,0,0),verts=18))
        up.append(cyl("ExhaustHole",(sx*dx,-2.24,1.28),0.10,0.03,BLACK,rot=(90,0,0),verts=18))
    # 黑色圆柱（甲板上4个）
    for yy in (-0.85,-1.25):
        up.append(cyl("DeckCyl",(sx*0.48,yy,1.24),0.12,0.22,BLACK,verts=18))
        up.append(cyl("DeckCylTop",(sx*0.48,yy,1.36),0.09,0.03,DARK,verts=18))
    # 尾翼白板
    up.append(prism_yz("TailFin",[(-1.55,1.12),(-1.85,1.62),(-2.18,1.60),(-2.12,1.12)],sx*0.88,0.09,WHITE))
for sx in (-1,1):
    up.append(box("SideArmor",(sx*0.88,-0.55,1.14),(0.16,1.9,0.34),RED,rot=(0,sx*14,0),bevel=0.04))
    up.append(box("SideTrim",(sx*0.97,-0.55,1.00),(0.06,1.8,0.09),GOLD,rot=(0,sx*14,0),bevel=0.015))
# 金色竖鳍（中央）
up.append(prism_yz("CenterFin",[(1.30,1.30),(1.05,1.94),(0.82,1.96),(0.78,1.32)],0,0.08,GOLD))
# 驾驶舱
up.append(box("Cockpit",(0,0.15,1.30),(0.78,0.95,0.34),RED,bevel=0.07))
up.append(box("CockpitGlass",(0,0.42,1.44),(0.58,0.5,0.14),BLACK,rot=(-16,0,0),bevel=0.04))
up.append(cyl("DeckEmblem",(0,-0.52,1.22),0.24,0.07,GOLD,verts=24))
# 后甲板红金纹
for sx in (-1,1):
    up.append(box("DeckStripe",(sx*0.42,-1.55,1.16),(0.16,0.85,0.05),GOLD,rot=(0,0,sx*10),bevel=0.01))
# ===== 细化轮：龙头面部 =====
for sx in (-1,1):
    up.append(box("BrowRidge",(sx*0.20,1.72,1.42),(0.16,0.34,0.07),GOLD,rot=(28,0,sx*-22),bevel=0.02))
    up.append(box("EyeGlow",(sx*0.20,1.68,1.36),(0.07,0.16,0.03),YELLOW,rot=(24,0,sx*-18),bevel=0.008))
    up.append(cone("FangBig",(sx*0.16,2.02,1.06),0.045,0.008,0.24,WHITE,rot=(180,0,0),verts=10))
    up.append(cone("FangSmall",(sx*0.07,2.06,1.04),0.03,0.006,0.16,WHITE,rot=(180,0,0),verts=8))
    up.append(cyl("Nostril",(sx*0.09,2.08,1.16),0.03,0.04,BLACK,rot=(90,0,0),verts=10))
    up.append(box("CheekPlate",(sx*0.30,1.42,1.22),(0.06,0.42,0.24),RED,rot=(0,sx*18,0),bevel=0.02))
    up.append(box("JawTrim",(sx*0.20,1.78,1.00),(0.08,0.5,0.06),GOLD,rot=(-8,0,0),bevel=0.015))
up.append(prism_yz("LowerJaw",[(2.08,1.00),(1.82,0.92),(1.40,0.94),(1.40,1.04),(1.90,1.06)],0,0.36,DRED))
for i in range(5):
    up.append(cone("Tooth",( -0.12+i*0.06,2.02,0.98),0.018,0.004,0.09,WHITE,rot=(0,0,0),verts=6))
# 鼻梁金鳍分段
for i,yy in enumerate((1.95,1.72,1.50)):
    up.append(prism_yz("NoseFin",[(yy,1.24),(yy-0.10,1.48-i*0.03),(yy-0.22,1.26)],0,0.05,GOLD))
# ===== 装甲叠片与刻线 =====
for sx in (-1,1):
    for i in range(3):
        up.append(box("ArmorLayer",(sx*(0.90+i*0.015),0.55-i*0.62,1.18-i*0.02),(0.10,0.58,0.30),RED if i%2==0 else DRED,rot=(0,sx*16,0),bevel=0.03))
        up.append(box("ArmorLine",(sx*0.97,0.26-i*0.62,1.18-i*0.02),(0.04,0.05,0.30),BLACK,rot=(0,sx*16,0),bevel=0.005))
    # 黄侧板纹路三道刻槽
    for i in range(3):
        up.append(box("PlateGroove",(sx*0.88,-1.35-i*0.28,1.125),(0.34,0.05,0.02),DARK,rot=(0,0,sx*8),bevel=0.004))
    up.append(box("PlateEdge",(sx*1.10,-1.60,1.06),(0.05,0.95,0.16),GOLD,bevel=0.01))
    # 金侧裙叠层
    for i in range(3):
        up.append(box("GoldSkirt",(sx*0.96,-0.95-i*0.34,0.98),(0.08,0.30,0.10),GOLD,rot=(0,sx*10,0),bevel=0.015))
    # 排气管细节：套环+支架
    for dx in (0.30,0.62):
        up.append(cyl("ExhaustRing",(sx*dx,-2.12,1.28),0.155,0.08,DARK,rot=(90,0,0),verts=18))
        up.append(box("ExhaustBracket",(sx*dx,-1.78,1.10),(0.08,0.10,0.22),DARK,bevel=0.01))
    # 龙爪第三刃片+金刃口+黑V纹
    up.append(prism_yz("ClawThird",[(2.14,1.30),(1.80,1.56),(1.30,1.66),(1.05,1.52),(1.50,1.36)],sx*0.50,0.09,WHITE))
    up.append(box("ClawGoldEdge",(sx*0.62,2.10,1.10),(0.14,0.55,0.05),GOLD,rot=(-38,0,0),bevel=0.01))
    up.append(box("ClawChevron",(sx*0.40,1.62,1.30),(0.12,0.30,0.05),BLACK,rot=(30,0,sx*20),bevel=0.008))
    # 红长角弯曲：两段下弯尖端
    up.append(cone("HornBend",(sx*1.04,1.78,1.16),0.075,0.012,0.52,RED,rot=(-104,0,sx*4)))
    up.append(cyl("HornRing",(sx*1.02,0.86,1.22),0.185,0.08,SILVER,rot=(90,0,0),verts=16))
    # 驾驶舱侧进气口+立柱
    up.append(box("CockpitIntake",(sx*0.44,0.30,1.28),(0.10,0.55,0.26),BLACK,rot=(0,sx*12,0),bevel=0.02))
    up.append(box("CockpitPillar",(sx*0.36,0.62,1.46),(0.07,0.10,0.34),GOLD,rot=(-18,0,0),bevel=0.015))
    # 尾翼金徽
    up.append(cyl("TailEmblem",(sx*0.94,-1.92,1.38),0.11,0.03,GOLD,rot=(0,90,0),verts=20))
# 甲板刻线
for yy in (0.95,0.55,-0.15,-1.05):
    up.append(box("DeckLine",(0,yy,1.145),(1.25,0.035,0.02),BLACK,bevel=0.004))
for sx in (-1,1):
    up.append(box("DeckChevron",(sx*0.45,-0.78,1.16),(0.14,0.55,0.04),GOLD,rot=(0,0,sx*-28),bevel=0.01))
join(up,"UpperArmor")

# ---------- 车轮（蓝，前小后大） ----------
def wheel(name,loc,r,width):
    parts=[]
    parts.append(cyl("Tire",(0,0,0),r,width,BLUE,rot=(0,90,0),verts=28))
    parts.append(cyl("Hub",(0,0,0),r*0.58,width+0.03,RED,rot=(0,90,0),verts=20))
    parts.append(cyl("Axle",(0,0,0),r*0.20,width+0.06,DARK,rot=(0,90,0),verts=12))
    for k in range(8):
        a=math.radians(k*45)
        parts.append(box("Tread",(0,math.sin(a)*r*0.97,math.cos(a)*r*0.97),(width*0.9,r*0.28,r*0.22),BLUE,rot=(math.degrees(a),0,0),bevel=0.01))
    w=join(parts,name); w.location=loc; return w
defs=[("WheelFL",(-0.98,1.42,0.25),0.25,0.20,True),("WheelFR",(0.98,1.42,0.25),0.25,0.20,True),
      ("WheelRL",(-0.98,-1.28,0.43),0.43,0.26,False),("WheelRR",(0.98,-1.28,0.43),0.43,0.26,False)]
for name,loc,r,wd,front in defs:
    w=wheel(name,loc,r,wd)
    if front:
        p=bpy.data.objects.new(name+"_Pivot",None); bpy.context.collection.objects.link(p)
        p.location=loc; bpy.context.view_layer.update()
        w.parent=p; w.matrix_parent_inverse=p.matrix_world.inverted()

tris=0
for o in bpy.context.scene.objects:
    if o.type=='MESH':
        o.data.calc_loop_triangles(); tris+=len(o.data.loop_triangles)
print("TRIS",tris,"MATS",len(MATS),"OBJECTS",[o.name for o in bpy.context.scene.objects])
os.makedirs(os.path.join(OUT,"assets/vehicles"),exist_ok=True)
os.makedirs(os.path.join(OUT,"assets/source"),exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,"assets/source/longzhanqi.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,"assets/vehicles/longzhanqi.glb"),
    export_format='GLB',export_apply=True,export_yup=True)
print("EXPORTED")
