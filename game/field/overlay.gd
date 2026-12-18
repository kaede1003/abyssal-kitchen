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

func setup(source, which:String) -> void:
	dive=source
	page=which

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
	if Game.settings.motion:
		panel.pivot_offset=UI.RECT.get_center()
		var t:=create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(panel,"scale",Vector2.ONE,.23).from(Vector2(.94,.94))
		t.tween_property(panel,"modulate:a",1.0,.15).from(.35)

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
	if dive:
		dive.show_card("")
	else:
		closed.emit()

func handle_back()->bool:
	if is_instance_valid(panel) and panel.has_method("handle_back") and panel.handle_back():
		return true
	_close()
	return true
