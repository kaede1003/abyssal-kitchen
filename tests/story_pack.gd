extends Node
## Compile the driven campaign's checkpoints and inputs into indexed scenes.
## The raw files are produced by story_trace.tscn. All positions and combat
## outcomes belong to the normal simulation. Only presentation pauses and
## section labels are added here. --prefix=N writes a partial test reel.
const Tape=preload("res://game/replay/tape.gd")
const Commands=preload("res://game/replay/actions.gd")
const Nav=preload("res://game/core/navigation.gd")
const Shift=preload("res://game/food/shift.gd")
const Kit=preload("res://game/core/outfit.gd")
const Names:={0:"寻矿与采鲜",26:"镜钳岩蟹",48:"月白蚌",58:"逐金鼹王",72:"毒沼琥珀",92:"焚脉傀儡",115:"焰心果",144:"古门 · 断层吞掘者",209:"夜航专列 · 潮汐信标与雷帆螳虾",223:"千门沉城 · 负城巨螯"}
const Sections:={"intro":"胡椒号迫降","ending":"重燃引擎","credits":"制作名单与结局","space":"无尽航行 · 驶往外环","landing":"新星球着陆"}
var source:=""
var target:=""
var limit:=0
var tape:=Tape.new()
var pending:Dictionary={}
var counts:={}
var error:=""
var sky_at:={}
var last_phase:=""
var last_day:=0


func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace-to="):source=arg.trim_prefix("--trace-to=")
		if arg.begins_with("--output="):target=arg.trim_prefix("--output=")
		if arg.begins_with("--prefix="):limit=int(arg.trim_prefix("--prefix="))
	var ok:=source.is_absolute_path() and target.is_absolute_path() and _pack()
	if not ok:
		push_error("Story reel failed: "+tape.error+" "+error)
		tape.close()
	else:
		print("STORY REEL ",tape.info.total," ticks, ",tape.info.parts.size()," scenes · ",counts)
	await Sound.shutdown()
	get_tree().quit(0 if ok else 1)


func _pack()->bool:
	if not tape.create(target,"横穿深渊 · 从坠机到星海" if limit==0 else "赤霞 · 前段核验",42):return false
	var index:=0
	for file in DirAccess.get_files_at(source):
		if not file.ends_with(".json"):continue
		if limit>0 and index>=limit:break
		error=file
		if not file.begins_with("%04d-"%index):return false
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(source.path_join(file)))
		if not raw is Dictionary:return false
		var part:Dictionary=Game.storage._as_ints(raw)
		if not Game.storage._valid(part.state):return false
		if part.phase=="base":
			if part.extra.has("shaft") and part.state.mode=="story":
				var next:=source.path_join("%04d-dive.json"%(index+1))
				if FileAccess.file_exists(next):
					var g:int=JSON.parse_string(FileAccess.get_file_as_string(next)).extra.goal
					if g in [502,516,520,527,530]:part.extra.inspect=(g-499)/2
			if not _camp(part):return false
		else:
			if not _flush():return false
			match part.phase:
				"dive":
					if not _dive(part):return false
				"dinner":
					if not _meal(part):return false
				_:_cinema(part)
			if not _write(part):return false
		index+=1
	if not _flush():return false
	if not limit and (not counts.has_all(["intro","ending","credits","space","landing"]) or counts.get("dive",0)!=counts.get("dinner",0)):return false
	return tape.finish() and tape.open(target)


# Include the actual menu and atlas viewing time in the sky state.
# The driver bypasses the outer Main node, so it supplies no clock pulses.
# Each independently seekable chapter gets the same starting local time.
func _sky(part:Dictionary)->void:
	var s:Dictionary=part.state
	if part.phase not in Game.PlanetSky.SURFACES:return
	var key:int=s.seed_id
	var now:int=sky_at.get(key,Game.PlanetSky.ticks(s))
	if last_phase=="dinner" and s.day!=last_day:now=Game.PlanetSky.align(s,now,true)
	if last_phase=="dive" and part.phase=="base" or part.phase=="dinner":
		now=Game.PlanetSky.align(s,now,false)
	Game.PlanetSky._store(s)[Game.PlanetSky.KEY]=now
	sky_at[key]=now+part.ticks
	last_phase=part.phase
	last_day=s.day


func _write(part:Dictionary)->bool:
	_sky(part)
	var s:Dictionary=part.state
	if part.phase not in Sections:
		part.title=("第%d天 · "%s.day if s.mode=="story" else "无尽 · ")+part.title
	part.extra["motion"]=true
	part.extra["hints"]=true
	for entry in part.events:
		if not Commands.valid(part.phase,entry[1],entry[2]):
			error+=str(entry)
			return false
	if not tape.append(part):return false
	counts[part.phase]=counts.get(part.phase,0)+1
	print("REEL ",tape.info.parts.size()-1," ",part.phase," ",part.title," · ",part.ticks," · ",part.events.size())
	return true


func _flush()->bool:
	if pending.is_empty():return true
	var ok:=_write(pending)
	pending={}
	return ok


func _step(data:Array,hold:int)->void:
	pending.events.append([pending.ticks,"story",data])
	pending.ticks+=hold


func _camp(part:Dictionary)->bool:
	var s:Dictionary=part.state
	var extra:Dictionary=part.extra
	var action:String=extra.get("action","")
	var evening:bool=s.evening
	var idle:=action.is_empty() and not extra.has("shaft") and not evening
	if not pending.is_empty() and (action in ["rig","tune"] or pending.title.begins_with("精调") or pending.state.day!=s.day or pending.state.world.district!=s.world.district or idle or extra.has("shaft")):
		if not _flush():return false
	if pending.is_empty():
		pending=part
		pending.ticks=0
		pending.title="返航清单" if evening else "出发前的整备"
		if not s.debrief.is_empty():
			pending.ticks=120
			# A field worker still needs to make the trip back. Keep the
			# stationary hull on screen before opening a purchase panel.
			var return_walk:bool=s.mode=="story" and (s.site_x!=0 or s.world.get("district",0)!=0) and not s.debrief.get("dead",false)
			_step(["dismiss"],190 if return_walk else 24)
	if extra.has("shaft"):
		if extra.has("inspect"):
			_step(["pattern",extra.inspect],180)
			_step(["dismiss"],18)
		var x:int=extra.shaft
		pending.title=("主厨出发 · " if s.mode=="story" else "移泊 · ")+("中央井" if x==0 else ("东 %d 井"%x if x>0 else "西 %d 井"%-x))
		pending.ticks+=50
		_step(["well",x],194 if s.site_x!=x else 56)
		return _flush()
	if idle:
		pending.title="第二天的清晨"
		pending.ticks=225
		return _flush()
	if action.is_empty():return true
	var id:String=str(extra.args[0]) if not extra.args.is_empty() else ""
	if action=="rig":
		pending.title=("过载 · " if extra.args[1] else "改装 · ")+Game.Rig.NAMES[int(id)]
		_step(["rig_open",int(id)],122)
		_step(["rig_fit",int(id),extra.args[1]],88)
		_step(["dismiss"],18)
		return _flush()
	if action=="tune":
		pending.title="精调 · "+preload("res://game/core/inlays.gd").NAMES[int(id)]
		_step(["pattern",int(id)],123)
		_step(["tune",int(id)],150)
		_step(["dismiss"],18)
		return true
	if action=="materials":
		pending.title="委托物资"
		_step(["report",id],106)
		_step(["redeem",id],64)
		_step(["dismiss"],12)
		return true
	if action=="merchant":
		var shop_idx:int=int(extra.args[0])
		var item_id:String=str(extra.args[1])
		var qty:int=int(extra.args[2])
		pending.title="地表商贩 · "+Game.item_name(item_id)
		_step(["merchant_open",shop_idx],48)
		_step(["merchant_buy",shop_idx,item_id,qty],34)
		_step(["dismiss"],16)
		return true
	if action=="rover_craft":
		pending.title="船坞 · 铸造全地形车"
		_step(["book","repair",""],58)
		_step(["rover_craft"],66)
		_step(["dismiss"],16)
		return true
	if action=="rover_mount":
		pending.title="驾驶全地形车"
		_step(["rover_mount"],54)
		return true
	if action=="talk":
		pending.title="地表见闻 · 居民对话"
		_step(["talk"],96)
		_step(["dismiss"],16)
		return true
	if action=="chop":
		pending.title="地表采伐 · 砍倒巨木"
		_step(["chop"],64)
		return true
	if action=="surface_hunt":
		pending.title="地表生态 · 野外作战"
		_step(["surface_hunt"],88)
		return true
	_step(["book",action,id],40 if action=="buy" else 88)
	match action:
		"buy":_step(["trade",id,extra.args[1]],28)
		"upgrade":
			var name_text:String=Kit.LABEL[id] if id in Kit.IDS else Game.Catalog.GEAR.get(id,Game.Catalog.SHOP.get(id))[0]
			pending.title="整备 · "+name_text
			_step(["gear",id],47)
		"repair":
			pending.title="船坞 · "+Game.Catalog.REPAIRS[s.repaired][0]
			_step(["repair"],77)
		"fuel":
			pending.title="船坞 · 提炼星酵"
			for j in 3:_step(["fuel"],38)
		"launch":
			pending.title="收舱启航"
			_step(["leave"],132)
			_step(["launch"],0)
		_:return false
	return true


func _dive(part:Dictionary)->bool:
	var goal:int=part.extra.goal
	part.title=Names.get(goal,part.title)
	part.title+=" · %d 米"%part.extra.depth
	# Show the surveyed route before reeling home. The two normal map
	# toggles pause the field; never skip or edit a simulation tick.
	if (goal==0 and part.state.day==1) or goal in [48,107,115,118,126,181,206,207,208] or goal>=500:
		var events:Array=part.events
		for i in events.size():
			var e:Array=events[i]
			if e[1]!="dive" or e[2]!=["key",KEY_R]:continue
			var at:int=e[0]
			for j in range(i,events.size()):events[j][0]+=150
			events.insert(i,[at,"dive",["key",KEY_TAB]])
			events.insert(i+1,[at+150,"dive",["key",KEY_TAB]])
			part.ticks+=150
			break
	for entry in part.events:
		if entry[1] not in ["d","recall","dive"]:
			entry[2].push_front(entry[1])
			entry[1]="dive"
	return true


func _meal(part:Dictionary)->bool:
	var info:Dictionary=part.extra
	var dish:String=info.selected
	info["driver"]="story"
	part.title="晚市 · "+Game.Catalog.RECIPES[dish].name
	# Automated restaurant enters service directly; demonstrate 4x speed console on screen.
	var lead:=24
	part.events.append([12,"story",["dinner_speed",4]])
	for tick in range(0,part.ticks,12):
		part.events.append([lead+tick,"story",["serve"]])
	part.ticks+=lead+120
	return true


func _cinema(part:Dictionary)->void:
	part.title=Sections.get(part.phase,part.title)
	match part.phase:
		"intro":part.ticks=960
		"ending":part.ticks=336
		"credits":
			part.ticks=48*60
			part.events.append([part.ticks,"key",[KEY_ENTER]])
		"space":
			var copy:Dictionary=part.state.duplicate(true)
			Nav.start(copy,4)
			var arrival:=ceili(copy.flight.duration*60.)
			part.events.append([0,"key",[KEY_5]])
			part.events.append([arrival+90,"key",[KEY_L]])
			part.ticks=arrival+91
		"landing":
			part.ticks=491
			part.events.append([part.ticks,"key",[KEY_ENTER]])
