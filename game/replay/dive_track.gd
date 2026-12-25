extends RefCounted
## The field receives decisions, not OS key states or calculated outcomes.
## Keep Vector2 components as exact floats when serialising the tape.
const DT:=1./60.
const Elites=preload("res://game/world/dive_elites.gd")
const MidBosses=preload("res://game/world/stratum_midbosses.gd")
const KEYS:=[KEY_SPACE,KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_B,KEY_C,KEY_H,KEY_G,
	KEY_TAB,KEY_M,KEY_R,KEY_N,KEY_Z,KEY_Y,KEY_Q,KEY_V,KEY_L,KEY_T,KEY_F,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_E]


static func _number(x:Variant,limit:float)->bool:
	return (x is int or x is float) and is_finite(x) and absf(x)<=limit


static func valid(op:String,data:Array)->bool:
	if op=="recall":return data.is_empty()
	if op=="d":
		if data.size() not in [9,11,16] or not data[0] is int or data[0] not in [-1,0,1]:return false
		for i in [1,2,7,8]:
			if not data[i] is bool:return false
		for i in [3,4,5,6]:
			if not _number(data[i],1024.):return false
		if data.size()>9 and (not _number(data[9],.28) or data[9]<0 or not _number(data[10],.14) or data[10]<0):return false
		if data.size()==16:
			return _number(data[11],65536.) and _number(data[12],65536.) and _number(data[13],3.) and data[13]>=0 and data[14] is bool and data[15] is bool
		return true
	if op!="dive" or data.is_empty() or not data[0] is String:return false
	match data[0]:
		"key":return data.size()==2 and data[1] is int and data[1] in KEYS
		"click":return data.size()==4 and data[1] is int and data[1] in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and _number(data[2],65536.) and _number(data[3],65536.)
		"card":return data.size()==2 and data[1] in ["","return","chef","pack","map","medals","book","shop"]
		"supply":return data.size()==2 and data[1] in ["med","air","bomb"]
		"drop":return data.size() in [2,3] and data[1] is String and data[1].length()<=48 and (data.size()==2 or data[2] is bool)
		"harvest":return data.size()==3 and data[1] is int and data[2] is int and _number(data[1],2048.) and _number(data[2],2048.)
		"swap","reload","tap","back","cache","life","return","clone":return data.size()==1
	return false


static func sample_encounters(d,sink)->void:
	if d==null or sink==null or not sink.has_method("mark"):return
	if not ("fauna" in d) or d.fauna==null:return
	var fauna=d.fauna
	if "boss_active" in fauna and bool(fauna.boss_active):
		var bname:String=str(fauna.boss_name()) if fauna.has_method("boss_name") else "地心守卫"
		if bname.strip_edges().is_empty():bname="地心守卫"
		sink.mark("boss","首领战 · "+bname,"boss:"+bname)
	if "free_guard" in fauna and fauna.free_guard!=null:
		var fg=fauna.free_guard
		if "active" in fg and fg.active is Dictionary and not fg.active.is_empty() and int(fg.active.get("hp",0))>0:
			var fname:=""
			if "body" in fg and fg.body!=null and fg.body.has_method("title"):
				fname=str(fg.body.title())
			if fname.strip_edges().is_empty():
				fname=str(fg.active.get("name","唤潮首领"))
			if fname.strip_edges().is_empty():fname="唤潮首领"
			sink.mark("boss","首领战 · "+fname,"field_boss:"+str(fg.active.get("warden",fname)))
	var actor_pos:Vector2=d.actor if ("actor" in d and d.actor is Vector2) else Vector2.ZERO
	if "mobs" in fauna and fauna.mobs is Array:
		for m in fauna.mobs:
			if not m is Dictionary or int(m.get("hp",0))<=0:continue
			var pos:Variant=m.get("p",Vector2.INF)
			var dist:float=actor_pos.distance_to(pos) if (pos is Vector2 and pos.is_finite()) else INF
			var total_hp:=int(m.get("total",0))
			var damaged:=total_hp>0 and int(m.get("hp",0))<total_hp
			var engaged:=dist<=280.0 or damaged or str(m.get("state","idle")) not in ["idle",""]
			if not engaged:continue
			if MidBosses.is_midboss(m):
				var mid_id:=str(m.get("midboss_id",m.get("kind","")))
				var spec:Dictionary=MidBosses.SPECS.get(mid_id,{})
				var mname:=str(spec.get("name",m.get("name","")))
				if mname.strip_edges().is_empty():mname="层级首领"
				sink.mark("elite","层级首领 · "+mname,"midboss:"+mid_id)
			elif int(m.get("elite",0))>0:
				var eid:=int(m.get("elite",0))
				var ename:=""
				if Elites.HOMES.has(eid):ename=str(Elites.HOMES[eid][2])
				if ename.strip_edges().is_empty():ename=str(m.get("name","深渊精英"))
				if ename.strip_edges().is_empty():ename="深渊精英"
				sink.mark("elite","精英战 · "+ename,"elite:"+str(eid))
			elif m.has("hunt"):
				var hname:=str(m.get("name","遗迹巢兽"))
				if hname.strip_edges().is_empty():hname="遗迹巢兽"
				sink.mark("elite","精英战 · "+hname,"hunt:"+str(m.get("room",hname)))


static func record(d,steer:int,down:bool,reel:bool,mine:Vector2,shot:Vector2,assist:bool)->void:
	var data:=[steer,down,reel,mine.x,mine.y,shot.x,shot.y,assist,
		d.jet_held or (d.pad and d.pad.jet)]
	if d.jet_burst>0. or d._jump_buffer>0. or d._cursor_valid:
		data.append_array([d.jet_burst,maxf(0.,d._jump_buffer)])
	if d._cursor_valid:
		data.append_array([d._cursor.x,d._cursor.y,maxf(0.,d._pointer_time),d._left_held,d._right_held])
	Game.replay_sink.event("d",data)
	sample_encounters(d,Game.replay_sink)


static func emit(d,data:Array)->void:
	if Game.replay_sink and not Game.replay_sink.ui_origin and not d._dispatching:
		Game.replay_sink.event("dive",data)


static func input(d,e:InputEvent)->void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in KEYS:
		emit(d,["key",e.keycode])
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var world:Vector2=d.pointer()
		emit(d,["click",e.button_index,world.x,world.y])


static func step(d,data:Array)->void:
	# Ignore the viewer's controller, including the separate shoulder jet.
	var pad=d.pad
	d.pad=null
	d.jet_held=data[8]
	# Nine-field recordings carry button edges as commands (jump/tap).
	# Let their timers expire normally unless we have an explicit sample.
	if data.size()>=11:
		d.jet_burst=float(data[9])
		d._jump_buffer=float(data[10])
	d._cursor_valid=data.size()==16
	if d._cursor_valid:
		d._cursor=Vector2(data[11],data[12])
		d._pointer_time=data[13]
		d._left_held=data[14]
		d._right_held=data[15]
	else:
		d._left_held=false
		d._right_held=false
		d._pointer_time=0.
	d.advance(DT,int(data[0]),data[1],data[2],Vector2(data[3],data[4]),Vector2(data[5],data[6]),data[7])
	d.pad=pad


static func recall(d)->void:
	if d.recovering and not d.finished:d._recall_step(DT)


static func command(d,data:Array)->bool:
	if not valid("dive",data):return false
	match data[0]:
		"key":
			var e:=InputEventKey.new()
			e.keycode=int(data[1])
			e.pressed=true
			d._unhandled_input(e)
		"click":
			var e:=InputEventMouseButton.new()
			e.button_index=int(data[1])
			e.pressed=true
			d._cursor=(Vector2(data[2],data[3])-d.view.cam)*3.
			d._cursor_valid=true
			d._unhandled_input(e)
		"supply":d.use_supply(data[1])
		"swap":d.swap_weapon()
		"reload":d.reload_weapon()
		"tap":d.jet_tap()
		"card":
			if data[1]=="shop" and d.shops.current.is_empty():return false
			d.show_card(data[1])
		"back":d.handle_back()
		"drop":d.drop_one(data[1],data[2] if data.size()>2 else true)
		"cache":d.collect_cache()
		"life":d.interact_life()
		"harvest":d.interact_bed(Vector2i(int(data[1]),int(data[2])))
		"return":d.start_recall()
		"clone":
			if d.card!="death":return false
			d._finish(true)
		_:return false
	return true
