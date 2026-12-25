# CHANGELOG.md — Sword-Rider-King 开发记录

所有变更记录按版本/批次倒序排列，注明分支与提交范围。

## [0.1.6-wip] — 分支 `antigravity/bugfix-0.1.6`（本地提交，未推送/未合并）

### 第四批（T4.1 车轮半径核对与分轮滚动 / T4.2 版本号同步）
- `game/export_presets.cfg`：`version/code` 从 `6` 递增为 `7`，`version/name` 从 `"0.1.5"` 更新为 `"0.1.6"`，与当前分支一致。
- `vehicle_model.gd`（提交 `0f86974`）：新增 `DEFAULT_FRONT_WHEEL_RADIUS`（`0.19`）、`DEFAULT_REAR_WHEEL_RADIUS`（`0.33`）、`MIN_WHEEL_RADIUS`（`0.05`）、`wheel_radii`、`get_wheel_radius()` 及 `_measure_wheel_radius()`，在 `_ready()` 中按轮轴父空间 AABB 自动测算各轮实际外半径（兼容 Blender GLB 导出 `rotation.z=-90°`），无网格时回退名义半径。
- `vehicle_controller.gd`：移除旧占位灰模遗留的统一 `0.42` 除数与共享 `_wheel_angle`，改为 `_wheel_angles` 按各轮半径独立计算滚动角速度（不改任何物理/操控参数）。
- `game/tests/run_tests.gd`：新增 8 项车轮半径测算、回退值、角速度比值与 `rotation.z` 保持断言（36/36 通过）。

### 第三批（性能 / 节点引用 / 自测清理）
- `arena.gd`：新增 `_mat_cache` 缓存同色/粗糙度/发光的 `StandardMaterial3D`（46 个网格复用 13 个材质实例，减少 71.7%）。
- `vehicle_model.gd`：新增 `get_blade_local_position()` 动态引用 `BladeRotor` 在 `body_root` 下的局部坐标设置气浪环位置（保持兄弟节点不随战刃重复自转），无节点时回退 `DEFAULT_AURA_POS = Vector3(0, 0.78, -0.50)`，并修正过期坐标注释。
- `main.gd`：清理 `--selftest` 中被立即覆盖的 `heading_ok` 死赋值及 `wheel_dir` 中存在 `>π` 回绕风险的 `angle_difference` 冗余分支；`--capture-stick` 改用 `simulate_button_touch` 真实多点触控路径并消除 `name` 遮蔽警告。
- `game/tests/run_tests.gd`：新增独立 headless 回归测试套件（28 项断言覆盖批 1/2/3）。

### 第二批（提交 `459c110`）
- `vehicle_controller.gd`：分离 `_touch_steer` 与 `_read_key_steer()`，修复键盘与摇杆互相覆盖、拖动单帧跳变及松键后卡死问题；补充 `_read_keyboard(delta: float)` 类型标注。
- `arena.gd`：外层地面视觉顶面压低到 `y=-0.04`（碰撞顶面仍为 `y=0.0`），场内地板顶面 `y=0.0`，标线与中圈底面抬高至 `y=0.004`，东西围栏及压顶条收进南北墙内侧，消除共面 z-fighting。
- `camera_rig.gd` & `main.gd`：相机更新迁入 `_physics_process` 并改用指数平滑消除物理/渲染相位抖动；新增竞技场边界约束、物理射线防穿墙避障、贴墙自动抬高及 `look_at` 安全防护；`--capture-closeup` 同步改为 `set_physics_process(false)`。

### 工作流初始化（提交 `6acc84c`）
- 新增 [AGENTS.md](AGENTS.md)、[TASKS.md](TASKS.md)、[CHANGELOG.md](CHANGELOG.md)、[TEST_REPORT.md](TEST_REPORT.md)。

### 既有提交（保留）
- `5c342bc` 第一批修复：HUD 多点触控按 index 追踪 / 车轮旋转方向 / 车身俯仰方向（0.1.6）。

---

## [0.1.5] — `main` (`e742b51`)
- 修复 ChatGPT 检查 4 问题：HUD 强类型 / 转向回正时间相关 / 漂移断言 / 模型完整性检查。
