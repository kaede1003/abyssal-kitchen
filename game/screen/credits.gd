extends Control

signal closed

const UI=preload("res://game/ui/ui.gd")
const Meadow=preload("res://game/art/homecoming.gd")
const CREW:=[
	["美术设计","Lumi"],["游戏程序","Pico"],
	["角色动画","Nori"],["音乐与音效","Echo"],
	["关卡设计","Mira"],["测试与平衡","Taro"]]
var meadow:=Meadow.new()
var t:=0.
var standalone:=false
var _exiting:=false


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(meadow)
	meadow.glider=null
	meadow.prompt=""
	if standalone or not Game.playing or Game.s.is_empty():
		_credits()
	else:
		_story()
	_process(0.)


func _credits()->void:
	var ver:=str(ProjectSettings.get_setting("application/config/version"))
	var slides:=[
		["深渊厨房    /    地心美食","制作名单",62,"v"+ver],
		["创意与游戏指导","kaedeyu"]]
	for member in CREW:slides.append([L10n.t(member[0]),member[1]])
	slides.append(["序章合成配音","Qwen3-TTS / Vivian",54,"Apache-2.0, Qwen Team, Alibaba Cloud"])
	slides.append(["守卫拟音与音效","Freesound CC0 1.0",50,"完整名单见 Licenses/GuardianFoley.txt"])
	slides.append(["游戏引擎","Godot Engine",56,"字体    方舟像素 / Noto Sans CJK"])
	slides.append(["感谢游玩","深渊厨房",50,"点击或按任意键返回"])
	meadow.sky.slides=slides


func request_exit()->void:
	if _exiting:return
	_exiting=true
	# DEV_REPLAY_BEGIN
	if Game.replay_playing:
		_finish_exit()
		return
	# DEV_REPLAY_END
	Sound.fx("back" if standalone else "click")
	var duration:=0.40 if Game.settings.motion else 0.05
	var tw:=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self,"modulate:a",0.0,duration)
	tw.tween_callback(_finish_exit)


func _finish_exit()->void:
	if standalone:
		closed.emit()
	else:
		Game.finish_credits()


func _story()->void:
	var together:=preload("res://game/world/lifeboats.gd").full(Game.s)
	var whale:bool=Game.s.world.get("atlas",{}).get("trials",{}).has("whale")
	var title:String=Game.FireArchive.ending(Game.s)
	if together:title="全员返航"
	if whale:title="与鲸同行" if not together else "星海的第五位乘客"
	var epilogue:=""
	var end:Dictionary=Game.s.world.get("atlas",{}).get("chapters",{}).get("7",{})
	if not end.is_empty():
		title=["昨日的航标","跨时晚餐"][end.choice]
		epilogue=Game.Chapters.Trench.SITES[0].endings[end.choice]
	var book:Dictionary=Game.s.world.get("atlas",{}).get("kitchen",{})
	var last:=""
	if whale:
		last="四张座椅都坐满了。舷窗外，第五位乘客轻轻敲了敲玻璃。" if together else "信号灯一明一暗。深井里领过路的小鲸，游到了群星之间。"
	elif together:
		last="四张空椅子都有了主人。白尾把回家的航线画在了菜单背面。"
	elif not book.is_empty():
		last="你为 %d 口遗灶续上火，找回了 %d 道菜。"%[book.count,book.pages]
		if book.stamps.size()==24:last="飞船在云下转了一圈。每座港口都留了一盏灯。"
		if book.count==Game.FireArchive.ALL:last="最后一碗蛋炒饭，留给点亮整颗星的你。"
	var slides:=[
		["故事完成    /    %s重燃"%Game.s.ship_name,title,66],
		["创意与游戏指导","kaedeyu"]]
	for member in CREW:slides.append([L10n.t(member[0]),member[1]])
	slides.append(["序章合成配音","Qwen3-TTS / Vivian",54])
	slides.append(["游戏引擎","Godot Engine",56,"字体    方舟像素 / Noto Sans CJK"])
	slides.append(["在%s的第 %d 天，引擎重新亮了起来。"%[Game.s.planet,Game.s.day],
		"你下潜了 %d 次，最远到达地下 %d 米。"%[Game.s.stats.get("dives",0),Game.depth_meters(int(Game.s.stats.get("deepest",0)))],34,
		"有 %d 位客人在这儿吃过一顿热饭。"%Game.s.stats.get("served",0)])
	slides.append([epilogue,"谢谢你陪我走到这里",45,last])
	meadow.sky.slides=slides


func _process(dt:float)->void:
	t+=dt
	meadow.pose(t)


func _input(e:InputEvent)->void:
	if not is_visible_in_tree():return
	var is_click:bool=e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]
	var is_key:bool=e is InputEventKey and e.pressed and not e.echo and e.keycode!=KEY_F11
	if not is_click and not is_key:return
	var vp:=get_viewport()
	if vp:vp.set_input_as_handled()
	if not _exiting:
		request_exit()


func _unhandled_input(e:InputEvent)->void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode!=KEY_F11:
		if not _exiting:
			request_exit()
