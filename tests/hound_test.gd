extends Node
## A natural day-one den. The camera winch starts two tiles from it.
## No fixture damage, synthetic kill awards or replacement collision shapes.
const Dive=preload("res://game/world/expedition.gd")
const Notes=preload("res://game/field/note_records.gd")
const DT:=1.0/60
var d
var dog:Dictionary
var origin:=Vector2.ZERO
var failures:=0
var checks:=0
var shots:=""

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func mount()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	dog={}
	var n:=0
	for m in d.fauna.mobs:
		if m.kind=="hound":
			dog=m
			n+=1
	check(n<=1,"No cloned den on reload")
	for m in d.life.actors:check(m.id!="C108","Cannot harvest a live combatant")

func position_rig()->void:
	var roof:Vector2i=d.tile_at(origin)
	while roof.y>0 and not d.cave.solid(roof.x,roof.y-1):roof.y-=1
	d.rope.setup(d.cave,d.center_of(roof),220,[[origin.x,origin.y]])
	d._braked=false
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	d._reveal(d.tile_at(origin))
	d.fauna.mobs=d.fauna.mobs.filter(func(m):return m.kind=="hound")

func reload_dive()->void:
	d.sync_save()
	var value:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(value),"Mid-attack save accepted")
	Game.s=value
	d.free()
	mount()
	position_rig()

func approach(label:String)->bool:
	for i in 420:
		if dog.state==label:return true
		d.advance(DT)
	print("Last state ",dog.state," pilot ",d.actor," hound ",dog.p," life ",d.hp)
	check(false,"Awaiting "+label)
	return false

func shot(label:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))

func _exercise()->void:
	check(not dog.is_empty(),"Daily corruption den exists")
	if dog.is_empty():return
	var den:Vector2i=d.tile_at(dog.p)
	print("Den ",den," HP ",dog.hp)
	check(den.y>30 and d.cave.width==401,"Deep continuous geography")
	check(not Notes.encountered("C108"),"No preview through unexplored rock")
	for delta in [2,-2,1,-1]:
		var point:Vector2i=den+Vector2i.RIGHT*delta
		if d.cave.solid(point.x,point.y+1) and d.cave.tile(point.x,point.y)=="air" and d.rope.clear(dog.p,d.center_of(point),Vector2(5,5)):
			origin=d.center_of(point)+Vector2.DOWN
			break
	check(origin!=Vector2.ZERO,"Accessible den floor")
	if origin==Vector2.ZERO:return
	position_rig()
	print("Player ",d.actor," local ",origin)
	var index:int=den.y*d.cave.width+d.cave.half_width+den.x
	check(d.sight.visible[index]==1 and d.seen[index]==1,"Den lit on the full-width chart")
	d.sight.visible[index]=0
	d.life._note_visible(d)
	check(not Notes.encountered("C108") and not d.fauna._target_visible(dog,dog.p),"Remembered terrain cannot expose a live hound")
	d.sight.visible[index]=1
	if not approach("mark"):return
	check(Notes.encountered("C108") and not Game.s.book.seen.has("C108"),"Sight unlock does not count as victory")
	check(Notes.build(Game.Records.row("C108")).note.contains("低照"),"Counter appears in the journal")
	check(not d.life.use(d,den),"E cannot harvest an attacking hound")
	await shot("warning")
	var hp:float=d.hp
	if not approach("tunnel"):return
	check(d.fauna._targets(dog,true).is_empty(),"Buried body is not a ranged target")
	if not approach("jaw"):return
	check(d.hp<hp and d.life.arm_lock()>.95,"Bite damages and locks the arm")
	var jam:float=d.life.arm_lock()
	reload_dive()
	check(is_equal_approx(jam,d.life.arm_lock()),"Reload keeps the lock duration")
	var before:int=dog.hp
	for i in 15:d.advance(DT,0,false,false,Vector2.DOWN,d.actor.direction_to(dog.p))
	check(before==dog.hp and d.drill_cell==d.NONE and d.firing<=0,"Bite prevents drilling and firing")
	await shot("lock")
	hp=d.hp
	if not approach("mark"):return
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_L
	d._unhandled_input(key)
	check(dog.lured and d.life.arm_lock()<=0,"Low light projects a false target")
	reload_dive()
	check(dog.lured and dog.state=="mark","Counter persists while winding up")
	for i in 8:d.advance(DT)
	await shot("low-lamp")
	if not approach("stun"):return
	check(dog.exposed>1 and d.life.arm_lock()==0 and hp==d.hp,"False target gives a damage opening")
	before=dog.hp
	var power:int=d.weapon_stats().power
	d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(dog.p))
	check(before-dog.hp==power*2,"Real weapon does double damage")
	for i in 1200:
		if dog.hp<=0 or d.hp<=0:break
		if dog.state=="mark" and not dog.lured:d._unhandled_input(key)
		d.advance(DT,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.RIGHT),true)
	check(dog.hp==0 and d.hp>0,"Normal fire defeats hound")
	check(Game.count("D108",true)==1 and Game.s.book.seen.has("C108"),"Gear and species earned")
	print("Reward ",Game.s.bag)
	await shot("win")
	reload_dive()
	check(dog.is_empty() and Game.count("D108",true)==1,"No second reward across load")
	d._finish(false)
	check(Game.process_sample("C108") and Game.s.book.seen.has("P108"),"Ring craft")
	check(is_equal_approx(d.fauna.Hound.lock_duration(),.42),"Crafted ring shortens the joint lock")

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_game("story")
	Game.go("base")
	Game.s.gear.rope=4
	Game.s.gear.armor=4
	Game.s.gear.pulse=4
	Game.s.protection={"mask":3,"lamp":3,"bit":8}
	Game.s.weapon="pulse"
	Game.s.sidearm="blade"
	Game.give("credits",5)
	Game.start_dive()
	if DisplayServer.get_name()!="headless":shots=OS.get_environment("HOUND_SHOTS")
	mount()
	await _exercise()
	d.free()
	await Sound.shutdown()
	print("HOUND · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
