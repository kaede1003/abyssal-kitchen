extends RefCounted
## Terminal controls share no references to the game, world, chapter or
## rescue pod. Read only the panel painted by the active equipment.
var meal:bool
var start_x:float
var started:=false
var return_height:=0.
var return_ticks:=0
var winch_ticks:=0


func _init(dinner:=false)->void:
	meal=dinner


static func plan(lamps:int)->int:
	# Toggle the bracketed lamp and both of its neighbours. Every
	# combination of four lights has exactly one parity solution.
	for turns in 16:
		var state:=lamps
		for k in 4:
			if turns&(1<<k):state^=(7<<k)>>1 & 15
		if state==15:return turns
	return -1


func step(o:Dictionary)->Dictionary:
	var v:Dictionary=o.sign
	if v.is_empty() or v.done:return {"done":true}
	var dir:Vector2i=v.compass
	if not started:
		started=true
		start_x=o.x
	if return_ticks:
		return_ticks-=1
		# Take up the cable after closing a wing. If the rope cuts
		# across an open pocket, let go and swim back to the deck.
		if absf(o.x-start_x)>6. and (o.x-start_x)*dir.x<0 and o.y>return_height-22.:
			return {"reel":true}
		return_ticks=0
	if v.use:
		if v.phase!="wheel" or (v.gear>=0 and plan(v.stars)&(1<<v.gear)):
			if v.phase=="relay" or v.gear in [0,3]:
				return_ticks=240
				return_height=o.y
			return {"use":true}
	if v.phase=="relay" and v.aim.x:return {"steer":v.aim.x}
	if v.phase=="stir" and v.aim!=Vector2i.ZERO:return {"mine":Vector2(v.aim)}
	# For dinner, use a vertical burst above the transmission ring.
	# Reeling here can draw the body off-centre around a cable bend.
	# Descend through the ring and look for the stove's stir signal.
	if meal and v.phase=="line" and absf(o.x-start_x)<8.:
		if v.aim.y and not winch_ticks:winch_ticks=1
		if winch_ticks:
			winch_ticks+=1
			if winch_ticks>96:winch_ticks=0
			if winch_ticks in range(1,40):
				return {"jet":true} if o.jet>.01 else {"reel":true}
			return {"down":true}
		if dir.y<=0:return {"jet":true} if o.jet>.01 else {"reel":true}
		return {"down":true}
	# Follow the marked wire and drill along it. We do not aim at
	# off-screen objects, inspect the level seed or ask for coordinates.
	if dir.x:
		# Swamp and deep water float the diver off a horizontal
		# walkway. Trim with S before the cable is a full tile below.
		if dir.y>0:
			return {"steer":dir.x,"down":o.wet or o.grounded,"mine":Vector2.DOWN if o.grounded else Vector2(dir.x,0)}
		if dir.y<0 and o.vy>=0 and o.jet>.1:return {"jet":true}
		return {"steer":dir.x,"mine":Vector2(dir.x,0)}
	if v.phase=="line":
		if v.aim.y:return {"reel":true,"shot":Vector2.DOWN}
		return {"reel":true} if dir.y<=0 else {"down":true}
	if dir.y<0:return {"reel":true}
	if dir.y>0:return {"down":true,"mine":Vector2.DOWN if o.grounded else Vector2.ZERO}
	return {}
