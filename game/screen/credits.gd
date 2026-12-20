extends Control

const UI=preload("res://game/ui/ui.gd")
const Meadow=preload("res://game/art/homecoming.gd")
const CREW:=[
	["美术设计","Lumi"],["游戏程序","Pico"],
	["角色动画","Nori"],["音乐与音效","Echo"],
	["关卡设计","Mira"],["测试与平衡","Taro"]]
var meadow:=Meadow.new()
var t:=0.


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(meadow)
	_story()
	# An unframed paper glider is also the controller focus target.
	var fly:=Button.new()
	fly.flat=true
	fly.tooltip_text="无尽航行"
	fly.accessibility_name="无尽航行"
	fly.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","hover_pressed"]:
		fly.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	UI.place(self,fly,Rect2(1190,687,225,104),Control.MOUSE_FILTER_STOP)
	meadow.glider=fly
	fly.pressed.connect(Game.finish_credits)
	_process(0.)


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
	for member in CREW:slides.append([L10n.t(member[0])+"   ·   Codex",member[1]])
	slides.append(["序章合成配音","Qwen3-TTS · Vivian",54])
	slides.append(["游戏引擎","Godot Engine",56,"字体    方舟像素 / Noto Sans CJK"])
	slides.append(["在%s的第 %d 天，引擎重新亮了起来。"%[Game.s.planet,Game.s.day],
		"你下潜了 %d 次，最远到达地下 %d 米。"%[Game.s.stats.get("dives",0),Game.s.stats.get("deepest",0)],34,
		"有 %d 位客人在这儿吃过一顿热饭。"%Game.s.stats.get("served",0)])
	slides.append([epilogue,"谢谢你陪我走到这里",45,last])
	meadow.sky.slides=slides


func _process(dt:float)->void:
	t+=dt
	meadow.pose(t)


func _unhandled_input(e:InputEvent)->void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_SPACE]:
		get_viewport().set_input_as_handled()
		Game.finish_credits()
