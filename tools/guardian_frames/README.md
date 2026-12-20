# 守卫部件帧动画

`layers.gd` 读取当前游戏原画及移动骨架的裁片，导出绑定图和关节位置。用项目根目录作为工作目录。PowerShell 7 与 Godot 4.7 命令行可以按下列顺序重新生成。

```powershell
godot --headless --import
godot --headless --script res://tools/guardian_frames/layers.gd -- "$PWD/artifacts/keyframes/bind"
./tools/guardian_frames/bake.ps1
godot --headless --import
godot --headless --fixed-fps 60 res://tests/warden_actions.tscn
```

离线生成器在 Windows 上使用 PowerShell 自带的 .NET 和 System.Drawing，运行游戏无需这些依赖。建议在独立的 PowerShell 进程中执行每次生成。初次生成先导入随项目提供的图集。更改原画、裁片形状或绑定点后，重新导出裁片再生成。

- `ActionBake.cs` 用插画的轮廓距离构建带正反面和厚度的浮雕网格，各部件有独立的旋转轴、活动幅度和材质。吞掘者的钻头单独按锥形螺旋建模。正交渲染器以深度缓冲处理遮挡，用两倍采样输出 PNG。带光源的部件会同步投影挂点。
- 20 张图集与 571 张部件帧保存在 `game/art/keepers/frames`。对应的帧数、图集列数、单帧尺寸、枢轴、采样倍率和光源轨迹由 `game/world/warden_cels.gd` 记录。请同步保留两者。用 `warden_actions.gd` 调整动作时机，选帧取决于战斗时间、步态及技能状态。
- 旱潮沙后有独立的[双镰模型与生成步骤](mantis/README.md)。彩层背龟沿用独立的 80 帧甲壳旋转图集。这两套都有专用的接触测试。
