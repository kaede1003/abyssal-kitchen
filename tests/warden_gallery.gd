extends Node
## Art fixture: hold camera, time and shaft equal for all guardian rigs.
## warden_test.tscn separately plays each fight through to collection.
const Dive = preload("res://game/world/expedition.gd")
const Plate = preload("res://tests/warden_plate.gd")
const DT := 1.0 / 60.0
var d
var shots := ""
var late := true
var hit := false
var counter := false
var opened := false
var plates := false
var beats := false


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	shots = ProjectSettings.globalize_path("user://wardens")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
		if arg == "--idle": late = false
		if arg == "--strike": hit = true
		if arg == "--counter": counter = true
		if arg == "--opened": opened = true
		if arg == "--plates": plates = true
		if arg == "--beats": beats = true
	DirAccess.make_dir_recursive_absolute(shots)
	Game.new_scenario("endless", 43)
	Game.s.gear.rope = 3
	Game.s.clues = 3
	Game.s.warden = "B001"
	Game.s.site_x = -10
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	for i in 1200:
		if d.fauna.boss_active and d.depth>=d.cave.vault.y: break
		d.advance(DT,0,true,false,Vector2.ZERO if d.fauna.boss_active else Vector2.DOWN)
	assert(d.fauna.boss_active)
	for i in 18: d.advance(DT)
	var tile := Plate.SIZE if plates else Vector2i(480, 270)
	var sheet := Image.create(tile.x*4, tile.y*4, false, Image.FORMAT_RGBA8)
	var portrait: Plate
	if plates:
		portrait = Plate.new()
		add_child(portrait)
	for n in range(1,17):
		Game.s.warden = "B%03d" % n
		var f = d.fauna
		f.mobs.erase(f.guardian)
		if n == 14:
			f.wyrm = f.Wyrm.new()
		else:
			f.wyrm = f.Wardens.new(Game.s.warden)
		f.guardian = f.add("boss", d.cave.vault)
		var m: Dictionary = f.guardian
		m.wake = true
		m.hp = roundi(m.total*0.45) if late else m.total
		if counter or opened:
			# Visual samples in the small fixed chamber. Give the actor the
			# same challenge fields as a continental gate, without changing
			# the campaign map, kit, or the normal gallery's health budget.
			m.gate_pool = m.total
			m.merge(f.Endurance.RESET)
			m.ward = 2 if late else 0
		if n == 14 and (plates or counter or opened):
			if opened: m.plates.fill(0)
			m.hp = m.skull_hp + m.plates.reduce(func(a, b): return a+b, 0)
		f.wyrm.pose(d,m,0)
		if opened:
			m.opening = 1.26
			m.state = "idle"
		elif not plates and (late or counter):
			if counter and n == 14:
				f.Borer.start(f, m)
				f.Borer._charge(f, m)
			else: f._prepare(m)
			m.timer = 0.26
			f.wyrm.pose(d,m,0)
			if hit and counter and n == 14:
				m.timer = DT
				f.Borer.tick(f, m, DT)
			elif hit:
				f._strike(m)
				f.wyrm.pose(d,m,DT)
		if plates: portrait.mount(f, n)
		d.view.tick(DT)
		d.hud.tick(0.20)
		await RenderingServer.frame_post_draw
		var img := (portrait.get_texture() if plates else get_viewport().get_texture()).get_image()
		var id: String = Game.s.warden
		if img.save_png(shots.path_join(id+".png")) != OK:
			push_error("Could not save "+id)
		print(id, " ",f.boss_name()," ",m.state)
		img.convert(Image.FORMAT_RGBA8)
		if not plates: img.resize(tile.x,tile.y,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img,Rect2i(Vector2i.ZERO,tile),Vector2i((n-1)%4,(n-1)/4)*tile)
		if plates and beats:
			var triptych:=Image.create(tile.x*3,tile.y,false,Image.FORMAT_RGBA8)
			triptych.blit_rect(img,Rect2i(Vector2i.ZERO,tile),Vector2i.ZERO)
			for beat in [1,2]:
				portrait.beat=beat
				portrait.mount(f,n)
				await RenderingServer.frame_post_draw
				var sample:=portrait.get_texture().get_image()
				sample.convert(Image.FORMAT_RGBA8)
				triptych.blit_rect(sample,Rect2i(Vector2i.ZERO,tile),Vector2i(tile.x*beat,0))
			portrait.beat=0
			triptych.save_png(shots.path_join(id+"-beats.png"))
	sheet.save_png(shots.path_join("all.png"))
	if plates: portrait.free()
	d.free()
	await Sound.shutdown()
	get_tree().quit(0)
