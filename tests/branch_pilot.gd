extends RefCounted
## An opportunistic human-input route. Never query an unrevealed rock. If
## a rich lateral face comes into view, follow the lode, reel back along
## the physical tether, and continue the pre-existing task at that well.
const Assay=preload("res://game/world/assay.gd")
const VALUES:={"cap":12,"ore":30,"spice":24,"stone":15,"crystal":55,"chip":98,"relic":145,"eel":30}
const DT:=1./60.
# A chart with a deep rotary cutter can afford to follow one previously
# unknown sample as it reaches the next post. Do not mine surplus stock.
var seek_sample:=false
var target:=Vector2i.ZERO
var next:=4
var left:=0
var returning:=false
var taken:=0
var pause:=0


func _look(d,limit:int,food:bool)->bool:
	var start:=int(Game.s.site_x)
	var best:=0.
	for id in d.sight._live:
		var x:int=id%d.cave.width-d.cave.half_width
		var y:int=id/d.cave.width
		var k:String=d.cave.tile(x,y)
		if not VALUES.has(k) or absi(x-start)<3 or y<5 or y>=limit:continue
		var dist:float=d.center_of(Vector2i(x,y)).distance_to(d.actor)/20.
		if dist>10. or y<d.depth-3 or y>d.depth+4:continue
		var p:=Vector2i(x,y)
		if seek_sample and (y<=100 or k not in ["chip","crystal","relic"] or Assay.district_sample(d,p,k)==0):continue
		var priority:float=VALUES[k]+(65 if Assay.district_sample(d,p,k)>0 else 0)-dist
		if food and k in ["cap","eel","spice"]:priority+=25.
		if Game.count(k)<2:priority+=12.
		if priority>best:
			best=priority
			target=p
	if best<=0:return false
	left=205
	taken+=1
	return true


func steer(d,goal:int,food:=false)->bool:
	if d.cave.relief_seed==0:return false
	if seek_sample and (d.depth<=100 or d.oxygen<60. or Game.volume()+3>Game.attr("volume")) and not returning and left<=0:return false
	var x0:float=(Game.s.site_x+.5)*20.
	if returning:
		if absf(d.actor.x-x0)<5. or d.rope.length<.5:
			returning=false
			return false
		d.advance(DT,0,false,true)
		return true
	if left<=0:
		if taken>=(2 if food else 1) or d.depth<next or d.depth>=goal-4 or d.hp<d.hp_max*.65:return false
		if pause>0:
			pause-=1
			return false
		pause=4
		if not _look(d,goal-2,food):return false
	var delta:Vector2=d.center_of(target)-d.actor
	var kind:String=d.cave.tile(target.x,target.y)
	if not VALUES.has(kind) or d.hp<d.hp_max*.5 or d.depth>=goal-2 or d.oxygen<35 or d.major_combat() or left==1:
		left=0
		next=d.depth+4
		returning=true
		return steer(d,goal,food)
	left-=1
	var shot:=Vector2.ZERO
	for foe in d.fauna.mobs:
		if not foe.wake or foe.kind=="boss" or foe.elite:continue
		if foe.p.distance_to(d.actor)<56 and d.fauna._target_visible(foe,foe.p):
			shot=d.actor.direction_to(foe.p)
			break
	var side:=signi(roundi(delta.x)) if absf(delta.x)>10 else 0
	var cut:=Vector2(side,0) if absf(delta.x)>35 else delta.normalized()
	if absf(delta.x)>35 and absf(delta.y)>18 and left%40<15:cut=delta.normalized()
	if delta.y< -18 and d.jet_fuel>.12:d.jet_tap()
	d.advance(DT,side,false,false,cut if shot.is_zero_approx() else Vector2.ZERO,shot)
	return true
