# 战斗实验室

独立 Godot 4 调试场景。用项目根目录作为工作目录，把下列 `godot` 换成自己的 Godot 4 可执行文件即可。本项目用 4.7.2 验证。首次取源码先在编辑器导入资源，或执行 `godot --headless --path . --import`。

```sh
# 独立可玩场景，也可以在编辑器里打开 tests/combat_lab.tscn 按 F6
godot --path . res://tests/combat_lab.tscn

# 将 3 种装配、2 个场地、2 个种子及匹配的站桩对照组跑完，共 24 轮
godot --headless --path . res://tests/combat_lab.tscn -- --batch --config=res://tests/combat_lab/example.json --out=report.json

# 固定场地种子，直接对比两种武器。--trace 附带逐次事件
godot --headless --path . res://tests/combat_lab.tscn -- --batch --seeds=42 --weapons=pulse,lance --targets=golem,B014 --trace --out=shots.json

# 验收，包括六节断甲、遮挡、空挥、供给冷却、无界面重放和界面切换
godot --headless --path . res://tests/combat_lab_test.tscn
```

## 使用调参台

出生时暂停。手控下可直接移动或攻击。修改设置后点「应用」从相同场地重开，「单帧」则应用后只推进一帧。「固定对照」保留当前指标，之后只调装配就能看同场差别。要跨种子比较，建议用下面的矩阵批测。

| 操作 | 键位 |
|---|---|
| 横移、收绳、向下 | A / D、W、S 或方向键 |
| 跳跃、喷气 | 空格、F |
| 瞄准攻击、自动瞄准 | 鼠标右键、K |
| 钻探 | 鼠标左键或 J |
| 提前装填或回充 | T（手控运行时） |
| 修复、补氧、爆破 | 1、2、3 或左下角道具 |
| 暂停、重开、推进一帧 | P、R、英文句点 |

- 数值支持直接输入，按回车提交。单击加减改变一个步长，按住 Shift 为十倍。武器与配件共用等级。切换武器时清除绝对参数覆盖值。护甲、武器、配件沿用游戏数值。
- 在「目标」切换普通生物、精英与首领。生命显示「原生」时沿用目标在此深度的实际数值。硬掩体是五格高的真实基岩屏障。目标处在墙的另一边时，仍有机会打中探到玩家这边的节甲。
- 「特效」可调震动、粒子数、光束宽度、寿命及伤害飘字。碰撞体开关只影响观察。浅青表示可瞄准部位，蜂蜜色表示受护甲保护或不可达。虚线表示当前朝向与武器射程，可能延伸至障碍之后。实际弹道和命中以游戏碰撞检测为准。
- 「保存配置」保存右侧草案，「导出 JSON」写入左侧正在运行或已经结束的本轮配置、指标、事件与固定对照。图形版读入批测矩阵时取第一轮。手控导出记录攻击与受击事件，无法自动复刻整段手控输入。

## 批测和复现

示例见 [example.json](example.json)、[misses.json](misses.json)、[cover.json](cover.json)。把上面命令的 `--config` 换成后两个文件，分别检查挥空与超出射程、遮挡与无遮挡。所有场景参数都可放在 `base`。也可以把某行 `runs[i].config` 单独写成 JSON，使用 `--no-control` 重放这一轮。

- 执行顺序为种子、场景、装配、实测再对照。未给 `seeds` 时取 `base.seed`，默认 42。装配可改武器、等级、配件、护甲、道具、阈值、使用计划、特效和覆盖值。场景可改目标、场地、策略、初始生命氧气、时长和使用计划。嵌套的 `tuning`、`fx`、`supplies` 按字段合并，数组整组替换。两个维度都有使用计划时，装配优先。
- `control` 默认开启，每轮额外复制同一场地与装配，改为 `still: true` 和 `pilot: "hold"`。站桩组固定敌人姿态并停用其行动和击退，保留真实碰撞与护甲。首领共鸣护甲需要走位才能解除，站桩时锁血超时是有效观察结果。若原方案本身就设为站桩，使用 `--no-control` 去掉重复组。
- `--weapons`、`--targets`、`--seeds` 用逗号分隔，各自整体替换配置中的对应维度。批测策略默认 `chase`。任一配置无效时在运行前退出，代码 2，错误行以 `COMBAT_LAB_ERROR ` 开头。单次不超过 512 轮、预计 180 万帧、2 MiB 输入。输出只写指定的 .json 路径，会覆盖已有的同名报告。
- 正常退出码为 0。标准输出中以 `COMBAT_LAB_JSON ` 起头的整行包含完整 JSON，前面可能有 Godot 引擎横幅。使用 `--out` 可直接读纯 JSON 文件。相同游戏版本、配置和种子生成相同逻辑结果。
- 在有图形环境时可加 `--screenshot=preview.png --frame=123 --tab=1 --outlines`，固定帧截图后退出。页码从 0 开始，0 装配，1 目标，2 道具，3 特效，4 宝石。使用自动策略才能在无手控输入时开火。

| 字段 | 范围与单位 |
|---|---|
| `seed`、`seconds` | 非负 32 位有符号整数种子，1–300 秒 |
| `weapon`、`parts` | blade、pulse、scatter、lance、arc。最多两个不同的 overdrive、focus、siphon、ward |
| `level`、`armor` | 1–4 |
| `rounds` | 含弹匣的初始总弹数。默认 −1 为出厂配额。霰星铳 0–54 发，贯星矛 0–27 发。实验室不发战利品 |
| `target`、`count` | crab、mole、slime、bat、golem 可 1–5 只。精英 E026 / E058 / E092 和首领 B001–B016 单只 |
| `distance`、`cover`、`still` | 1–10 格，每格 20 世界像素。有硬掩体时至少 3.5 格。首领按出生锚点计算，实体会随姿态移动 |
| `health` | 每只目标 0 随游戏、1–1000000 指定，B014 自定义最少 7，六节与头部共用此预算 |
| `speed_scale`、`damage_scale`、`attack_speed` | 移速 0.1–4、伤害 0–5、攻速 0.1–4，相对原生系数。固定式首领的一些动作由招式轨迹决定 |
| `pilot` | hold 定点自动瞄准，chase 追击，dodge 追击并尝试跳过蓄力，away 向初始目标的反方向开火，idle 原地不攻击。manual 仅图形版 |
| `hp_pct`、`air_pct` | 生命 1–100、氧气 0–100，均为初始百分比 |
| `supplies`、`events` | med / air / bomb 各 0–99 件。例 `[{"frame":1,"use":"med"},{"frame":17,"use":"air"}]`，帧号从 1 开始，最多 256 项 |
| `med_threshold`、`air_threshold` | 低于或等于该百分比时自动使用，0 关闭。指定动作先执行，同帧仍受原生冷却约束 |
| `tuning` | 装配加成之后的绝对覆盖值。power 单发或单枚伤害，cooldown 冷却秒数，reach 射程像素，count 弹丸数或电弧目标数，spread 散射半角弧度，pierce 额外贯穿数，heal 命中修复量，guard 减伤率，chain_distance 跳距像素，chain_scale 每跳保留伤害比例 |
| `fx` | shake 震动、sparks 粒子数、beam_width 光束宽度、duration 寿命，默认倍率 1。numbers 为布尔开关 |

完整边界和默认值在 [config.gd](config.gd)。建议先读 [example.json](example.json)，只各改一项，保留原装组作为锚点。

## 指标口径

每帧调用实际 `Expedition.advance`。玩家使用游戏的武器、补给、绳索、碰撞和呼吸逻辑。普通生物在隔离干燥靶场出生，首领在原生古门大厅出生。没有剧情任务、随机野生群落、全图远行、结算和存档写回。测试场地调用游戏的小地图生成器，方便批量复现。

- `runs[].metrics` 包含真实帧数和时长、生命与氧气、消耗、敌人出招、击倒和粒子计数。每行附带生效配置 `config`、武器数据 `metrics.profile`、敌人参数 `metrics.enemy`。输出不含机器耗时。
- `damage` 累计命中前后敌人实际损失的生命，包含爆破和岩击，过量伤害只计剩余生命。`weapon_damage` 仅计武器。`dps` 用实际损失除以实际运行秒数。极短的一击必杀请同时比较 `ttk` 和总生命。
- `feed` 记录剩余装弹数 `loaded`、备弹 `reserve`、完成的装填或回充次数 `cycles` 及倒计时秒数 `remaining`。实弹武器另外报告初始总弹数 `initial`、消耗 `used`。霰星铳 6 发装填 1.32 秒，贯星矛 3 发装填 1.88 秒，引雷器 4 发回充 1.60 秒。脉冲枪仅受开火间隔限制。
- `shots` 按挥击或齐射计数。`landed` 只计至少削减一次生命的攻击。`contacts` 统计传入伤害结算的武器接触，含格挡。同一扳机可击中多个目标。零开火时 `hit_rate` 返回 0。
- `hp_lost` 为机体累计实际损伤，`hp_repaired` 包含汲能和道具修复。`item_rejections` 记录被冷却、库存或满状态拒绝的使用动作。`broken_plates`、`plates_left`、`skull_hp` 记录 B014 节甲与头部。共鸣 `ward` 的 0、1、2 分别代表未触发、锁定和已破。
- `trace` 开启后看 `metrics.events`，`fire` 为开火，`rays.points` 每两个点组成一段真实射线，`contact` 给出命中部位与实际生命变化，`break` 表示断节。JSON 节号 0–5 对应图上 1–6，−1 代表头部，−2 表示没有节号。
- `outcome` 为 clear / dead / timeout，界面中途导出时也可能是 running。只有清场才有 `ttk`。汇总 `summary` 分场景、装配、对照状态跨种子计算，`mean_ttk_on_clear` 只纳入成功轮次。请同时看 `clears` 和 `n`。

## 宝石与次序

在实验室「宝石」页或 JSON 的 `gems` 数组按顺序填入最多两种宝石。第一枚决定触发条件，最后一枚决定效果。只装一枚时，由它自身触发同色效果，伤害系数为正常值的 70%。装一枚攻击间隔增加 5%，装两枚增加 12%。实验室显式指定 `tuning.cooldown` 时使用该最终间隔。

| ID | 首孔条件 | 效果孔 |
|---|---|---|
| ember | 3 米内命中 | 爆燃波及 2 米内两名目标 |
| frost | 至少 4 米命中，刀为 1 米 | 冰棱延迟普通敌人下一次起手 |
| storm | 每两次有效命中 | 连雷依次向附近两名目标传递 |
| vine | 机体耐久低于 65% | 汲取 2 点耐久，与汲能泵共用冷却，取更高者 |
| echo | 每三次有效命中 | 同一命中部位追加声波伤害 |
| rift | 敌人受击前耐久低于 45% | 额外贯穿后方 4 米内一名目标 |

同一挥砍或齐射最多触发一次。攻击被遮挡、落空或格挡不计。宝石不递归触发。界面显示的百分比按原始命中威力计算，实际伤害会受目标剩余生命、弱点、部位护甲和地形遮挡影响。实验室导出的 `gem_damage` 和 `gem_healed` 已包含在伤害和修复总数中，`gem_procs` 表示触发数。用下面的命令对比近身、远距、掩体三种场地。

```sh
godot --headless --path . res://tests/combat_lab.tscn -- --batch --config=res://tests/combat_lab/gems.json --out=gems-report.json
```

正式游戏中按 C、X 进入武装台，选中已拥有的武器，按 R 打开镶嵌台。点击或用 1–6 选宝石，Q 对调两孔，点宝石槽取下，Backspace 清空。各武器独立保存，卸下无损。宝石来自洞窟商铺和遗迹宝箱。新大地图的第一只宝箱必定给一枚未满额的宝石，此后每箱有 42% 的机会。回声晶和裂隙晶只在 58 米以下的宝箱或深层商铺出现。每种限 5 枚，已镶嵌的数量计算在内。
