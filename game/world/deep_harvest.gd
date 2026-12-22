extends RefCounted
## Unique cave produce is physical cargo. The plant is only spent when the
## backpack accepts it. A new local day restores the bed, including after death.
const Cast=preload("res://game/art/cast.gd")
const Outfit=preload("res://game/core/outfit.gd")
const IDS:=["pearls","antitoxin","cinder"]
const LIGHT:=[Color("8feafa"),Color("e0fa7d"),Color("ff8b58")]
var beds:Array[Vector2i]=[]
var picked:Dictionary

func setup(d)->void:
	if not Game.s.world.has("continent"):return
	beds=d.cave.mainland.points
	picked=Game.s.world.get("deep_harvest",{})
	Game.s.world.deep_harvest=picked

func available(i:int)->bool:
	return i>=0 and i<beds.size() and picked.get(IDS[i],-1)!=Game.s.day

func tip(tile:Vector2i)->String:
	var i:=beds.find(tile)
	if not available(i):return ""
	if i==1 and Outfit.level(Game.s,"mask")<1:return "毒沼琥珀   需要防毒面具"
	return Game.item_name(IDS[i])+"   攻击或钻击破坏采集"

func hit(d,origin:Vector2,tip_point:Vector2,_ranged:bool)->bool:
	if beds.is_empty():return false
	var any:=false
	for i in beds.size():
		if not available(i) or not d.surveyed(beds[i]):continue
		var p:Vector2=d.center_of(beds[i])
		var touch:=Geometry2D.get_closest_point_to_segment(p,origin,tip_point)
		if p.distance_to(touch)>14.0 or not d.fauna._visible(origin,p):continue
		if i==1 and Outfit.level(Game.s,"mask")<1:
			d.hint("毒孢子   需要防毒面具")
			return true
		var id:String=IDS[i]
		var total:=1 if i==1 else 3
		picked[id]=Game.s.day
		d.view.ring(p,LIGHT[i],18,.32)
		d.view.burst(p,LIGHT[i],12,38)
		Sound.fx("break",clampf((p.x-d.actor.x)/225.0,-1.0,1.0))
		for k in total:
			d.spawn_drop(id,1,p+Vector2((float(k)-float(total-1)*0.5)*5.0,-2.0),LIGHT[i])
		any=true
	return any

func use(d,cell:Vector2i)->bool:
	for i in beds.size():
		if not available(i) or (cell!=d.NONE and cell!=beds[i]):continue
		var p:Vector2=d.center_of(beds[i])
		if p.distance_to(d.actor)>36.0 or not d.surveyed(beds[i]) or not d.fauna._visible(d.actor,p):continue
		if i==1 and Outfit.level(Game.s,"mask")<1:
			d.hint("毒孢子   需要防毒面具")
			return true
		var id:String=IDS[i]
		var qty:=Game.carry(id,1 if i==1 else 3)
		if qty==0:
			d.hint("背包已满")
			return true
		picked[id]=Game.s.day
		d.view.ring(p,LIGHT[i],18,.32)
		d.view.burst(p,LIGHT[i],12,36)
		d.hud.float_text(p+Vector2.UP*15,"%s +%d"%[Game.item_name(id),qty],LIGHT[i])
		Sound.fx("bell")
		return true
	return false

func paint(c:CanvasItem,d,cam:Vector2,t:float)->void:
	for i in beds.size():
		var pos:Vector2=(d.center_of(beds[i])-cam).round()
		if not Rect2(-24,-24,528,318).has_point(pos) or not d.surveyed(beds[i]):continue
		var col:Color=LIGHT[i]
		for side in [-1,1]:
			for j in 4:
				c.draw_rect(Rect2(pos+Vector2(side*(j*2+3)-2,7-j),Vector2(4,3)),col.darkened(.62-j*.065))
		if not available(i):continue
		for radius in [22,15,10]:c.draw_circle(pos,radius,Color(col,.09))
		Cast.item(c,pos,IDS[i],1.32)
		for j in 6:
			var dy:=fposmod(t*10+j*5.3,26)
			var drift:=roundf(10*sin(j*9+t))
			c.draw_rect(Rect2(pos+Vector2(drift,7-floorf(dy)),Vector2(1,2)),Color(col,1-dy/26))
