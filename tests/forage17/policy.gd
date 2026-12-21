extends RefCounted
## Mineral-blind foraging. The *only* inputs are scalar observations from
## runner.gd. No world reference, map identifier, item names, targets, RNG
## stream, quest markers or actor other than the diver enters this file.
const DOWN:=2
const REEL:=3
const STOP:=0
const TICKS:=6
var stop:=""
var tick:=0
var goal:=0
var direct:=false
var station:=0
var heading:=0
var sweep_x:=0.
var reach:=0
var marked:=Vector2.ZERO
var still:=0
var turns:=0
var trapped:=0
var last_load:=0
var rich:=0
var span:=0
var back:=0
var preference:=1
var tight:=false
var floor_y:=0
var ceiling_y:=0
var probe:=0


func _init(depth:int,vertical:bool,minimum:int,rope:float)->void:
	goal=depth
	direct=vertical
	span=minimum
	# Allocate enough slack to reach the requested layer. If the line is
	# long enough, take a side cut in each of the preceding pressure bands.
	var branches:=clampi(floori((rope-goal)/12.),1,4)
	station=goal if span>0 else maxi(6,(goal/20-branches)*20+3)
	# At the 52 m reel limit, reaching the drill cap first can leave only
	# the minimum lateral offset with no room to cut, especially in open air.
	tight=span>0 and goal+span+4>=rope
	floor_y=(goal/20+1)*20
	ceiling_y=maxi(6,goal/20*20+1)
	if tight:station=maxi(5,goal-6)
	elif span>0 and goal>=40:station=ceiling_y


func _stop(why:String)->int:
	stop=why
	return STOP


func _start(x:float,slack:float,left:int,right:int,length:int)->void:
	sweep_x=x
	if absi(left-right)<4 and absf(x)>3.:
		heading=signi(roundi(x))
	elif left==right:
		heading=preference
	else:
		heading=1 if right>left else -1
	preference=-heading
	reach=mini(length,maxi(3,floori(slack-1.)))
	still=0
	rich=0


func decide(x:float,y:int,slack:float,hp:float,air:float,fullness:float,load_count:int,
		met:bool,left:int,right:int,danger:bool,busy:bool)->int:
	# One button decision per tenth of a second. A deposit can only affect
	# behaviour through a pickup, never through its appearance or coordinates.
	tick+=TICKS
	still+=TICKS
	if marked.distance_to(Vector2(x,y))>.45:
		marked=Vector2(x,y)
		still=0
	if load_count>last_load:
		rich=30
		last_load=load_count
	rich=maxi(0,rich-1)
	if met:return _stop("supplied")
	if hp<.34:return _stop("injury")
	if air<15.:return _stop("oxygen")
	if fullness>=.98:return _stop("cargo")
	if tick>=60*180:return _stop("deadline")
	if busy:still=0
	if span>0 and y>floor_y and back==0:
		# A through-cavern can open below the feet during the cut.
		# Recover with the winch rather than writing the layer off.
		if turns>=3:return _stop("missed")
		turns+=1
		back=8
	if span>0 and back>0:
		back-=1
		return REEL
	if tight and y>=station and not direct:
		if heading==0:
			heading=-1 if left>right else 1
		if y>=goal and absf(x)>=span-.45:
			probe+=1
			if probe>20:return _stop("line")
			return heading
		if still>15*6 and y<goal and still<20*6:return DOWN
		if still>=20*6 or slack<.1:return _stop("blocked")
		if absf(x)>=span+.45 and y<goal:return DOWN
		return heading
	if span>0 and heading!=0 and absf(x)>=span-.45 and y>=ceiling_y:
		probe+=1
		if probe>80:return _stop("blocked")
		if probe%16<7:return heading
	else:
		probe=0
	if direct:
		if y>=goal:return _stop("depth")
		if still>=90:return _stop("blocked")
		if slack<.25:return _stop("line")
		return DOWN
	if back>0:
		back-=1
		return REEL
	# Allow the bit to finish cutting dense rock before giving up.
	var stuck:=still>=90
	if slack<.30 or (danger and hp<.56) or stuck:
		trapped+=1
		if trapped>4:return _stop("blocked")
		if heading==0 and slack>=5.:
			_start(x,slack,left,right,6)
			return heading
		if heading==0 or turns>=4:return _stop("line" if slack<.3 else "blocked")
		var turn:=-heading
		_start(x,slack,left,right,30)
		heading=turn
		turns+=1
		back=4
		return REEL
	if heading!=0:
		var along:=(x-sweep_x)*heading
		var extra:=3 if rich>0 else 0
		if along<reach+extra:
			return heading
		heading=0
		if station>goal:return _stop("surveyed")
	# Bias the first cut toward both unseen rock and sufficient tether.
	# Before the target depth, keep the unused rope needed to get there.
	if y>=station:
		var final_cut:=span>0 or station>=goal or y>=goal
		if final_cut:
			station=goal+1
		else:
			station=mini(goal,(y/20+1)*20+3)
		var spare:=slack-maxi(0,goal-y)
		if spare>=4.:
			var distance:=clampi(floori(spare/(1+(goal-station)/20.)),8,20)
			_start(x,spare,left,right,36 if final_cut else distance)
			return heading
		if final_cut:return _stop("line")
	return DOWN
