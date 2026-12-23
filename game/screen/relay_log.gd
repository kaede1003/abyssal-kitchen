extends Control
signal closed
signal chapters
signal journey
signal relocated(index:int)
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const Art=preload("res://game/field/artwork.gd")
const Meals=preload("res://game/core/shore_suppers.gd")
const D=preload("res://game/core/districts.gd")
const Bio=preload("res://game/world/habitats.gd")
const Paper=preload("res://game/field/images/field-notes.png")
const INK:=Color("492e2b")
const TEAL:=Color("167062")
const FADE:=Color("8c674f")
const RED:=Color("ad432e")
const AMBER:=Color("c87619")
const TABS:=["航灯","炉火","来信","菜谱","饭盒"]
const TAB_TIPS:=["信标档案与矿区选择    1","沿岸炉火与失物记录    2","沿岸来信    3","旧灶菜谱    4","深井饭盒    5"]
const FILTERS:=["全部","待亮","饭盒"]
const FILTER_TIPS:=["显示全部 24 个矿区","高亮尚未点亮信标的已解锁矿区","高亮尚未收齐 4 封回信的已解锁矿区"]
const GRID_ORIGIN:=Vector2(770,240)
const GRID_STEP:=Vector2(81,41)
const GRID_CELL:=Vector2(77,37)
var chapter:=0
var clock_refresh:=0.0
var arrow:Button
var _nav_buttons:Array[Button]=[]
var _filter_buttons:Array[Button]=[]
var _filter:=0
var _hover_sector:=-1

static func station(camp)->void:
	var s:Dictionary=Game.s
	var sector:int=s.world.district
	var available:=D.unlocked(s)
	var named:String=D.NAMES[sector]
	var facts:=D.survey(s)
	var order:=Meals.request(s)
	var supper_ready:bool=not order.is_empty() and int(order.get("left",1))==0
	var blurb:="深井记录    M\n四处井口到达 %d 米，取得三类发现，上桌一单当日鲜味。"%Game.depth_meters(14)
	if supper_ready:
		blurb+="\n深井饭盒就绪：今晚供应当日鲜味「%s」可收来信。"%Game.recipes()[order.dish].name
	if available==0:blurb+="\n修好舱体后可前往其他矿区。"
	elif not s.evening:blurb+="\n在手记中点击已解锁的矿区即可前往。"
	var area:=Rect2(546,626,348,61)
	var b:=Ink.key(camp.hud,area,camp.open_device.bind("district"),blurb,func(c):
		var edge:=Ink.Gold if c.is_hovered() else Color("607c87")
		c.draw_style_box(UI.box(Color("071928ee"),edge,15,2),Rect2(2,1,344,57))
		Ink.text(c,Vector2(68,38),named,22,Ink.White,112)
		for k in 3:
			c.draw_circle(Vector2(178+k*11,29),4.0,Ink.Gold if facts.tier>k else Color("475971"))
		for i in 4:
			var p:=Vector2(215+15*i,30)
			c.draw_line(p+Vector2(0,6),p-Vector2(0,5+3*i),Ink.Aqua if facts.seats.size()>i else Color("47617b"),6)
		if supper_ready:
			c.draw_circle(Vector2(276,20),5.5,Color("ff994f44"))
			c.draw_circle(Vector2(276,20),3.2,Ink.Gold)
	)
	b.name="Signal"
	if available>0 and not s.evening:
		for direction:int in [-1,1]:
			var dest:=posmod(sector+direction,available+1)
			var tip:String="前往"+D.NAMES[dest]+("    Q" if direction<0 else "    E")
			Dial.key(camp.hud,"left" if direction<0 else "right",Rect2(551 if direction<0 else 829,625,59,58),camp.change_district.bind(direction),tip,"","plain",1.0)

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_exited.connect(_clear_hover)
	Ink.key(self,Rect2(1217,86,67,63),closed.emit,"合上手记    Esc",func(b):
		Ink.text(b,Vector2(7,48),"×",42,RED if b.is_hovered() else INK,55,UI.CENTER,false))
	for k in FILTERS.size():
		var fb:=Ink.key(self,Rect2(1018+k*60,118,56,28),_set_filter.bind(k),FILTER_TIPS[k],func(b):
			var active:bool=_filter==k
			var accent:=RED if k!=2 else AMBER
			var col:=accent if active else (INK if b.is_hovered() else FADE)
			var fill:=Color(accent,0.14) if active else Color("e5cfa155" if b.is_hovered() else "d8be9640")
			var edge:=accent if active else Color("9e775170")
			b.draw_style_box(UI.box(fill,edge,7,1.6 if active else 1.0),Rect2(0,0,56,28))
			Ink.text(b,Vector2(0,20),FILTERS[k],15,col,56,UI.CENTER,false)
		)
		fb.name="Filter"+str(k)
		fb.visible=(chapter==0)
		_filter_buttons.append(fb)
	var prev:=Ink.key(self,Rect2(768,603,42,46),_flip.bind(-1),"上一页    ←",func(b):
		Ink.text(b,Vector2(0,32),"‹",28,RED if b.is_hovered() else TEAL,42,UI.CENTER,false))
	_nav_buttons.append(prev)
	for k in TABS.size():
		var tab:=Ink.key(self,Rect2(814+k*78,603,74,46),_goto.bind(k),TAB_TIPS[k],func(b):
			var active:bool=chapter==k
			var col:=RED if active or b.is_hovered() else TEAL
			if active:
				b.draw_rect(Rect2(6,4,62,36),Color("ad432e16"))
				b.draw_line(Vector2(12,40),Vector2(62,40),RED,2.5)
			Ink.text(b,Vector2(0,30),TABS[k],19,col,74,UI.CENTER,false)
			if k==4:
				var req:=Meals.request(Game.s)
				if not req.is_empty() and int(req.get("left",1))==0:
					b.draw_circle(Vector2(63,11),4.2,AMBER)
		)
		tab.name="Tab"+str(k)
		_nav_buttons.append(tab)
	arrow=Ink.key(self,Rect2(1208,603,42,46),_flip.bind(1),"下一页    →",func(b):
		Ink.text(b,Vector2(0,32),"›",28,RED if b.is_hovered() else TEAL,42,UI.CENTER,false))
	_nav_buttons.append(arrow)
	queue_redraw()


func _clear_hover()->void:
	if _hover_sector!=-1:
		_hover_sector=-1
		mouse_default_cursor_shape=Control.CURSOR_ARROW
		queue_redraw()


func _process(dt:float)->void:
	if chapter!=0 or not Game.play_clock:return
	clock_refresh+=dt
	if clock_refresh>=1.0:
		clock_refresh=0.0
		queue_redraw()


func _set_filter(mode:int)->void:
	var target:=clampi(mode,0,FILTERS.size()-1)
	if target==_filter:return
	_filter=target
	for b in _filter_buttons:
		if is_instance_valid(b):b.queue_redraw()
	Sound.fx("select")
	queue_redraw()


func _goto(page:int)->void:
	var target:=posmod(page,5)
	if target==chapter:return
	chapter=target
	_hover_sector=-1
	mouse_default_cursor_shape=Control.CURSOR_ARROW
	for b in _nav_buttons:
		if is_instance_valid(b):b.queue_redraw()
	for fb in _filter_buttons:
		if is_instance_valid(fb):fb.visible=(chapter==0)
	Sound.fx("select")
	queue_redraw()


func _flip(step:=1)->void:
	_goto(chapter+step)


static func _sector_rect(idx:int)->Rect2:
	return Rect2(GRID_ORIGIN+Vector2((idx%6)*GRID_STEP.x,(idx/6)*GRID_STEP.y),GRID_CELL)


static func _lost_districts(w:Dictionary)->Array[int]:
	var found:Array[int]=[]
	var here:=int(w.get("district",0))
	if w.get("lost",[]).size()>0:found.append(here)
	var pages:Dictionary=w.get("atlas",{}).get("pages",{})
	for k in pages:
		var idx:=int(k)
		if idx!=here and int(pages[k].get("lost",0))>0 and idx not in found:
			found.append(idx)
	found.sort()
	return found


static func _lost_tag_rect(slot:int,total:=-1)->Rect2:
	# The compact grid reserves four full rows above the page tabs. Use
	# exactly the same rectangles for painting, hovering and travel.
	if total<0:total=_lost_districts(Game.s.world).size()
	if total>10:
		return Rect2(Vector2(783+(slot%6)*79,469+(slot/6)*32),Vector2(74,27))
	return Rect2(Vector2(786+(slot%5)*94,530+(slot/5)*34),Vector2(88,28))


func _lost_at(point:Vector2)->int:
	if chapter!=1:return -1
	var lost:=_lost_districts(Game.s.world)
	for slot in lost.size():
		if _lost_tag_rect(slot,lost.size()).has_point(point):
			return lost[slot]
	return -1


func _sector_at(point:Vector2)->int:
	if chapter==1:return _lost_at(point)
	if chapter!=0:return -1
	var rel:=point-GRID_ORIGIN
	if rel.x<0 or rel.y<0:return -1
	var col:=int(rel.x/GRID_STEP.x)
	var row:=int(rel.y/GRID_STEP.y)
	if col<0 or col>=6 or row<0 or row>=4:return -1
	var idx:=row*6+col
	return idx if _sector_rect(idx).has_point(point) else -1


func _gui_input(event:InputEvent)->void:
	if chapter not in [0,1]:return
	if event is InputEventMouseMotion:
		var idx:=_sector_at(event.position)
		if idx!=_hover_sector:
			_hover_sector=idx
			var can_jump:bool=idx>=0 and idx!=int(Game.s.world.district) and idx<=D.unlocked(Game.s) and not Game.s.evening
			mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if can_jump else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var idx:=_sector_at(event.position)
		if idx<0:return
		accept_event()
		if idx==int(Game.s.world.district):return
		if idx<=D.unlocked(Game.s) and not Game.s.evening:
			relocated.emit(idx)
		else:
			Sound.fx("deny")


func _sector_tip(idx:int)->String:
	var s:=Game.s
	var w:Dictionary=s.world
	var atlas:Dictionary=w.atlas
	var key:=str(idx)
	var unlocked_max:=D.unlocked(s)
	var is_here:bool=idx==int(w.district)
	var region:=int(w.theme) if is_here else D.theme(s,idx)
	var stars:=int(atlas.stars.get(key,0))
	var scan:=D.survey(s) if is_here else {}
	if is_here:stars=maxi(stars,int(scan.tier))
	var tiers:=["未点亮","★ 信标点亮","★★ 工坊复苏","★★★ 全境修复"]
	var out:PackedStringArray=["%02d · %s · %s"%[idx+1,D.NAMES[idx],Bio.NAMES[region]]]
	if idx>unlocked_max:
		var req_repair:=1 if idx<=7 else (2 if idx<=15 else 3)
		out.append("未解锁 · 完成第 %d 段船体维修后可达"%req_repair)
		return "\n".join(out)
	var status:String=tiers[clampi(stars,0,3)]
	if is_here:status="当前矿区 · "+status
	out.append(status)
	var page:Dictionary=atlas.pages.get(key,{})
	var letters:=int(atlas.get("letters",{}).get(key,0))
	var stamps:=int(atlas.get("kitchen",{}).get("stamps",{}).get(key,0))
	var lit_hearths:=0
	if is_here:
		lit_hearths=preload("res://game/world/hearth.gd").score(w)
	else:
		for bit in 32:
			if stamps&(1<<bit):lit_hearths+=1
	if is_here:
		out.append("井口 %d · 发现 %d/8 · 炉火 %d · 饭盒 %d/4"%[scan.seats.size(),scan.n,lit_hearths,letters])
		var lost_here:int=w.get("lost",[]).size()
		if lost_here>0:out.append("本区留有 %d 处遗失包"%lost_here)
	elif not page.is_empty() or lit_hearths>0 or letters>0:
		out.append("井口 %d · 发现 %d/8 · 炉火 %d · 饭盒 %d/4"%[int(page.get("wells",0)),int(page.get("n",0)),lit_hearths,letters])
		if int(page.get("lost",0))>0:out.append("遗失包 %d 处"%int(page.get("lost",0)))
	if not is_here:
		out.append("晚市期间不可换区" if s.evening else "单击或按空格前往此矿区")
	return "\n".join(out)


func _get_tooltip(point:Vector2)->String:
	if not Game.settings.hints:return ""
	if chapter==0 and Game.play_clock and Rect2(1015,162,226,46).has_point(point):
		return Game.play_clock.details(Game.s)
	if chapter==0:
		var idx:=_sector_at(point)
		if idx>=0:return _sector_tip(idx)
	if chapter==1:
		var idx:=_lost_at(point)
		if idx>=0:
			var is_here:bool=idx==int(Game.s.world.district)
			var count:int=Game.s.world.get("lost",[]).size() if is_here else int(Game.s.world.atlas.pages.get(str(idx),{}).get("lost",0))
			var tail:="当前矿区 · 下井按 M 查看回收信标" if is_here else ("晚市期间不可换区" if Game.s.evening else "点击前往此矿区找回失物")
			if idx>D.unlocked(Game.s):tail="矿区尚未解锁"
			return "%s · 遗失包 %d 处\n%s"%[D.NAMES[idx],count,tail]
	if chapter==3:
		var group:=int((point.y-203)/42)
		var x:=int(point.x)-867
		if x>=252:
			group+=8
			x-=252
		if group<0 or group>=16 or x<0 or x>=126 or point.y<203 or point.y>=539:return ""
		var card:=x/21
		var count:=int(Game.s.world.atlas.get("kitchen",{}).get("layers",{}).get(str(group),0))
		if count>=(card+1)*8:return Game.item_name(Game.FireArchive.product(group,card))
		return "？？？ · "+Bio.NAMES[group+1]+"还差 %d 口遗灶"%((card+1)*8-count)
	return ""


func _step_sector(delta:int)->void:
	var cap:=D.unlocked(Game.s)
	if chapter!=0 or cap<=0:return
	var cur:=_hover_sector if _hover_sector>=0 else int(Game.s.world.district)
	_hover_sector=posmod(cur+delta,cap+1)
	Sound.fx("select")
	queue_redraw()


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	if e.keycode>=KEY_1 and e.keycode<=KEY_5:
		_goto(e.keycode-KEY_1)
		return
	match e.keycode:
		KEY_ESCAPE,KEY_M:closed.emit()
		KEY_F:
			if Game.s.world.has("journey"):chapters.emit()
		KEY_P:
			if Game.s.world.get("journey",false):journey.emit()
		KEY_RIGHT,KEY_D,KEY_ENTER,KEY_E:_flip()
		KEY_LEFT,KEY_A,KEY_Q:_flip(-1)
		KEY_UP:_step_sector(-1)
		KEY_DOWN:_step_sector(1)
		KEY_SPACE:
			if chapter==0 and _hover_sector>=0 and _hover_sector!=int(Game.s.world.district):
				if _hover_sector<=D.unlocked(Game.s) and not Game.s.evening:
					relocated.emit(_hover_sector)
				else:
					Sound.fx("deny")


func line(x:int,y:int,text:String,px:=22,color:=INK,width:=480)->void:
	Ink.text(self,Vector2(x,y),text,px,color,width,HORIZONTAL_ALIGNMENT_LEFT,false)


func _filter_matches(is_open:bool,tier:int,family_done:bool)->bool:
	if _filter==1:return is_open and tier==0
	if _filter==2:return is_open and not family_done
	return true


func _draw_beacons(s:Dictionary,w:Dictionary,current_idx:int,scan:Dictionary)->void:
	var atlas:Dictionary=w.atlas
	var unlocked_max:=D.unlocked(s)
	var stars_map:Dictionary=atlas.get("stars",{})
	var pages_map:Dictionary=atlas.get("pages",{})
	var letters_map:Dictionary=atlas.get("letters",{})
	for idx in D.TOTAL:
		var box:=_sector_rect(idx)
		var key:=str(idx)
		var is_open:bool=idx<=unlocked_max
		var is_here:bool=idx==current_idx
		var is_hot:bool=idx==_hover_sector
		var tier:=int(stars_map.get(key,0))
		if is_here:tier=maxi(tier,int(scan.tier))
		var lost:int=w.get("lost",[]).size() if is_here else int(pages_map.get(key,{}).get("lost",0))
		var family_done:bool=int(letters_map.get(key,0))>=4
		var matched:bool=_filter_matches(is_open,tier,family_done)
		var dimmed:bool=_filter>0 and not matched
		var fill:=Color("d8be9640")
		var border:=Color("b6936a48")
		var border_w:=1.0
		if dimmed:
			fill=Color("e5cfa152") if is_hot else Color("d8be9622")
			border=Color("9e775158") if is_hot else Color("b6936a30")
			border_w=1.3 if is_hot else 1.0
		elif is_open:
			if is_here:
				fill=Color("fff6da")
				border=RED
				border_w=2.0
			elif _filter>0:
				var accent:=RED if _filter==1 else AMBER
				fill=Color("fff3d4") if is_hot else Color("f6e4bc")
				border=accent
				border_w=2.0 if is_hot else 1.5
			elif tier>0:
				fill=Color("16706224") if not is_hot else Color("1670623a")
				border=TEAL
				border_w=1.8 if is_hot else 1.2
			else:
				fill=Color("efe0bb") if is_hot else Color("e5cfa17a")
				border=RED if (is_hot and not s.evening) else Color("9e775170")
				border_w=1.6 if is_hot else 1.0
		draw_rect(box,fill)
		draw_rect(box,border,false,border_w)
		var text_col:=Color("a68868")
		if dimmed:
			text_col=FADE if is_hot else Color("b49878")
		elif is_open:
			text_col=RED if is_here else (TEAL if tier>0 else INK)
		Ink.text(self,box.position+Vector2(0,21),D.NAMES[idx],15,text_col,box.size.x,UI.CENTER,false)
		if is_open:
			for k in 3:
				var dot_p:=Vector2(box.position.x+27+k*11.5,box.end.y-6.5)
				var dot_col:Color
				if dimmed:
					dot_col=Color("16706244") if tier>k else Color("c7a57944")
				else:
					dot_col=AMBER if (tier>k and k==2) else (TEAL if tier>k else Color("c7a57988"))
				draw_circle(dot_p,2.6,dot_col)
		else:
			draw_line(box.position+Vector2(28,box.end.y-6.5),box.position+Vector2(49,box.end.y-6.5),Color("b5967050" if dimmed else "b5967070"),1.5)
		if family_done:
			draw_circle(box.position+Vector2(7,7),2.6,Color(AMBER,0.35 if dimmed else 1.0))
		if lost>0:
			draw_circle(Vector2(box.end.x-7,box.position.y+7),3.0,Color(RED,0.45 if dimmed else 1.0))


func _draw()->void:
	var s:=Game.s
	var w:Dictionary=s.world
	var i:int=w.district
	var scan:=D.survey(s)
	draw_rect(UI.RECT,Color("070b19c8"))
	draw_texture_rect(Paper,Rect2(77,28,1286,755),false)
	for y in [203,333,580]:
		draw_line(Vector2(202,y),Vector2(674,y),Color("955d3638"),2)
	line(211,144,D.NAMES[i],39,TEAL)
	line(214,185,Bio.NAMES[w.theme]+"  "+Game.planet_name(),22,FADE)
	for k in 3:
		var at:=Vector2(563+37*k,138)
		draw_circle(at,14,Color("d8af7d"))
		draw_circle(at,11,TEAL if scan.tier>k else Color("efe0b4"))
		if scan.tier>k:
			draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(6,-4)]),Color("fff0c7"),2.5)
	Cast.item(self,Vector2(173,245),"rope",2.1)
	Cast.item(self,Vector2(173,300),"soup",2.1)
	Cast.item(self,Vector2(173,365),"pack",2.1)
	line(204,253,"井口",25)
	line(298,253,"%d 处"%scan.seats.size(),24,TEAL if scan.seats.size()>=4 else RED)
	line(422,253,"四口井各下潜 %d 米"%Game.depth_meters(14),21,FADE)
	line(204,308,"晚市",25)
	line(298,308,"已上桌" if not scan.food.is_empty() else "待上桌",23,TEAL if not scan.food.is_empty() else RED)
	line(422,308,"一份当日鲜味",21,FADE)
	line(204,374,"收获",25)
	line(298,374,"任意三种",23,TEAL if scan.n>=3 else RED)
	for k in 3:
		var at:=Vector2(589+k*24,366)
		draw_circle(at,8,TEAL if scan.n>k else Color("c9a376"))
	var map:=Game.local_chart()
	for j in 8:
		var p:=Vector2i(208+j%2*237,427+j/2*47)
		var title:String=D.SYMBOLS[j]
		draw_circle(p+Vector2i(4,-7),7,TEAL if scan.proof[j] else Color("c4a27c"))
		if j>0 and j<7:
			var cell:Vector2i
			if j<=3:cell=D.Route.FIXED_HUNTS[j-1] if map.is_empty() else map.hunts[j-1]
			else:cell=D.Route.FIXED_BEDS[j-4] if map.is_empty() else map.beds[j-4]
			title+=" %s%d·%dm"%["西" if cell.x<0 else "东",absi(cell.x),Game.depth_meters(cell.y)]
		line(p.x+21,p.y,title,19,TEAL if scan.proof[j] else INK,216)
	line(202,608,["点亮后获得研究进度","信标亮起","工坊复苏","全境修复"][scan.tier],22,RED)
	line(202,640,"平安返航，打烊时结算。本区可分多日完成。",20,FADE)
	if chapter==0:
		line(772,144,"航道上的灯",35,RED)
		var goal_text:="外区点亮 %d 处"%D.count(s)
		line(774,193,goal_text,24,TEAL,240)
		if Game.play_clock:
			var clock:=Game.play_clock
			line(1023,193,"本站  "+clock.duration(clock.total(clock.visit(s))),19,FADE,230)
		line(774,225,"黑匣子记录离星线索。航灯为支线。" if s.mode=="story" and w.atlas.required else "自由远航，已复燃的矿区会保留记录。",19,FADE,480)
		_draw_beacons(s,w,i,scan)
		draw_line(Vector2(770,413),Vector2(1253,413),Color("955d3638"),1.5)
		line(774,441,"回响碑",21,TEAL,82)
		line(858,441,scan.trail.hint if i>0 else "前往其他矿区，寻找第一座回响碑。",19,INK,396)
		draw_line(Vector2(770,458),Vector2(1253,458),Color("955d3638"),1.5)
		line(774,487,"工坊复苏   ·   赠两份模组",20,TEAL,496)
		line(774,513,"五口井到 %d 米，六种发现，四只宝箱，两种当日鲜味主菜。"%Game.depth_meters(40),17,INK,496)
		line(774,548,"全境修复   ·   赠一枚甲核",20,TEAL,496)
		line(774,574,"九口井到 %d 米，八种发现，十二宝箱，三鲜味，外区四碑共鸣。"%Game.depth_meters(40),17,INK,496)
	elif chapter==1:
		line(788,144,"沿岸炉火",36,RED)
		line(791,193,"开箱后点击炉心，或按 Y 点火。",21)
		line(791,237,"击退两波敌人，成功应对两次机关。",21)
		line(791,281,"每轮完成后保留进度，随时可以收绳。",21)
		var lost:=_lost_districts(w)
		var dense:=lost.size()>10
		line(791,329 if dense else 352,"本区遗迹    %d 处已开箱"%scan.trail.looted,24,TEAL)
		line(791,369 if dense else 415,"本区炉火    %d 处复燃"%preload("res://game/world/hearth.gd").score(w),24,TEAL)
		var book:Dictionary=w.atlas.get("kitchen",{})
		line(791,406 if dense else 460,"全星复燃    %d 处    ·    %d 道旧菜单"%[book.get("count",0),book.get("pages",0)],20,TEAL)
		line(791,452 if dense else 515,"失物记录",24,RED)
		if lost.is_empty():
			line(791,558,"暂无遗失包。",21,FADE)
		else:
			for slot in lost.size():
				var idx:int=lost[slot]
				var tag:=_lost_tag_rect(slot,lost.size())
				var hot:bool=idx==_hover_sector
				var is_here:bool=idx==i
				draw_rect(tag,Color("ad432e2e") if hot else Color("ad432e16"))
				draw_rect(tag,RED if (hot or is_here) else Color("ad432e88"),false,1.8 if hot else 1.2)
				Ink.text(self,tag.position+Vector2(0,20),D.NAMES[idx],16,RED if (hot or is_here) else INK,tag.size.x,UI.CENTER,false)
	elif chapter==2:
		line(788,144,"沿岸来信",36,RED)
		for j in 6:
			var open:bool=D.count(s)>=[1,4,8,12,15,23][j]
			var letter:String=D.LETTERS[j] if open else "信号未接通    ·    第 %d 盏灯"%[1,4,8,12,15,23][j]
			line(790,211+j*69,letter.substr(0,21),20,INK if open else FADE)
			if letter.length()>21:line(790,239+j*69,letter.substr(21),20,INK)
	elif chapter==4:
		_suppers(s)
	else:
		var archive:Dictionary=w.atlas.get("kitchen",{})
		line(766,144,"旧灶菜谱",36,RED)
		line(768,190,"每个生境复燃八处，回船领一道可搭售的菜。",20)
		for group in 16:
			var x:=764+group/8*252
			var y:=230+group%8*42
			var n:=int(archive.get("layers",{}).get(str(group),0))
			line(x,y,Bio.NAMES[group+1],17,TEAL if n else FADE,104)
			for j in 6:
				var at:=Vector2(x+114+21*j,y-7)
				if n>=(j+1)*8:
					draw_texture_rect(Art.texture(Game.FireArchive.product(group,j)),Rect2(at-Vector2(12,12),Vector2(24,24)),false)
				else:
					draw_circle(at,5.5,Color("dabc91"))
					if n>j*8:draw_arc(at,6.5,-PI/2,TAU*(n%8)/8.-PI/2,16,TEAL,2.5)
		line(768,581,"全集九十六道。最后一碗蛋炒饭，留给你。",19,FADE)


func _suppers(s:Dictionary)->void:
	var text:Array=Meals.TALES.LETTERS[s.world.district]
	var rank:=Meals.chapter(s.world)
	line(786,144,text[0],33,RED,240)
	line(1040,143,text[1]+" 寄",21,TEAL,200)
	for j in 5:
		var y:=197+39*j
		if j==0 or j<=rank:
			draw_circle(Vector2(790,y-8),4,TEAL if j==rank else Color("c49968"))
			line(810,y,text[j+2],21,TEAL if j==rank else INK,418)
		else:
			draw_dashed_line(Vector2(810,y-6),Vector2(1150,y-6),Color("a179513f"),1.5,6)
	draw_line(Vector2(790,384),Vector2(1204,384),Color("955d3660"),2)
	if rank==4:
		line(797,432,"四封回信  ·  饭盒返还",26,RED)
		line(797,480,"此后在本区复燃遗灶，补充 6 点生命",21)
		line(797,515,"与 24 秒氧气。换个矿区，读下一封信。",21)
		var n:int=s.world.atlas.letters.values().count(4)
		line(797,568,"全星已有 %d 家等到了晚饭。"%n,22,TEAL)
		return
	var order:=Meals.request(s)
	var gift:Array=Meals.REWARDS[rank]
	var dish:String=Game.recipes()[order.dish].name
	var fresh_ready:bool=Meals.fresh_for(order.dish)
	var hint:="先下井勘查，返船后可查遗迹入口。"
	if not order.left:
		hint="已备妥，今晚试试把它选作招牌菜。"
	elif not order.targets.is_empty():
		var spot:Vector2i=order.targets.front()
		hint="入口线索   ·   %s %d 格，深 %d 米"%["东" if spot.x>=0 else "西",absi(spot.x),spot.y]
	line(790,428,Meals.BANDS[rank]+("  ·  还需复燃 %d 处遗灶"%order.left if order.left else "  ·  炉火已齐"),23,TEAL)
	line(790,468,hint,21,FADE)
	Cast.item(self,Vector2(804,507),order.dish,1.75)
	line(834,516,"当日鲜味上桌  ·  "+dish,22,INK,275)
	line(1110,516,"✓ 鲜料已备" if fresh_ready else "待采鲜料",18,TEAL if fresh_ready else FADE,126)
	Cast.item(self,Vector2(804,556),gift[0],1.6)
	line(834,565,"回礼  "+Game.item_name(gift[0])+" ×"+str(gift[1])+"    ·    每晚一封",20,RED)
