extends Control
## Surface field guide. Only report approach shafts and entry bands.
## Never call Cave.setup here. A preview must not stamp tunnels, seed loot,
## or count a visit to an unexplored district.
signal back
signal berth(shaft:int)
signal supply(id:String)
const B=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const L=preload("res://game/ui/ledger.gd")
const Cast=preload("res://game/art/cast.gd")
const Cave=preload("res://game/world/caverns.gd")
const District=preload("res://game/field/district_sites.gd")
const Layers=preload("res://game/world/habitats.gd")
const Ink=preload("res://game/world/survey_ink.gd")
const Kit=preload("res://game/core/outfit.gd")
const Art=preload("res://game/field/artwork.gd")
const Records=preload("res://game/field/note_records.gd")
const Inlays=preload("res://game/core/inlays.gd")
const GROUND:=Color("112332")
const DARK:=Color("081522")
const LINE:=Color("426775")
const STRIDE:=36
var bands:Array[Dictionary]=[]
var selected:=0
var side:=0
var rows:Array[Button]=[]
var paper:Control
var time:=0.
var owned:=0
var deep:=0


# Use the actual persistent layout when available. For an unvisited field,
# generate only its land reservations and determine which ruins are relays.
static func _layout(cave:Cave,world:Dictionary,chart:Dictionary)->Dictionary:
	var recorded:Dictionary=world.get("sites",{})
	if recorded.has("layout"):return recorded
	var land:=Cave.Land.new(cave,chart.chart.beds)
	var data:={"layout":[[1,-4,3,-1,0]],"retrofitted":false}
	for hall in land.halls:
		data.layout.append([hall.id,hall.x,hall.y,hall.side,hall.style])
	District.prepare(cave,world,data)
	return data


static func approach_chart()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if not Inlays.enabled(Game.s):return result
	var world:Dictionary=Game.s.world
	var c:=Cave.new()
	c.seed_id=Game.cave_seed()
	c.continental=true
	var dim:=Cave.dimensions(c.seed_id,world.continent.story)
	c.depth=dim.y
	c.half_width=dim.x/2
	c.ceiling=c.depth-24
	c.gate=Vector2i(Cave.vault_column(c.seed_id,true),c.ceiling)
	c.stops=Cave.docks(c.half_width)
	c.relief_seed=1+posmod(hash(Vector2i(world.continent.relief,c.seed_id)),99999999)
	Layers.configure(c.seed_id,dim.x,dim.y,world.continent.story,world.continent.get("routes",0))
	var chart:=Layers.layers(c.seed_id)
	var sites:=_layout(c,world,chart)
	for k in chart.zones.size():
		var zone:int=chart.zones[k]
		var row:={"zone":zone,"start":chart.starts[k],"end":chart.starts[k+1]-1,"routes":[],"done":Inlays.has(Game.s,zone)}
		for p in sites.layout:
			if p[0]<=1 or (int(p[0])+1)/2!=zone or sites.get("trail",{}).has("R%03d"%p[0]):continue
			# Stay on the entry side. The well beyond the chest is often
			# closer to it but leaves no path through the actual puzzle.
			var shaft:=0
			for dock in c.stops:
				if (p[1]-dock)*p[3]<0:continue
				if absi(dock-p[1])<absi(shaft-p[1]):shaft=dock
			var y:int=p[2]+6
			var bit:=0
			var rope:=1
			while bit<Kit.LIMIT.size()-1 and Kit.LIMIT[bit]<=y:bit+=1
			while rope<4 and Game.rope_range(rope)<y+absi(p[1]-shaft)+12:rope+=1
			var progress:Dictionary=sites.get("progress",{}).get("R%03d"%p[0],{})
			row.routes.append({"shaft":shaft,"depth":y,"bit":bit,"rope":rope,"looted":progress.get("looted",false)})
		result.append(row)
	return result


func _ready()->void:
	bands=approach_chart()
	if bands.is_empty():return
	deep=Inlays.deep_count(Game.s)
	selected=-1
	var best:=-1
	for i in bands.size():
		var row:Dictionary=bands[i]
		if row.done:owned+=1
		var score:=-1
		for path in row.routes:
			# Reachable, unclaimed deep inlays are the first destination.
			# An early-game crew sees a task it can tackle now instead.
			var priority:=int(not row.done)*4+int(_shortage(path)=="")*2+int(path.depth>=101)
			score=maxi(score,priority)
		if score>best:
			best=score
			selected=i
		var button:=B.key(self,Rect2(117,147+STRIDE*i,456,STRIDE),_choose.bind(i),
			Layers.NAMES[row.zone]+"  ·  "+Inlays.TASK[row.zone]+"     W / S",_row.bind(i))
		rows.append(button)
	B.key(self,Rect2(948,69,306,57),_next_deep,"查找深度超过 100 米的遗迹    Tab",func(b):
		B.text(b,Vector2(11,38),"深层镶片 ×%d"%deep,22,B.White if b.is_hovered() else B.Gold,295)
		if b.is_hovered():b.draw_line(Vector2(11,49),Vector2(165,49),B.Gold,2.)
	).name="Deep"
	B.link(self,Rect2(126,69,190,57),"journal","深井航记",back.emit,"返回    Esc",B.Aqua,23)
	B.key(self,Rect2(1270,67,58,52),back.emit,"返回    Esc",func(b):
		B.text(b,Vector2(10,38),"×",36,B.Gold if b.is_hovered() else B.Fog,40,UI.CENTER))
	paper=UI.layer(self)
	_choose(maxi(selected,0))


func _shortage(route:Dictionary)->String:
	if Kit.level(Game.s,"bit")<route.bit:return "bit"
	if Game.s.gear.rope<route.rope:return "rope"
	return ""


func _choose(index:int)->void:
	selected=posmod(index,bands.size())
	var paths:Array=bands[selected].routes
	side=0
	for i in paths.size():
		if absi(paths[i].shaft-Game.s.site_x)<absi(paths[side].shaft-Game.s.site_x):side=i
	_refresh()


func _next_deep()->void:
	var fallback:=-1
	for q in bands.size():
		var index:=posmod(selected+1+q,bands.size())
		var row:=bands[index]
		if row.routes.is_empty() or row.routes[0].depth<101:continue
		if not row.done:
			_choose(index)
			return
		if fallback<0:fallback=index
	if fallback>=0:_choose(fallback)


func _select_side(index:int)->void:
	var count:int=bands[selected].routes.size()
	if count>1:
		side=posmod(index,count)
		_refresh()


func _travel()->void:
	var paths:Array=bands[selected].routes
	if paths.is_empty() or Game.s.evening:return
	berth.emit(paths[side].shaft)


func _equipment()->void:
	var paths:Array=bands[selected].routes
	if paths.is_empty():return
	var id:=_shortage(paths[side])
	if not id.is_empty():supply.emit(id)


func _tune()->void:
	var zone:int=bands[selected].zone
	if not Inlays.ready(Game.s,zone) or not Inlays.tune(Game,zone):
		Sound.fx("deny")
		return
	_refresh()


func _draw_tune(b:Button,zone:int)->void:
	var active:=Inlays.tuned(Game.s,zone)
	var ready:=Inlays.ready(Game.s,zone)
	var hue:=B.Gold if active or b.is_hovered() else B.Aqua if ready else B.Fog
	b.draw_colored_polygon(PackedVector2Array([Vector2(0,2),Vector2(635,2),Vector2(660,24),Vector2(635,46),Vector2(0,46)]),
		Color(hue,.13 if ready or b.is_hovered() else .055))
	Cast.item(b,Vector2(22,24),"journal",2.55)
	B.text(b,Vector2(48,32),Inlays.condition(Game.s,zone),20,B.White,400)
	if ready:
		B.text(b,Vector2(460,32),"取消精调" if active else "精调",21,hue,163,UI.RIGHT)
	else:
		b.draw_rect(Rect2(510,24,13,10),hue)
		b.draw_arc(Vector2(516,25),5,PI,TAU,12,hue,2.)
		B.text(b,Vector2(529,32),"精调",20,hue,94,UI.RIGHT)


func key_pressed(key:Key)->void:
	match key:
		KEY_S,KEY_DOWN:_choose(selected+1)
		KEY_W,KEY_UP:_choose(selected-1)
		KEY_LEFT,KEY_A:_select_side(side-1)
		KEY_RIGHT,KEY_D:_select_side(side+1)
		KEY_HOME:_choose(0)
		KEY_END:_choose(bands.size()-1)
		KEY_ESCAPE,KEY_I,KEY_F:back.emit()
		KEY_TAB:_next_deep()
		KEY_T:_equipment()
		KEY_X:_tune()
		KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:_travel()


func _refresh()->void:
	UI.clear(paper)
	var row:=bands[selected]
	var paths:Array=row.routes
	var zone:int=row.zone
	var tip:=L10n.t("精调")+"   ·   "+L10n.t(Inlays.enhanced(zone))+"     X\n"+L10n.t("带回镶片并完成任务，可免费精调一枚。")
	var tune:=B.key(paper,Rect2(631,423,660,48),_tune,tip,_draw_tune.bind(zone))
	tune.name="Tune"
	if not Inlays.ready(Game.s,zone):tune.mouse_default_cursor_shape=Control.CURSOR_HELP
	if not paths.is_empty():
		for i in paths.size():
			var route:Dictionary=paths[i]
			var text:String=("西 %d 井" if route.shaft<0 else "东 %d 井")%absi(route.shaft)
			B.key(paper,Rect2(634+178*i,556,171,49),_select_side.bind(i),
				text+"    A / D",_path.bind(i,text))
		var choice:Dictionary=paths[side]
		var missing:=_shortage(choice)
		if not missing.is_empty():
			var tool:String=Kit.LABEL.bit if missing=="bit" else "牵引绳"
			B.link(paper,Rect2(635,646,242,54),"repair","整备"+tool,_equipment,
				"整备"+tool+"     T",B.Gold,22)
		L.action(paper,"Depart",Rect2(997,634,294,71),"compass",
			"清晨可出发" if Game.s.evening else "前往井口",_travel,
			"前往井口后，自行下潜    Enter",not Game.s.evening)
	for button in rows:button.queue_redraw()
	queue_redraw()


func _path(b:Button,index:int,label:String)->void:
	var color:=B.Gold if side==index else B.Aqua if b.is_hovered() else B.Fog
	if side==index or b.is_hovered():
		b.draw_rect(Rect2(0,8,159,36),Color(color,.10))
		b.draw_line(Vector2(19,46),Vector2(136,46),color,2)
	B.text(b,Vector2(2,34),label,22,color,155,UI.CENTER)


func _row(b:Button,index:int)->void:
	var row:=bands[index]
	var zone:int=row.zone
	var hot:=selected==index or b.is_hovered()
	var tone:Color=Ink.RIM[zone]
	if hot:
		b.draw_colored_polygon(PackedVector2Array([Vector2(1,1),Vector2(438,1),Vector2(455,18),Vector2(438,35),Vector2(1,35)]),
			Color(tone,.17 if selected==index else .08))
	if selected==index:b.draw_rect(Rect2(0,1,4,34),tone)
	var gem:=Vector2(101,18)
	var hue:Color=tone if row.done else Color("70838f")
	b.draw_colored_polygon(PackedVector2Array([gem+Vector2.UP*10,gem+Vector2.RIGHT*9,
		gem+Vector2.DOWN*10,gem+Vector2.LEFT*9]),hue)
	if Inlays.tuned(Game.s,zone):
		b.draw_circle(gem,13,B.Gold,false,2.)
		b.draw_rect(Rect2(gem-Vector2(3,3),Vector2(6,6)),B.White)
	elif not row.done:b.draw_rect(Rect2(gem-Vector2(4,4),Vector2(8,8)),GROUND)
	else:b.draw_rect(Rect2(gem-Vector2(4,5),Vector2(4,5)),B.White)
	B.text(b,Vector2(129,26),Layers.NAMES[zone],21,tone if hot or row.done else B.White,185)
	B.text(b,Vector2(304,25),"%d–%d m"%[row.start,row.end],18,B.Fog,122,UI.RIGHT)


func _process(dt:float)->void:
	if Game.settings.motion:
		time+=dt
		queue_redraw()


# A stepped crystal, cut with a different five-row hallmark in each biome.
func _jewel(at:Vector2,zone:int,col:Color)->void:
	at=at.round()
	var shade:=col.darkened(.52)
	for k in range(-9,10):
		var width:=10-absi(k)
		var left:=at+Vector2(-width*5,k*5)
		var vx:=Vector2(10*width,5)
		draw_rect(Rect2(left-Vector2(5,0),vx+Vector2(10,0)),DARK)
		draw_rect(Rect2(left,vx),col if k<=0 else shade)
		draw_rect(Rect2(left,Vector2(5,5)),B.White if k<=0 else col.lightened(.35))
		draw_rect(Rect2(left+Vector2(10*width-5,0),Vector2(5,5)),col.darkened(.16))
		if width>3:
			draw_rect(Rect2(left+Vector2(10,0),vx-Vector2(20,0)),col.lerp(DARK,.75))
	for j in 5:
		for i in 5:
			if Ink.GLYPHS[zone][j]&(16>>i):
				draw_rect(Rect2(at+Vector2((i-2)*6-3,(j-2)*6),Vector2(6,6)),col.lightened(.40))
	for point in [Vector2(-37,-16),Vector2(29,32)]:
		var size:=2.+roundf(1.5*sin(time*3.+point.x))
		draw_rect(Rect2(at+point-Vector2(1,size*2),Vector2(2,4*size)),B.White)
		draw_rect(Rect2(at+point-Vector2(size,1),Vector2(2*size,2)),B.White)


func _draw()->void:
	if bands.is_empty():return
	var row:=bands[selected]
	var zone:int=row.zone
	var tint:Color=Ink.RIM[zone]
	B.text(self,Vector2(342,109),"遗迹镶片",30,B.Gold,200)
	B.text(self,Vector2(556,107),Game.Districts.NAMES[Game.s.world.district],20,B.Fog,124)
	B.text(self,Vector2(702,107),"本星镶片 ×%d"%owned,22,B.Aqua,252)
	draw_line(Vector2(118,136),Vector2(1317,136),LINE,2)
	var book:=get_parent()
	for i in bands.size():
		var y:=147+STRIDE*i
		book.terrain(self,bands[i].zone-1,Rect2(122,y,76,STRIDE),Color(.94,.98,1.,.92))
		draw_rect(Rect2(122,y+STRIDE-2,76,2),Color(DARK,.55))
	draw_line(Vector2(218,165),Vector2(218,165+STRIDE*15),LINE,2)
	draw_line(Vector2(588,149),Vector2(588,719),LINE,1)
	book.terrain(self,zone-1,Rect2(610,150,707,185),Color.WHITE)
	for k in 51:
		draw_rect(Rect2(610+k*14,150,14,185),Color(DARK,.90*maxf(.0,1.-k*.024)))
		draw_rect(Rect2(610,335-k*2,707,2),Color(GROUND,pow(1.-k/51.,2)))
	for k in 54:
		var pos:=Vector2(882+fposmod(k*53.,421.),160+fposmod(k*41.-time*(2+k%9),154.))
		draw_rect(Rect2(pos,Vector2.ONE*(1+k%3)),Color(tint,.46+.23*sin(k+time)))
	var at:=Vector2(1196,238+sin(time*2.)*5.)
	draw_circle(at,76,Color(DARK,.54))
	draw_arc(at,71,.34,PI-.34,28,tint,2.)
	draw_arc(at,71,PI+.34,TAU-.34,28,tint,2.)
	_jewel(at,zone,tint)
	var beast:String=Inlays.Keepers.IDS[zone]
	if Records.encountered(beast):
		var top:=Vector2(1032.,252.+roundf(2.*sin(time*2.)))
		draw_texture_rect(Art.texture(beast),Rect2(top,Vector2(92,81)),false)
	B.text(self,Vector2(640,190),Layers.NAMES[zone],24,tint,403)
	B.text(self,Vector2(638,248),Inlays.TASK[zone],40,B.White,437)
	B.text(self,Vector2(640,305),"已镶入" if row.done else "开门或击退守兽，再开箱返航",23,B.Aqua if row.done else B.Gold,389)
	var tuned:=Inlays.tuned(Game.s,zone)
	B.text(self,Vector2(639,367),Inlays.NAMES[zone],31,tint,222)
	draw_line(Vector2(871,341),Vector2(871,372),LINE,2.)
	B.text(self,Vector2(894,365),Inlays.TARGET[zone],24,B.White,199)
	var x:=1295
	if not row.done:
		for key in Inlays.PAY[zone]:
			x-=85
			Cast.item(self,Vector2(x+14,353),key,2.65)
			B.text(self,Vector2(x+34,362),"×%d"%Inlays.PAY[zone][key],22,B.Gold,42)
	B.text(self,Vector2(640,407),Inlays.enhanced(zone) if tuned else Inlays.BONUS[zone],24,B.Gold if tuned else B.Aqua,642)
	draw_line(Vector2(631,477),Vector2(1294,477),LINE,1)
	var route:Dictionary=row.routes[side] if not row.routes.is_empty() else {}
	var req:=Kit.requirement(Game.s,"bit")
	var hint:="沿井侧向探入大厅，带回镶片后自动装配。"
	if row.done:
		var origin:Dictionary=Game.s.world.atlas[Inlays.LEDGER][str(zone)]
		hint=("第 %d 天  ·  %d m  ·  击退守兽" if origin.via=="hunt" else "第 %d 天  ·  %d m  ·  破解机关")%[origin.day,origin.depth]
	elif route.is_empty():hint="往着陆坡找同层遗迹"
	elif route.looted:hint="开箱后安全返航。旧箱可再次靠近。"
	elif route.depth>=101 and not req.is_empty():
		hint=L10n.t("钻头 %d 阶"%[Kit.level(Game.s,"bit")+1])+"  ·  "+L10n.t(req)
	B.text(self,Vector2(640,521),hint,21,B.Fog,655)
	if route.is_empty():return
	B.text(self,Vector2(996,591),("向西  ·  %d–%d m" if route.shaft<0 else "向东  ·  %d–%d m")%[route.depth-3,route.depth],23,tint,297,UI.RIGHT)
	var equipment:="建议  ·  钻头 %d 阶  ·  牵引绳 %d 级"%[route.bit,route.rope] if route.bit>0 else "初始装备即可"
	B.text(self,Vector2(640,637),equipment,20,
		B.Fog if _shortage(route)=="" else B.Pink,633)
