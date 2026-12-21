# 从井口到第一次接通的主线盲测

四个原剧情目标，各用 107、923、3793、7617 四个地质种子。每一趟独立恢复同一份 M17 首次到访存档，只替换未生成地区的地质号。M18 另打开 `world.atlas.gulf`。背包从空包开始，沿用各天的装备等级、消耗品、剧情进度和井口。跨趟不继承资源。

| 任务 | 目标深度 | 原始轨迹 | M17 公开录像段号（从零计） |
| --- | ---: | ---: | ---: |
| 双月星盘 | 121 米 | 0244 | 133 |
| 余烬列车 | 134 米 | 0252 | 137 |
| 昨日的餐桌 | 169 米 | 0365 | 202 |
| 最后的领航员 | 181 米 | 0373 | 207 |

## 哪些信息能用于决策

- `base` 和 `gulf` 都执行 `navigator.gd`。无风时调用 M17 的 `approach.gd`，遇到可见横洞会尝试进入。M18 额外响应当前位置公开的风向键提示和乘坐状态。`direct` 在 M18 的同一地图上放弃风道和自选侧洞，保留遇袭还击、偏航回正、低血量和低氧补给。
- `runner.gd` 只交给策略自身状态、任务卡公开深度和当前点亮的七格见方障碍布尔值。矿石、普通岩石均为相同的障碍。没有物品、怪物、收益、隐藏地图、坐标目标、地质号、任务机关状态或路线表。风向是当地 HUD 给出的按键方向。控制器没有仿真对象引用。
- 结束判据由输入层单独验证。按 E 后，本次目标真正进入任务状态才停表。之后的任务阶段和返航都不计时，未接通的死亡、中断或 120 秒超时仍保留。所有测试都不主动召唤守卫。
- `boundary.tscn` 以不提供实体、掉落和隐藏地形的模拟界面测试观测域，并比较连续 600 帧没有风时的新旧驱动决策。统计器只写数据，不向策略提供反馈。

## 如何复测

项目已用 Godot 4.7.2 导入资源时，可在项目根目录执行下列命令。将环境变量 `VOYAGE` 设为 M17 发布的 `Voyage.akrep` 绝对路径。录像读入必须使用 0.17.0 版本。已有 M17 的 `joined` 原始轨迹时，可直接用它代替下面的 `$work/joined`，跳过抽取。两组始终使用同一来源。公开录像合并了基地操作，星球时钟与原始轨迹有所不同，抽取的文件也只含状态和任务号，因此两种来源的文件摘要不同。

```bash
set -eu
work=$(mktemp -d)
mkdir -p "$work/old/.godot" "$work/old/tests"
git archive 0c15a4d project.godot game extensions tests/blind17 | tar -x -C "$work/old"
cp .godot/global_script_class_cache.cfg .godot/uid_cache.bin "$work/old/.godot/"
ln -s "$PWD/.godot/imported" "$work/old/.godot/imported"
cp -R tests/blind18 "$work/old/tests/"
export XDG_DATA_HOME="$work/data" LP_NUM_THREADS=1
godot --headless --audio-driver Dummy res://tests/blind18/boundary.tscn
godot --path "$work/old" --headless --audio-driver Dummy res://tests/blind18/extract.tscn -- \
    --tape="$VOYAGE" --joined="$work/joined"
for variant in base gulf direct; do
    project="$PWD"
    if [ "$variant" = base ]; then project="$work/old"; fi
    godot --path "$project" --headless --audio-driver Dummy --fixed-fps 60 res://tests/blind18/bench.tscn -- \
        --joined="$work/joined" --variant="$variant" --out="$work/$variant.jsonl"
done
python3 tools/balance/approach18.py --out "$work/report" "$work/base.jsonl" "$work/gulf.jsonl" "$work/direct.jsonl"
```

`--goals=208,181` 和 `--seeds=107,923` 可缩小仿真范围。报告脚本需要先写三个文件名，再附上空格分隔的列表，例如 `--goals 208 181 --seeds 107 923`。

## 如何读数

- 每秒 60 帧。`straight` 为向下开钻且没有横向输入的总帧数，包含在空中、水中未切到岩石的按键。`contact` 只算实际推进切削或破块的竖钻帧，`broken` 为对应的实际破块数。`dig` 为所有钻头输入。横钻接触和破块另记在 `horizontal_contact`、`horizontal_broken`。
- `walked` 是角色中心实际经过的去重格数，`new` 是新揭雾格数，`prior` 是出发时已知格数。每组分母 `area` 包括未挖岩石，只剔除地表与底部边界行。按地图行号每 20 格分层，并按真实起伏边界另算 16 个生境。帧数按 HUD 深度 1 至 20 米、21 至 40 米分组。`span` 为横向最大跨度，`walk` 是累计水平位移绝对值，单位米，含乘坐、收绳和受击移动。
- `samples` 在井口、每 30 帧和末帧采样。各列依次是帧数、深度、累计竖钻输入帧数、累计竖钻接触帧数、累计竖钻破块数、去重实走格数、新揭雾格数、横向跨度、血量、氧气和距井口的有符号水平位移（向右为正）。
- `rides` 记录每次进入和退出风道时的帧号、井口水平偏移和深度，`max_x` 为该次最远横向偏移。重入同一风道会另起一项，终止时仍在乘坐则退出数组为空。`prepared` 为接通前是否获得任务助力。`boss_encounters` 从井口开始记录游戏首领战斗标志首次出现和每次从无到有的次数。`shot_frames` 只算射击按键，`attacks` 只算攻击成功重新开始冷却的次数。四份出发存档都用即时命中的脉冲枪，射击和开钻输入互斥，`shot_broken` 为脉冲射击当帧摧毁的岩块数。早期未采这些指标的对照行保持缺失。
- `bag` 是井下背包，`returned` 要求通过正式返航、回到基地晚市且结算清单与背包相同。`net` 只统计普通仓库增量，图鉴特产另入专柜，以结算清单为准。上述指标只评价四次首次接近，不推算整条故事或无尽模式的通关时长。

## 阶段复测

第一轮的 M17 对照运行旧的 `Approach`，新策略从未遇到风向提示时执行同一套输入。初测保留了双月星盘在 3793 号地质的一次超时。复测在尝试过风道且离井时，允许控制器在移动长时间停滞后收绳脱困，只用自身位移和公开按键。复测还包括武器破岩等游戏改动，因此两轮差值无法单独归因给射击。

第二轮中，余烬列车的 107 号地质在约 42 米处出现收绳仍然无法移动、最终耗尽氧气的情况。第三轮重新测试全部 16 趟横探，收绳后若身体仍然不动，尝试按 W + J 向上钻开。另计向上钻的输入帧 `up_frames`、实际切削帧 `up_contact` 和破块数 `up_broken`。这条规则只在尝试当地风向提示后生效，直行沿用第二轮。

保存了三轮原始文件时，向报告命令追加 `--original "$work/gulf-A.jsonl" "$work/direct-A.jsonl" --recheck "$work/gulf-B.jsonl" "$work/direct-B.jsonl" --followup "$work/gulf-C.jsonl"` 即可同时核对三轮记录。
