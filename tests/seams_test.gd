extends SceneTree
## Cardinal components are the actual mineable deposits. This test deliberately
## does not infer adjacency from colours or from the separate in-game atlas.
const Cave=preload("res://game/world/caverns.gd")
const Beds=preload("res://game/world/seams.gd")
const MAIN:=["stone","ore","crystal"]
const WIDTH:=Cave.WIDTH
var failures:=0
var checks:=0
var deposits:=0
var particles:=0
var massive:=0
var faceted:=0
var thick:=0
var isolated:=0
var variety:Dictionary={}


func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<10:push_error(message)


func inspect_ores(cave)->void:
	var grid:PackedStringArray=cave._grid
	var visited:=PackedByteArray()
	visited.resize(grid.size())
	var found:Dictionary={}
	for i in grid.size():
		var kind:String=grid[i]
		if visited[i] or kind not in Beds.MATERIALS:continue
		found[kind]=true
		var group:Array[int]=[i]
		visited[i]=1
		var low:=Vector2i(i%WIDTH,i/WIDTH)
		var high:=low
		var square:=false
		var step:=0
		while step<group.size():
			var p:=group[step]
			step+=1
			var q:=Vector2i(p%WIDTH,p/WIDTH)
			low=low.min(q)
			high=high.max(q)
			if grid[p+1]==kind and grid[p+WIDTH]==kind and grid[p+WIDTH+1]==kind:
				square=true
			for j:int in [p-1,p+1,p-WIDTH,p+WIDTH]:
				if not visited[j] and grid[j]==kind:
					visited[j]=1
					group.append(j)
		deposits+=1
		if group.size()==1:
			isolated+=1
			check(false,"Isolated %s on %d at %d,%d"%[kind,cave.seed_id,i%WIDTH-Cave.HALF_WIDTH,i/WIDTH])
		if kind not in MAIN:continue
		particles+=group.size()
		if group.size()>=3:massive+=group.size()
		if high.x>low.x and high.y>low.y:faceted+=group.size()
		if square:thick+=group.size()
		variety[Vector3i(high.x-low.x,high.y-low.y,group.size())]=true
	check(found.size()==8,"All deposit families present on %d"%cave.seed_id)
	# The only passage in zone 14 bypasses the sealed arena. Verify that
	# its three mineral samples all have a neighbour for actual drilling.
	for k in range(3):
		for j in range(3):
			var x:int=cave.gate.x+signi(cave.gate.x)*([-7,-3,6][k]+j)
			check(cave.tile(x,55)==["ore","stone","crystal"][k] and cave.tile(x,54)=="air","Maintenance ledge %d"%k)


func _initialize()->void:
	var count:=256 if "--stress" in OS.get_cmdline_user_args() else 40
	for k in count:
		var cave:=Cave.new()
		var s:Dictionary={}
		var n:int=[42,43,44,117,458716273,2764920162][k] if k<6 else hash(Vector2i(k,2166))
		cave.setup(n,k%3,1,s)
		check(s.geology==2,"Fresh planets must use clustered deposits")
		inspect_ores(cave)
		if k<6:
			var tally:=0
			for x in range(-3,0):
				for y in [1,2]:
					if cave.tile(x,y)=="ore":tally+=1
			check(tally>=5,"The starting copper pocket should be two cells thick")
			cave.dig(-1,1)
			cave.sync_save()
			var recorded:=hash(cave._grid)
			cave.setup(n,k%3,1,JSON.parse_string(JSON.stringify(s)))
			check(recorded==hash(cave._grid) and cave.tile(-1,1)=="air","Save a nicked copper bed")
			cave.setup(n,k%3,1,{"tunnels":{}})
			check(cave._world.geology==1,"Existing tunnels keep the original profile")
	check(isolated==0 and deposits>90*count,"Non-trivial complete beds")
	check(massive*100>=particles*95,"Mineral continuity")
	check(faceted*100>=particles*76,"Avoid single-file resource bands")
	check(thick*100>=particles*56,"Area of two-by-two or thicker deposits")
	check(variety.size()>90,"Deposit shapes should vary across climates and seeds")
	print("ORE BEDS · ",count," planets, ",deposits," beds, ",isolated," singletons, ",variety.size()," profiles")
	print("Mineral tiles: ",particles," | 3+ cells ",massive," | two axes ",faceted," | solid 2×2 ",thick)
	print("SEAMS · %d checks | %d failed"%[checks,failures])
	quit(1 if failures else 0)
