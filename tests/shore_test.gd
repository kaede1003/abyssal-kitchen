extends "res://tests/local_meals_test.gd"
## Mock layouts deliberately interleave deep and shallow sites. Each night
## uses the real menu, stove, receipt, save and letter grant.
const Meals=preload("res://game/core/shore_suppers.gd")

func _route()->void:
	begin()
	Game.s.repaired=3
	Game.s.shop.stove=2
	for key in Game.s.gear:Game.s.gear[key]=4
	var prose:={}
	for i in 24:
		if i>0:check(Game.move_district(i),"Move to district "+str(i))
		var w:Dictionary=Game.s.world
		var letter:Array=Meals.TALES.LETTERS[i]
		check(letter.size()==7 and letter[0].length()<=6 and not prose.has(letter[0]),"One family")
		for line:String in letter:
			check(not line.is_empty() and line.length()<=18,"Printed line fits")
		prose[letter[0]]=true
		w.sites={"layout":[]}
		for n in 32:w.sites.layout.append([n+1,5,5*(31-n),1,0])
		w.hearths={}
		var last:=""
		for j in 4:
			var ask:=Meals.request(Game.s)
			var target:String=ask.dish
			check(ask.left==Meals.COUNTS[j] and ask.targets.size()==8 and last!=target,"Eight distinct targets and a new course")
			last=target
			var n:int=Meals.COUNTS[j]
			var gift:Array=Meals.REWARDS[j]
			for k in n:
				w.hearths["R%03d"%(32-j*8-k)]=4
			check(Meals.request(Game.s).left==n,"Unbanked fires do not count")
			Game.FireArchive.resolve(Game)
			check(Meals.request(Game.s).left==0,"Read rewards only after banking")
			check(not Meals.deliver(Game,{"local_dishes":{target:1}}),"Stale receipt is refused")
			var food:Dictionary=Game.recipes()[target].cost
			land(food)
			check(not Meals.deliver(Game,{"local_dishes":{"bread":2}}),"The wrong course does not pay")
			var prior:=Game.count(gift[0])
			var r:=dinner(target)
			check(r.get("local_dishes",{}).get(target,0)>0,"Requested dinner was actually served")
			check(Game.count(gift[0])==prior+gift[1]+(r.yeast if gift[0]=="yeast" else 0),"Guest gift reconciles")
			check(Meals.chapter(Game.s.world)==j+1 and not Meals.deliver(Game,r),"Once a night")
		var diver:={"hp":65.0,"hp_max":70.0,"oxygen":30.0,"air_max":100.0}
		check(Meals.nourish(diver,w) and diver.hp==70 and diver.oxygen==54,"Local recovery, with cap")
		check(Meals.request(Game.s).is_empty(),"End of chapter")
		if i%6==5:reload()
	check(Game.move_district(0) and Meals.chapter(Game.s.world)==4,"Letters survive revisits")
	for bad in [{"0":5},{"24":1},{"5":"four"},[],{"x":4}]:
		var s:=Game.s.duplicate(true)
		s.world.atlas.letters=bad
		check(not Game.storage._valid(s),"Corrupt letters rejected")
	print("Families ",prose.size()," supper nights ",Game.s.total_days-1," fires ",Game.s.world.atlas.kitchen.count)


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://letters-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	_route()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SHORE SUPPERS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
