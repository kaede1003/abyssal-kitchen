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
const TEAL:=Color("84e5d2")
const GOLD:=Color("ffcb81")
const WHITE:=Color("fff1d8")
const FOG:=Color("a3bbcb")
const STITCH:=Color("365366")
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


func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp:=ShaderMaterial.new()
	crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	material=crisp
	events=Events.entries(Game.s)
	hunts=Hunts.routes(Game.s)
	dishes=Game.Chef.entries(Game.s)
	if Game.s.world.has("law_seed"):local=Laws.profile(Game.s.seed_id)
	deck=Control.new()
	UI.place(self,deck,UI.RECT,Control.MOUSE_FILTER_IGNORE)
	_open(0,0 if local else maxi(0,Book.recommended(Game.s)))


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
				var info:={"title":Laws.NAMES[family],"icon":Laws.MINERALS[family],"hint":Laws.ACTIONS[family],"color":Laws.TINT[family],"guide":Laws.guide(Game.s,family)}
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
		rows.sort_custom(func(a,b):return int(a.ready)*2-int(a.claimed)>int(b.ready)*2-int(b.claimed))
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
	if rows.is_empty():return
	if page==0:
		if local:
			if selected==2:bench.emit()
			elif not Game.s.evening and rows[selected].has("x"):berth.emit(_next_mark())
			else:_open(1)
		elif selected>=5:_open(5,selected-5)
		elif selected==4:_open(2)
		else:
			for k in events.size():
				if "event/"+events[k].id in Book.TRACKS[selected]:
					_open(1,k)
					break
	elif page in [5,6,7] and not Game.s.evening and not rows.is_empty():
		var r:Dictionary=rows[selected]
		if r.done or r.get("locked",false) or not r.has("port") or r.port>D.unlocked(Game.s):return
		if r.port!=Game.s.world.district and not Game.move_district(r.port):return
		berth.emit(r.get("x",Game.s.site_x))
	elif page in [1,2] and rows.size() and not Game.s.evening:berth.emit(_next_mark())
	elif page==3:closed.emit()


func _claim(cash:bool)->void:
	if page!=4:return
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
			if page==0 and not local and selected>=5:_open(6,selected-5)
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
		var line:=Ink.key(deck,Rect2(375,y,399,52),_choose.bind(i),rows[i].hint,_draw_entry.bind(i))
		line.name="Record"+str(i)
	if rows.size():
		var label:=""
		var hint:=""
		var r:Dictionary=rows[selected]
		match page:
			0:
				if not local and selected>=5:
					Ink.main(deck,Rect2(837,604,208,74),"ship","追踪船员",_open.bind(5,selected-5),"救援地点    Enter")
					Ink.main(deck,Rect2(1062,604,209,74),"drill","实地寻访",_open.bind(6,selected-5),"另一条航路    X")
					queue_redraw()
					return
				label="查看考察" if local or selected!=4 else "追踪巢穴"
				if local and selected==2:label="遗物工坊"
				elif local and not Game.s.evening and r.has("x"):label="前往"+_location(_next_mark())
				hint=label+"    Enter"
			1,2:
				if not Game.s.evening:
					var site:=_next_mark()
					label=("已在"+_location(site) if site==Game.s.site_x else "前往"+_location(site))
					hint="前往最近的井口，不耗燃料    Enter"
			3:
				label="回到地表"
				hint="晚市备菜时预约"
			4:
				if r.ready:
					Ink.main(deck,Rect2(837,604,208,74),"pack","收物资",_claim.bind(false),"只领物资，放弃星币    X")
					Ink.main(deck,Rect2(1062,604,209,74),"coin","收星币",_claim.bind(true),"只领星币，放弃物资    R")
			5,6,7:
				if not r.done and not r.get("locked",false) and r.has("port") and not Game.s.evening and r.port<=D.unlocked(Game.s):
					label="前往"+D.NAMES[r.port]
					hint=("前往"+_location(r.x) if r.has("x") else "前往目的地")+"    Enter"
		if not label.is_empty():Ink.main(deck,Rect2(911,612,307,76),"compass" if page!=3 else "dinner",label,_enter,hint)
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
	var lit:bool=data.get("done",false)
	var ink:=GOLD if active or c.is_hovered() else WHITE
	if active or c.is_hovered():
		c.draw_colored_polygon(PackedVector2Array([Vector2(6,9),Vector2(378,3),Vector2(390,25),Vector2(376,48),Vector2(10,46),Vector2(0,25)]),Color("294056") if active else Color("213449"))
	if lit:c.draw_polyline(PackedVector2Array([Vector2(19,25),Vector2(25,31),Vector2(35,18)]),TEAL,3)
	else:c.draw_circle(Vector2(26,25),6,data.get("color",ink),active,-1 if active else 2)
	Ink.text(c,Vector2(52,34),data.title,22,ink,211)
	if data.get("ready",false):Ink.text(c,Vector2(282,34),"可领",19,GOLD,74,UI.RIGHT)
	if page==7:
		for point:int in data.total:
			var x:=284+point*13
			c.draw_rect(Rect2(x,23,8,8),TEAL if point<data.step else STITCH)
		return
	var number:int=data.get("y",data.get("depth",0))
	if number>0:
		var subtitle:="巢穴" if page==0 and i==4 else str(number)+" m"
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


func _shaft()->void:
	for band in 5:
		var y:=170+band*105
		var facet:int=[0,4,9,15,14][band]
		var bank:Texture2D=DEPTH_ART[facet/4]
		var size:=bank.get_size()*.5
		var uv:=Rect2(size*Vector2(facet%2+.084,facet%4/2+.15),size*Vector2(.823,.66))
		draw_texture_rect_region(bank,Rect2(108,y,233,106),uv,Color(1,1,1,.76))
		for jj in 9:
			var veil:=Color("0a1526",.54*(1.0-jj/9.0))
			draw_rect(Rect2(108,y+jj*3,233,3),veil)
			draw_rect(Rect2(108,y+102-jj*3,233,3),veil)
	draw_rect(Rect2(108,170,56,526),Color("071623b7"))
	for i in 20:
		var p:=Vector2(116,186+26*i)
		draw_line(p,p+Vector2(14 if i%4==0 else 7,0),Color("a3caca9c"),2)
		if i%4==0:_text(132,int(p.y+6),str(i*10),15,FOG,41)
	var depth:=0
	if not rows.is_empty():depth=rows[selected].get("y",rows[selected].get("depth",38+selected*34))
	if page==4:depth=clampi(9+selected*6,10,145)
	var end:=Vector2(228,clampi(186+int(2.6*depth),210,658))
	draw_line(Vector2(228,169),end,Color("071225"),8)
	draw_line(Vector2(228,169),end,Color("d68952"),4)
	for yy in range(178,int(end.y)-8,21):draw_rect(Rect2(224,yy,8,4),GOLD)
	for i in 3:draw_circle(end,48-10*i,Color("72f5ea0e"))
	draw_arc(end,39+sin(elapsed*2)*3,0,TAU,36,Color("aaf9f18f"),1.5)
	Cast.chef(self,end+Vector2(0,23),elapsed,1,"idle","drill",2.2)
	_text(114,728,"深度  ·  米",18,FOG,220,UI.CENTER)


func _draw()->void:
	draw_rect(UI.RECT,Color("050918ce"))
	var ring:=PackedVector2Array([Vector2(75,109),Vector2(108,76),Vector2(466,76),Vector2(485,65),Vector2(961,65),Vector2(981,76),Vector2(1309,76),Vector2(1363,125),Vector2(1363,691),Vector2(1321,748),Vector2(115,748),Vector2(75,705)])
	draw_colored_polygon(ring,Color("101e30"))
	ring.append(ring[0])
	draw_polyline(ring,Color("09121f"),11)
	draw_polyline(ring,Color("77959b"),3)
	for yy in [154,700]:draw_line(Vector2(105,yy),Vector2(1330,yy),STITCH,2)
	_text(120,132,D.NAMES[Game.s.world.district],31,GOLD,250)
	_shaft()
	draw_line(Vector2(799,184),Vector2(799,675),STITCH,2)
	var label:String=["行星档案" if local else "飞行记录","地层来讯","巢穴踪迹","食客的心愿","地层委托","求救信号","实地寻访","行星来信"][page]
	_text(397,202,label,24,TEAL,325)
	if rows.size()>8:
		draw_rect(Rect2(777,232,3,448),STITCH)
		draw_rect(Rect2(776,232+int(448.0*first/rows.size()),5,int(448.0*8/rows.size())),TEAL)
	_text(395,729,Game.s.planet+"    ·    "+("暮色" if Game.s.evening else "白昼"),19,FOG,627)
	if rows.is_empty():
		if page==2 and Game.s.world.get("sites",{}).has("layout"):
			_paragraph(344,L10n.t("本区没有深层巢穴。可到其他矿区追猎。"),FOG)
		else:_paragraph(344,"从这里下井一次，就能收到本区的巢穴方位。",FOG)
		return
	var data:Dictionary=rows[selected]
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
			y=_paragraph(y+14,data.get("guide","行星特征   ·   "+local.name),TEAL)
			_paragraph(y+9,"随船建议   ·   "+local.gear,GOLD)
		else:
			y=_paragraph(y,Book.SIGNALS[selected] if data.done else data.hint)
			if selected in [0,1,2]:_paragraph(y+28,"获得图纸后，%d 级破层钻头可改用模组替代甲核。"%[2,4,6][selected],TEAL)
			elif selected>=5:
				var other:Dictionary=Trials.manifest(Game.s)[selected-5]
				var crew:Dictionary=Boats.manifest(Game.s)[selected-5]
				_paragraph(y+14,"%s %d 米   或   %s %d 米"%[D.NAMES[crew.port],crew.y,D.NAMES[other.port],other.y],TEAL)
			elif selected==4:_paragraph(y+24,L10n.t("在 80 米以下的大型遗迹开箱，再按 N 或点封印。"),TEAL)
			else:_paragraph(y+24,"深层观测能找出穿越碎石带的时机。",TEAL)
			_text(846,571,"记忆已修复" if data.done else "尚未解读",21,GOLD)
	elif page==7:
		_text(847,346,data.field,21,TEAL)
		y=_paragraph(389,data.note,FOG)
		y=_paragraph(y+7,data.hint)
		if not data.locked:_paragraph(y+8,data.reward,GOLD)
	elif page==6:
		_text(847,350,D.NAMES[data.port]+"  ·  "+_location(data.x)+"  ·  "+str(data.y)+" 米",22,TEAL)
		y=_paragraph(397,data.note if data.done else data.hint)
		_paragraph(y+10,("已带回  ·  " if data.done else "回礼  ·  ")+data.reward,GOLD)
		if not data.done:
			if data.port>D.unlocked(Game.s):_text(847,572,"修复船体后可前往",21,FOG)
			elif Rig.depth_limit(Game.s)<=data.get("max_y",data.y) or Game.attr("rope")<data.get("reach",data.y+1):
				_text(847,572,"建议绳长 %d 米  ·  钻头需穿过 %d 米"%[data.get("reach",data.y+1),data.get("max_y",data.y)],20,GOLD)
			elif Game.s.evening:_text(847,618,"清晨可出发",21,FOG)
	elif page==5:
		_text(847,350,D.NAMES[data.port]+"  ·  "+_location(data.x)+"  ·  "+str(data.y)+" 米",22,TEAL)
		y=_paragraph(394,data.name+"   "+(Boats.NOTES[selected] if data.done else data.hint))
		_paragraph(y+9,data.perk,GOLD)
		if data.done:_text(847,624,"已登船",23,TEAL)
		elif data.port>D.unlocked(Game.s):_text(847,624,"修复船体后可前往",21,FOG)
		elif Game.s.evening:_text(847,624,"清晨可出发",21,FOG)
	elif page==4:
		_text(848,348,data["from"]+"   ·   "+("回报已领" if data.done else "首次发现"),21,TEAL)
		if data.ready and Game.Commissions.SALVAGE.any(func(id):return data["items"].has(id)):
			y=_paragraph(391,"在巢里找到了坠船残骸。选物资就把缺件送到船坞，选星币仍可去找地层首领。")
		elif data.ready or data.done:y=_paragraph(391,data.note)
		else:y=_paragraph(391,"完成「"+data.title+"」并平安返航，或在晚市交付对应私房菜。",FOG)
		if data.done:_text(847,527,"已收星币" if Game.s.commissions[data.key]=="cash" else "已收物资",23,GOLD)
		else:
			_paragraph(497,Game.cost_text(data["items"]),GOLD)
			_text(847,565,"或  %d 星币    ·    仅选一份"%data.price,20,FOG)
	elif page==3:
		y=_paragraph(y,data.hint)
		y=_paragraph(y+12,"随行餐  ·  "+data.bonus,TEAL)
		_paragraph(y+18,"备菜时预约，招待这位客人。" if not data.done else "可在备菜或收摊时携带。",GOLD)
	else:
		_text(846,353,_location(data.x)+"     ·     地下 %d 米"%data.y,23,TEAL)
		y=_paragraph(406,data.hint)
		if page==2:
			y=_paragraph(y+6,L10n.t("开箱后按 N 或点封印")+"  ·  "+data.trait,TEAL)
			var part:=Game.Commissions.wreck_part(Game.s,data.id)
			if part!="" and Game.s.world.district==0:
				_text(846,618,"委托物资可换"+Game.item_name(part),20,TEAL)
		if Rig.depth_limit(Game.s)<data.y or Game.attr("rope")<data.y+1:_text(846,572,"出发前检查绳长和破层钻头",20,GOLD)
		elif data.done:_text(846,572,"本区已完成",20,GOLD)
		elif page==2:_text(846,572,data.reward,20,GOLD)
		if Game.s.evening:_text(846,650,"清晨可出发",21,FOG)
