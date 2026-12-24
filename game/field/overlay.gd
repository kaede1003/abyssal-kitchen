extends Control
## The scene below owns pause, inventory and saving. This object is view-only.
const UI = preload("res://game/ui/ui.gd")
const Dial = preload("res://game/ui/instruments.gd")
const Banner = preload("res://game/field/banner.gd")
const Data = preload("res://game/field/records.gd")
signal closed
signal navigate(section:String)
var dive
var panel:Control
var page:String
var _tween:Tween

func setup(source, which:String) -> void:
	dive=source
	page=which

func _stop_tween()->void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween=null

func _exit_tree()->void:
	_stop_tween()

func _ready() -> void:
	match page:
		"medals":
			panel=Banner.new()
			panel.setup(Data.db().medals, Data.profiles(Game.s))
		"pack":
			panel=load("res://game/field/satchel.gd").new()
			panel.setup(dive!=null)
			if dive!=null:
				panel.drop_one.connect(_drop)
				panel.use_supply.connect(_use)
		"chef":
			panel=load("res://game/field/equipment.gd").new()
			panel.setup(dive!=null)
		"book":
			panel=load("res://game/field/guide.gd").new()
			if dive and dive.depth>0:
				var cell:Vector2i=dive.tile_at(dive.actor)
				panel.zone=preload("res://game/world/habitats.gd").zone_at(cell.x,cell.y,Game.cave_seed(),Game.s.climate)
		"hangar":
			panel=load("res://game/field/hangar.gd").new()
			panel.setup(false)
		_:
			call_deferred("_close")
			return
	if panel.has_signal("navigate"):
		panel.connect("navigate", _move)
	panel.connect("closed",_close)
	UI.place(self,panel,UI.RECT,Control.MOUSE_FILTER_STOP)
	if page=="pack" and dive and "fauna" in dive and "free_guard" in dive.fauna:
		var guard=dive.fauna.free_guard
		if guard.unlocked() and guard.active.is_empty() and not dive.major_combat():
			var open:=preload("res://game/ui/breeze.gd").link(panel,Rect2(246,648,258,46),"signal",
				L10n.t("唤潮螺")+"  ×"+str(guard.count()),_summons,
				"4  唤潮螺  ·  在地下 %d 米以深的大型遗迹召唤守卫\n5  切换召唤目标" % Game.depth_meters(80),Color("9a520d"),20)
			open.name="TideConch"
	if Game.settings.motion:
		panel.pivot_offset=UI.RECT.get_center()
		_tween=create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_tween.tween_property(panel,"scale",Vector2.ONE,.23).from(Vector2(.94,.94))
		_tween.tween_property(panel,"modulate:a",1.0,.15).from(.35)

func _summons()->void:
	if not dive or dive.card!="pack":return
	var expedition=dive
	expedition.show_card("")
	expedition.hud.reveal_guard()


func _move(dest:String)->void:
	if dive:
		if dest in ["chef","pack","medals","map"]:
			dive.show_card(dest)
		return
	navigate.emit(dest)

func _drop(id:String)->void:
	if not dive or dive.card!="pack":
		return
	dive.drop_one(id,false)

func _use(id:String)->void:
	if not dive or dive.card!="pack":
		return
	var expedition=dive
	expedition.show_card("")
	expedition.use_supply(id)

func _close()->void:
	_stop_tween()
	if dive:
		dive.show_card("")
	else:
		closed.emit()

func handle_back()->bool:
	if is_instance_valid(panel) and panel.has_method("handle_back") and panel.handle_back():
		return true
	_close()
	return true
