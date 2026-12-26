# TEST_REPORT.md — Sword-Rider-King 测试记录

> 本文件仅记录**真实执行过**的命令与输出摘要，区分「实际运行验证」「静态检查」「环境限制未验证」。

## 2026-12-26 战斗规则（feature/combat-rules-2026-12-26）
- GPT 第三轮复核修复后：回归 run_tests.gd 62/62 PASS（新增 combat.aura_clash_requires_blade_ratio 低转速断言）；--selftest PASS（max_speed=17.0 drift_lat_max=7.1 brake_no_reverse=true reverse_works=true）；--combat-demo xvfb 实跑 8 次 COMBAT_HIT 伤害 15~106（气浪封顶 120 内），气浪对抗分级触发。
- GPT 第二轮复核修复后：回归 run_tests.gd 61/61 PASS（新增气浪分级边界断言 combat.aura_clash_boundaries）；--selftest PASS（max_speed=17.0 drift_lat_max=7.1 brake_no_reverse=true reverse_works=true）；--combat-demo xvfb 实跑 6 次 COMBAT_HIT 伤害 12~106（气浪封顶 120 内），气浪对抗分级触发；软件渲染帧率低，capture-frame=300 截图在 60 秒超时内未截到（对撞日志已验证）。
- GPT 复核修复后：回归 run_tests.gd 60/60 PASS（新增掀翻清零/能量不恢复/delta 非正/能量钳制/低能量即时钳制/平局双原因断言）；--selftest PASS；--combat-demo xvfb 实跑对撞伤害 15~33（封顶内）并截图。
- 回归 run_tests.gd：53/53 PASS（新增伤害量级/封顶/气浪分级/能量/掀翻/胜负判定/边界无墙碰撞）。
- combat_physics_test.gd：PASS (9 checks)。
- --selftest：PASS（max_speed=17.0 drift_lat_max=7.1 brake_no_reverse=true reverse_works=true）。
- --combat-demo xvfb 实跑：8 次 COMBAT_HIT，伤害 15~106（气浪封顶 120 内），气浪对抗分级触发。
- --force-result=win 截图 shots/combat-result.png：胜利结算+原因+再来一局正常；shots/combat-rules.png 双血条/能量条正常。
- 未验证：真机帧率/触控、完整一局自然打到结算的时长、掀翻演出真机观感。

## 环境信息
- Godot：`4.8.stable.official.6b1d9928d`（`~/workspace/godot/godot`）
- 图形环境：无硬件 GPU；支持 `xvfb-run` + Mesa `llvmpipe` OpenGL 4.5 Compatibility 软件渲染
- 0.1.7 合并验证环境含本地生成的 `game/assets/vehicles/longzhanqi.glb`（二进制随 Release 发布，不入源码仓库）

---

## 0.1.7 合并验证（2026-12-26）
- 合并：`main`（`f9f2dd7`）与 `antigravity/bugfix-0.1.6`（`cd2170e`），冲突文件 `arena.gd`、`main.gd`、`vehicle_controller.gd`、`vehicle_model.gd` 按语义合并（保留 main 漂移物理与占位车体，合入分支触控/相机/分轮半径等修复）。
- 模型：Blender 4.2.3 运行 `game/tools/build_longzhanqi.py`，TRIS 34180、MATS 10，节点含 Chassis/BladeRotor/UpperArmor/WheelFL/WheelFL_Pivot/WheelFR/WheelFR_Pivot/WheelRL/WheelRR；GLB 2,279,416 字节，sha256 `57ee517cae4ff01f6870403592595f8d09dd96cbce5180580a8722a48730376f`。
- 回归：`godot --headless --path game -s res://tests/run_tests.gd` 退出码 0，`TEST_SUMMARY passed=36 failed=0 result=PASS`。
- 自测：`godot --headless --path game -- --selftest` 退出码 0，`SELFTEST max_speed=17.0 turned_rad=2.5 drift=true drift_lat_max=7.1 final_speed=-11.0 grounded=true stick_on=true stick_reset=true multi=true hud_knob_centered=true heading_front_negz=true blade_rot_y=true wheel_rot_x=true btn_all=true btn_release=true wheel_dir=true pitch_accel=true pitch_brake=true result=PASS`。
- APK：`--export-debug Android` 成功，`sword-rider-king-0.1.7.apk` 28,362,649 字节，sha256 `d3049310da445e6e50a00de9a2cb188f4974293ee57fadd2552c7b3d7a061045`；aapt2 显示 `versionCode='8' versionName='0.1.7'`；apksigner 验证通过（Android Debug 签名）。
- 未验证：真机安装、帧率、触控手感、发热。

---

## 第四批验证（2026-12-25，T4.1 车轮半径核对 + T4.2 版本号同步）

### 1. T4.2 版本号同步（`game/export_presets.cfg`）
- 静态核对：`git diff` 仅修改 `version/code=6` → `7`、`version/name="0.1.5"` → `"0.1.6"`；全仓 `game/` 内已无残留 `"0.1.5"`。
- 回归复验：`run_tests.gd` 退出码 `0`（36/36 通过）；`--selftest` 退出码 `1`（13 项非 GLB 断言通过，4 项缺 GLB 断言为已知环境失败）。
- 未验证：Android APK 导出打包与真机安装版本号展示（缺 Android 导出模板及本仓库无 GLB）。

### 2. 只读静态核对（T4.1）：`build_longzhanqi.py`、`git log` 与参考 `longzhanqi.glb` 元数据
- `git log -S "0.42"` 确认 `0.42` 为初始占位灰模轮径；未改动建模脚本与任何模型资源。
- 只读解析 `~/workspace/qirenwang-research/game/assets/vehicles/longzhanqi.glb` 的 glTF JSON：
  - `BladeRotor`：`translation=[0, 0.78, -0.50]`（与 `DEFAULT_AURA_POS` 完全一致）。
  - `WheelFL`/`WheelFR`：`Wheel*_Pivot.translation=[±1, 0.19, -1.30]`，`rotation=[0, 0, -0.7071, 0.7071]`（绕 Z `-90°`），网格含胎齿半径 `0.2033`（名义 `0.19`）。
  - `WheelRL`/`WheelRR`：`translation=[±1, 0.33, 1.22]`，`rotation=[0, 0, -0.7071, 0.7071]`（绕 Z `-90°`），网格含胎齿半径 `0.3531`（名义 `0.33`）。
- Godot 4.8 headless 轴向脚本验证：`order=2` (`EULER_ORDER_YXZ`) 下设置 `rotation.x=-0.5` 时，车轴 `basis.y` 保持 `(1, 0, 0)`，轮顶 `(0, 1, 0)` 前滚至 `(0, 0.877583, -0.479426)`，父空间 AABB 投影半径准确为 `0.2033`。

### 3. 实际运行：独立回归测试套件 `game/tests/run_tests.gd`
- 命令：`~/workspace/godot/godot --headless --path game -s res://tests/run_tests.gd`
- 退出码：`0`，`TEST_SUMMARY passed=36 failed=0 result=PASS`（新增 8 项：`wheel.measure_front_radius_rotated_glb`、`wheel.measure_rear_radius_rotated_glb`、`wheel.fallback_front_radius`、`wheel.fallback_rear_radius`、`wheel.front_rolls_at_own_radius`、`wheel.rear_rolls_at_own_radius`、`wheel.front_spins_faster_than_rear`、`wheel.rotation_z_preserved`）。

### 4. 实际运行：原有 `--selftest`
- 命令：`~/workspace/godot/godot --headless --path game -- --selftest`
- 退出码：`1`（预期：仅缺 GLB 的 4 项模型断言失败）
- 结论：13 项非 GLB 断言全部通过，4 项缺 GLB 断言为已知环境失败。

---

## 最终验证（2026-12-25，第二批 + 第三批完成后）

### 1. 实际运行：独立回归测试套件 `game/tests/run_tests.gd`
- 命令：`~/workspace/godot/godot --headless --path game -s res://tests/run_tests.gd`
- 退出码：`0`
- 关键输出：
  ```text
  SWORD_RIDER_KING_TRAINING_OK
  PASS arena.ground_collision_top_zero
  PASS arena.outer_below_inner_no_zfight
  PASS arena.inner_top_matches_collision
  PASS arena.line_above_floor_center
  PASS arena.line_above_floor_side_l
  PASS arena.line_above_floor_side_r
  PASS arena.ring_above_floor
  PASS arena.fence_corners_no_overlap
  PASS arena.material_reuse
  INFO arena.materials meshes=46 unique_mats=13 cache=13
  PASS steer.touch_only
  PASS steer.key_overrides_touch
  PASS steer.touch_drag_no_flicker_while_key_held
  PASS steer.release_key_restores_touch
  PASS steer.release_touch_keeps_key
  PASS steer.both_released_smooth_decay
  PASS steer.both_released_returns_zero
  PASS hud.multitouch_three_buttons_on
  PASS hud.multitouch_release_one_isolated
  PASS hud.multitouch_all_released
  PASS model.aura_follows_blade_node
  PASS model.aura_not_child_of_blade
  PASS model.aura_fallback_without_blade
  PASS camera.bounds_wired_from_arena
  PASS camera.uses_physics_process
  PASS camera.clamped_inside_south_wall
  PASS camera.compressed_lifts_height
  PASS camera.raycast_blocks_wall_clip
  PASS camera.raycast_above_min_height
  TEST_SUMMARY passed=28 failed=0 result=PASS
  ```
- 结论：**28/28 通过**（注：启动时打印的 4 行 GLB 缺失 `ERROR` 为已知仓库环境缺失，不影响测试逻辑）。

### 2. 实际运行：原有 `--selftest`
- 命令：`~/workspace/godot/godot --headless --path game -- --selftest`
- 退出码：`1`（预期：仅缺 GLB 的 4 项模型断言失败）
- 输出：
  ```text
  SWORD_RIDER_KING_TRAINING_OK
  SELFTEST max_speed=26.6 turned_rad=3.06 drift=true final_speed=-11.0 pos=(31.46122, 0.000943, -5.143353) grounded=true stick_on=true stick_reset=true multi=true hud_knob_centered=true heading_front_negz=false blade_rot_y=false wheel_rot_x=false btn_all=true btn_release=true wheel_dir=false pitch_accel=true pitch_brake=true result=FAIL
  ```
- 结论：
  - 通过（13 项）：`max_speed`、`turned_rad`、`drift`、`final_speed`、`grounded`、`stick_on`、`stick_reset`、`multi`、`hud_knob_centered`、`btn_all`、`btn_release`、`pitch_accel`、`pitch_brake`
  - 已知环境失败（4 项，因缺 GLB）：`heading_front_negz`、`blade_rot_y`、`wheel_rot_x`、`wheel_dir`

### 3. 实际运行：`xvfb-run` 软件渲染截图检查（OpenGL Compatibility）
- 命令：`timeout 30 xvfb-run -a -s "-screen 0 1280x720x24" ~/workspace/godot/godot --path game --rendering-driver opengl3 -- --capture=<scratch>/arena_check.png --capture-frame=15 --capture-stick`
- 退出码：`0`，生成 `1920x1080` PNG（440,497 字节），已用 `read_file` 目视检查：
  - 地面、边线、围栏角落及橙色压顶条无闪面/重合伪影；
  - 左侧虚拟摇杆旋钮位置正确（向右上推）；
  - 右侧「战刃」「加速」按钮通过真实 `simulate_button_touch` 进入按下高亮状态，「刹车」保持未按下；
  - 速度 HUD 显示 `76 km/h 漂移`；
  - 车辆本身因本仓库缺 GLB 未显示（预期）。

### 4. 未在本环境实际验证（需完整模型或真机）
- 真实 `longzhanqi.glb` 加载、车头朝向 `heading_front_negz`、战刃/车轮节点动画与真实 `BladeRotor` 气浪位置对齐；
- 真实 Android 触屏多点触控、高帧率相机平滑体感与移动端深度缓冲闪面；
- 真实 GLB 载入后分轮滚动视觉匹配度（名义 `0.19`/`0.33` 与胎齿外径 `0.2033`/`0.3531` 的实机观感及 `wheel_rot_x`/`wheel_dir` 断言）；
- Android APK 打包安装运行。

---

## 基线测试（2026-12-25，提交 `5c342bc` 修复前）
- 命令：`~/workspace/godot/godot --headless --path game -- --selftest`
- 退出码：`1`（13 项非 GLB 断言通过，4 项缺 GLB 断言失败）
- 输出：
  ```text
  SELFTEST max_speed=26.6 turned_rad=3.06 drift=true final_speed=-11.0 pos=(31.46122, 0.000943, -5.143353) grounded=true stick_on=true stick_reset=true multi=true hud_knob_centered=true heading_front_negz=false blade_rot_y=false wheel_rot_x=false btn_all=true btn_release=true wheel_dir=false pitch_accel=true pitch_brake=true result=FAIL
  ```
