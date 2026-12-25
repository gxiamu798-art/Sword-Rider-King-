# TEST_REPORT.md — Sword-Rider-King 测试记录

> 本文件仅记录**真实执行过**的命令与输出摘要，区分「实际运行验证」「静态检查」「环境限制未验证」。

## 环境信息
- Godot：`4.8.stable.official.6b1d9928d`（`~/workspace/godot/godot`）
- 图形环境：无硬件 GPU；支持 `xvfb-run` + Mesa `llvmpipe` OpenGL 4.5 Compatibility 软件渲染
- 分支：`antigravity/bugfix-0.1.6`
- 已知环境缺失：本仓库无 `game/assets/vehicles/longzhanqi.glb`（完整模型在 `~/workspace/qirenwang-research/game/`，未复制入仓库）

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
- 车轮滚动半径 `0.42` 与实际前后轮半径（`0.19`/`0.33`）视觉匹配度；
- Android APK 打包安装运行。

---

## 基线测试（2026-12-25，提交 `5c342bc` 修复前）
- 命令：`~/workspace/godot/godot --headless --path game -- --selftest`
- 退出码：`1`（13 项非 GLB 断言通过，4 项缺 GLB 断言失败）
- 输出：
  ```text
  SELFTEST max_speed=26.6 turned_rad=3.06 drift=true final_speed=-11.0 pos=(31.46122, 0.000943, -5.143353) grounded=true stick_on=true stick_reset=true multi=true hud_knob_centered=true heading_front_negz=false blade_rot_y=false wheel_rot_x=false btn_all=true btn_release=true wheel_dir=false pitch_accel=true pitch_brake=true result=FAIL
  ```
