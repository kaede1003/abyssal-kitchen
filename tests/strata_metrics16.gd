extends Node
## Structural survey of generated hall approaches. Search the initial tile grid
## with solid, breakable cells allowed. A route here is not a victory: the body,
## rope bends, falling blocks, fluids, oxygen, enemies and puzzle still matter.
const Cave=preload("res://game/world/caverns.gd")
const Kit=preload("res://game/core/outfit.gd")
const Inlays=preload("res://game/core/inlays.gd")
var csv:FileAccess
var failed:=0
var grids:=0
var halls:=0
var deep:=0
var maps:={}


func _check(ok:bool,why:String)->void:
	if not ok:
		failed+=1
		if failed<12:push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var quick:="--quick" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):csv=FileAccess.open(arg.trim_prefix("--csv="),FileAccess.WRITE)
	if csv:
		csv.store_csv_line(["mode","planet","geology","district","district_seed","width","height","layout",
			"room","task","material","puzzle","keeper","shaft","chest_offset","chest_depth","approach",
			"shaft_cuts","shaft_hazards","path_to_pot","bit_floor","rope_budget","rope_grade"])
	else:
		push_error("Provide --csv=ABSOLUTE_PATH")
		get_tree().quit(1)
		return
	for seed_id in ([42] if quick else [42,27183,382761,29700187]):
		Game.new_game("story",seed_id)
		_profile()
	var seen:={}
	for seed_id in range(400001,410000):
		var size:=Cave.dimensions(seed_id,false)
		if seen.has(size):continue
		seen[size]=seed_id
		Game.new_game("endless",seed_id)
		_profile()
		# Cover every district on an endless planet where all are unlocked.
		if seen.size()==1:
			for i in range(1,2 if quick else 24):
				_check(Game.move_district(i),"Cannot transfer to field "+str(i))
				_profile()
		if seen.size()==(2 if quick else 35):break
	_check(seen.size()==(2 if quick else 35),"Missing a world size")
	csv.close()
	await Sound.shutdown()
	print("STRATA · ",grids," grids · ",maps.size()," distinct layouts · ",halls," halls · ",deep," deep · ",failed," failed")
	get_tree().quit(int(failed>0))


func _profile()->void:
	var s:Dictionary=Game.s
	var c:=Cave.new()
	c.setup(Game.cave_seed(),s.biome,1,s.world,s.warden)
	grids+=1
	var fingerprint:=hash(s.world.sites.layout)
	maps[fingerprint]=true
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(-c.half_width,0,c.width,c.depth)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for i in c.width*c.depth:
		var tile:String=c._grid[i]
		if tile in Cave.PASSABLE:continue
		# Do not tunnel through another coffer, the gate or a puzzle door.
		if tile in ["site_chest","gate"] or tile not in Cave.DRILL_TIME:
			grid.set_point_solid(Vector2i(i%c.width-c.half_width,i/c.width))
	var zones:={}
	var count:=0
	for r in c.sites.rooms:
		if r.micro or r.mode=="district":continue
		var zone:=Inlays.Keepers.zone_of(r.id)
		zones[zone]=true
		halls+=1
		if r.chest.y>=101:
			count+=1
			deep+=1
		_room(c,grid,r,zone,fingerprint)
	_check(count>0,"No deep rooms on "+str(c.seed_id))
	if not s.world.district:_check(zones.size()==16,"Missing inlay on "+str(c.seed_id))
	print("GRID ",grids," · ",c.seed_id," · ",c.width," × ",c.depth," · ",zones.size()," zones · ",count," deep")


func _room(c,grid:AStarGrid2D,r:Dictionary,zone:int,layout:int)->void:
	# Start at the nearest shaft on the entrance side. Approaching a chest
	# from the rear does not cross the nave and cannot earn the inlay.
	var shaft:=0
	for x in c.stops:
		if (r.entry.x-x)*r.dir>=0 and absi(r.entry.x-x)<absi(r.entry.x-shaft):shaft=x
	var offset:int=r.chest.x-shaft
	var y:int=r.chest.y
	var front:=0
	var hazards:=0
	for yy in y+1:
		if c.solid(shaft,yy):front+=1
		if c.tile(shaft,yy) in ["swamp","lava"]:hazards+=1
	var path:=grid.get_id_path(Vector2i(shaft,0),r.entry)
	var label:String=str(c.seed_id)+" "+r.id
	_check(not path.is_empty(),"No grid route to "+label)
	_check(absi(offset)>=12,"Chest on approach shaft "+label)
	var cap:=y+1
	for p in path:cap=maxi(cap,p.y+1)
	var bit:=0
	while bit<Kit.LIMIT.size() and Kit.LIMIT[bit]<cap:bit+=1
	# Estimate to local u=11 (inside the two-cell interaction radius).
	# Account for the first cell below the surface and the length of the hall.
	var span:=path.size()+11
	var grade:=1
	while grade<=4 and Game.rope_range(grade)<span:grade+=1
	_check(grade<=4 and bit<Kit.LIMIT.size(),"Exceeds equipment budget on "+label)
	var s:Dictionary=Game.s
	csv.store_csv_line(PackedStringArray([s.mode,s.seed_id,s.world.continent.relief,s.world.district,c.seed_id,
		c.width,c.depth,layout,r.id,Inlays.TASK[zone],Inlays.NAMES[zone],r.mode,Inlays.Keepers.NAMES[zone],
		shaft,offset,y,absi(r.entry.x-shaft),front,hazards,path.size()-1,bit,span,grade]))
