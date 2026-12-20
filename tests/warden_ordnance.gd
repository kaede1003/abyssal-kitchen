extends "res://tests/warden_patterns.gd"
## Contacts on both sides of zero, starting flush with a ceiling,
## restored in flight and fast-forwarded through several tile boundaries.
const Trace=preload("res://game/world/warden_ordnance.gd")
const Flora=preload("res://game/world/dive_flora.gd")
const Sites=preload("res://game/field/sites.gd")
const View=preload("res://game/world/dive_view.gd")

class Quarry extends Arena:
	var flora:=Flora.new()
	var sites:=Sites.new()
	var caches:Array=[]
	var faces:Array=[]
	func ordnance(at:Vector2,normal:Vector2,hue:Color,kind:String,brace:bool)->void:
		faces.append([at,normal,hue,kind,brace])


func _contacts(side:int)->void:
	key="surface "+str(side)
	var d:=Quarry.new()
	d.vault.x=10*side
	d.gate.x=d.vault.x
	var a:=Vector2(70*side,970)
	var b:=Vector2(330*side,970)
	var cell:=d.tile_at(Vector2(230*side,970))
	d.shell[cell]=true
	var hit:=Trace.trace(d,a,b,5.)
	check(hit.at==Vector2(220*side,970) and hit.center.x==215*side,"Sweep hits actual face before centre enters")
	check(hit.normal==Vector2(-side,0),"Normal points into passage")
	check(Trace.trace(d,a-Vector2.DOWN*16,b-Vector2.DOWN*16,5.).is_empty(),"No inflated corner")
	check(Trace.trace(d,Vector2(230*side,957),Vector2(230*side,913),5.).is_empty(),"Free release from ceiling")
	var corner:=Trace.trace(d,a-Vector2.DOWN*13,b-Vector2.DOWN*13,5.)
	check(corner.at.is_equal_approx(Vector2(220*side,960)) and is_equal_approx(corner.center.x,216.*side),"Round edge contact")
	var box:=d.tile_at(Vector2(170*side,970))
	d.caches=[{"kind":"lost","x":box.x,"y":box.y,"items":{"core":1}}]
	hit=Trace.trace(d,a,b,5.)
	check(hit.kind=="bronze" and hit.at.x==162*side,"Cache occludes rock but remains collectible")
	check(d.caches[0].items.core==1,"No involuntary pickups")
	d.caches.clear()
	d.sites.pieces[box]={"kind":"chest","which":0,"p":box,"tile":"","role":""}
	d.sites.rooms.append({"state":{"looted":false,"open":false}})
	check(Trace.trace(d,a,b,5.).kind=="wood","Intact chest")
	d.sites.rooms[0].state.looted=true
	check(Trace.trace(d,a,b,5.).kind=="stone","Looted chest cannot stop a hit")
	var stem:=Flora.Plant.new()
	stem.cell=box
	stem.height=17.
	stem.radius=7.
	stem.root=d.center_of(box)+Vector2.DOWN*10.
	d.flora._occupied[box]=stem
	hit=Trace.trace(d,a,b,5.)
	check(hit.kind=="leaf","Surface growth")
	Game.settings.motion=false
	Trace.shake(d,hit,a.direction_to(b))
	check(d.flora._stirred.is_empty(),"Reduced motion")
	Game.settings.motion=true
	Trace.shake(d,hit,a.direction_to(b))
	check(not stem.broken and d.flora._stirred==[stem],"Bends but does not loot plant")
	stem.broken=true
	check(Trace.trace(d,a,b,5.).kind=="stone","Removed stem")
	d.finish()


func _cast(mode:int)->void:
	key="flight "+str(mode)
	var d:=Quarry.new()
	d.actor=Vector2(282,970)
	var f=Fauna.new()
	f.dive=d
	var b=Warden.new("B006")
	f.wyrm=b
	var m:Dictionary=f.add("boss",d.vault)
	f.guardian=m
	m.lanes=[]
	m.state="strike"
	m.grazed=false
	m.fired=0
	m.brace=mode==3
	m.window=.36
	b._cap(m,Vector2(85,970),Vector2(327,970),9.,0.,"shell")
	m.timer=m.window
	b.resolve(f,m)
	check(m.fired==1 and m.lanes[0].airborne and d.impacts==0,"Release is not an early hit")
	m.timer=.27
	b.resolve(f,m)
	check(d.faces.is_empty() and d.impacts==0,"No future contacts")
	m.lanes=Game.storage._as_ints(JSON.parse_string(JSON.stringify(m.lanes,"",false,true)))
	if mode==1:d.shell[Vector2i(11,48)]=true
	if mode==2:d.caches=[{"kind":"lost","x":11,"y":48}]
	m.timer=0.
	b.resolve(f,m)
	check(d.faces.size()==1 and not m.lanes[0].has("airborne"),"One terminal burst after frame skip")
	check(d.impacts==(1 if mode==0 else 0),"Cover and guard")
	check(d.faces[0][3]==["air","stone","bronze","air"][mode],"Correct material")
	b.resolve(f,m)
	check(d.faces.size()==1,"No double impact on reload")
	d.finish()


func _budget()->void:
	key="effects"
	var v=View.new()
	Game.settings.motion=false
	for j in 48:v.ordnance(Vector2(10+j*7,66),Vector2.UP,Color.WHITE,"crystal",false)
	check(v._effects.size()==16 and v._impulse==Vector2.ZERO,"Bounded fragment and motion budget")
	v._effects.clear()
	Game.settings.motion=true
	v.ordnance(Vector2(150,60),Vector2.LEFT,Color.WHITE,"stone",false)
	var kick:Vector2=v._impulse
	v.ordnance(Vector2(154,62),Vector2.LEFT,Color.WHITE,"stone",false)
	check(kick!=Vector2.ZERO and kick==v._impulse and v._effects.size()==1,"Merged simultaneous hits")
	v.free()


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Sound.set_levels(0,0,0)
	for side in [-1,1]:_contacts(side)
	for mode in 4:_cast(mode)
	_budget()
	await Sound.shutdown()
	print("WARDEN ORDNANCE · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
