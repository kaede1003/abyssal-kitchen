extends Control
## The log only moves the ship to a legal winch. No layer is skipped.
signal closed
signal berth(x:int)
signal bench
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Cast=preload("res://game/art/cast.gd")
const D=preload("res://game/core/districts.gd")
const Book=preload("res://game/core/journey.gd")
const Events=preload("res://game/world/depth_events.gd")
const Hunts=preload("res://game/world/deep_hunt.gd")
const Laws=preload("res://game/world/planet_laws.gd")
const Cave=preload("res://game/world/caverns.gd")
const Rig=preload("res://game/core/outfit.gd")
const Boats=preload("res://game/world/lifeboats.gd")
const Trials=preload("res://game/world/abyss_trials.gd")
const Cache=preload("res://game/world/hidden_cache.gd")
const TABS:=["黑匣子","考察","追猎","私房菜","委托","救援","寻访","星闻"]
const ICONS:=["signal","relic","core","dinner","coin","ship","relic","compass"]
const TEAL:=Color("16695e")
const GOLD:=Color("9a520d")
const WHITE:=Color("2b1b0e")
const FOG:=Color("61482f")
const STITCH:=Color("7d583066")
const DEPTH_ART:=[
	preload("res://game/art/horizons/biomes-1.png"),
	preload("res://game/art/horizons/biomes-2.png"),
	preload("res://game/art/horizons/biomes-3.png"),
	preload("res://game/art/horizons/biomes-4.png")]
const TOPS:=Book.DEPTHS
var page:=0
var selected:=0
var first:=0
var rows:Array=[]
var deck:Control
var events:Array=[]
var hunts:Array=[]
var dishes:Array=[]
var local:Dictionary={}
var elapsed:=0.0
var _seen_bytes:PackedByteArray=PackedByteArray()
var _cave_dims:=Vector2i.ZERO


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	material=crisp
	_load_seen_cache()
	events=Events.entries(Game.s)
	hunts=Hunts.routes(Game.s)
	dishes=Game.Chef.entries(Game.s)
	if Game.s.world.has("law_seed"):local=Laws.profile(Game.s.seed_id)
	deck=Control.new()
	UI.place(self,deck,UI.RECT,Control.MOUSE_FILTER_IGNORE)
	_open(0,0 if local else maxi(0,Book.recommended(Game.s)))


func _load_seen_cache()->void:
	_seen_bytes=PackedByteArray()
	_cave_dims=Vector2i.ZERO
	var w:Variant=Game.s.get("world",{})
	if not w is Dictionary:return
	var layout:Variant=w.get("continent",{})
	if layout is Dictionary and int(layout.get("version",0))==1:
		_cave_dims=Cave.dimensions(Game.cave_seed(),bool(layout.get("story",false)))
	else:
		_cave_dims=Vector2i(Cave.WIDTH,Cave.DEPTH)
	var b64:=str(w.get("seen",""))
	if not b64.is_empty():
		_seen_bytes=Marshalls.base64_to_raw(b64)


func _tile_surveyed(x:int,y:int)->bool:
	if _seen_bytes.is_empty() or _cave_dims.x<=0 or _cave_dims.y<=0:return false
	if _seen_bytes.size()<_cave_dims.x*(_cave_dims.y+1):return false
	var col:=x+_cave_dims.x/2
	if col<0 or col>=_cave_dims.x or y<0 or y>_cave_dims.y:return false
	var idx:=y*_cave_dims.x+col
	return idx>=0 and idx<_seen_bytes.size() and _seen_bytes[idx]!=0


func _room_discovered(room_id:String)->bool:
	if room_id.is_empty():return false
	var sites:Variant=Game.s.get("world",{}).get("sites",{})
	if not sites is Dictionary:return false
	var prog:Variant=sites.get("progress",{})
	if not prog is Dictionary or not prog.has(room_id):return false
	var row:Variant=prog[room_id]
	return row is Dictionary and (bool(row.get("open",false)) or bool(row.get("looted",false)))


func _is_discovered(p:int,idx:int,data:Dictionary)->bool:
	if data.is_empty():return false
	var s:Dictionary=Game.s
	var w:Dictionary=s.get("world",{})
	var atlas:Dictionary=w.get("atlas",{})
	match p:
		0:
			if local:
				if idx<2:
					if bool(data.get("done",false)):return true
					if data.has("x") and data.has("y") and _tile_surveyed(int(data.x),int(data.y)):return true
					return false
				# Row 2: planet orbit current — revealed once at least one local law or district is charted
				if (atlas.get("law_discoveries",{}) as Dictionary).size()>0:return true
				if (atlas.get("done",{}) as Dictionary).size()>0:return true
				if (atlas.get("local_tales",{}) as Dictionary).has(str(6+int(local.get("current",0)))):return true
				return false
			return bool(data.get("done",false))
		1:
			if bool(data.get("done",false)):return true
			if data.has("x") and data.has("y") and _tile_surveyed(int(data.x),int(data.y)):return true
			return false
		2:
			if bool(data.get("done",false)):return true
			if _room_discovered(str(data.get("room",""))):return true
			if data.has("x") and data.has("y") and _tile_surveyed(int(data.x),int(data.y)):return true
			return false
		3:
			if bool(data.get("done",false)):return true
			var dish_id:=str(data.get("id",""))
			if (atlas.get("traces",{}) as Dictionary).has("dish/"+dish_id):return true
			var dinner:Variant=s.get("dinner",{})
			if dinner is Dictionary and str(dinner.get("private_order",{}).get("id",""))==dish_id:return true
			var salvage:Dictionary=w.get("salvage",{})
			var bed:String=Game.Chef.BEDS[idx] if idx>=0 and idx<Game.Chef.BEDS.size() else ""
			if idx in [1,2,4] and not bed.is_empty() and salvage.has(bed):return true
			if idx in [0,3] and not Game.Chef.samples(s,idx).is_empty():return true
			if idx==5 and salvage.has("pearls") and not Game.Chef.samples(s,5).is_empty():return true
			return false
		4:
			if bool(data.get("ready",false)) or bool(data.get("claimed",false)) or bool(data.get("done",false)):return true
			var key:=str(data.get("key",""))
			return not key.is_empty() and (s.get("discoveries",{}) as Dictionary).has(key)
		5:
			if bool(data.get("done",false)):return true
			var cur_port:=int(w.get("district",-1))
			if int(data.get("port",-2))==cur_port:
				if data.has("x") and data.has("y") and _tile_surveyed(int(data.x),int(data.y)):return true
				var lb:Variant=s.get("dive",{}).get("lifeboat",{})
				if lb is Dictionary and int(lb.get("phase",0))>0:return true
			return false
		6:
			if bool(data.get("done",false)):return true
			var cur_port:=int(w.get("district",-1))
			if int(data.get("port",-2))==cur_port:
				if data.has("x") and data.has("y") and _tile_surveyed(int(data.x),int(data.y)):return true
				var row_id:=str(data.get("id",""))
				var dive:Variant=s.get("dive",{})
				if dive is Dictionary:
					if str(dive.get("trials",{}).get("id",""))==row_id:return true
					if str(dive.get("hidden",{}).get("id",""))==row_id:return true
			return false
		7:
			return bool(data.get("done",false)) or int(data.get("step",0))>0
	return false


func _tabs()->Array:
	if local:return [0,7,1,2,3,6,4]
	return [0,1,2,3,6,4,5] if Game.s.world.atlas.required else [0,1,2,3,6,4]


func _turn(step:int)->void:
	var tabs:=_tabs()
	_open(tabs[posmod(tabs.find(page)+step,tabs.size())])


func _open(index:int,pick:=0)->void:
	page=index if index in _tabs() else 0
	if page==0:
		rows=[]
		if local:
			for family:int in [local["trait"],local.other]:
				var info:={"family":family,"title":Laws.NAMES[family],"icon":Laws.MINERALS[family],"hint":Laws.ACTIONS[family],"color":Laws.TINT[family],"guide":Laws.guide(Game.s,family)}
				var mark:Array=Game.s.world.get("law_marks",{}).get(str(family),[])
				if mark.size()==2:
					info.x=mark[0]
					info.y=mark[1]
				info.done=Game.s.world.atlas.get("law_discoveries",{}).has(str(family))
				rows.append(info)
			rows.append({"title":Laws.ORBITS[local.current],"icon":"ship","hint":Laws.CURRENT_RULES[local.current],"color":TEAL})
		else:
			for i in Book.size(Game.s):
				rows.append({"title":Book.TITLES[i],"y":TOPS[i],"done":Book.solved(Game.s,i),"icon":["signal","pearls","antitoxin","cinder","core","oxygen","drill","lamp"][i],"hint":Book.HINTS[i]})
	elif page==1:rows=events
	elif page==2:rows=hunts
	elif page==3:rows=dishes
	elif page==5:rows=Boats.manifest(Game.s)
	elif page==6:
		rows=Trials.manifest(Game.s)
		var cache:=Cache.entry(Game.s)
		if not cache.is_empty():rows.append(cache)
	elif page==7:rows=Game.PlanetStories.entries(Game.s)
	else:
		rows=Game.Commissions.offers(Game.s)
		rows.sort_custom(func(a,b):return int(a.ready)*3+int(a.claimed)*2>int(b.ready)*3+int(b.claimed)*2)
		for row in rows:
			row.hint=row["from"]+" · 首次完成后任选一份回报"
			row.done=row.claimed
			if row.ready:row.color=GOLD
	selected=clampi(pick,0,maxi(0,rows.size()-1))
	_refresh()


func _choose(idx:int)->void:
	if rows.is_empty():return
	selected=posmod(idx,rows.size())
	_refresh()


func _next_mark()->int:
	if rows.is_empty():return 0
	var target:int=rows[selected].get("x",0)
	var w:Dictionary=Game.s.world
	var stops:=Cave.docks(Cave.dimensions(Game.cave_seed(),w.continent.story).x/2)
	var shaft:=0
	for here in stops:
		if absi(target-here)<absi(target-shaft):shaft=here
	return shaft


func _enter()->void:
	if rows.is_empty() or not _is_discovered(page,selected,rows[selected]):return
	if page==0:
		if local:
			if selected==2:bench.emit()
			else:_open(1)
		elif selected>=5:_open(5,selected-5)
		elif selected==4:_open(2)
		else:
			for k in events.size():
				if "event/"+events[k].id in Book.TRACKS[selected]:
					_open(1,k)
					break
	elif page==3:closed.emit()


func _claim(cash:bool)->void:
	if page!=4 or rows.is_empty() or not _is_discovered(page,selected,rows[selected]):return
	var row:Dictionary=rows[selected]
	if not Game.Commissions.take(Game,row.key,cash):return
	row.claimed=true
	row.done=true
	row.ready=false
	_refresh()


func _input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.pressed and Rect2(359,190,445,514).has_point(get_local_mouse_position()):
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			get_viewport().set_input_as_handled()
			_choose(selected+(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_ESCAPE,KEY_P:closed.emit()
		KEY_LEFT,KEY_Q:_turn(-1)
		KEY_RIGHT,KEY_E:_turn(1)
		KEY_UP,KEY_W:_choose(selected-1)
		KEY_DOWN,KEY_S:_choose(selected+1)
		KEY_Z:bench.emit()
		KEY_X:
			if page==0 and not local and selected>=5:
				if not rows.is_empty() and _is_discovered(page,selected,rows[selected]):
					_open(6,selected-5)
			else:_claim(false)
		KEY_R:_claim(true)
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:_enter()


func _refresh()->void:
	UI.clear(deck)
	var tabs:=_tabs()
	for col in tabs.size():
		var i:int=tabs[col]
		var tab:String="星球" if i==0 and local else TABS[i]
		var chip:=Ink.key(deck,Rect2(352+112*col,94,111,52),_open.bind(i),tab+"   ← / →",_draw_tab.bind(i,tab))
		chip.mark=(i==4 and Game.Commissions.pending(Game.s)) or (i==0 and Game.Districts.needs_route(Game.s))
	Ink.link(deck,Rect2(1140,95,126,49),"repair","遗物",bench.emit,"遗物工坊    Z",GOLD,22)
	Ink.key(deck,Rect2(1281,91,61,58),closed.emit,"合上   P / Esc",func(c):Ink.text(c,Vector2(13,38),"×",34,GOLD if c.is_hovered() else FOG,45))
	first=clampi(selected-3,0,maxi(0,rows.size()-8))
	for i in range(first,mini(rows.size(),first+8)):
		var y:=226+(i-first)*mini(74,464/clampi(rows.size(),1,8))
		var tip_text:String=rows[i].hint if _is_discovered(page,i,rows[i]) else "???"
		var line:=Ink.key(deck,Rect2(375,y,399,52),_choose.bind(i),tip_text,_draw_entry.bind(i))
		line.name="Record"+str(i)
	if rows.size():
		var r:Dictionary=rows[selected]
		if _is_discovered(page,selected,r):
			var label:=""
			var hint:=""
			match page:
				0:
					if not local and selected>=5:
						Ink.main(deck,Rect2(837,578,208,68),"ship","追踪船员",_open.bind(5,selected-5),"救援地点    Enter")
						Ink.main(deck,Rect2(1062,578,209,68),"drill","实地寻访",_open.bind(6,selected-5),"另一条航路    X")
						queue_redraw()
						return
					label="查看考察" if local or selected!=4 else "追踪巢穴"
					if local and selected==2:label="遗物工坊"
					hint=label+"    Enter"
				3:
					label="回到地表"
					hint="前往地表准备营业"
				4:
					if r.ready:
						Ink.main(deck,Rect2(837,578,208,68),"pack","收物资",_claim.bind(false),"只领物资，放弃星币    X")
						Ink.main(deck,Rect2(1062,578,209,68),"coin","收星币",_claim.bind(true),"只领星币，放弃物资    R")
			if not label.is_empty():Ink.main(deck,Rect2(911,578,307,68),"compass" if page!=3 else "dinner",label,_enter,hint)
	queue_redraw()


static func _location(x:int)->String:
	return "中央井" if x==0 else ("东" if x>0 else "西")+str(absi(x))+" 井"


func _draw_tab(c:Button,i:int,title:String)->void:
	var tone:=GOLD if i==page or c.is_hovered() else FOG
	Cast.item(c,Vector2(23,26),ICONS[i],2.3)
	Ink.text(c,Vector2(42,34),title,21,tone,70)
	if i==page:c.draw_rect(Rect2(7,47,95,3),tone)


func _draw_entry(c:Button,i:int)->void:
	var data:Dictionary=rows[i]
	var active:=selected==i
	var discovered:=_is_discovered(page,i,data)
	var lit:bool=discovered and bool(data.get("done",false))
	var ink:=GOLD if active or c.is_hovered() else (WHITE if discovered else FOG)
	if active or c.is_hovered():
		c.draw_colored_polygon(PackedVector2Array([Vector2(6,9),Vector2(378,3),Vector2(390,25),Vector2(376,48),Vector2(10,46),Vector2(0,25)]),Color("f3dfad") if active else Color("f6e9cc"))
	if not discovered:
		c.draw_circle(Vector2(26,25),5.5,Color(FOG,0.45),false,1.8)
		Ink.text(c,Vector2(52,34),"???",22,ink,211)
		Ink.text(c,Vector2(264,34),"???",20,Color(FOG,0.72),92,UI.RIGHT)
		return
	if lit:c.draw_polyline(PackedVector2Array([Vector2(19,25),Vector2(25,31),Vector2(35,18)]),TEAL,3)
	else:
		var dot_col:Color=data.get("color",ink)
		if dot_col.get_luminance()>0.45:dot_col=dot_col.darkened(0.35)
		c.draw_circle(Vector2(26,25),6,dot_col,active,-1 if active else 2)
	Ink.text(c,Vector2(52,34),data.title,22,ink,211)
	if data.get("ready",false):Ink.text(c,Vector2(282,34),"可领",19,GOLD,74,UI.RIGHT)
	if page==7:
		for point:int in data.total:
			var x:=284+point*13
			c.draw_rect(Rect2(x,23,8,8),TEAL if point<data.step else STITCH)
		return
	var number:int=data.get("y",data.get("depth",0))
	if number>0:
		var subtitle:="巢穴" if page==0 and i==4 else str(Game.depth_meters(number))+" m"
		Ink.text(c,Vector2(264,34),subtitle,20,TEAL if lit else FOG,92,UI.RIGHT)


func _process(dt:float)->void:
	if Game.settings.motion:
		elapsed+=dt
		queue_redraw()


func _text(x:int,y:int,label:String,px:=22,color:=WHITE,width:=429,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
	Ink.text(self,Vector2(x,y),label,px,color,width,align,false)


func _paragraph(y:int,copy:String,tone:=WHITE)->int:
	var line:=""
	for ch in copy:
		if ch=="\n" or (UI.FONT.get_string_size(line+ch,0,-1,21).x>420 and ch not in ["。","、","，","！"]):
			_text(847,y,line,21,tone,450)
			line=""
			y+=33
		if ch!="\n":line+=ch
	_text(847,y,line,21,tone,450)
	return y+35


func _draw_mystery_badge(center:Vector2)->void:
	for k in 14:
		var a:=k*PI/7.0
		draw_line(center+Vector2.from_angle(a)*41.0,center+Vector2.from_angle(a)*46.0,STITCH,3.0)
	draw_circle(center,35.0,Color("e8d6b2"),true,-1,true)
	draw_arc(center,35.0,0.0,TAU,40,Color("7d5830",0.85),2.2,true)
	draw_arc(center,29.0,0.0,TAU,36,Color("9c794e",0.55),1.2,true)
	Ink.text(self,Vector2(center.x-24.0,center.y+14.0),"?",40,GOLD,48.0,UI.CENTER,false)


func _shaft()->void:
	for band in 5:
		var y:=166+band*102
		var facet:int=[0,4,9,15,14][band]
		var bank:Texture2D=DEPTH_ART[facet/4]
		var size:=bank.get_size()*.5
		var uv:=Rect2(size*Vector2(facet%2+.084,facet%4/2+.15),size*Vector2(.823,.66))
		draw_texture_rect_region(bank,Rect2(108,y,233,103),uv,Color(1,1,1,.84))
		for jj in 9:
			var veil:=Color("1a1109",.48*(1.0-jj/9.0))
			draw_rect(Rect2(108,y+jj*3,233,3),veil)
			draw_rect(Rect2(108,y+99-jj*3,233,3),veil)
	draw_rect(Rect2(108,166,68,512),Color("1a1109c2"))
	var world_tiles:int=Cave.dimensions(Game.cave_seed(),Game.s.world.continent.story).y if Game.s.world.has("continent") else 180
	for i in 20:
		var p:=Vector2(116,182+25*i)
		draw_line(p,p+Vector2(14 if i%4==0 else 7,0),Color("e8d2a8bb"),2)
		if i%4==0:
			var tile_mark:int=roundi(float(i)*float(world_tiles)/20.0)
			_text(132,int(p.y+6),str(Game.depth_meters(tile_mark)),14,Ink.Ivory,46)
	var discovered:=(not rows.is_empty()) and _is_discovered(page,selected,rows[selected])
	if not discovered:
		# Neutral uncalibrated shaft state — never leak secret target depths
		draw_rect(Rect2(176,166,165,512),Color("1a1109",0.34))
		draw_line(Vector2(256,166),Vector2(256,204),Color("21150c"),6)
		draw_line(Vector2(256,166),Vector2(256,204),Color("8d6d48"),2.5)
		draw_circle(Vector2(256,206),5.0,Color("d6a45c",0.8))
		var badge_c:=Vector2(256,408)
		draw_circle(badge_c,42.0,Color("2b1b0e",0.76),true,-1,true)
		draw_arc(badge_c,42.0,0.0,TAU,40,Color("d6a45c",0.78),2.0,true)
		draw_arc(badge_c,35.0,0.0,TAU,36,Color("d6a45c",0.34),1.2,true)
		Ink.text(self,Vector2(badge_c.x-24.0,badge_c.y+12.0),"?",36,Color("f5dfa8"),48.0,UI.CENTER,false)
		Ink.text(self,Vector2(186,476),"???",18,Color("f5dfa8",0.88),140.0,UI.CENTER,false)
		return
	var depth:=0
	if not rows.is_empty():depth=rows[selected].get("y",rows[selected].get("depth",38+selected*34))
	if page==4:depth=clampi(9+selected*6,10,145)
	var frac:float=clampf(float(depth)/float(maxi(1,world_tiles)),0.0,1.0)
	var end:=Vector2(236,clampi(182+roundi(frac*460.0),206,646))
	draw_line(Vector2(236,166),end,Color("21150c"),8)
	draw_line(Vector2(236,166),end,Color("d68952"),4)
	for yy in range(175,int(end.y)-8,21):draw_rect(Rect2(232,yy,8,4),Color("f2c26b"))
	for i in 3:draw_circle(end,48-10*i,Color("f5d28016"))
	draw_arc(end,39+sin(elapsed*2)*3,0,TAU,36,Color("f7dba09a"),1.5)
	Cast.chef(self,end+Vector2(0,23),elapsed,1,"idle","drill",2.2)


func _draw()->void:
	draw_rect(UI.RECT,Color("160e07d6"))
	Ink.console_frame(self,Rect2(75,65,1288,683),0.96,Ink.Aqua,Ink.Brass)
	draw_line(Vector2(105,154),Vector2(1330,154),STITCH,1.5)
	_text(120,132,D.NAMES[Game.s.world.district],31,GOLD,250)
	_shaft()
	draw_line(Vector2(799,184),Vector2(799,670),STITCH,2)
	var label:String=["行星档案" if local else "飞行记录","地层来讯","巢穴踪迹","食客的心愿","地层委托","求救信号","实地寻访","行星来信"][page]
	_text(397,202,label,24,TEAL,325)
	if rows.size()>8:
		draw_rect(Rect2(777,232,3,448),STITCH)
		draw_rect(Rect2(776,232+int(448.0*first/rows.size()),5,int(448.0*8/rows.size())),TEAL)
	if rows.is_empty():
		if page==2 and Game.s.world.get("sites",{}).has("layout"):
			_paragraph(344,L10n.t("本区没有深层巢穴。可到其他矿区追猎。"),FOG)
		else:_paragraph(344,"从这里下井一次，就能收到本区的巢穴方位。",FOG)
		return
	var data:Dictionary=rows[selected]
	if not _is_discovered(page,selected,data):
		_draw_mystery_badge(Vector2(888,237))
		_text(960,248,"???",31,FOG,331)
		draw_line(Vector2(847,308),Vector2(1282,308),STITCH,2)
		_text(847,355,"???",23,TEAL,429)
		_paragraph(405,"???",FOG)
		_text(847,472,"???",21,Color(FOG,0.78),429)
		return
	var badge:String=data.get("icon","relic")
	if page==1:badge=data.get("prize","relic")
	elif page==2:badge=["armor","core","crystal"][selected]
	elif page==3:badge=data.dish
	elif page==4:badge="pack"
	for k in 14:
		var a:=k*PI/7
		draw_line(Vector2(888,237)+Vector2.from_angle(a)*41,Vector2(888,237)+Vector2.from_angle(a)*46,STITCH,3)
	if page==5:Cast.guest(self,Vector2(888,268),elapsed,Boats.FACES[selected],1,"idle",2.3)
	else:Cast.item(self,Vector2(888,237),badge,4.8)
	_text(960,248,data.title,31,WHITE,331)
	draw_line(Vector2(847,308),Vector2(1282,308),STITCH,2)
	var y:=355
	if page==0:
		if local:
			y=_paragraph(y,data.hint)
			if selected==2:
				var trait_lbl:String=Laws.NAMES[local["trait"]] if rows.size()>0 and _is_discovered(0,0,rows[0]) else "???"
				var other_lbl:String=Laws.NAMES[local.other] if rows.size()>1 and _is_discovered(0,1,rows[1]) else "???"
				y=_paragraph(y+14,"行星特征  "+trait_lbl+" · "+other_lbl,TEAL)
				var gear_lbl:String=local.gear if rows.size()>1 and _is_discovered(0,1,rows[1]) else Laws.GEAR[local["trait"]]
				_paragraph(y+9,"随船建议  "+gear_lbl,GOLD)
			else:
				var fam:int=int(data.get("family",local["trait"]))
				y=_paragraph(y+14,data.get("guide",""),TEAL)
				_paragraph(y+9,"随船建议  "+Laws.GEAR[fam],GOLD)
		else:
			y=_paragraph(y,Book.SIGNALS[selected] if data.done else data.hint)
			if selected>=5:
				var other:Dictionary=Trials.manifest(Game.s)[selected-5]
				var crew:Dictionary=Boats.manifest(Game.s)[selected-5]
				var crew_lbl:String="%s %d 米"%[D.NAMES[crew.port],Game.depth_meters(crew.y)] if _is_discovered(5,selected-5,crew) else "???"
				var trial_lbl:String="%s %d 米"%[D.NAMES[other.port],Game.depth_meters(other.y)] if _is_discovered(6,selected-5,other) else "???"
				_paragraph(y+14,"%s  或  %s"%[crew_lbl,trial_lbl],TEAL)
			_text(846,540,"记忆已修复" if data.done else "尚未解读",21,GOLD)
	elif page==7:
		_text(847,346,data.field,21,TEAL)
		y=_paragraph(389,data.note,FOG)
		y=_paragraph(y+7,data.hint)
		if not data.locked:_paragraph(y+8,data.reward,GOLD)
	elif page==6:
		_text(847,350,D.NAMES[data.port]+"  "+_location(data.x)+"  "+str(Game.depth_meters(data.y))+" 米",22,TEAL)
		y=_paragraph(397,data.note if data.done else data.hint)
		_paragraph(y+10,("已带回 " if data.done else "回礼 ")+data.reward,GOLD)
		if not data.done:
			if data.port>D.unlocked(Game.s):_text(847,572,"修复船体后可前往",21,FOG)
			elif Rig.depth_limit(Game.s)<=data.get("max_y",data.y) or Game.attr("rope")<data.get("reach",data.y+1):
				_text(847,572,"建议绳长 %d 米  钻头需穿过 %d 米"%[Game.depth_meters(int(data.get("reach",data.y+1))),Game.depth_meters(int(data.get("max_y",data.y)))],20,GOLD)
			elif Game.s.evening:_text(847,618,"清晨可出发",21,FOG)
	elif page==5:
		_text(847,350,D.NAMES[data.port]+"  "+_location(data.x)+"  "+str(Game.depth_meters(data.y))+" 米",22,TEAL)
		y=_paragraph(394,data.name+"   "+(Boats.NOTES[selected] if data.done else data.hint))
		_paragraph(y+9,data.perk,GOLD)
		if data.done:_text(847,624,"已登船",23,TEAL)
		elif data.port>D.unlocked(Game.s):_text(847,624,"修复船体后可前往",21,FOG)
		elif Game.s.evening:_text(847,624,"清晨可出发",21,FOG)
	elif page==4:
		_text(848,348,data["from"]+"  "+("回报已领" if data.done else "首次发现"),21,TEAL)
		if data.ready and Game.Commissions.SALVAGE.any(func(id):return data["items"].has(id)):
			y=_paragraph(391,"在巢里找到了坠船残骸。选物资就把缺件送到船坞，选星币仍可去找地层首领。")
		elif data.ready or data.done:y=_paragraph(391,data.note)
		else:y=_paragraph(391,"完成「"+data.title+"」并平安返航，或在晚市交付对应私房菜。",FOG)
		if data.done:_text(847,527,"已收星币" if Game.s.commissions[data.key]=="cash" else "已收物资",23,GOLD)
		else:
			_paragraph(497,Game.cost_text(data["items"]),GOLD)
			_text(847,565,"或  %d 星币（仅选一份）"%data.price,20,FOG)
	elif page==3:
		y=_paragraph(y,data.hint)
		y=_paragraph(y+12,"随行餐  "+data.bonus,TEAL)
		_paragraph(y+18,"开店招待这位客人即可解锁。" if not data.done else "已收录至随行餐清单。",GOLD)
	else:
		_text(846,353,_location(data.x)+"  地下 %d 米"%Game.depth_meters(data.y),23,TEAL)
		y=_paragraph(406,data.hint)
		if page==2:
			y=_paragraph(y+6,L10n.t("开箱后按 N 或点封印")+"  "+data.trait,TEAL)
			var part:=Game.Commissions.wreck_part(Game.s,data.id)
			if part!="" and Game.s.world.district==0:
				_text(846,618,"委托物资可换"+Game.item_name(part),20,TEAL)
		if Rig.depth_limit(Game.s)<data.y or Game.attr("rope")<data.y+1:_text(846,572,"出发前检查绳长和深层抗压罩",20,GOLD)
		elif data.done:_text(846,572,"本区已完成",20,GOLD)
		elif page==2:_text(846,572,data.reward,20,GOLD)
		if Game.s.evening:_text(846,632,"清晨可出发",21,FOG)
