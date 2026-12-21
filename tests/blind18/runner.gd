extends RefCounted
## Approach only. No downstream puzzle timing, loot feedback or scripted rides.
const Controls:=preload("res://tests/blind17/runner.gd")
const Approach:=preload("res://tests/blind17/approach.gd")
const Observe:=preload("res://tests/blind17/observe.gd")
const Navigator:=preload("res://tests/blind18/navigator.gd")


class Direct extends Approach:
	# Same safety and interaction policy, decline every exploratory turn.
	func _opening(_o:Dictionary)->int:
		return 0


static func screen(d,goal:int,target:int)->Dictionary:
	var o:=Observe.screen(d,goal,0,target,{})
	# Archived pre-wind builds have no such instrument.
	var wind=d.get("current")
	o.flow=signi(wind.flow(d)) if wind!=null else 0
	o.riding=bool(wind.riding()) if wind!=null else false
	return o


static func run(d,goal:int,target:int,direct:bool,meter,trace:=false)->String:
	var driver=Direct.new() if direct else Navigator.new()
	for tick in Controls.APPROACH_LIMIT:
		if d.hp<=0. or d.finished or d.recovering:return "death or recovery"
		if not d.card.is_empty():return "interrupted by "+d.card
		if d.hp<d.hp_max*.5 and d.repair_wait<=0. and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24. and Game.s.consumables.air>0:d.use_supply("air")
		var o:=screen(d,goal,target)
		var a:Dictionary=driver.step(o)
		if trace and (tick%120==0 or a.get("use",false)):
			print("INPUT ",tick," ",d.actor," ",o.flow," ",o.riding," ",a)
		if a.get("use",false):
			Controls.key(d,KEY_E)
			# Confirm a real E event on this specific quest. This assertion
			# stops the clock; it is never an input to the driver.
			if goal>=206 and not d.saga.parts[goal-201].task.is_empty():return "arrived"
			if goal==181 and d.lifeboat.phase!=0:return "arrived"
			a.erase("use")
		Controls.apply(d,a)
		meter.sample(d,a,o.riding)
	return "approach timeout"
