extends RefCounted
## The shipped M16 hints describe the two relays relative to the pod.
## Learn each wheel state by hovering at the operator's current position.
## Do not read the task's private star bitset, marker locations or puzzle RNG.
var home:=Vector2.INF
var read:=0
var lit:=0
var press:=-1
var rising:=true
var steps:=0
var sending:=false


func step(o:Dictionary)->Dictionary:
	steps+=1
	if not home.is_finite():home=Vector2(o.x,(o.target+.5)*20.)
	var to_home:=home-Vector2(o.x,o.y)
	if o.goal==126:
		if absf(to_home.y)>20.:return {"reel":to_home.y<0,"down":to_home.y>0}
		return {"shot":Vector2.UP}
	if o.goal==181:
		match o.sign.phase:
			"左二格，上二格":to_home+=Vector2(-40,-40)
			"右二格，上三格":to_home+=Vector2(40,-60)
		var side:=signi(roundi(to_home.x)) if absf(to_home.x)>5. else 0
		var cut:=to_home.normalized()
		var climb:=to_home.y< -10.
		if absf(to_home.x)>30. and absf(to_home.y)<20.:cut=Vector2(side,0)
		var jump:bool=climb and (o.jet<.12 and o.grounded or o.wet and o.vy> -40. and steps%12==0)
		var reel:bool=climb and o.jet<.08 and not o.wet and to_home.y< -56. and not o.grounded
		return {"steer":side,"down":to_home.y>14.,"reel":reel,"mine":cut,
			"jet":climb and not reel and o.jet>0. and o.vy> -100.,"jump":jump,"use":to_home.length()<24.}
	var gear:int=o.sign.gear
	if gear>=0 and press<0:
		read|=1<<gear
		if o.sign.on:lit|=1<<gear
		if read==15:press=_solve()
	if press<0:return {"reel":true}
	if press>0:
		if gear>=0 and (press&(1<<gear)):
			press^=1<<gear
			return {"use":true,"down":true}
		return {"down":true}
	if o.sign.phase=="recorded":sending=true
	if sending:
		return {"use":absf(to_home.y)<14.,"down":to_home.y>0.,"reel":to_home.y< -14.}
	if to_home.y<15.:rising=true
	elif to_home.y>125.:rising=false
	if rising and o.sign.ring and to_home.y>75.:return {"shot":Vector2.DOWN,"reel":true}
	return {"reel":rising,"down":not rising}


func _solve()->int:
	for mask in 16:
		var lights:=lit
		for slot in 4:
			if mask&(1<<slot):lights^=[3,7,14,12][slot]
		if lights==15:return mask
	return -1
