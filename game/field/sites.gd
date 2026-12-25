extends RefCounted
## Physical ruin mechanisms. Runtime annotations use tile positions. Only
## plain values are persisted, alongside the cave's actual drilled holes.
signal solved(id:String)
signal looted(id:String)
const District=preload("res://game/field/district_sites.gd")
const Layout=preload("res://game/field/site_map.gd")
const Art=preload("res://game/field/ruin_art.gd")
const Planet=preload("res://game/field/planet_sites.gd")
const Strata=preload("res://game/core/strata.gd")
const TILE:=20
const MID:=Vector2(10,10)
const RANGE:=42.0
const LINE:=Color("80ffdf")
const GOLD:=Color("ffe091")
const HORIZON:=Rect2(-48,-48,576,366)
const MESSAGES:={
	"sluice":"凿开蓝纹石塞，让水落在铜轮上",
	"weight":"拉下扳杆或凿断支点，让重岩砸中压板",
	"step":"踩住铜压板，打开石门",
	"lever":"打碎入口陶罐，再扳动上方的拉杆",
	"lamps":"点亮门柱两侧的引灯",
}

var rooms:Array[Dictionary]=[]
var pieces:Dictionary={}
var _owner:WeakRef
var _data:Dictionary


func setup(cave,world:Dictionary) -> void:
	_owner=weakref(cave)
	_data=world.get("sites",{})
	var map:=Layout.new()
	map.build(cave,world,_data)
	rooms=map.rooms
	pieces=map.at
	world["sites"]=_data


func _alive(cave,part:Dictionary) -> bool:
	var p:Vector2i=part.p
	return part.tile=="" or cave.tile(p.x,p.y)==part.tile


func _status(cave,room:Dictionary,part:Dictionary) -> int:
	var data:Dictionary=room.state
	if part.kind=="chest" and data.looted:return 2
	if part.kind=="door" and data.open:return 2
	if not _alive(cave,part):
		return 2 if part.kind in ["pot","crate"] else -1
	if part.role=="plug":return 1
	if part.kind=="lever":return 1 if data.lamps.has(part.key) or data.open else 0
	if part.kind in ["chest","rotor","plate","tablet","door"]:return 1 if data.open else 0
	return 0


func _gauge_at(cell:Vector2i)->Vector2i:
	# Pointing at a raised dial selects its foot switch. Leave a fallen
	# block targetable by the drill, never operate the switch through rock.
	if pieces.has(cell):return cell
	var foot:=cell+Vector2i.DOWN
	var part:Dictionary=pieces.get(foot,{})
	if part.get("kind")!="lever":return cell
	var r:Dictionary=rooms[part.which]
	if r.mode!="district" or r.station.type not in [2,6,9,14,15]:return cell
	var cave=_owner.get_ref()
	if not cave or cave.solid(cell.x,cell.y):return cell
	if r.station.type in [6,9]:
		return foot if not r.state.open and foot==r.switches[r.notes[r.state.step]] else cell
	return foot if foot!=r.switches[2] else cell


func _rift_at(cell: Vector2i) -> Dictionary:
	for room in rooms:
		if room.get("destiny", "quiet") == "warp" and room.has("rift"):
			var rp: Vector2i = room.rift
			if absi(cell.x - rp.x) <= 1 and absi(cell.y - rp.y) <= 1:
				return room
	return {}


func tip(cell:Vector2i) -> String:
	var rift_room := _rift_at(cell)
	if not rift_room.is_empty():
		var cleared := bool(rift_room.state.get("rift_cleared", false))
		return "%s  ·  未知裂隙%s\n%s" % [rift_room.title, "（已平息）" if cleared else "",
			"按 E 或左键再次传送至未知区域首领战" if cleared else "按 E 或左键传送至未知区域并触发首领战"]
	cell=_gauge_at(cell)
	if not pieces.has(cell):return ""
	var cave=_owner.get_ref()
	if not cave:return ""
	var part:Dictionary=pieces[cell]
	var room:Dictionary=rooms[part.which]
	var status:=_status(cave,room,part)
	if status<0:return ""
	if status==2:
		if room.micro and part.kind=="pot" and not room.state.open:
			return "陶罐已碎  ·  靠近上方金色扳杆按 E"
		return "已开封  ·  "+str(room.artifact) if part.kind=="chest" else ""
	if room.mode=="district" and part.kind not in ["pot","crate"]:
		return District.tip(cave._world,room,part)
	if room.mode in Planet.IDS and part.kind not in ["pot","crate"]:
		return Planet.tip(room,part)
	var title:String=room.title
	if part.role=="plug":
		return "裂纹石塞  ·  向上凿开放水" if room.mode=="sluice" else "承重插销  ·  凿断后重岩坠落"
	var destiny_note := ""
	if not room.micro and room.origin.y >= 80:
		match str(room.get("destiny", "quiet")):
			"boss": destiny_note = "\n[首领共鸣遗迹 · 可吹响唤潮螺]"
			"warp": destiny_note = "\n[裂隙遗迹 · 内部藏有未知传送门]"
			_: destiny_note = "\n[沉寂遗迹 · 无法召唤首领]"
	match part.kind:
		"pot":return title+"  ·  陶罐\n左键敲碎，取出封存食材"
		"crate":return title+"  ·  补给箱\n左键凿开，回收旧物资"
		"chest":
			var note:="靠近后按 E 或左键开启"
			if cave.continental:
				var clue:=preload("res://game/world/gems.gd").ruin_hint(cave._world,cell.y)
				if not clue.is_empty():
					note=clue if room.state.open else "先解开机关可得印记\n"+clue
			return title+"  ·  宝箱\n"+note+destiny_note
		"lever":
			if status==1:return "扳杆已锁定  ·  "+title
			if room.micro and cave.solid(room.entry.x,room.entry.y):return "拉杆被陶罐挡住了  ·  先打碎陶罐"
			if room.mode=="weight":return "落锤扳杆  ·  E 释放重岩，避开压板"
			if room.mode=="sluice":return "放水扳杆  ·  E 打开水闸"
			if room.mode=="lamps":return "引灯  ·  按 E 点亮两处火种"
			return "石龛扳杆  ·  E 开门"
		"plate","rotor","tablet","door":return title+"  ·  "+("石门已开" if status==1 else MESSAGES[room.mode])+destiny_note
	return title+"  ·  遗迹石墙\n左键开凿，可绕过机关"


func _reachable(dive,part:Dictionary) -> bool:
	var origin:Vector2=dive.actor
	var target:Vector2=dive.center_of(part.p)
	var delta:=target-origin
	if delta.length_squared()>RANGE*RANGE:return false
	if part.tile!="":
		# Trace up to the near face of the target. Its own solid tile cannot
		# hide the handle, and an intervening wall cannot be clicked through.
		var longest:=maxf(absf(delta.x),absf(delta.y))
		if longest>0.01:target-=delta*minf(1.0,10.7/longest)
	# clear() sweeps from left to right. Check the starting face as well,
	# so a wall flush against a chest to our west cannot be skipped.
	var face:Vector2i=dive.tile_at(target)
	if dive.cave.solid(face.x,face.y):return false
	if not dive.rope.clear(origin,target,Vector2.ONE*.4):return false
	if part.tile=="" and dive.cave.solid(part.p.x,part.p.y):return false
	return true


func _candidate(dive,cell:Vector2i) -> bool:
	if not pieces.has(cell):return false
	var part:Dictionary=pieces[cell]
	if part.kind not in ["lever","chest"]:return false
	var room:Dictionary=rooms[part.which]
	if part.kind=="chest":
		if room.state.looted or not _alive(dive.cave,part):return false
	else:
		if room.state.open or room.state.lamps.has(part.key):return false
		if room.micro and dive.cave.solid(room.entry.x,room.entry.y):return false
	return _reachable(dive,part)


func use(dive,cell:Vector2i) -> bool:
	if cell != dive.NONE:
		var clicked_rift := _rift_at(cell)
		if not clicked_rift.is_empty():
			var rp: Vector2 = dive.center_of(clicked_rift.rift)
			if dive.actor.distance_to(rp) <= RANGE and dive.has_method("enter_rift"):
				return dive.enter_rift(clicked_rift)
		cell=_gauge_at(cell)
	if cell==dive.NONE:
		var best:=INF
		var current:Vector2i=dive.tile_at(dive.actor)
		for x in range(current.x-2,current.x+3):
			for y in range(current.y-2,current.y+3):
				var choice:=Vector2i(x,y)
				if not _candidate(dive,choice):continue
				var d:float=dive.actor.distance_squared_to(dive.center_of(choice))
				if d<best:
					best=d
					cell=choice
		if cell == dive.NONE:
			var near_rift := _rift_at(current)
			if not near_rift.is_empty() and dive.has_method("enter_rift"):
				if dive.actor.distance_to(dive.center_of(near_rift.rift)) <= RANGE:
					return dive.enter_rift(near_rift)
	if not _candidate(dive,cell):return false
	var part:Dictionary=pieces[cell]
	var room:Dictionary=rooms[part.which]
	if part.kind=="chest":
		dive.cave.dig(cell.x,cell.y)
		dive.rope.polish()
		_loot(dive,room)
		return true
	if room.mode=="district":
		District.use(self,dive,room,part)
		return true
	if room.mode in Planet.IDS:
		Planet.use(self,dive,room,part)
		return true
	room.state.lamps[part.key]=true
	_pulse(dive,cell,LINE,"servo")
	match room.mode:
		"lever":_open(dive,room)
		"weight","sluice":
			var plug:Vector2i=room.plug
			if dive.cave.tile(plug.x,plug.y)=="site_wall":
				dive.cave.dig(plug.x,plug.y)
				dive.rope.polish()
				_pulse(dive,plug,GOLD,"break")
			dive.hint("落锤脱扣" if room.mode=="weight" else "水闸开启",1.5)
		"lamps":
			if room.state.lamps.size()>=2:_open(dive,room)
			else:dive.hint("引灯 1/2",1.5)
	return true


func _pulse(dive,cell:Vector2i,color:Color,cue:String) -> void:
	var p:Vector2=dive.center_of(cell)
	if p.distance_squared_to(dive.actor)>315.0*315.0:return
	dive.view.ring(p,color,18,0.34)
	dive.view.burst(p,color,9,37.0)
	var sound=dive.get_node_or_null("/root/Sound")
	if sound:sound.fx(cue,clampf((p.x-dive.actor.x)/220,-1,1))


func mined(dive,cell:Vector2i,_blast:bool) -> void:
	# Invoked only by the player's direct hit, never on the automatic
	# fracture path. Check both the material and the per-container latch.
	if not pieces.has(cell):return
	var part:Dictionary=pieces[cell]
	if part.kind not in ["pot","crate","chest"] or not _alive(dive.cave,part):return
	var room:Dictionary=rooms[part.which]
	if part.kind=="chest":
		_loot(dive,room)
		return
	if room.state.broken.has(part.key):return
	room.state.broken[part.key]=true
	var cargo:Array
	if dive.cave.continental:
		var dm:=Game.depth_meters(room.chest.y)
		var sid:=Strata.stratum_for_depth(dm)
		if part.kind=="pot":
			if sid==1:cargo=["cap","cap","cap","spice" if dm>=120 else "cap"]
			else:cargo=["spice","cap","cap","eel"]
		else:
			if sid==1:cargo=["stone","ore","stone","ore"]
			elif sid==2:cargo=["ore","crystal","spice","ore"]
			elif sid==3:cargo=["ore","chip","crystal","crystal"]
			else:cargo=["chip","chip","crystal","crystal"]
	else:
		cargo=["spice","cap","cap","eel"] if part.kind=="pot" else ["ore","chip","spice","crystal"]
	dive.award(cargo[room.culture],1,dive.center_of(cell))
	_pulse(dive,cell,GOLD,"pickup")
	if room.micro:
		dive.hint("陶罐已碎",1.2)


func _loot(dive,room:Dictionary) -> void:
	if room.state.looted:return
	room.state.looted=true
	var p:Vector2=dive.center_of(room.chest)
	if dive.has_method("issue_ammo"):dive.issue_ammo("chest",p)
	if dive.has_method("issue_gem"):dive.issue_gem(room.chest,room.culture)
	var cargo:String
	var bonus:String=""
	if dive.cave.continental:
		var dm:=Game.depth_meters(room.chest.y)
		var sid:=Strata.stratum_for_depth(dm)
		if sid==1:
			cargo="ore"
			if not room.micro:bonus="crystal" if dm>=220 else "stone"
		elif sid==2:
			cargo="crystal"
			if not room.micro:bonus="ore"
		elif sid==3:
			cargo="chip"
			if not room.micro:bonus="crystal"
		else:
			cargo=["chip","relic","crystal","chip"][room.culture]
			if not room.micro:bonus="relic" if cargo!="relic" else "chip"
	else:
		cargo=["chip","relic","crystal","ore"][room.culture]
		if not room.micro:bonus="relic" if cargo!="relic" else "crystal"
	dive.award(cargo,1,p)
	if not bonus.is_empty():
		dive.award(bonus,1,p)
	var game=dive.get_node_or_null("/root/Game")
	if game and game.has_method("record_ruin"):
		game.call("record_ruin",room.id)
	_pulse(dive,room.chest,GOLD,"pickup")
	looted.emit(room.id)
	var extra:=Planet.loot(dive,room,p) if room.mode in Planet.IDS else ""
	dive.hint("%s  ·  发现%s%s"%[room.title,room.artifact,extra],2.8)


func _open(dive,room:Dictionary) -> void:
	if room.state.open:return
	room.state.open=true
	for cell in room.doors:
		if dive.cave.tile(cell.x,cell.y)!="site_door":continue
		var index:int=cell.y*dive.cave.width+dive.cave.half_width+cell.x
		dive.cave._release(index)
		dive.cave.physics.cut(index)
	dive.rope.polish()
	solved.emit(room.id)
	var p:Vector2i=room.doors[-1]
	if dive.actor.distance_squared_to(dive.center_of(p))<320.0*320.0:
		_pulse(dive,p,LINE,"seal")
		dive.view.quake(1.03)
		if room.mode=="district":District.finish(dive,room)
		else:dive.hint("%s  ·  石门开启"%room.title,1.9)


func _drop_parts(dive,dt:float)->void:
	var cave=dive.cave
	for room in rooms:
		if room.micro or room.mode == "mirror":continue
		for part in room.parts:
			if part.tile!="" or part.kind not in ["lever","plate","rotor","tablet"]:continue
			if part.role in ["source","sink","memory","marker"]:continue
			var p:Vector2i=part.p
			if p.y>=cave.depth-1 or cave.solid(p.x,p.y+1):
				part.erase("_fy")
				part.erase("_vy")
				continue
			if cave.tile(p.x,p.y+1)!="air":
				continue
			var vy:=minf(240.0,float(part.get("_vy",0.0))+cave.gravity*dt)
			var fy:=float(part.get("_fy",0.0))+vy*dt
			part["_vy"]=vy
			var moved:=false
			while fy>=TILE:
				if p.y>=cave.depth-1 or cave.solid(p.x,p.y+1) or cave.tile(p.x,p.y+1)!="air":
					fy=0.0
					vy=0.0
					break
				var next:=p+Vector2i.DOWN
				if pieces.has(next):
					var occ:Dictionary=pieces[next]
					if occ.tile=="" or _alive(cave,occ):
						fy=0.0
						vy=0.0
						break
				pieces.erase(p)
				var sw_idx:int=room.switches.find(p)
				if sw_idx>=0:room.switches[sw_idx]=next
				if not part.role.is_empty() and room.get(part.role)==p:
					room[part.role]=next
				part.p=next
				pieces[next]=part
				p=next
				fy-=TILE
				moved=true
			if cave.solid(p.x,p.y+1):
				part.erase("_fy")
				part.erase("_vy")
				if moved and dive.actor.distance_squared_to(dive.center_of(p))<260.0*260.0:
					dive.view.burst(dive.center_of(p)+Vector2(0,8),Color("d2c3a3"),5,28.0)
					var sound = dive.get_node_or_null("/root/Sound")
					if sound: sound.fx("step")
			else:
				part["_fy"]=fy


func tick(dive,_dt:float) -> void:
	# Every room responds to the real simulation, even when the opening is
	# off-screen. Latching on the first valid physical contact prevents a
	# door from closing on a player or intersecting an existing tether.
	_drop_parts(dive,_dt)
	for room in rooms:
		if room.state.open:continue
		if room.mode=="district":
			District.tick(self,dive,room,_dt)
			continue
		if room.mode in Planet.IDS:
			Planet.tick(self,dive,room)
			continue
		match room.mode:
			"sluice":
				var p:Vector2i=room.rotor
				if not dive.cave.solid(room.plug.x,room.plug.y) and dive.cave.tile(p.x,p.y)=="water" and dive.cave.fluid_level(p.x,p.y)>=.065:
					_open(dive,room)
			"step","weight":
				var p:Vector2i=room.plate
				var heavy:bool=dive.cave.tile(p.x,p.y)=="dense" and dive.cave.solid(p.x,p.y+1)
				var feet:Vector2=dive.actor+dive.FOOT
				var step:bool=room.mode=="step" and absf(feet.x-(p.x+.5)*TILE)<11 and absf(feet.y-(p.y+1)*TILE)<.7 and dive.cave.solid(p.x,p.y+1)
				if heavy or step:_open(dive,room)


func _rect(room:Dictionary,cam:Vector2) -> Rect2:
	return Rect2(Vector2(room.area.position)*TILE-cam,Vector2(room.area.size)*TILE)


func backdrop(c:CanvasItem,cam:Vector2,t:float) -> void:
	for room in rooms:
		var rect:=_rect(room,cam)
		if not HORIZON.intersects(rect):continue
		if room.micro:Art.shrine(c,rect,room.culture,t,room.state.open)
		else:
			Art.backdrop(c,rect,room.culture,t,room.state.open,room)
			Art.draw_destiny(c,rect,room,t,cam,false)


func _links(c:CanvasItem,cam:Vector2,room:Dictionary,t:float) -> void:
	var data:Dictionary=room.state
	var door:=Vector2(room.doors[-1])*TILE-cam+MID
	var source:Vector2i
	match room.mode:
		"sluice":source=room.rotor
		"step","weight":source=room.plate
		"lamps":source=room.first
		_:source=room.lever
	var start:=Vector2(source)*TILE-cam+MID
	var energy:=1 if data.open else 0
	var hue:int=room.culture
	if room.micro:
		Art.link(c,start,Vector2(door.x,start.y),hue,"wire",energy,t)
		return
	var height:=door.y-14.0
	Art.link(c,start,Vector2(start.x,height),hue,"wire",energy,t)
	if room.mode=="lamps":
		var lower:=Vector2(room.second)*TILE-cam+MID
		var first: int = 1 if data.lamps.has(pieces[room.first].key) else 0
		var second: int = 1 if data.lamps.has(pieces[room.second].key) else 0
		var center:=(start.x+lower.x)*.5
		Art.link(c,Vector2(start.x,height),Vector2(center,height),hue,"wire",first,t)
		Art.link(c,Vector2(lower.x,height),Vector2(center,height),hue,"wire",second,t)
		Art.link(c,Vector2(lower.x,height),Vector2(door.x,height),hue,"wire",energy,t)
	else:
		Art.link(c,Vector2(start.x,height),Vector2(door.x,height),hue,"wire",energy,t)
	if room.mode=="sluice":
		var inlet:=Vector2(room.plug)*TILE-cam+MID
		var side:=Vector2(13*room.dir,0)
		Art.link(c,inlet+side,start+side,hue,"pipe",energy,t)
	if room.mode=="weight":
		var lever:=Vector2(room.release)*TILE-cam+MID
		var plug:=Vector2(room.plug)*TILE-cam+MID
		Art.link(c,lever,Vector2(lever.x,plug.y),hue,"wire",1 if not data.lamps.is_empty() else 0,t)


func paint(c:CanvasItem,cam:Vector2,t:float) -> void:
	var cave=_owner.get_ref()
	if not cave:return
	for room in rooms:
		var rect:=_rect(room,cam)
		if not HORIZON.intersects(rect):continue
		var regional:bool=room.mode in Planet.IDS
		var district:bool=room.mode=="district"
		if not regional and not district:_links(c,cam,room,t)
		for part in room.parts:
			var status:=_status(cave,room,part)
			if status<0:continue
			var p:=Vector2(part.p)*TILE+Vector2(0,float(part.get("_fy",0.0)))-cam
			if (regional or district) and part.kind=="lever":continue
			Art.draw_piece(c,p,room.culture,part.kind,status,t)
			if part.role=="plug" and status==1:
				var color:=Color("65fcff" if room.mode in ["sluice","pollen"] else "ffad65")
				c.draw_line(p+Vector2(7,7),p+Vector2(10,11),color,1.5)
				c.draw_line(p+Vector2(10,11),p+Vector2(13,7),color,1.5)
		if district:District.paint(c,cave,cam,room,t)
		if regional:Planet.paint(c,cave,cam,room,t)
		if not room.micro:
			Art.fringe(c,rect,room.culture,t,room,cave)
			Art.draw_destiny(c,rect,room,t,cam,true)


func spill(c:CanvasItem,cam:Vector2,t:float) -> void:
	var cave=_owner.get_ref()
	if not cave:return
	for room in rooms:
		var rect:=_rect(room,cam)
		if not HORIZON.intersects(rect):continue
		var lit:=1 if room.state.open else 0
		if room.micro:
			Art.spill(c,rect.position+Vector2(20,10),room.culture,"shrine",lit,t)
		else:
			Art.spill(c,rect.position+Vector2(130,62),room.culture,"core",lit,t,room)
		for part in room.parts:
			if part.kind not in ["chest","plate","rotor","lever","tablet","pot","crate","door"]:continue
			var status:=_status(cave,room,part)
			if status>=0:
				Art.spill(c,Vector2(part.p)*TILE-cam,room.culture,part.kind,status,t)
