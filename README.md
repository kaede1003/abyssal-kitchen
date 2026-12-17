# 深渊厨房 · 地心美食

Godot 4 桌面横版冒险与餐厅经营游戏。白天带绳下潜，凿岩、采集、战斗，晚上把飞船展开成餐厅。修复引擎，向来访食客打听地心焰，在星图中寻找下一家店的落脚点。

## 试玩基线 M1 · 胡椒号重燃

- 以 Godot 4.7.2 标准版打开 `project.godot`，或在本目录执行 `godot --import --headless` 后执行 `godot`。完整游玩无需网络。
- 选择「故事模式」。在地表点击「下井」，按住 S 向下凿，A、D 移动，K 战斗，R 返航。开店后可按空格服务最急的客人。悬停查看操作，F1 查看手册，F5 保存，F11 切换全屏。
- 无尽模式支持直接开局和从故事结局延续。单击行星驶入轨道，抵达后单独点「降落」。
- 首版用小规模的物种、菜谱和装备验证完整流程。新美术和后续交互以各自的里程碑说明为准。

## 文档

[里程碑](docs/MVP.md) · [试玩路线](docs/试玩说明.txt) · [美术确认范围](docs/art_direction.md) · [项目结构与扩展](docs/contract.md) · [验证记录](docs/QA.md)

## 本地检查与打包

```bash
bash tools/qa.sh
QA_STRESS=1 bash tools/qa.sh
bash tools/export.sh
python3 tools/package.py
```

正式导出需安装与 Godot 匹配的桌面导出模板。脚本支持环境变量 `GODOT` 指定引擎路径。导出目录为 `build/`，压缩包和校验表位于 `artifacts/`。项目仅使用 GDScript，随包附带引擎和字体声明，见 [game/assets/legal](game/assets/legal)。
