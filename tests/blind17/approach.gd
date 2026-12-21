extends RefCounted
## Only the operator's own instruments, the public shaft/depth on the mission
## card and currently lit, anonymous solid/clear cells reach this policy.
## An opening is interesting because it is walkable, never because of loot.
var origin:float
var visited:={}
var direction:=0
var started:=0.
var junction:=0.
var blocked:=0
var previous_hp:=0.
var counter:=0
var returning:=false
var cooldown:=0
var retry:=0
var initialized:=false


func _opening(o:Dictionary)->int:
	var best:=0
	var length:=1
	for side:int in [o.face,-o.face]:
		var open:=0
		for i in range(1,4):
			if o.solid.get(Vector2i(i*side,0),true):break
			open+=1
		if open>length:
			best=side
			length=open
	return best


func step(o:Dictionary)->Dictionary:
	if not initialized:
		initialized=true
		origin=o.x
		previous_hp=o.hp
	var away:float=o.x-origin
	var remaining:float=(o.target+.5)*20.-o.y
	if o.hp<previous_hp-1.:counter=13
	previous_hp=o.hp
	if cooldown>0:cooldown-=1
	if retry>0:retry-=1
	if direction:
		blocked=blocked+1 if absf(o.vx)<3. else 0
		if blocked>=28 or absf(away)>=160. or o.elapsed-started>2.25 or counter>0 or remaining<150.:
			direction=0
			returning=true
		else:
			return {"steer":direction,"jet":not o.grounded and o.vy>75. and o.jet>.4,
				"mine":Vector2(direction,0) if blocked>=4 else Vector2.ZERO}
	if returning:
		if absf(away)>7. and o.y>=junction-32. and o.elapsed-started<4.:
			return {"reel":true}
		returning=false
		cooldown=60
	if counter>0:
		counter-=1
		# No aim assist, target selection or monster query. Suppress the
		# facing side for one short burst after taking damage.
		if remaining>100.:return {"shot":Vector2(o.face,0)}
	if absf(away)>7.:
		var toward:=-signi(roundi(away))
		return {"steer":toward,"mine":Vector2(toward,0),"jet":o.vy>90. and o.jet>.3}
	if absf(remaining)<13. and not retry and o.solid.get(Vector2i(0,o.target-floori(o.y/20.)),true)==false:
		retry=8
		return {"use":true}
	if remaining< -6.:return {"reel":true}
	var band:=floori(o.depth/20.)
	if not visited.has(band) and not cooldown and o.depth>4 and remaining>230. and o.oxygen>65 and o.hp>o.hp_max*.55:
		direction=_opening(o)
		if direction:
			visited[band]=true
			started=o.elapsed
			junction=o.y
			blocked=0
			return {"steer":direction}
	return {"down":true,"mine":Vector2.DOWN}
