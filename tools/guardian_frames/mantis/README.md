# 旱潮沙后双镰图集

在 Windows 的 PowerShell 7.7 环境下，从仓库根目录运行以下命令。生成器使用 PowerShell 自带的 .NET 程序集，读取 `game/art/keepers/B003.png` 的绘画纹理。

```powershell
pwsh -NoProfile -File tools/guardian_frames/mantis/bake.ps1
```

默认输出到 `artifacts/keyframes/mantis/B003_sickles.png`，以每轴四倍采样离线渲染。参数 `-SS 2` 适合快速预览。参数 `-Profile` 只打印以关节为原点的原画轮廓，用来校准断面。

确认预览后，用以下命令更新游戏图集。随后在 Godot 项目中重新导入，并运行 `tests/warden_sickle.tscn` 和 `tests/warden_combo.tscn`。

```powershell
Copy-Item -LiteralPath artifacts/keyframes/mantis/B003_sickles.png -Destination game/art/keepers/B003_sickles.png
```

## 调整模型

`Sickle.cs` 的 `Model` 建模左右两组上臂、前臂和镰刃。`Chitin` 生成双面甲壳，`Tine` 生成锯齿，`Joint` 构造铰链和铆钉。渲染器按三角面深度和法线计算遮挡、金边和高光。

每手有 31 个视角，从 −75° 到 +75°，以 5° 为步长。轴线穿过前后两端关节，刀尖与腕部在转动过程中固定。图集按每行八格排列，每格 368 × 236，前 31 格对应左手，后 31 格对应右手。修改轴线、采样角或排版时，需要同步 `game/world/warden_sickle.gd` 中的 `ENDS`、`TURN`、`CELLS` 和 `CENTERS`，并复核组合攻击和破岩的接触点。
