extends RefCounted
## Runs from the surface collar. Leaves the return / banking controls to
## the campaign or benchmark. Inputs pass through the normal replay sink.
const Approach=preload("res://tests/blind17/approach.gd")
const Legacy=preload("res://tests/blind17/legacy.gd")
const Observe=preload("res://tests/blind17/observe.gd")
const DT:=1./60.
const LIMIT:=6000
const APPROACH_LIMIT:=7200
var result:=""
var activation:=-1
var trace:=false
var log_frame:=Callable()


static func play(d,goal:int,choice:int=0)->bool:
	return new().run(d,goal,choice)


static func key(d,k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	d._unhandled_input(e)


static func apply(d,a:Dictionary)->void:
	if a.get("use",false):key(d,KEY_E)
	if a.get("jump",false):key(d,KEY_SPACE)
	d.jet_held=a.get("jet",false)
	d.advance(DT,a.get("steer",0),a.get("down",false),a.get("reel",false),
		a.get("mine",Vector2.ZERO),a.get("shot",Vector2.ZERO))
	d.jet_held=false


func _stop(message:String)->bool:
	result=message
	return message=="done"


func run(d,goal:int,choice:=0)->bool:
	if goal not in [107,118,126,181,206,207,208]:return _stop("unsupported")
	var target:=Observe.target_depth(goal)
	if target<=0:return _stop("missing task")
	var modern:bool=Game.s.world.atlas.get("crosscut",false)
	var rail:=goal in [107,118,206,207]
	var approach:=Approach.new()
	var controller
	var rig
	if rail:
		var resource:="res://tests/routes_pilot.gd"
		if not ResourceLoader.exists(resource):return _stop("missing pilot")
		controller=load(resource).new()
	elif modern and goal!=126:
		controller=load("res://tests/terminal_pilot.gd").new(choice==1)
	else:
		controller=Legacy.new()
	if goal>=206:rig=d.saga.parts.get(goal-201)
	elif goal in [107,118]:rig=d.depth_events
	else:rig=d.lifeboat
	if rail and not modern:rig=load("res://tests/routes_legacy.gd").new()
	if rig==null:return _stop("inactive district")
	var observed:=false
	activation=-1
	for tick in LIMIT+APPROACH_LIMIT:
		if d.hp<=0. or d.finished or d.recovering:return _stop("death or recovery")
		if not d.card.is_empty():return _stop("interrupted by "+d.card)
		if d.hp<d.hp_max*.5 and d.repair_wait<=0. and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24. and Game.s.consumables.air>0:d.use_supply("air")
		var panel:={}
		if observed:
			if modern and goal!=126:
				panel=rig.signal_view(d,goal) if goal in [107,118] else rig.signal_view(d)
			elif rail:panel=rig.signal_view(d,goal)
			else:panel=Observe.legacy(d,goal)
		if panel.get("done",false):return _stop("done")
		if activation<0 and not panel.get("phase","").is_empty():activation=tick
		if activation>=0 and panel.is_empty():return _stop("lost signal")
		if activation<0 and tick>=APPROACH_LIMIT:return _stop("approach timeout")
		if activation>=0 and tick-activation>=LIMIT:return _stop("task timeout")
		var o:=Observe.screen(d,goal,choice,target,panel)
		var a:Dictionary=approach.step(o) if activation<0 else controller.step(o)
		if trace and (tick%180==0 or a.get("use",false) or activation==tick):
			print("PILOT ",tick," ",d.actor," HP ",roundi(d.hp)," O2 ",roundi(d.oxygen)," ",o.sign," ",a)
		if a.get("use",false):observed=true
		if log_frame.is_valid():log_frame.call(d,a,activation>=0)
		apply(d,a)
	return _stop("timeout")
