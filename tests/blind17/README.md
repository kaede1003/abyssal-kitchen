# 主线横探盲测

`sweep.tscn` 以真实井口、装备、背包和消耗品开局。每次独立恢复 M16 全程录像的一次首次到访，沿用故事星球 42。地质号依次为 107、923、3793 和 7617。只替换该处尚未生成的地质号，新版另启用 `atlas.crosscut`。不改已探索区、怪群或背包。

| 目标 | 原始轨迹序号 | 原始日 |
| --- | --- | --- |
| 盲区 | 0241 | 31 |
| 双月星盘 | 0255 | 33 |
| 余烬列车 | 0262 | 34 |
| 昨日的餐桌 | 0381 | 50 |
| 最后的领航员 | 0388 | 51 |

盲区保留为相同玩法的对照。双月星盘、余烬列车和昨日的餐桌均选择原任务第一种结局。领航员沿用救援任务。各次运行之间不累计成长，不能据此推算整条剧情通关时长。冰卵的原始晨档已有探索痕迹，未纳入本组换种子试验。

## 信息边界

- `observe.gd` 只传入自身状态、任务卡公开的目标深度，以及周围七格见方中当前可见的通行性布尔值。岩石与内嵌资源均为同一障碍，未照亮的格子没有键。玩家站立处是已选择的公开井口。
- `approach.gd` 遇到可见侧洞会尝试走入，在受伤、受阻或接近目标时折回。每个二十米区段至多一次。受伤后仅向当前面朝的方向短射，不传入敌人坐标，也不自动瞄准。
- 激活原任务后，`routes_pilot.gd`、`terminal_pilot.gd` 和 `legacy.gd` 读取各版本屏幕显示的方向、灯号、可交互状态或提示。旧版厨房需要在自己的位置悬停来认识齿轮。每帧由普通按键、钻头、喷气和射击输入驱动。无存档改写、跳层或自动判定成功。
- `meter.gd` 只记录，结果不送回控制器。测试由井口开始，接近目标上限 120 秒，激活后上限 100 秒。用按键返航并在晚市前核对背包及原任务回执。死亡、中断和超时均保留。程序错误请先修复再重跑。
- `boundary.tscn` 用没有怪物、战利品与地图访问接口的简化角色检查观测边界。它还核对将可见矿物改为普通岩石、将未见障碍换成通路不会改变决策。

## 复测

以下示例在当前项目根目录运行，使用 Godot 4.7.2、Python 3、已导入的游戏资源和 M16 的完整剧情录像。也可以直接使用 `story_trace.tscn` 产生的 M16 原始轨迹目录，跳过抽取。抽取器只保存初始状态和任务编号，两个版本应使用同一批文件以便核对来源摘要。

```bash
work=$(mktemp -d)
export XDG_DATA_HOME="$work/data"
mkdir -p "$XDG_DATA_HOME" "$work/m16/.godot" "$work/m16/tests"
git archive bee40ec game extensions project.godot | tar -x -C "$work/m16"
cp .godot/{global_script_class_cache.cfg,uid_cache.bin} "$work/m16/.godot"
ln -s "$PWD/.godot/imported" "$work/m16/.godot/imported"
cp -R tests/blind17 tests/routes_legacy.gd tests/routes_pilot.gd "$work/m16/tests/"
godot --headless res://tests/blind17/boundary.tscn
godot --path "$work/m16" --headless res://tests/blind17/extract.tscn -- \
  --tape="$HOME/Downloads/01-穿过十六层.akrep" --joined="$work/starts"
godot --path "$work/m16" --headless --fixed-fps 60 res://tests/blind17/sweep.tscn -- \
  --joined="$work/starts" --out="$work/m16.jsonl"
godot --headless --fixed-fps 60 res://tests/blind17/sweep.tscn -- \
  --joined="$work/starts" --out="$work/m17.jsonl" --m17
python3 tests/blind17/compare.py "$work/m16.jsonl" "$work/m17.jsonl" --out "$work/comparison"
```

比较目录中可直接打开 `Blind.html`，按任务、种子和深度切换，查看全部尝试或两版均有回执的配对。`trials.csv`、`bands.csv`、`seeds.csv` 依次给出逐趟、分层和分种子数据。`summary.json`、`trials.jsonl` 供数值复核。无外部脚本或网络请求。

可附加 `--goals=208,181 --seeds=107 --trace` 调试单组，比较脚本默认拒绝漏测、重复、存档无效及起点不匹配。仅在调试时用 `--partial` 查看不完整结果。

## 统计口径

行动时间按 60 个逻辑帧一秒计算，截止到完成目标或结束尝试，不含返航动画。钻头指向正下且未横移输入的帧除以所有钻掘输入帧即为直挖占比，未开钻时留空。横向跨度取区段内最东和最西实际足迹之差，汇总时先取单趟各段最大跨度再取中位数，横向行程另计折返。耐久和氧气损耗为相邻帧读数下降量之和，自动补给或修复会抵消同一帧内发生的消耗。

每个区段按 HUD 深度 1–20、21–40 米等分组，地图格对应自上向下第 0–19、20–39 行等。新增覆盖取返航前相对井口初始视野的新增格数除以区段所有格数，纳入不可通行区域以及未到达的深度，末段按地图实际高度截断。单趟覆盖、总面积和原有已见格分别保留。合并占比使用分子总和除以分母总和。深层效果应查看 `terminal` 下的 `161+`，避免用浅层任务未到达的地底稀释结果。

## 发布前复核

通过 M16 项目抽取已发布录像时，天光时钟会比开发轨迹多出菜单和转场的演示时间。五个起点的其他存档字段逐项一致。地质 107、双月星盘已用抽取文件执行一次，除源文件摘要外，观测与结果相同。两版必须始终使用同一套起点文件。

只复核终章时，可在前述原始对照命令后执行以下两步。保持原控制器和地质顺序，另存两次观测，不拿纠偏记录替换超时。

~~~sh
godot --headless --fixed-fps 60 res://tests/blind17/sweep.tscn -- \
  --joined="$work/starts" --out="$work/frozen.jsonl" --m17 --goals=208,181
python3 tests/blind17/compare.py "$work/m16.jsonl" "$work/m17.jsonl" \
  --frozen "$work/frozen.jsonl" --out "$work/release"
~~~

`original.jsonl` 保存原始对照的 40 次记录，`frozen.jsonl` 保存 8 次终章复核。`frozen-check.json` 列出每对记录发生变化的字段。两次观测不同的情况下，复核目录的主表优先使用发布版本的终章数据，其余任务保持原有样本。
