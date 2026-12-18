# 胡椒号的声音

游戏直接读取 `game/audio` 中的十段配乐和 56 个音效文件。所有音色、曲谱、混响和拟音都在本目录生成，无外部采样。玩家运行游戏无需安装 Python 或 FFmpeg。

| 场景 | 乐曲 | 时长 | 编配 |
|---|---|---:|---|
| 标题 | 胡椒号的呼唤 | 68.6 秒 | 长笛与电钢琴奏出上行四度动机 |
| 序章 | 失联 | 40 秒 | 弦乐低音、求救电码和星际引擎底噪 |
| 营地 | 第一个晴天 | 73.8 秒 | 拨弦、手鼓和木琴 |
| 探索 | 晶洞 | 80 秒 | 矿滴、钟琴与稀疏的慢拍 |
| 深层 | 地下潮汐 | 80 秒 | 低音脉搏、弓弦和远处的回声 |
| 战斗 | 破岩 | 80 秒 | 切分鼓组与闷音电吉他 |
| 守卫 | 炉心 | 80 秒 | 双倍速打击乐、重鼓与铜管 |
| 晚市 | 末班餐舱 | 68.6 秒 | 摇摆四重奏、餐具碰撞和灶台声 |
| 片尾 | 重返星海 | 57.6 秒 | 全乐队重奏主题 |
| 航图 | 下一站 | 58.2 秒 | 无鼓的长音、泛音和缓慢琶音 |

## 运行方式

- `Sound.music(id)` 切换场景，传入 `"silence"` 淡出。地底四段配乐采用相同的 96 BPM、32 小节和弦布局与 3,528,000 个采样帧。Godot 的 `AudioStreamSynchronized` 同步播放四段，随深度和威胁改变各段音量。跨场景时每次折返都能延续日常配乐进度。
- `Sound.fx(id, pan)` 触发一次音效。声像取值从 -1 到 1，居中传 0。高频动作使用多种采样、微调音高、最小触发间隔和 16 个声部。胜利、成就与剧情音效会暂时压低配乐。暂停时配乐会柔化，菜单反馈仍可听见。
- `Sound.set_levels(master, music_level, fx_level)` 分别接收 0 到 1 之间的浮点数。0 完全静音。输出保护限幅器的上限为 -1.2 dBFS。
- 退出程序前调用 `await Sound.shutdown()`，让混音线程释放最后一批播放对象。该方法供最终退出使用。
- 资源按路径动态加载。导出时保留 `game/audio/fx` 和 `game/audio/music`。

## 修改与复现

使用 Python 3、NumPy、SciPy 和带 libvorbis 的 FFmpeg。在项目根目录执行下列命令可重建全部素材，单独改动时也能指定曲目或音效名。

```sh
python3 tools/audio/score.py
python3 tools/audio/foley.py
godot --headless --import
godot --headless res://tests/audio_test.tscn
```

下列命令分别重建四段地下配乐、三种载具拟音和五种战斗反馈。战斗音效依次对应热能刃反击、三连破、激光球分射、榴弹引爆和流光鞭命中。

```sh
python3 tools/audio/score.py dive depths battle boss
python3 tools/audio/foley.py landing servo thruster
python3 tools/audio/foley.py riposte trinity ion_snap fuse_pop lash_crack
```

`synth.py` 定义乐器、鼓组、声像、空间响应和编码。`score.py` 中每个竖线隔开一个小节，音名后缀是八度，短横线表示延音，点号表示休止。`foley.py` 合成离散音效。随机变化均使用固定种子。编码器版本可能改变音频容器字节。
