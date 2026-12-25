extends RefCounted
## A local current, entered by steering towards the bent grass. No steering
## means normal gravity. Release at an outcrop to drill, then catch it again.
const SPEED:=280.
const MAX_GAP:=36.
var _on:Dictionary={}
var _next:=0
var _steer:=0
var _tiles:={}
var prepared:=false
var _briefed:=false
const PERKS:={
	13:"星盘校准  ·  双月各差一转",
	15:"耐热轴承  ·  列车加速，松钻保留破闸进度",
	18:"齿轮解锁  ·  中间两轮已校准",
	23:"气路接通  ·  每座中继器补氧 15 秒",
}
var _brace:=0.
const PASSABLE:=["air","water","swamp"]


static func local_side(entry:Array)->int:
	var route:Dictionary=entry[0]
	var idx:int=int(entry[1])
	var cells:Array=route.cells
	if idx<0 or idx+1>=cells.size():
		return int(route.side)
	var origin_x:int=cells[idx].x
	for k in range(idx+1,mini(cells.size(),idx+5)):
		var dx:int=cells[k].x-origin_x
		if dx!=0:return signi(dx)
	for k in range(idx+5,cells.size()):
		var dx:int=cells[k].x-origin_x
		if dx!=0:return signi(dx)
	return int(route.side)


func setup(_d, _saved:Dictionary)->void:
	_tiles.clear()
	prepared=Game.s.dive.get("prepared",false)
	_on={}
	_next=0
	_steer=0
	_brace=0.


# A section of rock from the flank can calibrate the current installation.
# No marked node, buyable substitute, permanent counters or required detour.
func _approach(d)->bool:
	if prepared or not Game.s.world.get("atlas",{}).get("gulf",false):return false
	var port:int=Game.s.world.district
	if port==23:
		return d.lifeboat.index==3 and d.lifeboat.phase==0 and d.actor.y<d.lifeboat.anchor.y
	var index:int={13:5,15:6,18:7}.get(port,-1)
	if not d.saga.parts.has(index):return false
	var part=d.saga.parts[index]
	return part.task.is_empty() and d.actor.y<part.anchor.y


func brief(d)->void:
	if _briefed or d.depth<9 or d.hint_time>0. or not Game.settings.hints:return
	_briefed=true
	if _approach(d):
		d.hint(L10n.t("到站前，离井 6 米横钻岩壁")+"  ·  "+L10n.t(PERKS[Game.s.world.district]),4.)


func sample(d,p:Vector2i,kind:String,aim:Vector2)->void:
	if absf(aim.x)<=absf(aim.y) or kind not in preload("res://game/core/crosscut.gd").STONE:return
	var here:Vector2i=d.tile_at(d.actor)
	if here.y<5 or p.x==here.x or absi(here.x-Game.s.site_x)<6 or not _approach(d):return
	prepared=true
	d.view.ring(d.actor,Color("83fbda"),30,.48)
	d.hint(L10n.t(PERKS[Game.s.world.district]),3.)
	Sound.fx("bell")


func riding()->bool:
	return false


func packed()->Dictionary:
	return {}


# Active machinery has its own vertical cable guide. A rope threaded
# through a side entrance otherwise pulls the pilot *away* from the deck.
# Use normal winch speed, cable and collision. A blocked roof needs W+J.
func mast(d)->Vector2:
	if not Game.s.world.get("atlas",{}).get("gulf",false):return Vector2.INF
	var anchor:=Vector2.INF
	if d.lifeboat.phase and d.lifeboat.loom and not d.lifeboat.returning:
		anchor=d.lifeboat.anchor
	for i in [5,6,7]:
		if not d.saga.parts.has(i):continue
		var part=d.saga.parts[i]
		if not part.task.is_empty() and not part.task.returning and (part.task.has("lift") or part.task.has("loom")):
			anchor=part.anchor
	if d.actor.y<anchor.y-8.*d.TILE or d.actor.y>anchor.y+2.*d.TILE:return Vector2.INF
	return anchor


func lift(d,distance:float)->bool:
	var at:=mast(d)
	if not at.is_finite() or absf(at.x-d.actor.x)>9.:return false
	var delta:float=clampf(at.x-d.actor.x,-distance,distance)
	if absf(delta)>.01:
		d.rope.move_axis(0,delta)
	else:d.rope.move_axis(1,-distance)
	return true


func near(_d)->Array:
	return []


func flow(_d)->int:
	return 0


func step(_d,_dt:float,_steer_in:int,_down:bool,_reel:bool,_mine:Vector2,_shot:Vector2)->bool:
	_on={}
	_steer=0
	_brace=0.
	return false
