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


func setup(d,saved:Dictionary)->void:
	_tiles.clear()
	prepared=Game.s.dive.get("prepared",false)
	_on={}
	_steer=0
	for arc in d.cave.hollows:
		for i in range(arc.cells.size()-1):
			var cell:Vector2i=arc.cells[i]
			# Don't steal steering on a straight descent past the outlet.
			if i>arc.cells.size()/2 and absi(cell.x-arc.well)<2:continue
			_tiles[cell]=[arc,i]
		if saved.is_empty() or arc.mouth!=Vector2i(saved.x,saved.y):continue
		if saved.next>=arc.cells.size():continue
		var target:Vector2=d.center_of(arc.cells[saved.next])
		if d.actor.distance_to(target)<=MAX_GAP:
			_on=arc
			_next=saved.next
			_brace=saved.get("brace",0.)
			_steer=int(saved.get("steer",local_side([arc,maxi(0,saved.next-1)])))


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
	return not _on.is_empty()


func packed()->Dictionary:
	return {"x":_on.mouth.x,"y":_on.mouth.y,"next":_next,"brace":_brace,"steer":_steer} if riding() else {}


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


func near(d)->Array:
	if _tiles.is_empty() or d.exposure=="lava" or mast(d).is_finite():return []
	var cell:Vector2i=d.tile_at(d.actor)
	for offset:Vector2i in [Vector2i.ZERO,Vector2i.DOWN,Vector2i.UP]:
		var p:=cell+offset
		if not _tiles.has(p):continue
		var entry:Array=_tiles[p]
		var route:Dictionary=entry[0]
		# The operator and automated controls share precisely the same cue.
		var next:Vector2i=route.cells[entry[1]+1]
		var k:int=next.y*d.cave.width+next.x+d.cave.half_width
		if k>=d.sight.visible.size() or not d.sight.visible[k] or d.cave.tile(next.x,next.y) not in PASSABLE or d.cave.tile(p.x,p.y) not in PASSABLE:continue
		var dir:=local_side(entry)
		var next_pt:Vector2=d.center_of(next)
		if (next_pt.x-d.actor.x)*dir<-4.0:continue
		var point:Vector2=d.center_of(p)
		if d.actor.distance_to(point)<27. and d.rope.clear(d.actor,point):return entry
	return []


func flow(d)->int:
	if riding():return _steer if _steer!=0 else int(_on.side)
	var entry:=near(d)
	return 0 if entry.is_empty() else local_side(entry)


func step(d,dt:float,steer:int,down:bool,reel:bool,mine:Vector2,shot:Vector2)->bool:
	if not steer or down or reel or not shot.is_zero_approx() or \
			d.impact_lock>0. or d.debris.buried>0. or d._jump_buffer>0. or d.jet_held or \
			d.jet_burst>0. or (d.pad and d.pad.jet) or d.exposure=="lava":
		_on={}
		_steer=0
		return false
	if not riding():
		if not mine.is_zero_approx():return false
		var offer:=near(d)
		if offer.is_empty():return false
		var dir:=local_side(offer)
		if dir!=steer:return false
		_brace=0.
		_on=offer[0]
		_steer=steer
		var start_idx:int=int(offer[1])
		# Never yank backward to an earlier cell center behind the player's steer direction.
		if start_idx+1<_on.cells.size():
			var c0:Vector2=d.center_of(_on.cells[start_idx])
			var c1:Vector2=d.center_of(_on.cells[start_idx+1])
			if (c0.x-d.actor.x)*steer<-2.0 and d.rope.clear(d.actor,c1):
				start_idx+=1
		_next=start_idx
	if steer!=_steer:
		_on={}
		_steer=0
		return false
	# Brace briefly against a real face. The ordinary drill must still
	# break it, with the same range, pressure lock, inventory and hazards.
	if not mine.is_zero_approx():
		if absf(mine.x)>.7 and _brace<.48 and d.find_tile(mine)!=d.NONE:
			_brace+=dt
			d.vel=Vector2.ZERO
			return true
		_on={}
		_steer=0
		return false
	_brace=0.
	d.rope.taut=false
	var drag:float=1.-.36*d.immersion
	var budget:float=SPEED*Game.Rig.wind_speed(Game.s)*drag*dt
	var before:Vector2=d.actor
	while budget>.001:
		var target:Vector2=d.center_of(_on.cells[_next])
		var gap:float=d.actor.distance_to(target)
		if gap>MAX_GAP or d.cave.tile(_on.cells[_next].x,_on.cells[_next].y) not in PASSABLE:
			_on={}
			_steer=0
			break
		# Smooth a stair-step only if the full body can clear the corner.
		if gap<10. and _next+1<_on.cells.size() and d.rope.clear(d.actor,d.center_of(_on.cells[_next+1])):
			_next+=1
			continue
		var dest:Vector2=d.actor.move_toward(target,budget)
		var dy:float=dest.y-d.actor.y
		if (d.field_kit and d.field_kit.descent(d,dy)<dy) or not d.rope.glide(dest):
			_on={}
			_steer=0
			break
		budget-=gap
		if gap>0. and not dest.is_equal_approx(target):break
		_next+=1
		if _next>=_on.cells.size():
			_on={}
			_steer=0
			break
	if before==d.actor:return false
	d.vel=((d.actor-before)/dt).limit_length(99.) if riding() else Vector2.ZERO
	if absf(d.vel.x)>3.:d.facing=signi(roundi(d.vel.x))
	d._take_up=0.
	d._coyote=0.
	d.climbing=false
	d.suspended=false
	d.grounded=false
	d.winch_speed=0.
	d.fall_distance=0.
	return true
