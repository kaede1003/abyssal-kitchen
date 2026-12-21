extends RefCounted
## No supplied depth target or cut quota. Scan lengths come from the tether.
## Inputs are body status and aggregate *unknown* fractions on the paper map.
## This pilot carries its own memory of attempted fronts across visits.
const STOP:=0
const DOWN:=2
const REEL:=3
var attempted:=PackedInt32Array()
var branch:=0
var direction:=1
var start_x:=0.
var start_depth:=0
var heading:=0
var still:=0
var last:=Vector2.ZERO
var catches:=0
var back:=0
var why:=""


func depart(west:PackedFloat32Array,east:PackedFloat32Array)->void:
	# A tie goes to the deeper edge. Avoid selecting the very same level
	# after an unsuccessful expedition, even if most of it remains dark.
	var best:=-INF
	for i in west.size():
		var score:=maxf(west[i],east[i])+.20*minf(west[i],east[i])
		for previous in attempted:
			score-=.30*maxf(0.,1.-absf(i-previous)/3.)
		if score>=best:
			best=score
			direction=-1 if west[i]>east[i] else 1
			branch=i
	attempted.append(branch)
	branch=branch*10+4
	start_x=0.
	start_depth=0
	heading=0
	still=0
	last=Vector2.ZERO
	catches=0
	back=0
	why=""


func _done(reason:String)->int:
	why=reason
	return STOP


func move(x:float,y:int,slack:float,hp:float,air:float,load_ratio:float,
		left:int,right:int,drilling:bool,hot:bool)->int:
	var p:=Vector2(x,y)
	still+=1
	if p.distance_to(last)>.45 or drilling:
		still=0
		last=p
	if hp<.35:return _done("injury")
	if air<15.:return _done("oxygen")
	if load_ratio>=.97:return _done("cargo")
	if slack<.35:return _done("line")
	if back>0:
		back-=1
		return REEL
	if still>=15 or (hot and hp<.53):
		if catches>=3:return _done("blocked")
		catches+=1
		heading=-heading if heading!=0 else direction
		back=4
		still=0
		start_x=x
		start_depth=y
		return REEL
	if heading==0 and y>=branch:
		heading=direction if absi(left-right)<10 else (-1 if left>right else 1)
		start_x=x
		start_depth=y
	# Where the path loops through a previously opened corridor, take a
	# fresh cut below it. Where gravity drops us, keep surveying forward.
	if heading!=0:
		var ahead:=left if heading<0 else right
		if absf(x-start_x)>12. and ahead<12 and y-start_depth<5:
			branch=y+6
			direction=heading
			heading=0
	if heading!=0:return heading
	return DOWN
