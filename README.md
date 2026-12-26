# 骑刃王 3D 游戏项目

本仓库用于开发一款受动画《铁甲威虫之骑刃王》启发的 3D Android 战车竞技游戏。

## 当前方向
- 平台：Android；引擎：Godot 4.8；画面：3D 横屏。
- 操作：自由方向驾驶，左侧摇杆，右侧加速、刹车、战刃和冲刺。
- 战斗：参考原作竞技感，加入自由走位、绕后和战术攻击。
- 首个可玩原型：单机 1v1 训练场。

## 本地运行准备
模型文件 `game/assets/vehicles/longzhanqi.glb` 若不在本地（例如全新 clone 后只有 `.import`），
先用 Blender 生成（需要本机已安装 Blender 并可在命令行调用）：

```bash
blender -b -P game/tools/build_longzhanqi.py
```

脚本会自动定位 `game/` 目录，在其中生成 `assets/source/longzhanqi.blend` 和
`assets/vehicles/longzhanqi.glb`。在 GLB 生成前直接运行游戏也能进入场景，但战车会显示为占位模型，
并在日志中提示模型加载失败。

自测（无需模型也可跑通核心断言，完整 GLB 模型下验证原始节点约定）：

```bash
godot --path game -- --selftest
```

## 资料原则
1. 原作明确展示的事实、二手资料记载、游戏设计推断必须分开标注。
2. 不确定的车辆尺寸、质量、马力、速度、碰撞公式等不得伪装成官方参数。
3. 战车外观以多角度动画画面为依据。
4. 当前资料库是研究起点，不代表已完成逐集逐帧考据。

## 文档
- [原作研究总览](docs/original_research.md)
- [人物资料](docs/characters.md)
- [骑刃王资料](docs/vehicles.md)
- [战斗规则与游戏化](docs/combat_rules.md)
- [视觉参考与取材方法](docs/visual_references.md)
- [游戏设计原则](docs/game_design_rules.md)

## 版权说明
动画及其角色、名称、战车造型、画面和音乐等相关权利归相应权利人所有。本项目目前为个人学习/原型研究用途。公开发行或商业化前，应确认并取得必要授权。
