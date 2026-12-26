# CHANGELOG.md — Sword-Rider-King 开发记录

所有变更记录按版本/批次倒序排列，注明分支与提交范围。

## [未发布] — 2026-12-26 战斗规则落地（分支 feature/combat-rules-2026-12-26）
- GPT 第三轮复核修复：气浪对抗触发与气浪显示统一判定（双方转速比例 >0.25 且有效强度 >0，抽为 CombatPhysics.should_aura_clash），低转速/能量归零不触发对抗与稳定性损失；补低转速断言。回归 62/62、自测 PASS、--combat-demo 实跑对撞验证。
- GPT 第二轮复核修复：气浪碰撞与气浪显示改按实际有效气浪强度判断（能量归零后转速衰减期间不再触发气浪对抗/稳定性损失、不再显示气浪）；补气浪分级边界断言（0.099999/0.10/0.249999/0.25/0.449999/0.45 及反向）。回归 61/61、自测 PASS、--combat-demo 实跑对撞验证。
- GPT 复核修复：掀翻计时倾斜 <75° 立即清零、翻覆候选暂停稳定性恢复；开刃能量归零不恢复（关刃才恢复）；delta<=0 不改状态、能量钳制 0~100；低能量实际转速立即钳制 50%；平局原因分别显示双方。回归 60/60、自测 PASS、--combat-demo 实跑对撞验证。
- 胜负：出界（拆墙碰撞、方形擂台、越界 0.25 秒）/ 掀翻（稳定性模拟姿态 ≥75° 持续 3 秒）/ 耐久归零严重损坏，任一判负，同时平局，不限时；结算面板+再来一局重置。
- 伤害重标定：全力正撞约 40~60、擦碰 5~20，普通封顶 75、气浪封顶 120，部位倍率正面 x0.8/侧面 x1.0/尾部 x1.15，一次碰撞只结算一次（冷却 0.25 秒），攻击方承受 40% 反冲。
- 气浪对抗：P=转速比例×能量修正×战刃状态，强度差分级击退 x1.0/1.15/1.35/1.60 与稳定性损失 3/6/10/16。
- 能量 0~100：开刃耗 5~15/秒、关刃恢复 4/秒，能量 <10 转速上限 50%，归零气浪停但不判负。
- HUD 顶部双血条+能量条+掉血残影+场边警告；AI 低血保守、场边压制、能量管理，与玩家同规则。
- 验证：回归 53/53 PASS；战斗物理 9 checks PASS；驾驶自测 PASS；--combat-demo 实跑对撞伤害 15~106（封顶内）；结算截图确认。真机未验证。

## [未发布] — 2026-12-26 合并战斗分支
- 合并 `feature/longzhanqi-combat-physics-2026-12-25`：对手战车与基础 AI、方向性碰撞伤害/击退、刹车不倒车 + 独立倒车按钮、战斗物理文档与测试。
- 冲突解决保留 0.1.7 的漂移侧滑、转向来源分离、分轮半径、气浪跟随与占位车体；`--selftest` 时隔离对手 AI/碰撞，正常游玩不受影响。
- 验证：回归 36/36 PASS；战斗测试 PASS (9 checks)；驾驶自测 PASS（max_speed=17.0、drift_lat_max=7.1、brake_no_reverse=true、reverse_works=true）。真机未验证；伤害量级待调。

## [0.1.7] — 2026-12-26
- 合并 `antigravity/bugfix-0.1.6` 至 `main`：保留 main 的漂移侧滑物理、模型缺失占位车体与自测累计断言，合入分支的转向触控来源分离、地面/围栏防闪面、相机物理帧平滑与避障、材质复用、气浪跟随战刃、分轮半径滚动、车轮/俯仰方向修复及回归测试套件。
- 龙战骑 v6 建模脚本（四片龙牙刃）重新生成 GLB/blend（34,180 三角面），随 Release 附件发布；APK 内含导入后的模型场景。
- `game/export_presets.cfg` 版本更新为 `version/code=8`、`version/name="0.1.7"`。
- 验证：回归测试 36/36 PASS；驾驶自测 PASS（max_speed=17.0、drift_lat_max=7.1、final_speed=-11.0）；Android debug APK 导出并通过签名验证（28,362,649 字节）。真机帧率与触控手感未验证。

## [0.1.6] — 分支 `antigravity/bugfix-0.1.6`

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
