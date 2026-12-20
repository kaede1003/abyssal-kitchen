extends Node2D
## Collision-free motion study. The game input runs test the chapters.
## This fixture checks the joints, frame ranges and saved return paths.
const Den=preload("res://game/world/den_frames.gd")
const Combat=preload("res://game/world/deep_hunt_combat.gd")
const Forge=preload("res://game/world/forge_chapter_dens.gd")
const Owl=preload("res://game/world/wild_crown.gd")
const SkyFrames=preload("res://game/world/sky_frames.gd")
const Crab=preload("res://game/world/reef_king.gd")
const Prawn=preload("res://game/world/intercept_run.gd")
const Siege=preload("res://game/art/side/siege/siege_frames.gd")
const Fixtures=preload("res://tests/side_counters.gd")
var checks:=0
var failed:=0
var frame:=-1
var owl:=Owl.new()
var prawn:=Prawn.new()
var crab:=Crab.new()


class Bay extends Fixtures.Bay:
	var support:=false
	func _free(_p)->bool:return true
	func quake(_n)->void:pass
	func tile_at(at:Vector2)->Vector2i:return Vector2i(at/20.)
	func _trace(at:Vector2,axis:Vector2,_length:float)->Vector2:return at+axis*37.
	func break_support(cell:Vector2i)->bool:return support and cell.x>0


func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	failed+=1
	push_error(label)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	var bay:=Bay.new()
	owl.site={"variant":0}
	prawn.site={"rail":0,"dock":0}
	for side in [-1,1]:
		for phase in ["rush","retreat"]:
			var m:={"p":Vector2(11,0),"facing":side,"hunt_type":0}
			Combat._begin(m,phase,1.)
			var offset:=32 if phase=="rush" else 44
			for i in 36:
				m.p.x=11.+(i+.5)*Den.stride(m)/12.*side*(1 if phase=="rush" else -1)
				check(Den.index(m)==offset+i%12,"Displacement selects hoof phase")
				m.timer*=.99
				check(Den.index(m)==offset+i%12,"No sliding on a blocked step")
		for crown in [0,74]:
			owl.task={"phase":"break" if crown>0 else "sac","crown":crown,"side":side,
				"rise":0,"span":80,"age":1.7,"clock":2.16,"duration":2.16}
			var at:Vector2=owl.hunter()
			owl._begin("lure",2.5)
			check(at.distance_to(owl.hunter())<.01,"Take off from actual perch")
			owl.task.age+=.017
			owl.task.clock=.017
			at=owl.hunter()
			owl._begin("pounce",1.15)
			check(at.distance_to(owl.hunter())<.01,"Rearmed during return")
			for i in 12:
				owl.task.clock=.43*(i+.5)/12.
				var copy:Dictionary=bytes_to_var(var_to_bytes(owl.task))
				check(SkyFrames.owl_frame(copy,true)==i+(58 if crown else 100),"All twelve aerial poses")
		for phase in ["roll","dive"]:
			prawn.task={"phase":phase,"target":-8.,"hp":215,"turn":1,"elapsed":1.3,
				"duration":1.2,"clock":1.2,"assist":false}
			var at:Vector2=prawn.head()
			prawn._launch(bay)
			check(at.distance_to(prawn.head())<.01,"The ascent starts at the old head")
			for i in 12:
				prawn.task.clock=.03*(i+.5)
				var copy:Dictionary=bytes_to_var(var_to_bytes(prawn.task))
				check(Siege.prawn(copy,false)==168+i and Siege.prawn(copy,true)==180+i,"Ascent body and tips")
	var den:=Forge.new()
	for chipped in [false,true]:
		bay.support=chipped
		for mask in 3:
			var m:={"phase":"wind","p":Vector2(60,60),"target":Vector2(50,40),
				"fins":[[88,88],[0,88],[88,0]][mask]}
			den._flash(bay,m,bay)
			check(m.get("hard_stop",false)==chipped,"Only breaking a physical support loads the recoil")
			for i in 12:
				m.timer=m.duration-.57*(i+.5)/12.
				var cel:=SkyFrames.forge_frame(m,true)
				check(cel==144+12*mask+i if chipped else cel<108,"Separate impact for each remaining fin")
	for i in 24:
		crab.task={"phase":"pin","age":1.,"marching":true,"x":19.*(i+.5)/12.}
		check(Siege.crab(crab)==240+i%12,"The tower steps with the planted tripod")
	if DisplayServer.get_name()!="headless":
		position=get_viewport_rect().size*.5
		scale=Vector2.ONE*get_viewport_rect().size.x/246.
		for i in 630:
			frame=i
			if i==360:scale=Vector2.ONE*get_viewport_rect().size.x/310.
			if i==450:scale=Vector2.ONE*get_viewport_rect().size.x/246.
			queue_redraw()
			await RenderingServer.frame_post_draw
	await Sound.shutdown()
	print("SIDE FOOTWORK · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func _draw()->void:
	if frame<0:return
	var slot:=floori(frame/90.)
	var u:=float(frame%90)/90.
	var t:=u*1.5
	var size:=get_viewport_rect().size/scale
	draw_rect(Rect2(-size*.5,size),Color("101a32"))
	var floor_y:=10. if slot==0 else 8.
	if slot in [0,6]:
		draw_rect(Rect2(-size.x*.5,floor_y,size.x,size.y*.5),Color("1c3046"))
		draw_line(Vector2(-125,floor_y),Vector2(125,floor_y),Color("6292a8"),.6)
		for i in 16:
			var x:float=(i-8)*19.
			draw_line(Vector2(x,floor_y),Vector2(x,floor_y+5.),Color("37627c"),.5)
	var m:={"hunt_type":slot,"phase":"rush","timer":1.-u,"duration":1.,"feral":true,
		"facing":1,"variant":0,"age":t,"clock":u,"side":1,"rise":0,"span":80}
	match slot:
		0:
			m.feral=false
			m.hoof_start=-94.
			m.p=Vector2(-94.+minf(178.,t*236.),0)
			if t>178./236.:
				m.phase="retreat"
				m.p.x=84.-(t-178./236.)*105.
				m.hoof_start=84.
			Den.draw(self,m,m.p,Color.WHITE)
		1:
			m.phase="flow"
			m.tide_start=-26.
			m.tide_end=26.
			Den.draw(self,m,Vector2(lerpf(-26.,26.,smoothstep(.06,.91,u)),0),Color.WHITE)
		2:
			m.phase="flutter"
			m.timer=1.-fposmod(t/.72,1.)
			m.bank=1 if u<.5 else -1
			Den.draw(self,m,Vector2(19*cos((t-.72)*1.72),4*sin(t*3.1)),Color.WHITE)
		3:
			m.fins=[88,88]
			m.phase="stagger" if t<.7 else "cross"
			m.hard_stop=t<.7
			m.timer=1.-(t if t<.7 else (t-.7)/.8)
			SkyFrames.paint_forge(self,m,Vector2(lerpf(-50.,50.,smoothstep(.7,1.5,t)),0),1.,Color.WHITE)
		4:
			m.phase="watch"
			m.duration=1.28
			m.clock=t
			m.surface_y=-6.
			m.surface_x=0.
			m.elapsed=t
			m.hp=90
			m.turn=0
			m.left=1
			m.target=-6.
			if t<.81:
				m.phase="dive"
				m.duration=.81
			else:m.clock=t-.81
			prawn.task=m
			Prawn.Art._fight(self,prawn.head()+Vector2.DOWN*47.,prawn,t,Siege.prawn(m,true))
		5:
			m.phase="pounce"
			m.crown=74
			m.aim=80.
			m.clock=t
			m.duration=1.07
			if t>=1.07:
				m.phase="lure"
				m.flight_start=80.
				m.flyback=.43
				m.clock=t-1.07
			owl.task=m
			SkyFrames.paint_owl(self,m,owl.hunter()-Vector2(40.,0),2,Color.WHITE)
		6:
			m.phase="pin"
			m.marching=true
			m.pace=1.
			m.claw=100
			m.x=t*64.
			crab.task=m
			Crab.Art._beast(crab,self,crab.king()-Vector2(48.,0),t)
