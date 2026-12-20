extends "res://tests/arsenal_test.gd"
## Use the arsenal's controlled gallery and real hitscan. The triggers are
## placed in front of, behind or between crabs; never pass fabricated hits.
const Saga=preload("res://game/world/chapters.gd")


func _station(index:int):
	d.fauna.mobs.clear()
	d.saga.parts.clear()
	d.climbing=index==7
	var rig=Saga.Scripts[index].new()
	d.saga.parts[index]=rig
	rig.site=Saga.manifest(Game.s)[index]
	match index:
		3: # Charged beetle, 80 px to the east.
			rig.anchor=d.actor+Vector2.DOWN*80
			rig.task={"stage":3,"phase":0,"rise":4,"span":4}
		6: # The near lamp lies 60 px to the east.
			rig.anchor=d.actor+Vector2.RIGHT*80
			rig.task={"stage":0,"returning":false}
		7: # Message tube, 80 px below the charge ring.
			rig.anchor=d.actor+Vector2.DOWN*80
			rig.task={"stars":15,"packet":-1}
	return rig


func _lit(rig)->bool:
	match rig.site.index:
		3:return rig.task.phase==1
		6:return rig.task.stage==1
		_:return rig.task.packet==0


func _probe(index:int)->void:
	var aim:=Vector2.DOWN if index==7 else Vector2.RIGHT
	var site=_station(index)
	_shot_at("pulse",aim)
	check(_lit(site),"Unobstructed shot activates "+site.site.title)
	site=_station(index)
	var shield:=_enemy(aim*31)
	_shot_at("pulse",aim)
	check(shield.hp==991 and not _lit(site),"Stopped pulse cannot operate "+site.site.title)
	shield.hp=1
	_shot_at("pulse",aim)
	check(shield.hp<=0 and not _lit(site),"A fatal hit still stops that pulse")
	_shot_at("pulse",aim)
	check(_lit(site),"Only the following shot can reach "+site.site.title)
	site=_station(index)
	shield=_enemy(aim*40)
	_shot_at("lance",aim)
	check(shield.hp==973 and _lit(site),"Contact before the penetration limit")
	site=_station(index)
	for distance in [16.,34.,54.]:_enemy(aim*distance)
	_shot_at("lance",aim)
	check(not _lit(site),"The third target stops the lance")
	site=_station(index)
	shield=_enemy(aim*105)
	_shot_at("pulse",aim)
	check(shield.hp==991 and _lit(site),"A later contact does not block an earlier switch")


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Sound.set_levels(0,0,0)
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	_fixture()
	for y in range(7,14):d.cave._put(0,y,"air")
	for index in [3,6,7]:_probe(index)
	var site=_station(3)
	var shield:=_enemy(Vector2(52,0))
	_shot_at("scatter")
	check(shield.hp<1000 and not _lit(site),"Wide side pellets cannot bypass a blocked centre")
	site=_station(3)
	_enemy(Vector2(51,0))
	var linked:=_enemy(Vector2(100,0))
	_shot_at("arc")
	check(linked.hp<1000 and not _lit(site),"Chain lightning is not a direct shot")
	d.free()
	await Sound.shutdown()
	print("CHAPTER RAYS · %d checks | %d failed"%[done,errors])
	get_tree().quit(int(errors>0))
