extends RefCounted
## Observation boundary for an input-only drill operator. Contract: stock
## targets refer to this sortie's bag, "depth" is a preference in metres.
## The caller handles recall so recording, completion and failure all use
## the same public controls as the surrounding playthrough.
const Policy:=preload("res://tests/forage17/policy.gd")
const DT:=1./60.
var policy:Policy
var needs:Dictionary
var seen_weight:=0.
var seen_space:=0.
var shaft:=0.
var mined_ticks:=0
var down_ticks:=0
var frames:=0
var start:=0
var sample_key:=""


static func play(d,want:Dictionary)->bool:
	var runner:=new()
	runner.begin(d,want)
	while runner.step(d):
		pass
	return d.hp>0 and runner.met()


func begin(d,want:Dictionary,straight:=false)->void:
	needs=want.duplicate()
	var cap:=mini(floori(Game.attr("rope")*.85),d.field_kit.cap if d.field_kit else 80)
	var span:=int(needs.get("span",0))
	sample_key=str(int(needs.get("depth",mini(45,cap)))/20)
	needs.erase("span")
	var target:=clampi(int(needs.get("depth",mini(45,cap)))+int(span>0),5,cap)
	needs.erase("depth")
	policy=Policy.new(target,straight,span,Game.attr("rope"))
	shaft=Game.s.site_x+.5
	start=Game.volume()
	seen_weight=Game.attr("weight")
	seen_space=Game.attr("volume")


func met()->bool:
	if policy.span>0 and not Game.s.world.get("core_bag",{}).has(sample_key):return false
	for key in needs:
		if Game.count(key,true)<int(needs[key]):return false
	return policy.span>0 or not needs.is_empty() or Game.volume()>start


# Unseen cells score as equally unknown. Even on a lit cell the only
# additional observations allowed are solid, empty, or hazardous fluid.
# No per-cell observations are retained or forwarded to the controller.
static func _score(d,pos:Vector2i,side:int,clearance:=0)->int:
	var total:=0
	var half:int=d.cave.half_width
	if clearance>0 and absi(pos.x+clearance*side)>half:return -1000
	for dy in range(-2,3):
		for dx in range(1,8):
			var cell:=pos+Vector2i(dx*side,dy)
			if absi(cell.x)>half or cell.y<0 or cell.y>d.cave.depth:continue
			var i:int=cell.y*d.cave.width+cell.x+half
			if d.seen[i]==0:
				total+=2
			elif d.sight.visible[i]!=0:
				if d.cave.solid(cell.x,cell.y):
					total+=1
				elif d.cave.fluid_at(d.center_of(cell)) in ["lava","swamp"]:
					total-=6
	return total


func step(d)->bool:
	if d.finished or d.recovering or not d.card.is_empty() or d.hp<=0.:
		policy.stop="death" if d.hp<=0. else "closed"
		return false
	if d.hp<d.hp_max*.60 and Game.s.consumables.med>0:d.use_supply("med")
	if d.oxygen<30. and Game.s.consumables.air>0:d.use_supply("air")
	var p:Vector2i=d.tile_at(d.actor)
	var fullness:=maxf(Game.weight()/seen_weight,Game.volume()/seen_space)
	var cmd:=policy.decide(d.actor.x/d.TILE-shaft,d.depth,(d.rope.max_length-d.rope.length)/d.TILE,
			d.hp/d.hp_max,d.oxygen,fullness,Game.volume(),(policy.span>0 or not needs.is_empty()) and met(),
			_score(d,p,-1,policy.span),_score(d,p,1,policy.span),d.exposure in ["lava","swamp"],d.drill_part>.0)
	if cmd==Policy.STOP:return false
	var steer:=cmd if absi(cmd)==1 else 0
	var drill:=Vector2.DOWN if cmd==Policy.DOWN else Vector2(steer,0)
	if policy.tight and policy.probe>0 and steer!=0:
		steer=0
		drill=Vector2(policy.heading,-.55 if policy.probe>7 else 0.).normalized()
		if policy.probe>14:drill=Vector2(-policy.heading,-.65).normalized()
	elif policy.probe>0 and steer!=0 and policy.probe%16<7:
		# A lateral bite angled into the shelf underfoot can take a
		# sample without waiting for a wall at the far end of the pool.
		steer=0
		drill=Vector2(policy.heading,.78).normalized()
	for k in Policy.TICKS:
		if d.finished or d.recovering or not d.card.is_empty() or d.hp<=0.:break
		var sink:bool=steer!=0 and d.wet() and (policy.span==0 or d.depth<policy.floor_y-2)
		d.advance(DT,steer,cmd==Policy.DOWN or sink,cmd==Policy.REEL,drill)
		frames+=1
		if not drill.is_zero_approx():mined_ticks+=1
		if cmd==Policy.DOWN:down_ticks+=1
	return true
