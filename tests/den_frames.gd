extends Node
## The visual clock is a function of the playable den state. Verify every
## cel, including the quiet recovery frames, after a save-style round trip.
const Frames=preload("res://game/world/den_frames.gd")
const SPEEDS:=[236.,194.,194.]
const DURATIONS:=[
	{"notice":.58,"wind":.64,"rush":1.55,"retreat":.73,"recoil":.71,"dazed":1.65,"death":.72},
	{"notice":.58,"ebb":1.04,"flow":1.71,"lull":.62,"death":.72},
	{"notice":.58,"cast":1.07,"flutter":.72,"exposed":.59,"death":.72}]
var checks:=0
var errors:=0


func check(ok:bool,detail:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error("DEN "+detail)


func _pose(m:Dictionary,phase:String,u:float)->int:
	m.phase=phase
	m.duration=DURATIONS[m.hunt_type][phase]
	m.timer=m.duration*(1.-u)
	if phase=="rush":
		var stride:float=48./(SPEEDS[m.variant]*(1.19 if m.feral else 1.))
		m.timer=m.duration-stride*u
	return Frames.index(m,u if phase=="death" else -1.)


func _sample(kind:int)->void:
	var sheet:=Frames.page(kind)
	check(sheet!=null,"Load "+Frames.PAGES[kind])
	if sheet==null:return
	check(Vector2i(sheet.get_size())==Frames.CELL*Vector2i(12,20 if kind==2 else 16),"Incorrect page dimensions")
	# The dummy renderer only has a texture stub. Exercise the same frame
	# rectangles against the source PNG in headless CI.
	var image:Image
	if DisplayServer.get_name()=="headless" and FileAccess.file_exists(Frames.PAGES[kind]):
		image=Image.new()
		var result:=image.load_png_from_buffer(FileAccess.get_file_as_bytes(Frames.PAGES[kind]))
		check(result==OK,"Decode "+Frames.PAGES[kind])
		if result!=OK:return
	else:
		image=sheet.get_image()
	if image==null:
		check(false,"Read texture data "+Frames.PAGES[kind])
		return
	var sampled:={}
	var hashes:={}
	var sizes:={}
	var margin:=999
	var m:={"hunt_type":kind,"facing":-1,"variant":0,"feral":false}
	for feral in [false,true]:
		m.feral=feral
		var offset:int=Frames.BANK if feral else 0
		for phase:String in DURATIONS[kind]:
			var segment:Vector2i=Frames.CLIPS[kind][phase]
			for j in segment.y:
				var u:float=(j+.5)/segment.y
				var n:=_pose(m,phase,u)
				var label:="%d %s[%d]"%[kind,phase,n]
				check(n==offset+segment.x+j,label+" wrong frame")
				var copy:Dictionary=bytes_to_var(var_to_bytes(m))
				copy.facing=1
				check(Frames.index(copy,u if phase=="death" else -1.)==n,label+" changed when restored / mirrored")
				if sampled.has(n):check(false,label+" double assignment")
				sampled[n]=true
				var rect:=Frames.region(n)
				var cel:=image.get_region(rect)
				var used:=cel.get_used_rect()
				sizes[n]=used.size
				var edge:=Frames.CELL-used.end
				margin=mini(margin,mini(mini(edge.x,edge.y),mini(used.position.x,used.position.y)))
				check(used.size.x>59 and used.size.y>50,label+" empty silhouette")
				hashes[hash(cel.get_data())]=true
		if kind==0:
			for v in 3:
				m.variant=v
				for j in 3:
					check(_pose(m,"rush",j+.53)==offset+38,"Distance driven gallop %d"%v)
		elif kind==1:
			check(sizes[36+offset].x>sizes[26+offset].x+35,"The umbrella must open at the first tide hit")
		elif kind==2:
			check(sizes[38+offset].x>sizes[31+offset].x+55,"The clock wings must snap open at beam release")
			m.bank=-1
			for j in 24:
				var n:=_pose(m,"flutter",(j+.5)/24.)
				check(n==(216 if feral else 192)+j,"Left turn keeps clock colours")
				var cel:=image.get_region(Frames.region(n))
				var used:=cel.get_used_rect()
				var edge:=Frames.CELL-used.end
				margin=mini(margin,mini(mini(edge.x,edge.y),mini(used.position.x,used.position.y)))
				hashes[hash(cel.get_data())]=true
				sampled[n]=true
			m.erase("bank")
	if kind==0:check(sizes[32].y<sizes[18].y-12,"Lower the horns after scraping the ground")
	check(margin>=3,"Cell-edge bleed or clipping")
	var count:=240 if kind==2 else 192
	check(sampled.size()==count,"Unreachable frame")
	check(hashes.size()==count,"Repeated artwork")
	print("Den ",kind," unique cels ",hashes.size()," / ",sampled.size(),", minimum gutter ",margin)


func _ready()->void:
	Game.test_mode=true
	for i in 3:_sample(i)
	await Sound.shutdown()
	print("DEN FRAMES · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
