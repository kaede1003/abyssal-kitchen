extends "res://tests/local_meals_test.gd"
## Fixed service inputs at 60 Hz. Frames measure operator time, not test
## runtime. Every queue, ingredient, missed deadline and payment is real.
## --csv=/absolute/path.csv adds UTF-8 export. No player input is captured.
const MENUS:=[
	["初期",1,"soup",0,0,0,10,{"cap":4}],
	["中期",7,"rice",1,1,0,45,{"cap":3,"eel":3,"pearls":1}],
	["后期",15,"feast",2,1,0,90,{"meat":3,"eel":2,"spice":2,"cinder":1}],
	["后期加厨师",15,"feast",2,1,1,90,{"meat":3,"eel":2,"spice":2,"cinder":1}],
]
const DELAYS:={"熟练":15,"常规":51,"迟点":150,"漏单":51,"不操作":0}
const HEADERS:=["配置","菜式","倍率","节奏","反应秒","营业输入秒","营业模拟秒","客流","成交","流失","接单操作","闹事","收入","小费","少收星币","采购支出","现金净变化","剩余采购原价","星酵","少酿星酵","口碑变化","星际成交"]
var table:Array=[HEADERS]
var line:Array
var arrivals:={}
var visits:=0


func _door(event:String,k:int,_text:String)->void:
	if event=="door":
		visits+=1
		arrivals[k]=visits


func _target(shift:Shift,miss:bool)->int:
	if shift.d.ticket>=0:return -1
	if not miss:return shift.urgent()
	# Ignore the third and sixth customers. A hired cook may still save them.
	var who:=-1
	var closest:=INF
	for i in shift.d.slots.size():
		var g:Dictionary=shift.d.slots[i]
		if arrivals.get(i) in [3,6] or g.get("state","")!="wait":continue
		if Shift.time_left(g)<closest:
			who=i
			closest=Shift.time_left(g)
	return who


func _run(menu:Array,rate:int,mode:String,best:Dictionary)->Dictionary:
	begin()
	var s:=Game.s
	s.day=menu[1]
	s.total_days=s.day
	s.rep=menu[6]
	s.shop.stove=menu[3]
	s.shop.seats=menu[3]
	s.shop.hangar=menu[4]
	s.shop.cook=menu[5]
	s.climate=0
	s.protected_sky=true
	s.stock.clear()
	var dish:String=menu[2]
	var count:int=6+2*s.shop.seats+s.shop.hangar
	var recipe:Dictionary=Game.recipes()[dish].cost
	s.credits=[35,450,1000][menu[3]]
	var initial:int=s.credits
	check(Game.start_dive(),"Exhibition catch")
	for item in menu[7]:check(Game.carry(item,menu[7][item])==menu[7][item],"Full daily basket")
	Game.finish_dive(false,[12,48,115][menu[3]])
	for id in recipe:check(Game.trade(id,true,count-Game.count(id)),"Buy shortage with starting budget")
	var spent:int=initial-s.credits
	check(Game.start_dinner(),"Open")
	var shift:=Shift.new()
	if mode=="熟练" and rate==1:line=shift.d.queue.duplicate(true)
	check(shift.d.queue==line and line.size()==count,"Same visitors and patience")
	visits=0
	arrivals.clear()
	shift.cue.connect(_door)
	# Assume the shuttle docked while preparing the menu.
	check(shift.select(dish) and shift.begin(),"Start regular service")
	shift.d.speed=rate
	var frames:=0
	var presses:=0
	var ready:=-1
	while shift.d.stage=="service" and frames<12000:
		if mode!="不操作":
			var target:=_target(shift,mode=="漏单")
			if target<0:ready=-1
			elif ready<0:ready=frames+int(DELAYS[mode])
			elif frames>=ready:
				if shift.choose(target if mode=="漏单" else -1):presses+=1
				ready=-1
		shift.advance(float(rate)/60.)
		frames+=1
	var r:Dictionary=shift.d.report
	var stock:=0
	for item in recipe:
		stock+=(Game.count(item)-Game.local_food_count(item))*Game.Catalog.ITEMS[item][4]
	check(shift.d.stage=="report" and r.served+r.lost==count and visits==count,"All arrivals resolved")
	check(shift.d.shuttle.phase=="away","Pier cleared")
	check(s.credits==initial-spent+r.earned and r.tips+r.base==r.earned,"Till matches")
	check(s.credits>=0 and stock<=spent,"No debt, leftovers not valued above cost")
	if mode=="熟练":check(r.served==count,"Prompt responses succeed")
	if mode=="不操作" and not s.shop.cook:check(r.served==0 and stock==spent,"No unauthorized sales")
	if mode=="漏单" and not s.shop.cook:check(r.lost>=2,"Skipped receipts stay unpaid")
	check(absf(shift.d.clock-frames*rate/60.)<.06,"Rate and request clock agree")
	table.append([menu[0],Game.item_name(dish),rate,mode,DELAYS[mode]/60.0 if DELAYS[mode] else "",snappedf(frames/60.,.01),snappedf(shift.d.clock,.01),count,r.served,r.lost,presses,r.riots,r.earned,r.tips,best.get("earned",r.earned)-r.earned,spent,r.earned-spent,stock,r.yeast,best.get("yeast",r.yeast)-r.yeast,r.rep_delta,r.aliens])
	print("PACE ",",".join(table.back()))
	Game.finish_dinner(r)
	return r


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://pace-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for menu in MENUS:
		for rate in [1,2,3]:
			var best:={}
			for mode in DELAYS:
				var bill:=_run(menu,rate,mode,best)
				if mode=="熟练":best=bill
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):
			var out:=FileAccess.open(arg.trim_prefix("--csv="),FileAccess.WRITE)
			if check_file(out):
				out.store_string("\ufeff")
				for row in table:out.store_csv_line(PackedStringArray(row))
				out.close()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SHIFT PACE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func check_file(file:FileAccess)->bool:
	check(file!=null,"CSV output")
	return file!=null
