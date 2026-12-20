extends Control

const UI = preload("res://game/ui/ui.gd")
const Cosmos = preload("res://game/space/cosmos.gd")
const Planet = preload("res://game/space/pixel_planet.gd")
const Vista = preload("res://game/art/vista.gd")
var planet
var t := 0.0
var lines: Array[Label]=[]

class FlyBy extends Node2D:
	var elapsed:=0.0
	func _process(dt: float) -> void:
		if Game.settings.motion:
			elapsed+=dt
			queue_redraw()
	func _draw() -> void:
		Vista.ship(self,Vector2(896+cos(elapsed*.55)*100,265+sin(elapsed*.9)*31),elapsed,1,.86,4.)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	planet=Planet.new(Game.s.biome,Game.s.seed_id,187,true)
	add_child(planet)
	planet.point(Vector2(1124,405),t)
	var pass_by:=FlyBy.new()
	pass_by.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ship_mat := ShaderMaterial.new()
	ship_mat.shader = preload("res://game/art/pixel_crisp.gdshader")
	pass_by.material = ship_mat
	add_child(pass_by)
	UI.label(self,"故事完成    /    %s重燃"%Game.s.ship_name,Rect2(80,63,830,58),22,UI.MINT)
	var together:=preload("res://game/world/lifeboats.gd").full(Game.s)
	var whale:bool=Game.s.world.get("atlas",{}).get("trials",{}).has("whale")
	var title:String=Game.FireArchive.ending(Game.s)
	if together:title="全员返航"
	if whale:title="与鲸同行" if not together else "星海的第五位乘客"
	var end:Dictionary=Game.s.world.get("atlas",{}).get("chapters",{}).get("7",{})
	if not end.is_empty():
		title=["昨日的航标","跨时晚餐"][end.choice]
		UI.label(self,Game.Chapters.Trench.SITES[0].endings[end.choice],Rect2(82,353,850,42),22,UI.MINT)
	UI.label(self,title,Rect2(76,130,801,99),59,UI.CREAM)
	var words := [
		"在%s的第 %d 天，引擎重新亮了起来。" % [Game.s.planet,Game.s.day],
		"你下潜了 %d 次，最远到达地下 %d 米。" % [Game.s.stats.get("dives",0),Game.s.stats.get("deepest",0)],
		"有 %d 位客人在这儿吃过一顿热饭。" % Game.s.stats.get("served",0)]
	var book:Dictionary=Game.s.world.get("atlas",{}).get("kitchen",{})
	if whale:
		var last:="四张座椅都坐满了。舷窗外，第五位乘客轻轻敲了敲玻璃。" if together else "信号灯一明一暗。深井里领过路的小鲸，游到了群星之间。"
		UI.label(self,last,Rect2(82,397,817,39),22,UI.AMBER)
	elif together:
		UI.label(self,"四张空椅子都有了主人。白尾把回家的航线画在了菜单背面。",Rect2(82,397,817,39),22,UI.AMBER)
	elif not book.is_empty():
		var finale:="你为 %d 口遗灶续上火，找回了 %d 道菜。"%[book.count,book.pages]
		if book.stamps.size()==24:finale="飞船在云下转了一圈。每座港口都留了一盏灯。"
		if book.count==Game.FireArchive.ALL:finale="最后一碗蛋炒饭，留给点亮整颗星的你。"
		UI.label(self,finale,Rect2(82,397,797,39),22,UI.AMBER)
	for i in 3:
		lines.append(UI.label(self,words[i],Rect2(82,235+i*40 if not end.is_empty() else 258+i*48,797,50),23,UI.SKY))
	UI.swatch(self,Rect2(81,442,535,2),UI.BORDER)
	UI.label(self,"制作名单",Rect2(80,464,461,51),24,UI.AMBER)
	var names:=["创意与产品    主厨与船长","游戏开发、美术及音乐    Codex","序章合成配音    Qwen3-TTS · Vivian","游戏引擎    Godot Engine       字体    方舟像素 / Noto Sans CJK"]
	for i in names.size():
		UI.label(self,names[i],Rect2(81,526+i*37,745,42),19,UI.DIM)
	UI.button(self,"无尽航行",Rect2(80,693,413,70),Game.finish_credits,"primary",23)
	UI.label(self,"",Rect2(530,702,816,54),20,UI.DIM)

func _process(dt: float) -> void:
	t+=dt
	for i in lines.size():
		lines[i].modulate.a=smoothstep(.38*i,.38*i+.7,t) if Game.settings.motion else 1.0
	if Game.settings.motion:
		planet.point(Vector2(1124,405+sin(t*.68)*8),t)
		queue_redraw()
	if t>22:
		Game.finish_credits()

func _draw() -> void:
	Cosmos.stars(self,t)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_SPACE]:
		get_viewport().set_input_as_handled()
		Game.finish_credits()
