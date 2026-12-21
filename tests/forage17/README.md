# 无任务盲探对照

在工程根目录设置环境变量 TRACE 指向 M16 故事录像拆出的晨档目录。需要 0002、0173、0241 和 0388 四个 dive.json 文件，原始文件名例如 0388-dive.json。OUT 指向新建的绝对路径。测试只读晨档，不加载其中的控制序列。

~~~sh
mkdir -p "$OUT/pairs" "$OUT/results"
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/forage17/benchmark.tscn -- --check-only
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/forage17/benchmark.tscn -- --trace="$TRACE" --out="$OUT/pairs"
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/forage17/free.tscn -- --trace="$TRACE" --out="$OUT/free.json"
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/forage17/equal_budget.tscn -- --trace="$TRACE" --pairs="$OUT/pairs" --out="$OUT/equal"
python3 tests/forage17/report.py "$OUT/pairs" "$OUT/free.json" "$OUT/results" "$OUT/equal"
~~~

- 观察边界测试使用没有物品或生物接口的替身。暗格与已调查但不在视野内的格子必须产生零次碰撞、液体查询。
- 成对试验的每个出发点都从完整晨档重载，启用新采芯规则，使用四种地形种子。两个控制器的出发装备、地图、补给、目标深度及撤退阈值一致。直挖只向下，盲探按余绳在目标附近寻找缺口。零发现、受阻、阵亡都保留。可用 --trial=0241 --seeds=923,3793 复跑子集。另设输出目录并加 --core-test 可单独检查故事录制中的 5、63、103、163 米定层取芯请求。
- 自由勘察另取第 51 天晨档，连续走四天，自动经营晚市后再次下井。每天选择地图上黑区较多的层，偏好此前未尝试的位置。出发前验证上一天保存的揭雾掩码未丢失。逐帧记录玩家中心经过的格子，自动回收时不计步。
- policy.gd 和 frontier.gd 仅接收数值与布尔量，无法从传参访问游戏对象。runner.gd 在玩家附近统计两个方向的未调查程度和可见地形，free.gd 另统计分层的未揭雾比例。控制器不能查看种子、坐标列表、掉落物、任务路线或矿物种类。调查分层与仓库结算由独立统计代码在操作完成后读取。
- 故事录制也能调用 Runner.play(d, needs)。depth 为偏好深度，span 为指定层岩芯的横向最低距离。其余键是本趟希望带回的物品数量。此调用停在井下，调用方负责结算返航。比较试验不传物品或岩芯目标。
- 报告是同版本的策略对照。两组行动时长和最终到达深度可能不同。不能将多趟独立的首次采芯收益叠加成一个存档的可持续收入。

## 指标口径

- 等时截断取每对较早的返航时刻。较短一侧直接读原始结算数据，较长一侧用原来的盲探策略重新操作到同一帧，核对每 6 帧采样的全部位移记录。等时视野从实机读取，不按时间比例插值。传给操作策略的观测中不包含另一趟的计时、路径或库存。
- 各自完成则取每趟实际返航前的揭雾与返航后的入库。分层揭雾文件 ForageLayers.csv 用各层整图面积为分母，按每个出发日的四种种子合计。direct、survey 是完整行程的揭雾格数，equal_direct、equal_survey 是等时截断的格数。
- 同图四日自由勘察的 FreeLayers.csv 记录区域总格数、去重已见格数、逐帧实走格数、揭雾率和实走率。bands 按深度统计，biome 按生境统计，同一块地图仅在每个维度计一次。第 0 行和最后一行均排除。
- 如果只需要按原始轨迹比较两类行走策略，可以省去等时实机复跑与最后一个参数。此时报告不会显示等时揭雾。等时轨迹点使用每 6 帧的深度仪读数，四日实走则逐帧用角色中心的地图格，两者不可互换。
