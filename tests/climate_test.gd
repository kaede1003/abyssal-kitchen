extends Node
## Exercise real surface and dinner rendering at every climate index.
## godot --audio-driver Dummy --resolution 1440x810 res://tests/climate_test.tscn
## Add -- --shots=/absolute/path to retain individual comparison frames.
const Surface=preload("res://game/art/surface.gd")
const Climate=preload("res://game/art/climate.gd")
const Dinner=preload("res://game/food/dining_room.gd")
const Shift=preload("res://game/food/shift.gd")
var shots: String
var errors:=0
var checks:=0
var signatures:Dictionary={}
var sheet:=Image.create(1280,1440,false,Image.FORMAT_RGBA8)
var dinner_sheet:=Image.create(1280,1440,false,Image.FORMAT_RGBA8)


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1


func frame(subject:CanvasItem,name:String) -> Image:
	subject.queue_redraw()
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	check(not img.is_empty() and img.get_size().x >= 960,"Viewport "+name)
	if not shots.is_empty():
		check(img.save_png(shots.path_join(name+".png"))==OK,"Written "+name)
	return img


func add_to_sheet(img:Image,index:int,dinner:bool) -> void:
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640,360,Image.INTERPOLATE_BILINEAR)
	var page:=dinner_sheet if dinner else sheet
	page.blit_rect(img,Rect2i(0,0,640,360),Vector2i(index%2*640,index/2*360))


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Climate._load()
	check(Climate._sheets.size()==4,"Two sky atlases, one foreground and one FX sheet")
	for j in 4:
		check(Climate._sheets[j].get_size()==[Vector2(1672,941),Vector2(1672,941),Vector2(672,768),Vector2(768,512)][j],"Layer dimensions")
	var capture:=DisplayServer.get_name()!="headless"
	for i in range(8):
		Game.new_scenario("story",42)
		Game.go("base")
		Game.settings.motion=true
		Game.s.hull=[0,2,3,4,1,4,0,2][i]
		Game.s.climate=i
		Game.s.shop.hangar=2
		Game.s.protected_sky=false
		var surf:=Surface.new()
		add_child(surf)
		surf.set_process(false)
		surf.t=1.5
		check(Climate.kind(surf)==i,"Active climate "+str(i))
		if capture:
			var off:Image=await frame(surf,"W0%d-off"%(i+1))
			Game.s.protected_sky=true
			var img:Image=await frame(surf,"W0%d-day"%(i+1))
			var digest:=hash(img.get_data())
			check(not signatures.has(digest),"Distinct terrain "+str(i))
			signatures[digest]=true
			check((digest!=hash(off.get_data()))==(i!=0),"Weather protector "+str(i))
			surf.t=2.74
			var later:Image=await frame(surf,"W0%d-later"%(i+1))
			check(hash(later.get_data())!=digest,"Live particles "+str(i))
			add_to_sheet(img,i,false)
		surf.free()
		Game.s.protected_sky=true
		check(Game.start_dinner(),"Available evening "+str(i))
		var sh:=Shift.new()
		sh.select(sh.best_dish())
		sh.begin()
		for j in range(24):
			sh.choose()
			sh.advance(.25)
		var room:=Dinner.new(sh)
		add_child(room)
		room.t=1.5
		check(Climate.kind(room)==i,"Dinner keeps the same planetary sky")
		if capture:
			var feast:Image=await frame(room,"W0%d-dinner"%(i+1))
			add_to_sheet(feast,i,true)
		room.free()
		print("W0",i+1," hull ",Game.s.hull)
	if not shots.is_empty() and capture:
		check(sheet.save_png(shots.path_join("day.png"))==OK,"Daylight contact sheet")
		check(dinner_sheet.save_png(shots.path_join("dinner.png"))==OK,"Dinner contact sheet")
	await Sound.shutdown()
	print("CLIMATE · ",checks," checks | ",errors," failed, rendered ",capture)
	get_tree().quit(1 if errors else 0)
