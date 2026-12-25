# TASKS.md — Sword-Rider-King 自主开发任务清单

> 当前分支：`antigravity/bugfix-0.1.6`（基于 `main` `e742b51`，保留第一批提交 `5c342bc`）
> 状态标记：`[ ]` 待办 / `[~]` 进行中 / `[x]` 已完成并验证 / `[!]` 阻塞需人工处理

## 0. 工作流与基础设施
- [x] **T0.1** 检查 Git 仓库、分支状态、Godot 4.8 与 Antigravity 自动化能力
- [x] **T0.2** 建立项目规则与追踪文档（`AGENTS.md`、`TASKS.md`、`CHANGELOG.md`、`TEST_REPORT.md`）

## 1. 第一批（已有提交 `5c342bc`，保留并完成回归复验）
- [x] **T1.1** HUD 多点触控按 `index` 追踪与释放（`game/scripts/hud.gd`）— `run_tests.gd` 3/3 与 `--selftest` 均通过，并经软件渲染截图确认按钮高亮状态
- [x] **T1.2** 车轮前滚旋转方向修正（`game/scripts/vehicle_controller.gd`）— 仅静态核对（本仓库缺 GLB，`wheel_dir` 属已知环境失败）
- [x] **T1.3** 车身加减速俯仰方向修正（`game/scripts/vehicle_controller.gd`）— `--selftest` 中 `pitch_accel=true`、`pitch_brake=true` 通过

## 2. 第二批（高优先级：操作 / 渲染正确性 / 视角）
- [x] **T2.1** [P1] 修复键盘与触摸摇杆转向冲突（`game/scripts/vehicle_controller.gd`）
  - 已分离 `_touch_steer` 与 `_read_key_steer()`，补充 `delta: float` 类型；7/7 转向组合断言通过。
- [x] **T2.2** [P1] 修复地面与围栏角落重合闪面 z-fighting（`game/scripts/arena.gd`）
  - 外层地面视觉顶面压低至 `y=-0.04`（碰撞顶面维持 `y=0.0`），场内地板顶面 `y=0.0`，标线底面抬高至 `y=0.004`，中圈底面 `y=0.004`，东西围栏及压顶条收进南北墙内侧；8/8 几何断言 + `xvfb-run` 渲染截图验证通过。
- [x] **T2.3** [P1] 修复相机穿墙与帧率抖动（`game/scripts/camera_rig.gd`、`game/scripts/main.gd`）
  - 迁至 `_physics_process` 同步物理帧并使用指数阻尼平滑；加入场内边界约束 + 物理射线避障 + 贴墙自动抬高；6/6 断言通过（真机高帧率肉眼抖动感仍需实机验证）。

## 3. 第三批（中优先级：性能 / 节点引用 / 代码整洁）
- [x] **T3.1** [P2] 竞技场材质复用缓存（`game/scripts/arena.gd`）
  - `_mat_cache` 复用同参 `StandardMaterial3D`：46 个网格复用 13 个材质（减少 71.7%），断言通过。
- [x] **T3.2** [P2] 气浪环位置改为动态引用战刃节点（`game/scripts/vehicle_model.gd`）
  - 新增 `get_blade_local_position()` 沿父链变换到 `body_root` 局部坐标，保持气浪为 `body_root` 子节点不随战刃重复自转，无战刃时回退 `DEFAULT_AURA_POS = (0, 0.78, -0.50)` 并修正旧注释；3/3 mock 节点测试通过（真实 GLB 待有模型环境复验）。
- [x] **T3.3** [P2] 清理无用/冗余自测代码并独立新增单元测试（`game/scripts/main.gd`、`game/tests/run_tests.gd`）
  - 移除 `heading_ok` 被覆盖的死赋值、修正 `--capture-stick` 遮蔽 `Node.name` 且改走 `simulate_button_touch` 真实多点触控路径、移除 `wheel_dir` 易回绕的 `angle_difference` 冗余分支；新增独立 `game/tests/run_tests.gd`（28/28 通过）。

## 4. 后续待办 / 需人工确认项（不阻断当前批次）
- [x] **T4.1** [P3] 核对前/后车轮滚动角速度半径参数（`vehicle_controller.gd` / `vehicle_model.gd`）
  - 经 `git log` 溯源确认原 `0.42` 为旧占位灰模轮径；只读核对 `build_longzhanqi.py` 与参考 GLB：前轮名义半径 `0.19`（含胎齿外径 `0.2033`）、后轮名义半径 `0.33`（含胎齿外径 `0.3531`），旧值导致前轮慢 55%、后轮慢 21%，且 `rotation.z = -90°` 下 `EULER_ORDER_YXZ` 绕 X 滚轴正确。
  - 已改为 `VehicleModel` 按网格父空间 AABB 自动测算各轮半径（无网格回退 `0.19`/`0.33`）与 `VehicleController` 分轮累计 `_wheel_angles`；8 项新增单元测试 + `run_tests.gd` 36/36 通过。
- [x] **T4.2** [P3] 同步 `game/export_presets.cfg` 版本号至 `0.1.6`（`version/code=7`、`version/name="0.1.6"`），与分支 `antigravity/bugfix-0.1.6` 及既有递增惯例一致（APK 实际导出打包仍需含 GLB 与 Android 模板环境完成）。
- [ ] **T4.3** [人工/环境] 在包含 `longzhanqi.glb` 的完整工程或真机 Android 上复验：GLB 加载、`heading_front_negz`、`blade_rot_y`、`wheel_rot_x`、`wheel_dir`、气浪环实际对齐位置、真实多点触控、高帧率相机平滑度与移动端闪面。
- [ ] **T4.4** [人工] 推送分支 `antigravity/bugfix-0.1.6` 至 GitHub 并审阅合并（按指令由 Muse 负责，本智能体不执行 `git push` 或 merge）。
