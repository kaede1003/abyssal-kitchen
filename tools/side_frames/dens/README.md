# 巢穴首领逐帧图集

Windows 上使用 PowerShell 7.7 和内置 .NET 绘图组件。以下命令从项目根目录执行，输出目录相对于项目根目录解析。每次运行约十秒。

```powershell
pwsh -NoProfile -File tools/side_frames/dens/bake.ps1 -Study
pwsh -NoProfile -File tools/side_frames/dens/bake.ps1
```

默认仅写入 `artifacts/fullbody/dens`。第一条生成 3 张抽帧预览和 `den_poses.png`。第二条生成透明图集并检查最小边距。需要替换游戏资源时，确认预览后将第二条命令加上 `-Out game/art/side/dens`，随后用 Godot 重新导入。

## 绘制坐标

`Dens.cs` 从 `game/field/images/creatures.png` 取角色面部局部。四足、螺角、晶背、九条分节触手、十二瓣伞盖、前后翅和钟盘在各帧分开绘制。可在 `Ram`、`Bell`、`Moth` 内调整关节、前后层及关键时间点。模型 2 单位等于 1 个世界像素，采样倍率 1.45。牦王朝左，运行时按冲锋方向镜像。

每页 12 列 × 16 行，单格 224 × 192，按行从 0 编号。牦王、伞母、蝶后的世界锚点在格内分别为 (112,140)、(112,96)、(112,87)。半血阶段取同一动作帧加 96。游戏仅缓存正在使用的一张图集。

| 首领 | 出场 | 蓄力 | 攻击与跟随 | 恢复 | 死亡 |
| --- | --- | --- | --- | --- | --- |
| 裂角牦王 | 0–11 | 刨地 12–31 | 冲锋 32–43，每 48 世界像素循环一次 | 退步 44–55、砸地 56–73、失衡 74–87 | 88–95 |
| 月潮伞母 | 0–11 | 缩伞 12–35 | 潮爆与移动 36–75 | 回收 76–87 | 88–95 |
| 双秒蝶后 | 0–11 | 收翼 12–37 | 展翼与回旋 38–61 | 失护 62–83 | 84–95 |

`game/world/den_frames.gd` 直接读取实战 phase、timer、duration 和 feral。改动帧段时请同时更新该文件的 CLIPS 及 `tests/den_frames.gd` 的关键姿态检查。左右镜像和读档不改变取帧。翼晶保留实际受击坐标，动态生成于前景。

## 验证

- `res://tests/den_frames.tscn` 检查所有动画段、两种阶段、帧唯一性、边距、姿势幅度及冲锋步幅。
- `res://tests/deep_hunt_test.tscn` 走完整实战流程。
- `res://tests/deep_hunt_turns.tscn` 检查三种转阶段与读档。显示环境下追加 `-- --shots=绝对目录` 可输出三张实战截图。
