# Sword-Rider-King 项目规则（Antigravity 自动加载）

## 权限与 Git 安全规则
1. 所有代码修改必须在独立分支进行（当前分支：`antigravity/bugfix-0.1.6`）。
2. 严禁直接修改、提交、合并或推送 `main`。
3. 严禁擅自合并分支；默认**不执行 `git push`**（推送由 Muse 负责），只做本地 commit。
4. 不得删除原有功能或伪造断言来掩盖错误。
5. 涉及删除大量文件、重构核心架构、引入外部依赖、密钥或权限变更时，必须先向用户申请批准。
6. 不要覆盖其他智能体在当前分支上的已有提交或修改。

## 环境与已知限制
- Godot 4.8 可执行文件：`~/workspace/godot/godot`（`4.8.stable.official.6b1d9928d`）。
- 本仓库刻意不包含 `game/assets/vehicles/longzhanqi.glb`（完整模型位于 `~/workspace/qirenwang-research/game/`，仅作只读参考）。
- 运行 `--selftest` 时，`heading_front_negz`、`blade_rot_y`、`wheel_rot_x`、`wheel_dir` 因缺少 GLB 而失败属于已知环境问题，**不要为此修改代码或弱化断言**。

## 自主工作流与验证命令
- 任务清单：[TASKS.md](TASKS.md)
- 开发记录：[CHANGELOG.md](CHANGELOG.md)
- 测试记录：[TEST_REPORT.md](TEST_REPORT.md)
- 每次修改后按顺序运行适用测试，结果如实记录到 `TEST_REPORT.md`：
  - 原有自测：`~/workspace/godot/godot --headless --path game -- --selftest`
  - 独立回归测试：`~/workspace/godot/godot --headless --path game -s res://tests/run_tests.gd`
- 每项任务完成后同步更新 `TASKS.md`、`CHANGELOG.md`、`TEST_REPORT.md`，验证通过后再做本地 commit。
- 若某项任务无法在当前环境解决，记录报错、已尝试方法和需人工处理事项，然后继续其他无依赖任务。
