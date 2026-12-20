# 主线守卫攻击帧

游戏直接加载 `game/art/keepers/assault/` 下的图集和同名姿势数据。修改分层美术、骨骼、动作曲线或采样时刻后，从仓库根目录执行以下命令。渲染图集这一步需要图形设备，不能加 `--headless`。

```sh
godot --headless --import
godot --audio-driver Dummy --disable-vsync res://tools/attack_frames/film.tscn
godot --headless --import
godot --headless --fixed-fps 60 res://tests/warden_reels.tscn
godot --headless --fixed-fps 60 res://tests/warden_attack_motion.tscn
```

只重绘沙后、果王和鹿皇时，在第二条命令末尾加 `-- --only=3,4,8`。蚀月双生需要同时传 `11,111`。每套动画的 `.res` 和各页 `.png`、`.png.import` 一并提交。若重新排版减少了页数，移除对应动画不再使用的末页。

每帧记录像素范围、原点和全身关节变换。普通地面直接绘制整帧，遇到高低差时用该帧姿势重新对齐脚底，武器接触点跟随同一帧。沙后的两套连招各有三档高度。背龟收壳后接原有转壳序列。吞掘者的每帧包含头部与 24 个体节，沿地道弯曲或失去护甲时仍可单独定位。

`warden_reels` 核验图集范围、留白、不同画面数量、骨骼次序、采样时间和坡面接触。若修改了动作或骨骼导致测试报告旧姿势，请重新生成相应图集和姿势数据。
