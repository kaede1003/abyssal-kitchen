# 里程碑技术验收

## M17 · 横穿深渊

Godot 4.7.2，Python 3。从主线开始到无尽第二天，采用同一存档连续取证。操作录像用于确认玩家可以完成各阶段。它含有定向战斗、菜单、选井、寻敌脚本，不参与盲测覆盖率统计。既有三场巢穴讨伐可在途中开箱，但没有专程收镶片的下潜。输出目录必须为空。

~~~sh
set -eu
work=$(mktemp -d "$PWD/../m17-XXXXXXXX")
mkdir -p "$work/data" "$work/mornings" "$work/dens" "$work/Replays"
export XDG_DATA_HOME="$work/data"
scene_run() {
    target="$1"
    shift
    godot --headless --audio-driver Dummy --fixed-fps 60 "res://tests/$target.tscn" -- "$@"
}
campaign_run() {
    target="$1"
    shift
    scene_run "$target" --geology=42 --chapters --convoy --crossroads --wilds --all-hands --reef "$@"
}
godot --headless --audio-driver Dummy --import
for scene in first_shift dinner_checkout dive_lesson hud_test bag_meter free_guard pulse_ledge rig rock_core_test jet_test inlays rare_trade ruin_keepers inlay_map inlay_book sky_meter replay_service weather_service_test replay_ui; do
    scene_run "$scene"
done
r="$work/Replays"
scene_run planet_sky --output="$r/02-八颗行星.akrep"
scene_run dining_reel --output="$r/03-五舰晚市.akrep"
scene_run mooring_test --output="$r/04-基地与远行.akrep"
campaign_run story_trace --until=7 --checkpoints="$work/mornings" --trace-to="$work/start"
campaign_run long_conches --from=7 --checkpoints="$work/mornings" --out="$work/field"
campaign_run long_side --from=7 --until=8 --den-order=102 --checkpoints="$work/field/after" --trace-to="$work/dens/trace" --after="$work/dens/after"
campaign_run complete_voyage --from=7 --checkpoints="$work/dens/after" --trace-to="$work/late"
python3 tools/review/voyage_trace.py "$work/joined" "$work/start" "$work/field/trace" "$work/dens/trace" "$work/late"
movie="$r/01-横穿深渊.akrep"
scene_run story_pack --trace-to="$work/joined" --output="$movie"
scene_run voyage_index --reel="$movie" --index="$work/index.json"
python3 tools/review/voyage_guide.py "$work/index.json" "$work" "$r"
scene_run tape_test --imports="$r"
scene_run story_playback --reel="$movie"
~~~

桌面导出使用已安装 Godot 4.7.2 模板的用户目录。运行下列命令前恢复原有 XDG_DATA_HOME 或在新的 shell 中指定上述 work。

~~~sh
bash tools/export.sh Linux Windows macOS
python3 tools/package.py --only desktop --replay "$work/Replays"
python3 tools/verify_replays.py build/Linux/AbyssalKitchen.x86_64 "$work/Replays" --timeout 7200
~~~

### 盲测与复现

- 原任务新旧配对参见 [盲测说明](../tests/blind17/README.md)。两版本同装备、同井口、同一地质配对，保留超时。只读控制器自身状态、目前可见的通行性，以及玩家在面板上能看见的信号。控制器不知道矿石、掉落、敌人或宝箱位置。
- 自由采样和同图连续探险参见 [盲探说明](../tests/forage17/README.md)。区分角色实际踩过的格子和解除黑雾的格子。按格深或 HUD 深度分组时保留各自口径。分开报告独立库存试验与连续存档产出。
- 供需明细使用 tools/balance/supply17.py。对应的原始晨档与长卷输入是本地验收工件，不含玩家存档。保持同一顺序时，删除委托的最大短缺量是反事实估算。实际玩家可以改变升级顺序。
- 单独校验一段长卷时，先用 story_pack 的 --prefix=原始片段数 生成一份从开头开始的临时录像。用 voyage_index 的 --match=0:临时录像绝对路径 将存档、帧数与指令逐章比对。在 Linux 发行版中，tools/verify_replays.py 的 --chapter 参数从 1 开始。
- 实机复查时，开启失焦暂停，分别在井下和晚市打开截图程序，再切回游戏。确认暂停期间无耗氧、无人走单，切回后恢复。手动按 Esc 再切出，返回后应保留菜单。关闭失焦暂停再测，游戏应保持运行。
- 在带左右黑边的窗口启动 tests/dinner_checkout.tscn，检查按钮四周、鼠标按下后切换提示、重复点击与第一帧回车。tests/pulse_ledge.tscn 校验左右射角、不可见目标、遮挡和旧存档。tests/first_shift.tscn 校验提示、点击、临时暂停归属和未收到应用级聚焦事件时的恢复。

## M16 · 穿过十六层

以下命令在 0.16.0 仓库根目录执行。使用 Godot 4.7.2 和 Python 3。录制采用独立存档，主路线使用故事编号 42、地质种子 42。长战保持实际装备与耐久，模拟消耗时间较长。测试只接受正常游戏输入触发的胜利与返航结算。

~~~sh
set -eu
work=$(mktemp -d "$PWD/../m16-XXXXXXXX")
mkdir -p "$work/data" "$work/mornings" "$work/dens" "$work/Replays"
export XDG_DATA_HOME="$work/data"
scene_run() {
    target="$1"
    shift
    godot --headless --audio-driver Dummy --fixed-fps 60 "res://tests/$target.tscn" -- "$@"
}
campaign_run() {
    target="$1"
    shift
    scene_run "$target" --geology=42 --inlays --chapters --convoy --crossroads --wilds --all-hands --reef "$@"
}
godot --headless --audio-driver Dummy --import
for scene in inlays rare_trade ruin_keepers inlay_map inlay_book sky_meter replay_service weather_service_test replay_ui; do
    scene_run "$scene"
done
r="$work/Replays"
scene_run planet_sky --output="$r/02-八颗行星.akrep"
scene_run dining_reel --output="$r/03-五舰晚市.akrep"
scene_run mooring_test --output="$r/04-基地与远行.akrep"
campaign_run story_trace --until=4 --checkpoints="$work/mornings" --trace-to="$work/opening"
campaign_run story_trace --from=4 --until=7 --checkpoints="$work/mornings" --trace-to="$work/live"
campaign_run long_conches --from=7 --checkpoints="$work/mornings" --out="$work/field"
campaign_run long_side --from=7 --until=8 --den-order=102 --checkpoints="$work/field/after" --trace-to="$work/dens/trace" --after="$work/dens/after"
campaign_run complete_voyage --from=7 --checkpoints="$work/dens/after" --trace-to="$work/late"
python3 tools/review/voyage_trace.py "$work/joined" "$work/opening" "$work/live" "$work/field/trace" "$work/dens/trace" "$work/late"
movie="$r/01-穿过十六层.akrep"
scene_run story_pack --trace-to="$work/joined" --output="$movie"
scene_run voyage_index --reel="$movie" --index="$work/index.json"
python3 tools/review/voyage_guide.py "$work/index.json" "$work" "$r"
scene_run tape_test --imports="$r"
scene_run story_playback --reel="$movie"
~~~

桌面导出使用已安装 Godot 4.7.2 模板的用户目录。运行下列命令前恢复原有 XDG_DATA_HOME 或在新的 shell 中指定上述 work。

~~~sh
bash tools/export.sh Linux Windows macOS
python3 tools/package.py --only desktop --replay "$work/Replays"
python3 tools/verify_replays.py build/Linux/AbyssalKitchen.x86_64 "$work/Replays" --timeout 7200
~~~

历史对照使用 dd09a84 的游戏代码及当时的原始操作目录。用与游戏匹配的运行时执行 tests/deep_metrics16.gd 和同名 tscn，基线目录只需复制这两个测量文件。先在旧版测量旧记录，再在本版执行新记录。命令中 old 指向旧版的合并操作目录，base 指向旧版的逐帧统计输出。

~~~sh
scene_run deep_metrics16 --trace-to="$work/joined" --metrics="$work/measure"
scene_run strata_metrics16 --csv="$work/Strata.csv"
python3 tools/balance/deep_compare.py "$old" "$base" "$work/joined" "$work/measure" --strata="$work/Strata.csv" --out "$work/compare"
python3 tools/balance/deep_compare.py "$old" "$base" "$work/joined" "$work/measure" --strata="$work/Strata.csv" --through=207 --out "$work/rail"
~~~

回放分段测试时要逐章核对最终长卷与短卷的一致性。采用 voyage_index 的 --match=0:短卷路径 可比对从开头开始的连续子集。累计章节时间包括菜单和地图停留，禁止把它当成真人时长估计。录制包含独立的地表检查点，观察打开界面、购买和升级时应核对实际库存扣减和装备生效。

## M15 · 固定基地与地质复测

[改动范围与路线对照](M15井下岔路.md) 中的供给估值与自动操作分开统计。以下命令在仓库根目录运行，使用 Godot 4.7.2、Python 3.10+ 和新工作目录。录制时不要覆盖个人档或混用不同工作目录下的晨档。

~~~sh
set -eu
work=$(mktemp -d "$PWD/../voyage-XXXXXXXX")
mkdir -p "$work/data" "$work/mornings" "$work/Replays" "$work/maps" "$work/dens"
export XDG_DATA_HOME="$work/data"
run_scene() {
    scene="$1"
    shift
    godot --headless --audio-driver Dummy --fixed-fps 60 "res://tests/$scene.tscn" -- "$@"
}
godot --headless --audio-driver Dummy --import
for scene in assay survey_ink map_ui hud_test dining_motion replay_roundtrip canopy_chapter district_sites_test; do
    run_scene "$scene"
done
godot --headless --script tests/karst.gd -- --stress --proof="$work/maps"
python3 tools/review/karst.py "$work/maps" "$work/Karst.html"
godot --headless --script tests/regional_seams.gd -- --stress --csv="$work/RegionalSeams.csv"
~~~

### 重新录制游戏内全流程

游戏启动的故事地质随机，这条可复现实测选择地质种子 42。下面的每段接续上段的完整晨档。野外召唤使用真实唤潮螺，支线和古门保留战斗数值。录制脚本使用 60 Hz 模拟，运行耗时较长。对照主干 `dfbec83` 时，只在旧版里单独运行到第一条 story_trace 的第 7 边界并保存原始目录。用 `python3 tools/balance/route_compare.py 旧目录 新目录 --out 输出目录` 生成对照。地质种子参数仅新版使用。

~~~sh
campaign() {
    target="$1"
    shift
    run_scene "$target" --chapters --convoy --crossroads --wilds --all-hands --reef "$@"
}
r="$work/Replays"
campaign story_trace --geology=42 --until=7 --checkpoints="$work/mornings" --trace-to="$work/opening"
campaign long_conches --from=7 --checkpoints="$work/mornings" --out="$work/field"
campaign long_side --from=7 --until=8 --den-order=102 --checkpoints="$work/field/after" --trace-to="$work/dens/trace" --after="$work/dens/after"
campaign complete_voyage --from=7 --checkpoints="$work/dens/after" --trace-to="$work/ending"
python3 tools/review/voyage_trace.py "$work/joined" "$work/opening" "$work/field/trace" "$work/dens/trace" "$work/ending"
run_scene story_pack --trace-to="$work/joined" --output="$r/01.akrep"
run_scene mooring_test --output="$r/02.akrep"
run_scene dining_reel --output="$r/03.akrep"
campaign side_vein_reel --from=7 --checkpoints="$work/mornings" --output="$r/04.akrep"
run_scene voyage_index --reel="$r/01.akrep" --index="$work/index.json"
python3 tools/review/voyage_guide.py "$work/index.json" "$work" "$r"
run_scene tape_test --imports="$r"
run_scene story_playback --reel="$r/01.akrep"
~~~

若分段复核，`story_playback` 的 --first-scene 与 --last-scene 使用从 0 开始的左闭右开区间。向 `voyage_index` 追加 `--match=起始下标:已复播的短卷绝对路径` 会逐章比较实际状态、全部输入、时长和附加信息。发行包与 UI 的 --chapter 从 1 开始。回到安装了导出模板的原环境，运行 `bash tools/export.sh Linux Windows macOS` 和 `python3 tools/package.py --only desktop --replay "$r"`，并在 Linux 上使用 `python3 tools/verify_replays.py build/Linux/AbyssalKitchen.x86_64 "$r" --timeout 7200`。分段复核的场景与发行包使用同一套输入。应同时检查所有日志中是否存在 SCRIPT ERROR 或 ERROR。

## M14 语言切换与录像读写

~~~sh
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/locale_test.tscn
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/tape_test.tscn
~~~

- 初次桌面启动按系统语言选择。繁体脚本、香港、台湾和澳门使用繁中，葡萄牙语使用巴西葡语，未匹配的语言回到简中。无窗口运行默认简中。手动选择保存在 `user://locale.cfg`，优先于系统和无窗口默认值。
- 语言测试检查十种语言、地区代码、占位参数调序、冻结的回放界面、动态字号及字体回退。手测时切换语言后重启游戏，确认片名输入、原始按钮文本和存档均不随语言改变。
- 录像测试在独立临时目录生成 120 段稀疏操作，共 432 万帧，等效 20 小时。另测持续输入、任意跳段、文件截断、校验失败和非法快照。该样本只验证存储能力。运行时可追加 `-- --history=/path/to/gates --imports=/path/to/Replays`，按段校验十六份入场存档及指定目录的同版录像，保持原文件不变。

## M14 录像实测与交付

[玩法、条件与实测结果](M14古门与航行录像.md) · [结构化记录](balance/m14.json)

在项目根目录用 Godot 4.7.2 运行。使用新的临时目录，防止测试偏好影响个人存档。下列命令中的录像输出路径和快照目录均为绝对路径。

~~~sh
set -eu
work=$(mktemp -d)
export XDG_DATA_HOME="$work/data"
mkdir -p "$XDG_DATA_HOME" "$work/Replays" "$work/mornings" "$work/actions"
godot --headless --audio-driver Dummy --import
for scene in locale_test shell_locale dinner_locale dive_locale replay_ui replay_roundtrip tape_test warden_pursuit bore_fault gate_finale; do
    godot --headless --audio-driver Dummy --fixed-fps 60 "res://tests/$scene.tscn"
done
godot --headless --audio-driver Dummy --script res://tests/gate_sluice.gd
python3 tools/balance/gate_habitats.py "$work/habitats" --jobs 2 --table "$work/gates.csv"
~~~

有显示设备时去掉 replay_roundtrip 的 --headless，追加 `-- --proof="$work/roundtrip"`。实际输入覆盖标题待录、漫画、背包、井下、开图、攻击、保存、暂停点击章节、倍速、切换与原局恢复。shell_locale、replay_ui 截图参数为 `-- --shots=绝对路径`。长战实测可用下文的 guardians.py 命令，指定 `--only B009 B012 B014 B015` 时省略 --report。

### 生成六份操作录像

主线和巨螯会完整执行每个模拟步，耗时较长。02 依赖主线第七个晨间边界，04 依赖 16 个完整的入场档，05 的两个结局从同一分歧点开始。

~~~sh
run_scene() {
    scene="$1"
    shift
    godot --headless --audio-driver Dummy --fixed-fps 60 "res://tests/$scene.tscn" -- "$@"
}
r="$work/Replays"
run_scene story_trace --chapters --convoy --crossroads --wilds --all-hands --trace-to="$work/actions" --checkpoints="$work/mornings"
run_scene story_pack --trace-to="$work/actions" --output="$r/01.akrep"
run_scene story_playback --reel="$r/01.akrep"
run_scene replay_port --source="$work/mornings/morning-07.bin" --out="$r/02.akrep"
run_scene ecology_track --out="$r/03.akrep"
run_scene gate_showcase_tape --entries="$work/habitats" --series="$r/04.akrep"
run_scene reef_king --stand --dock="$work/dock.bin"
run_scene reef_tape --dock="$work/dock.bin" --snapshots="$work/reef" --output="$r/05.akrep"
run_scene replay_salvage --output="$r/06.akrep"
run_scene tape_test --imports="$r" --history="$work/habitats"
~~~

主线复核支持从 0 开始的左闭右开区间，如 `--first-scene=132 --last-scene=133` 只播第 133 章。游戏界面和发行包命令行的 --chapter 从 1 开始。完整目录复播逐个创建独立的临时用户目录，检测错误日志、超时、非零退出和缺失结束标记。

### 发行版

恢复安装了导出模板的 Godot 用户目录。Linux 原生运行一次可以发现编辑器没有暴露的脚本装载问题，例如旧版来信节点调用无前缀 free() 在发行模板下报错。把签名检查、归档完整性与原生平台运行分别记录。

~~~sh
unset XDG_DATA_HOME
bash tools/export.sh Linux Windows macOS
python3 tools/verify_replays.py build/Linux/AbyssalKitchen.x86_64 "$r/01.akrep" --chapter 145
python3 tools/verify_replays.py build/Linux/AbyssalKitchen.x86_64 "$r" --timeout 7200
python3 tools/package.py --only desktop --stage build --out "$work/packages" --replay "$r"
(cd "$work/packages" && sha256sum -c SHA256SUMS.txt)
~~~

## 古门十六战

[古门十六战](古门十六战.md)记录 M13 单项验收的成绩和限制。Godot 4.7.2，Python 3。图形回放另需 FFmpeg、NumPy 和带中文字体的图形环境。每个守卫都运行一场原地射击和一场主动走位。游戏逻辑使用每秒 60 步，耗时较长。脚本会拒绝覆盖已存在的同名测试日志。

~~~sh
godot --headless --audio-driver Dummy --import
python3 tools/balance/guardians.py artifacts/gates --run --jobs 4 --report artifacts/results
python3 tools/balance/guardians.py artifacts/gates --only B014
~~~

- 首次运行可加 `--only B001 B002` 只打指定目标，同时省略 `--report`。完整战报要求 16 名守卫齐全，按编号排序。启动器设置独立的 XDG_DATA_HOME，各实例按进程号隔离测试槽。
- 每份记录分别导出满血进场的 `entry.sav`、剩余耐久不超过 400 时的 `last.sav` 和返航后回读的 `returned.sav`。领取地心焰和回船入库是两个独立断言。省略 `--run` 可在原输出目录或解压后的验收存档目录复核。无需替换个人存档。
- `tests/gate_finish_reel.tscn` 从最后一个战斗存档执行两遍相同操作。先定位击杀帧，再对照每个物理步的角色与守卫状态，保留攻击及消散。M13 存档版每段 88 帧。为容纳完整的新演出，当前版本每段 142 帧，包括最后一击前 46 帧。旧录制用提交 `a7b1ad6` 复现，重新录制须使用同版战斗与录像脚本。下列命令在项目根目录运行。

~~~sh
mkdir -p artifacts/clips
for id in B{001..016}; do
    godot --resolution 1280x720 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/gate_finish_reel.tscn -- --expect="$id" --door="$PWD/artifacts/gates/$id/last.sav" --movie="$PWD/artifacts/clips/$id.mp4" --hd --stride=2 >"artifacts/clips/$id.log" 2>&1
done
python3 tools/review/guardian_film.py artifacts/gates artifacts/clips artifacts/results/guardians-hd.mp4
~~~

合片脚本检查全程计时与重放击杀的时间戳、角色身份、首领血量、地心焰回收、图鉴、回船记录和文件完整性，输出带章节的录像、离线 HTML、CSV 和存档包。每段重放是最后一次交锋，表格记录整场战斗。视频由游戏音源后期混音。

## M13 深渊交锋

[战斗条件与验收口径](M13深渊交锋.md)列出实机与台架的区别。归档复算使用 Python 3、Node.js 和仓库内 M12、M13 的 JSON。录像与截图均可省略。游戏驱动使用 Godot 4.7.2。

~~~sh
python3 tools/balance/siege.py artifacts/m13
export XDG_DATA_HOME="$PWD/artifacts/profiles-m13"
godot --headless --audio-driver Dummy --import
for scene in remains gate_ceremony gate_pressure reef_stage support_dive life_support_ui elite_curve; do
    godot --headless --audio-driver Dummy --fixed-fps 60 "res://tests/$scene.tscn"
done
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/support_trials.tscn -- --out="$PWD/artifacts/m13/support.json"
~~~

巨螯首次由 `reef_king` 创建实际下潜至开战前的档案。后续读取同一档。下列 `--kit` 指定三组比较装备，使用真实物理和攻击。全量测试要比静态验收耗时长。增加 `--range` 只适合在冻结其他生态的隔离场调试。另有 `--max` 和 `--skip` 用于比较高阶枪和跳过出场。

~~~sh
checkpoint="$PWD/artifacts/m13/dock.bin"
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/reef_king.tscn -- --stand --dock="$checkpoint"
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/reef_endurance.tscn -- --dock="$checkpoint" --stand
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/reef_endurance.tscn -- --dock="$checkpoint" --snapshots="$PWD/artifacts/m13/bouts"
for kit in 0 1 2; do
    godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/reef_endurance.tscn -- --dock="$checkpoint" --kit="$kit"
done
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/gate_endurance.tscn -- --seed=51 --resume
~~~

古门长虫用 `gate_battle.tscn` 的 `--checkpoints=绝对路径 --from=7 --export-door=绝对路径` 从同路线 M12 晨档取得门前档，再用 `--door=绝对路径` 对照。加 `--stand` 为站桩，`--sample=12 --reenter` 验证返航和隔日续战。战备经济用 `supply_mornings.tscn -- --supply-root=绝对路径` 读取四条实际存档目录，目录约定见测试脚本。旧晨档仅供复测，用户存档不进入仓库。

`tools/balance/siege.py --logs` 从原始 Godot 日志整理归档。验收目录的“数据”子目录已按所需文件名收集。用 `--record` 指定另一份 JSON 可避免覆盖基准。默认复算完全离线。前后时长沿用 73017 随机序列，每个情境一万次，比较时不对实测长战再乘探索倍率。

`tools/review/siegefilm.py` 用 Python、NumPy、FFmpeg 与 Noto Sans CJK 剪辑。CUTS 定义素材名、帧范围与来源。普通遗体用 `remains_watch` 实速实验室录制，古门 `gate_stage` 是脚本触发的美术检查，巨螯 `reef_stage` 分别调用开场和两种结局，`reef_king_reel` 读入实战中保存的四个片段。声音用游戏音乐及效果库离线混合。录像帧与战斗有效输出分别核验。

## M12 活礁沉城

[流程、材料与对照](M12活礁沉城.md)列出每种测试的条件。以 Godot 4.7.2 运行，测试场景应使用隔离的用户目录。Python 3 和 Node.js 可以直接复算归档结果。

~~~sh
python3 tools/balance/night.py artifacts/m12 --reef
export XDG_DATA_HOME="$PWD/artifacts/test-profile"
godot --headless --audio-driver Dummy --import
for test in reef_book reef_gun reef_kelp reef_kiln reef_city reef_king reef_nest play_clock_test; do
    godot --headless --fixed-fps 60 --audio-driver Dummy "res://tests/$test.tscn"
done
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/reef_nest.tscn -- --retreat
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/reef_king.tscn -- --stand --dock="$PWD/artifacts/m12/king.bin"
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/reef_king.tscn -- --single --fresh --dock="$PWD/artifacts/m12/king.bin"
python3 tools/balance/night.py artifacts/fresh --reef --run --logs artifacts/fresh/logs --current artifacts/fresh/ledger.json
~~~

最后一行从新档重跑四条故事路线和对照组，耗时较长。保留 `--logs` 但去掉 `--run` 可从已有日志重建。默认模型读取 `docs/balance/m11.json` 和 `m12.json`。35 个生成样本、变体实测、固定及移动靶和首领压力数据由 `m12-reef.json` 提供，重新运行故事驾驶不会改写这些独立试验。

保留一组地层考察晨档后，可复查一路连潜、插入围猎或提前返航。录制需要图形显示和 FFmpeg，`--fixed-fps 24` 仅给录像场景使用。去掉 `--action-only` 可保留赶路。用 `--overnight` 替代它可检查先结算沉城、再于次日下潜。

~~~sh
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/story_campaign.tscn -- --chapters --convoy --crossroads --wilds --reef --checkpoints="$PWD/artifacts/mornings"
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/reef_nest.tscn -- --reef-slots="$PWD/artifacts/mornings/reef" --retreat
godot --resolution 1280x720 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/reef_watch.tscn -- --reef-slots="$PWD/artifacts/mornings/reef" --reef-start=2 --pick=0 --king-pick=0 --action-only --hd --movie="$PWD/artifacts/city.mp4"
~~~

`tools/review/reeffilm.py` 的 SHOTS 按顺序列出剪辑素材、实测路线和倍速。工坊截图由 `reef_book` 的 `--shots` 输出，晶翼巢用 `reef_nest` 的同名参数。四种潮铳效果来自 `reef_gun_watch` 的连续 216 帧，依次每 54 帧剪成一段。将现场录制的材料按表放置后执行以下命令。离线页面的照片目录接受 `s0.jpg` 至 `s4.jpg`、`bench.jpg` 和 `cover.jpg`。

~~~sh
python3 tools/review/reeffilm.py artifacts/footage artifacts/m12/review.mp4
python3 tools/balance/night.py artifacts/m12 --reef --photos artifacts/footage/pics --clip artifacts/m12/review.mp4
~~~

## M11 逐潮纪

[逐潮纪装备与栖地](M11逐潮纪.md)列出采样条件、图纸与实测指标。Godot 4.7.2，模拟输入按每秒 60 个物理步进。默认复算只需要 Python 3、Node.js 与归档 JSON。全新驾驶会生成独立的临时存档。

~~~sh
python3 tools/balance/night.py artifacts/m11 --wilds
godot --headless --import
python3 tools/balance/night.py artifacts/replay --wilds --run --logs artifacts/replay/logs --current artifacts/replay/ledger.json
godot --headless --fixed-fps 60 --audio-driver Dummy res://tests/story_campaign.tscn -- --chapters --convoy --crossroads --wilds --checkpoints="$PWD/artifacts/mornings"
godot --resolution 1280x720 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/wild_watch.tscn -- --wild-slots="$PWD/artifacts/mornings/wilds" --wild-start=2 --pick=0 --action-only --hd --movie="$PWD/artifacts/e2.mp4"
~~~

- 标准回归添加 biosphere、wild_root、wild_shoal、wild_drift、wild_crown、wild_tasting 和 bubble_boundaries。jet_test 在同一 15 米竖井对比四级背包，immersion_test 覆盖足部接触、满浸、出水、持续致死和战斗无敌。air_test 覆盖混合反应与透墙检查，protection_test 加 --amber 检查 72 米采集及后续破层。高级解谜样例显式使用相应的中高级背包。低配长虫和螳虾战保留原输入。
- 四条主策略分别经过四、四、二、二个栖地。两个经典时钟独立运行。快速时钟另跑 --early-jet 作为购买时点对照。地方样本沿用 35 个种子，逐个从游戏内生成变体索引。m11-ecology.json 还归档了试验场的喷气、毒液数据与野外回放时间。运行 --run 会重新驾驶故事路线、购买时点对照与无尽 51 号专列，其他独立夹具用归档值。
- 录像复核可用 --wild-start=0 至 3。--pick=0 留种，1 采鲜。--action-only 略过赶路，--dive-only 略过地表和晚市。影片的第 4 站取主动委托路线，前 3 站取地层考察。四段均检查恢复时的游戏日与存档摘要。毒池对照在降低连续毒伤的红闪强度之前录制，鲸骨探索段展示减弱后的红闪。每段均保留录像对应的情节与物资。
- tests/toxin_watch.tscn 使用 --mask=0 或 3、--tempo=1.6、--hd 和 --movie=绝对路径。tests/jet_test.tscn 使用 --flight=绝对目录导出 12 fps 的两段轨迹。tools/review/tidefilm.py 需要 ffmpeg，设置 CJK_FONT 可指定中文字库。源目录包含 toxin0.mp4、toxin3.mp4、flight/、e0.mp4 至 e3.mp4、pics/ 下的 mask.jpg、jet.jpg、tray.jpg。图中明确区分对照池、回放和备餐测试画面。--photos 和 --clip 可把截图与视频嵌进单文件对比报告。

## M10 回声栈道

[同档对照和模型解释](M10回声栈道.md)记录了三种末站走法、古门偏转、九组螳虾输入和失败恢复。Godot 4.7.2 物理步长 60 Hz。以下命令在工程根运行。Python 3、Node.js 用于复算，录制另需图形环境与 ffmpeg。

~~~sh
python3 tools/balance/night.py artifacts/m10 --crossroads
godot --headless --import
python3 tools/balance/night.py artifacts/replay --run --logs artifacts/replay/logs --crossroads --current artifacts/replay/ledger.json
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters --convoy --crossroads --checkpoints="$PWD/artifacts/mornings"
godot --resolution 1280x720 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/convoy_watch.tscn -- --from=7 --until=8 --checkpoints="$PWD/artifacts/mornings" --chapters --convoy --crossroads --hd --tempo=1.65 --movie="$PWD/artifacts/path.mp4" --with-bento
~~~

复算使用 docs/balance 的 m9.json 与 m10.json。--run 重跑四种故事策略、原有两条时钟和种子 51 连续三段护送。换轨、近战、古门和坠落固定条件对照取自归档 m10-rail.json 与 m10-trials.json，独立于全程驾驶。--photos 和 --clip 可选，未传时仍能查看所有数字表。去掉 --crossroads 可重建 M8 与 M9 的旧比较。

- 在同一普通第七晨档重放时，去掉 --crossroads 走正面路线，保留并加 --unbraced 走无网栈道。--with-bento 仅用于额外录像。tests/echo_path.tscn -- --recovery --trace 检查三个死亡断点，tests/rail_recovery.tscn 默认铸坊线，--right 测古库线。跨日恢复的专项测试使用测试营业结算。
- tests/gate_reflector.tscn 需要真实古门开战前存档，按文件头两条命令先导出再传入 --door。tests/intercept_run.tscn -- --plan=4 --duel=绝对路径 读取或建立同档输入对照。tests/fall_chime.tscn 可用 --morning=绝对路径 指定 morning-07.bin。
- tools/balance/field_trials.py 接受包含标准、无网、迎战三组完整日志、intercept.csv、偏转棱镜实测.csv 和 fall.json 的目录及目标 JSON 路径。它检查相同晨档和前两站计时，再收集控制组。脚本不会将特定输入的胜负当作总体概率。
- 已重跑受影响的脚本编译、控制器与界面、井下物理、战斗、晚市、存档及统计场景。没有重跑每个旧场景或三平台打包测试。模拟参数没有真人数据拟合，不能据此承诺游戏时长。

## M9 夜航专列

[实测和模型](M9夜航专列.md)给出了完整口径。Godot 4.7.2 运行游戏，使用 Python 3 和 Node.js 复算。所有命令从项目根运行。

~~~sh
# 只用两版归档重算。图片和录像可选
python3 tools/balance/night.py artifacts/m9
# 从新档重新跑四路故事、两条经典速度对照和星种 51 连续护送
godot --headless --import
python3 tools/balance/night.py artifacts/check --run --logs artifacts/check/logs --current artifacts/check/verified.json
# 地表开始的全程驾驶，保留每个早晨的断点
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters --convoy --checkpoints="$PWD/artifacts/morning"
# 使用同一早晨，另录专列任务与当晚餐厅。需要图形环境与 ffmpeg
godot --resolution 1440x810 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/convoy_watch.tscn -- --from=7 --until=8 --chapters --convoy --checkpoints="$PWD/artifacts/morning" --high-res --movie="$PWD/artifacts/train.mp4" --tempo=1.55
~~~

- 通过 --photos 传入本机图片目录，包括 0.jpg 至 7.jpg、beacon.jpg、tow.jpg、intercept.jpg、letter.jpg。--clip 传入 H.264 MP4 即可把录像嵌入报告。校验日志拒收缺少三段交接、太早离星、任务与收获不一致、续档摘要不匹配及纯补给空返。
- tools/balance/night.py 保留 M8 基础数据。--run 另跑专列，重返时间默认读 docs/balance/m9-reentry.json。单独运行 tests/express_winch.tscn -- --trace，用两次 WINCH REPEAT 0 和 1 输出按同一晨档成对核对，变更后用 --reentry 传入新表。更换输入须保留原始版本以便对照。
- 四路实测日志的前、后半程用同一存档、日期、阶段编号和摘要核对。另从第七晨档重放三种货物与泊位组合，校对时间、氧气和耐久。录像与主动委托第一次验收使用浮力补偿调整前的驾驶。地层考察局部动作改变 0.05 秒，专列总耗时不变。主动委托三站数据未变，遗物和地层考察账本用修订后驾驶重跑。
- 已分批复验编译、输入与手柄、航记与车票、战斗与地图、重返、晚市、存档、统计和相关回归。模型使用 60 Hz 固定步长，录像按 24 fps 采样并加速。没有重跑全部历史压力测试、各操作系统导出及真人长时验收。
- 本地计时只在真实游戏窗口聚焦和近期有操作时计入。active-序号.json 中新增可选 field 数据，按同一停靠编号记录各深度带以及章节、专列和重返用时。与原有 visits 读数有重叠，不可相加。离线报告的本地导入不修改模拟结果。

## M8 深井航记

[八段设计与实测对照](M8深井航记.md)说明目标下潜口径、装备与关卡关系、时间预算和未达目标。Godot 4.7.2 使用 60 Hz 固定物理步长。测试驾驶走真实井口和碰撞，菜单和购买部分直接调用游戏接口。以下脚本在项目根目录运行。

```sh
# 用存档数据重建两版比较，不改动原始账本。需要 Python 3 和 Node.js
python3 tools/balance/milestone.py artifacts/m8
node tools/balance/sweep.js docs/balance/m8.json

# 在当前工作区重跑一条从新档到下一颗星的八章故事
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/story_campaign.tscn -- --chapters

# 完整的四条路线、先购齐对照和两条旧计时路线。先导入项目，结果另存
godot --headless --import
python3 tools/balance/milestone.py artifacts/resim --run --logs artifacts/resim/runs --current artifacts/resim/m8.json
```

每轮均保存完整日志、模拟输入与结果。再次迭代先保留本版账本，传入新的 `--version`、`--base docs/balance/m8.json` 及不同的 `--current` 路径。新增站点或改变驾驶顺序时同步更新 `milestone.py` 的 RUNS、PLANS、BANDS 与采集规则。需保持两版的基础服务时间、补给、寻宝和当地地图参照一致。若重标定基线，另存数据并重算两版，避免混用不同假设。续跑日志要求相同的检查点编号、早晨日期和状态摘要，并完成最后的第二天校验。工具拒收报错、缺潜、提前终止或有普通补给空包的正式路线。

- `--run` 重跑故事，校准无尽仍读 `docs/balance/m8-planet51.json`。无尽分章重新测量时运行下列游戏场景，保留现场计时，别把召回 0.65 秒算入操作。再以 `--sites` 指向新测量。额外图片可用 `--photos` 提供按 0 至 7 命名的 JPG，`--clip` 接受铸钟鳐战的 MP4。无素材也能离线重新比较数值。
- `tide_chapter`、`canopy_chapter`、`forge_chapter`、`vault_chapter` 对应 1–7 章，额外种子用 `--seed=51`。第 8 章 `trench_chapter` 用 `--planet=51`。运行方式同上面的故事测试，场景名更换为对应的 `.tscn`。无尽数据来自不同阶段装备的独立成功样本。
- `chapter_book` 验证井口、预览、资源扣款、装备切换、损坏存档、餐盒一次性和耗氧、钻速。图形模式可传 `--shots=目录`。界面展示的全收集商店状态由测试预置，通关计时无此预置。`pad_test` 以手柄事件走完整菜单，没有使用实体手柄。
- `chapter_rays` 用真实武器检验甲虫、轨灯和炉心，命中阻挡物时不会误触后面的机关。贯穿弹尊重穿透数，引雷只取主射线，散射看中央弹道。`forge_chapter --idle` 是站桩对照，`--retreat` 检验脱战。图形录制可用 `--fixed-fps 30 res://tests/forge_chapter.tscn -- --frames=目录`。每两步采一帧，包含击杀前后的短暂画面，录制时不中途读档。
- 此次完成工程导入、全脚本编译、章节、战斗、手柄、角色存档、氧气、HUD、旧故事兼容和受影响场景的分批回归。另从零复跑地层考察 2,071 项检查，与拼接账本逐日一致。没有重做所有旧场景、全平台导出和真人长时验收。

## M7 星海回声

[时长与平衡复核](M7时长与平衡.md)提供速通、保守路线、36 场战斗、60 组晚市和 35 种地图尺寸的测量方法。当前检查点分批执行受影响的专项及集成回归，未重跑全部旧场景。

| 测试 | 实测边界 |
|---|---|
| journey_test、pad_test | 八组航向搭配、旧版通行权、领奖快捷入口、星闻、手柄翻页 |
| abyss_trials、hidden_cache | 真实绞盘出发，按阶段预置装备，横向钻进、失败和读档。可分别使用 --timed --max 或 --sweep 扩展覆盖 |
| elite_curve、market_tips、shift_pace | 三档精英战、鲜货与库存收益、员工和不同输入速度下的营业账本 |
| planet_stories、planet_stories_walk、planet_stories_epilogue | 任务生成、领取与回访，六个实地考察，1008 星种的失重摇篮终章 |
| campaign_clock、planet_clock | 角色真实出装与通关，种子压力回放，无尽新档首次有燃料出发 |

## M6 黑匣子里的晚餐

[审计报告](M6审计.md)列出实测路线、装备前置和未覆盖风险。Godot 4.7.2 下按 `tools/qa.sh` 的用例表分批验证，默认 123 组，工程导入单列。核对进程退出码、完整成功标记，并排查错误日志。另跑 5 组扩展项，不含其余压力项。

| 用例 | 核验内容 |
|---|---|
| story_campaign、story_diversity | 无预置新档，默认考察 26 次下井，主动委托 16 次。均包含古门、离星和无尽首夜 |
| journey_test、pad_test | 记录替代、旧档抵扣、零件互斥、换星保留、无效存档及手柄翻页不领奖 |
| depth_events、crew_rescue | 固定故事八个考察点、四种救援、返航、开火方向和储存恢复 |
| deep_chef、shore_receipt_test | 六道私房菜、鲜味和餐后福利，沿岸奖励预览与结算相同 |
| deep_hunt_test、field_build_test | 三种巢兽站桩与主动输入对照、蝶后护盾闪避反攻、战中读档、缺件兑换维修、遗物装配及充能 |
| planet_laws、sky_cache_test | 地质采获研究、四种轨道、星图预报与落地、背景几何缓存 |
| satchel_test、hd_art_test | 背包两种高度、6–245 像素填充的三角化，高清图集边界、来源标识和渲染资源 |
| kitchen_route、relic_route、event_variants、hunt_sites、law_paths | 两条备选新档、六类本土考察、96 区 288 处巢穴召唤与撤离、35 张不同尺寸地图的目标路径 |

`bash tools/qa.sh` 复跑默认集，`QA_STRESS=1 bash tools/qa.sh` 还会扩大地图、航线和守灶覆盖。无头脚本不绘制所有界面，必须检查实际显示下的录像日志，包括渲染错误。

### 沿岸炉火与高清资源回归

| 用例 | 核验内容 |
|---|---|
| story_campaign | 旧 M5 路线曾有 94 次下潜和营业、15 外区。当前见上表。起飞、制作名单、无尽降落和首夜。记录采购、实收、委托、精英掉落与跨阶段存盘 |
| district_campaign、district_sites_test | 随机星球、移泊归档与实时矿区/失物快照、24 区航灯总览与「全部/待亮/饭盒」筛选、失物标签直达移泊、锁区/晚市拦截、船坞航灯入口、手柄 LB/RB 与键鼠翻页及双栏菜谱悬停、16 类机关与食谱收藏 |
| district_art、district_foes、district_duel、rhythm_test | 视差、地形连接、生态组合、反击窗口、喷气回充、三连击倒计时条和站桩对照 |
| hearth_access | 逐处核对箱底锚点、开箱、可见性、引火、第一波。使用测试绞盘和清障。加压模式再跑 51、46、56 三颗星 |
| tidal_hearth | 黑潮港东井的宝箱曾是最后一根支撑。开门开箱后箱座保持可钻，实际击退八只敌人并完成四轮 |
| hearth_fight、shore_walk | 高阶配置在灯盏峡东井走通机关、四轮战斗、战时读档、洞穴图矿区名与复燃/回响碑标记、返航清单饭盒提示、晚市饭盒信封徽章、打烊小票 M5 来信预览、鲜汤和回信，后者走实际召回与经营界面 |
| shore_test | 模拟不同深度的炉火进度，通过晚市交付 24 家 96 份订单，检查存档、回礼与恢复上限 |
| research_test、play_clock_test | 研究费用与互斥、采购折价与恢复、地方原料替代、独立有效时间账本 |
| hd_art_test | 4× 高清角色/怪物/58 图标图集边界与完整性、`pixel_crisp.gdshader`、960×540 星云与 2× 行星网格、PNG 出处元数据及全 UI 零旧 `Rig.texture` 残留；另用 OpenGL3 复检 2560×1440 的部分场景 |

### 复录

需要 Godot 4.7.2、可用的图形显示、FFmpeg、Python 与 NumPy。下列命令在仓库根目录执行。默认 QA 不需要显示环境。视频用桌面视口画面，音轨按标记混入游戏素材。

```bash
godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/story_campaign.tscn
mkdir -p artifacts/film
film="$PWD/artifacts/film"
godot --resolution 1440x810 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/story_diversity.tscn -- --movie="$film/all.mp4" --high-res --tempo=1.65 --stride=2 --append --checkpoints="$film/checkpoints"
python3 tools/review/assemble_campaign.py "$film/Story.mp4" "$film/all.mp4"
python3 tools/review/offline.py "$film/Story.mp4" "$film/Review.html"
godot --resolution 960x540 --disable-vsync --fixed-fps 24 --audio-driver Dummy res://tests/shore_walk.tscn -- --movie="$film/letters.mp4"
python3 tools/review/assemble_campaign.py "$film/Supper.mp4" "$film/letters.mp4"
```

分段录制须使用同一个全新目录作为 `--checkpoints`，另加 `--append --from=0 --until=1`。下一段使用前段结束编号作为起点，依次经过 1、2、3、4、5、6。任何状态摘要不一致均会停止。每段保留同名的 .mp4.tsv 交给合片工具，按录制顺序传入 MP4。不同帧采样会使战斗、探索与物理轨迹产生细微差异，不能混接两次新开局。

## 一张远航菜单

| 用例 | 核验内容 |
|---|---|
| long_voyage_test | 无尽新档不发物资，四星十晚，五段航行，复验卖店、重访、常客、天气、采矿与机库 |
| freight_test | 六条定向线路，接单封存、撤回、星门、错站、到港确认、交付、首次收藏与餐桌搭售 |
| route_event_test | 三类事件、往返只结一次、两选一、跳过、直接降落、航行中存取 |
| pad_test | 在 Godot 视口注入单人手柄按键与摇杆，覆盖开局、4 章手册（含 M5 沿岸炉火键鼠/手柄排版）、战斗、常客、货单和星图 |
| voyage_options | 八类开局与固定故事星、存档版本和账本回退、提示字号及仪表宽度 |

手柄测试只覆盖输入事件进入游戏后的响应。离线录制采用 Linux、Godot 4.7.2、Xvfb 和软件渲染。桌面导出、真实手柄映射、不同显卡上的帧时间和玩家实际用时仍需另测。

## 深夜常客

- `regulars_test` 验证三个预约、九个心愿。分别用库存和当日采回的食材对照，并在烹饪中与首单交付后读档。另从地表留座、在准备页翻看旧漫画再跳过，确认不会触发开店。
- `regular_comic_test` 核对三种角色和分镜时刻，完整播放、跳过与减少动态选项。
- `style_ui_test` 从实际招牌选择到打烊账单，覆盖缺料、天气和星酵净变化。
- `service_style_test` 使用预置厨房、库存和员工比较三条经营路线。12 名原订客搭配满级员工，只卖盛宴时，常规、精品和高周转各收入 1507、1747、1841 星币。配上小吃后三组分别为 1866、2310、2280。高周转多接三人，消耗更多食材。以上为营业收入，未扣除食材与星酵成本。

## 第二条下潜路线

| 测试 | 核验内容 |
|---|---|
| planet_routes_test、continent_terrain | 旧图坐标不变，千个种子分布，现场首领与攻略提示坐标，极限尺寸实地检查 |
| kit_test、regional_meals_test | 地表换装、背包和氧气取舍、鲜味小费与遗物赏金、特产菜单 |
| planet_fauna_test、planet_salvo_test、planet_sites_test | 原生种群、蓄力预警与反制、三个地方机关的完整操作和掉落 |
| endless_campaign | 三种配置的新档，实价采购防护、营业、炼油、换星、重访与检查点读档 |

## 从新档复验日夜与远航

运行 `bash tools/qa.sh`。其中 `story_campaign` 从正式故事开局，自动操作采矿、战斗、购物、烹饪、维修、离星和新店营业，不直接发材料。它与下方的剪辑录制脚本分开。自动操作会跳过思考时间，不能用来估算真人通关时长。

| 用例 | 重点 |
|---|---|
| local_meals_test | 应急餐、卖出重购、跨日、复捡、当日鲜味、星酵与黑市 |
| weather_service_test | 八种大气、无本钱自救、旧档晚市接驳、修复增益跨星保留 |
| medal_rules | M095 实采地貌、M096 不同客单及旧档校正 |
| hound_test | 腐化区咬影犬预警、闪避、锁臂、掉落与加工 |
| flight_test、dive_lighting_test、immersion_test | 越过矮墙的抛物线、当前地图行宽、窒息计时与毒水伤害 |

## 早期版本的连续流程录制与交互验证

| 测试 | 核验内容 |
|---|---|
| flight_test | 投射飞行时间、撞墙、溅射、光鞭持续扫动、命中计费与存档 |
| wyrm_orbit | 故事与无尽行星上的连续弧形掉头，检查头尾与非邻近节段间距 |
| plant_decay_test | 腐蚀、焚烧、真实水线与掩体、无重复掉落 |
| guide_test、notebook_test、map_ui | 未见条目在查询、筛选、跳转和制作中不可泄露，已知条目保留原操作 |
| robot_test | 检查角色贴图导入尺寸匹配动作表，避免新动作读取旧缓存的空区域 |
| voyage_test | 旧地图按实价采购医疗包，计入收支，普通与禁用炸弹路线分别通关 |

复拍前运行 `godot --headless --import`。图形会话中将 `REEL_SAVES` 指向专用的新目录，按下列顺序录制。录制测试会更新这个目录的 1 号存档。

```bash
export REEL_SAVES="$(mktemp -d)"
for chapter in start east night hunt descent guard home flight finale
do
    godot --resolution 960x540 --fixed-fps 24 --write-movie "$REEL_SAVES/$chapter.avi" res://tests/story_reel.tscn -- "$chapter" || break
done
```

本节为历史混剪素材，当前 M6 无赠送录制见页首。早期主线从故事星新档开始。各段通过录像专用存档延续，可用同一检查点复拍。中期省略反复采矿、经营和重复首领战，为录像补入常用材料、星币、重复甲核和琥珀。三件独有飞船零件、地心焰、收支、机库、主线情报、维修与离星仍检查真实结果。古门前通过背包操作留出容量。部分赶路与营业加速，`finale` 另录无界面餐厅与片尾。成片采用这些片段和独立验收场景交叉剪辑。

图鉴采收、遗迹、液体、坍塌、克隆、宝石和武器展示含固定场景或预置条件。武器在战斗实验室使用三级武器与静止靶。商店演示设定已有对应首领战绩。独立静音素材使用游戏内音乐与效果音补配。宣传片使用格里格《在山魔王的宫殿中》，捷克国家交响乐团演奏，由 [Musopen 释为公有领域](https://commons.wikimedia.org/wiki/File:Musopen_-_In_the_Hall_Of_The_Mountain_King.ogg)，经节选、动态调整和混音。该录音仅用于宣传片。

## 洞窟生态与光效

| 场景 | 核验内容 |
|---|---|
| air_test | 造氧口、跨天与存档，毒液扩散、淡水鱼、面具、毒雾致死 |
| collapse_test | 动态落石、流沙掩埋、钻出、窒息、冰锥与晶刺 |
| difficulty_test | 同尺寸地图的深度曲线、医疗冷却、存档与氧气罐独立使用 |
| bazaar_test | 六处地下商店、物资交易、限购与存档 |
| gem_test | 有序组合、库存、宝箱、战斗与遮挡 |
| motion_test | 主厨姿态、首领关节和长虫骨链 |
| ruin_finish | 四类遗迹的拼接和破损、16 个生境 |
| volley_test | 五件武器、隔墙开火、六种宝石的实弹命中与视觉路径 |

需要复拍特效时，将环境变量 `VOLLEY_DIR` 指向一个已创建的空目录，在图形会话中运行 `godot --resolution 960x540 --fixed-fps 60 res://tests/volley_test.tscn`。12 组各拍 60 帧，使用战斗实验室预置装备、静止目标、1.55 倍镜头和正式的战斗渲染。每秒播放 60 帧为原速，30 帧为半速。设置 `VOLLEY_STILLS=1` 只保留各组四个关键帧。环境与遗迹对照图使用固定机位，关闭 HUD 与视野迷雾。宝石伤害批测参数见 [gems.json](../tests/combat_lab/gems.json)。

## 洞窟物理与追击战

使用 Godot 4.7.2，按默认 60 Hz 跑 `tools/qa.sh`。本轮附加场景可用 `godot --headless --fixed-fps 60 res://tests/场景名.tscn` 单独运行。

| 场景 | 核验内容 |
|---|---|
| cascade_test | 固定洞室打破支撑。检查质量守恒、落水、触水轮廓。命令末尾加 `-- --lava` 切换熔岩 |
| rockfall_test | 凿断一处岩颈，检查 25 格混合岩体外轮廓与撞击后仅剩 4 格致密岩 |
| drill_test | 真实钻取、硬度差异、钻头升级和受阻反弹 |
| jet_test | 15 米干落地、喷气耗尽及恢复、受伤闪红、水池缓冲和绳索拉紧 |
| grove_test | 手动切菇、藤蔓、树木与灌木落果、伴生怪和荆刺机关 |
| ammo_test | 弹匣、储备、购买、开箱、击杀、切枪、存读档与实验室配额 |
| impact_test | 武器命中反馈、普通敌人招式、首领冲击效果 |
| breach_test | 从西 20 井下凿，带着预置装备和古门线索，穿过首领打通的侧墙、读档并在原战区外追击 |

录像包括实机调试场景。水流、落石和喷气使用固定地形。钻岩镜头移除了敌人。植物演示预置近景绞盘和伴生敌人。武器演示取自战斗实验室。长虫片段使用故事地图、已升级装备和预置线索。这些短片不反映开局资源或自然通关耗时。

## 连续地层检查点

推荐使用空存档体验[地层与甲核](地层与甲核.md)。游戏入口 `Game.new_game` 使用连续地形。以往的单井脚本改用 `Game.new_scenario` 重建 0.1.1 的存档条件，保留原有探索、战斗、经营和航行回归。独立[战斗实验室](../tests/combat_lab/README.md)不写正式存档。

- `tests/continent_terrain.gd -- --stress` 验证故事星和全部 35 种无尽星尺寸。检查绳路、支撑、遗迹、液体、矿脉、存取和关键资源可达性。
- `tests/continental_encounters.tscn` 使用四个阶段的装备和线索，从地表井口向下操作，寻找三只地层首领和古门守卫。
- `tests/hunt_contract.tscn` 和 `tests/combat_lab_test.tscn` 验证命中范围、遮挡、断节、站桩和移动对照。
- `tests/deep_run.tscn -- --film` 以预置装备隔离主井的地形与液体，每 8 个物理帧采一张图，写入环境变量 `SHOTS` 所指的已有目录。按 24 帧每秒播放为 3.2 倍速，末尾是 Tab 地图。需图形环境。
- `tests/wyrm_showcase.tscn` 从相同的单区存档开始对照长虫战斗，和大地图的装备推进测试分开。

这些用例有意将经济、真实路径和战斗分别控制，不能当成玩家从白手起家到离星的计时。

## 0.1.1 实机录像检查点

本次通过 Godot 4.7.2 运行工程，使用实际输入路径、正常碰撞、战斗、视野、库存与收银逻辑，按章节录制。仅保留录像与源码，本轮暂停桌面打包。产品验收待反馈。

| 章节 | 进度来源 | 检查结果 |
|---|---|---|
| 荧苔浅井 | 种子 42，新档首日 | 凿穿铜矿、击退岩蟹、破罐拉杆、开箱、破堤、地图、背包、带遗物返航 |
| 第三夜 | 种子 44，正常旅行第 3 天 | 7 位客人全部接待，含 2 位星际食客，晚市收入 142 星币，拿到最后一条情报 |
| 古门 | 同一局第 4 天，三级绳、初级脉冲枪 | 击败断层吞掘者，带回一枚地心焰 |
| 重燃引擎 | 同一局第 5 天 | 完成最后一次维修、提炼燃料、起飞、制作名单，转入无尽模式 |
| 无尽航行 | 同一局通关后 | 点击运行中的青芥湾，入轨后另发降落指令，在季雨中展开飞船 |

自动输入驱动以上镜头。各章节保留正常玩法速度，晚市使用游戏内双倍速。镜头之间有剪接。自动测试覆盖 16 位守卫，8 组连续 16 次新星分配，32 处遗迹与五类机关。采集、制作用完整目录检查跳转关系，不能据此推断已经由玩家逐项体验。

地质回归抽检 40 颗行星，5,532 片资源床均有相邻的同类格。额外的 1,024 颗行星压力测试检查 5,120 个井口和 48 次全图采尽后的恢复。故事自动驾驶另覆盖种子 100–129，以及三局不用爆破弹的通关。更换武器、躲避预警和不同装备选择仍会影响实际难度。

### 复现录像

在有图形显示环境的项目根目录运行。指定新的空目录，避免改写已有检查点。录制脚本只读取自动试玩取得的样本。

```bash
out="$(mktemp -d)"
godot --headless --import
godot --headless --fixed-fps 60 res://tests/voyage_test.tscn -- --seed=44 --samples="$out/earned" --record
for part in well night gate dock stars; do
    godot --fixed-fps 30 --write-movie "$out/$part.avi" res://tests/milestone_movie.tscn -- "$part" samples="$out/earned"
done
```

可另用 `godot --headless res://tests/undersky_lodes.tscn -- "$out/well" --sample` 记录刚进入浅井时的真实存档。该文件与录像一样使用正常迷雾。图形检查中的完整剖面只用于比较矿床和边界，未用于录像。

## 0.1.0 历史记录

本记录对应 Godot 4.7.2 的第一个可玩检查点。后续版本另记新增检查。

| 项目 | 实测结果 |
|---|---|
| 最终基础回归 | 53 个游戏脚本，138 项核心、92 项探索、612 项经营、106 项声音、34 项航行输入检查均通过 |
| 连续游玩 | 常规和禁用爆破各完成 3 次故事至无尽回归，分别为 449 和 571 项检查 |
| 扩展回归 | 种子 100–129 完成 30 局共 4,462 项检查。地形压测覆盖 1,024 颗星、5,120 个起点及 48 次资源耗尽与再生 |
| 显示 | X11 虚拟显示器上完成 11 项窗口与全屏检查，覆盖 960 × 540 至 3840 × 2160，并验证全屏后恢复 |
| 打包 | Linux、Windows 和双架构 macOS 包内各 254 个资源通过校验。独立体验档各 259 个资源，未混入常规包 |
| 交互 | Linux 原生与 Wine 下的 Windows 包进行鼠标、键盘、存取档和场景切换检查。Linux X11 发布模板嵌入提示窗断开信号时曾报错，改用原生提示窗，在有和无窗口管理器的两种环境验证 |

**平台范围**　Windows 测试通过 Wine 完成。macOS 验证了 arm64、x86_64 可执行文件、资源及临时签名完整性，未在 Apple 硬件运行，未做公证。实际显示器、声卡、Windows 和 macOS 真机仍需发行前复核。

**难度范围**　自动驾驶使用固定策略，能说明资源路径、剧情条件和存档恢复在所测种子可通行。首次理解成本、节奏、战斗手感与长期经济平衡仍需产品试玩。
