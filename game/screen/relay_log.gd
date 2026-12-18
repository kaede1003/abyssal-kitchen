extends Control
signal closed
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
var chapter:=0
var clock_refresh:=0.0
var arrow:Button

static func station(camp)->void:
	var s:Dictionary=Game.s
	var sector:int=s.world.district
	var available:=D.unlocked(s)
	var named:String=D.NAMES[sector]
	var facts:=D.survey(s)
	var blurb:="深井记录   ·   M\n四处井口到达 14 米，取得三类发现，上桌一单当日鲜味。"
	if available==0:blurb+="\n修好舱体后可移泊到其他矿区。"
	var area:=Rect2(546,626,348,61)
	var b:=Ink.key(camp.hud,area,camp.open_device.bind("district"),blurb,func(c):
		var edge:=Ink.Gold if c.is_hovered() else Color("607c87")
		c.draw_style_box(UI.box(Color("071928ee"),edge,15,2),Rect2(2,1,344,57))
		Ink.text(c,Vector2(72,38),named,23,Ink.White,126)
		for i in 4:
			var p:=Vector2(211+16*i,30)
			c.draw_line(p+Vector2(0,6),p-Vector2(0,5+3*i),Ink.Aqua if facts.seats.size()>i else Color("47617b"),7)
		c.draw_circle(Vector2(191,28),6,Ink.Gold if facts.tier else Color("475971"))
	)
	b.name="Signal"
	if available>0 and not s.evening:
		for direction:int in [-1,1]:
			var dest:=posmod(sector+direction,available+1)
			var tip:String="移泊到 "+D.NAMES[dest]+("    Q" if direction<0 else "    E")
			Dial.key(camp.hud,"left" if direction<0 else "right",Rect2(551 if direction<0 else 829,625,59,58),camp.change_district.bind(direction),tip,"","plain",1.0)

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	Ink.key(self,Rect2(1217,86,67,63),closed.emit,"合上手记   ·   Esc",func(b):
		Ink.text(b,Vector2(7,48),"×",42,RED if b.is_hovered() else INK,55,UI.CENTER,false))
	arrow=Ink.key(self,Rect2(815,596,375,60),_flip,"翻页    ← / →",func(b):
		Ink.text(b,Vector2(5,37),"‹    "+["炉火传讯","沿岸来信","旧灶菜谱","深井饭盒","信标档案"][chapter]+"    ›",23,RED if b.is_hovered() else TEAL,358,UI.CENTER,false))
	queue_redraw()


func _process(dt:float)->void:
	if chapter!=0 or not Game.play_clock:return
	clock_refresh+=dt
	if clock_refresh>=1.0:
		clock_refresh=0.0
		queue_redraw()


func _flip(step:=1)->void:
	chapter=posmod(chapter+step,5)
	arrow.queue_redraw()
	Sound.fx("select")
	queue_redraw()


func _get_tooltip(point:Vector2)->String:
	if not Game.settings.hints:return ""
	if chapter==0 and Game.play_clock and Rect2(1015,162,226,46).has_point(point):
		return Game.play_clock.details(Game.s)
	if chapter==3:
		var group:=int((point.y-203)/42)
		var x:=int(point.x)-897
		if x>=242:
			group+=8
			x-=242
		if group<0 or group>=16 or x<0 or x>=132 or point.y<203 or point.y>=539:return ""
		var card:=x/22
		var count:=int(Game.s.world.atlas.get("kitchen",{}).get("layers",{}).get(str(group),0))
		if count>=(card+1)*8:return Game.item_name(Game.FireArchive.product(group,card))
		return "？？？ · "+Bio.NAMES[group+1]+"还差 %d 口遗灶"%((card+1)*8-count)
	return ""


func _unhandled_input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_ESCAPE,KEY_M:closed.emit()
		KEY_RIGHT,KEY_D,KEY_ENTER:_flip()
		KEY_LEFT,KEY_A:_flip(-1)


func line(x:int,y:int,text:String,px:=22,color:=INK,width:=480)->void:
	Ink.text(self,Vector2(x,y),text,px,color,width,HORIZONTAL_ALIGNMENT_LEFT,false)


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
	line(214,185,Bio.NAMES[w.theme]+"    ·    "+s.planet,22,FADE)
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
	line(422,253,"四口井各下潜 14 米",21,FADE)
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
			title+=" %s%d·%d"%["西" if cell.x<0 else "东",absi(cell.x),cell.y]
		line(p.x+21,p.y,title,19,TEAL if scan.proof[j] else INK,216)
	line(202,608,["点亮后解锁舰载研究","信标亮起","工坊复苏","全境修复"][scan.tier],22,RED)
	line(202,640,"平安返航，打烊时结算。本区可分多日完成。",20,FADE)
	if chapter==0:
		line(788,144,"航道上的灯",36,RED)
		line(791,194,"外区点亮 %d 处"%D.count(s),25,TEAL)
		if Game.play_clock:
			var clock:=Game.play_clock
			line(1023,193,"本站  "+clock.duration(clock.total(clock.visit(s))),19,FADE,230)
		line(791,242,"穿越碎石带需要十五处外区信标。" if s.mode=="story" and w.atlas.required else "自由远航，已复燃的矿区会保留记录。",22)
		line(791,299,"回响碑",26,TEAL)
		line(791,339,scan.trail.hint if i>0 else "移泊到外区后，寻找第一座回响碑。",21)
		line(791,394,"工坊复苏   ·   赠两份模组",23,TEAL)
		line(791,432,"五口井到 40 米，六种发现，四只宝箱。",21)
		line(791,465,"用今日鲜料卖出两种主菜。",21)
		line(791,520,"全境修复   ·   赠一枚甲核",23,TEAL)
		line(791,558,"九口井到 40 米，八种发现，十二只宝箱。",21)
		line(791,587,"三种鲜味主菜，外区另需四碑共鸣。",21)
	elif chapter==1:
		line(788,144,"沿岸炉火",36,RED)
		line(791,193,"开箱后点击炉心，或按 Y 点火。",21)
		line(791,237,"击退两波敌人，成功应对两次机关。",21)
		line(791,281,"每轮完成后保留进度，随时可以收绳。",21)
		line(791,352,"本区遗迹    %d 处已开箱"%scan.trail.looted,24,TEAL)
		line(791,415,"本区炉火    %d 处复燃"%preload("res://game/world/hearth.gd").score(w),24,TEAL)
		var book:Dictionary=w.atlas.get("kitchen",{})
		line(791,460,"全星复燃    %d 处    ·    %d 道旧菜单"%[book.get("count",0),book.get("pages",0)],20,TEAL)
		line(791,515,"失物记录",24,RED)
		var lost:PackedStringArray=[]
		for k in w.atlas.pages:
			if w.atlas.pages[k].get("lost",0)>0:lost.append(D.NAMES[int(k)])
		line(791,558,"、".join(lost) if not lost.is_empty() else "暂无遗失包。",21)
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
		line(788,144,"旧灶菜谱",36,RED)
		line(791,190,"每个生境复燃八处，回船领一道可搭售的菜。",20)
		for group in 16:
			var x:=782+group/8*242
			var y:=230+group%8*42
			var n:=int(archive.get("layers",{}).get(str(group),0))
			line(x,y,Bio.NAMES[group+1],18,TEAL if n else FADE,113)
			for j in 6:
				var at:=Vector2(x+126+22*j,y-7)
				if n>=(j+1)*8:
					draw_texture_rect(Art.texture(Game.FireArchive.product(group,j)),Rect2(at-Vector2(13,13),Vector2(26,26)),false)
				else:
					draw_circle(at,6,Color("dabc91"))
					if n>j*8:draw_arc(at,7,-PI/2,TAU*(n%8)/8.-PI/2,16,TEAL,2.5)
		line(791,581,"全集九十六道。最后一碗蛋炒饭，留给你。",19,FADE)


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
		line(797,515,"与 24 秒氧气。可移泊去读另一家来信。",21)
		var n:int=s.world.atlas.letters.values().count(4)
		line(797,568,"全星已有 %d 家等到了晚饭。"%n,22,TEAL)
		return
	var order:=Meals.request(s)
	var gift:Array=Meals.REWARDS[rank]
	var dish:String=Game.recipes()[order.dish].name
	var hint:="先下井勘查，返船后可查遗迹入口。"
	if not order.left:
		hint="已备妥，今晚试试把它选作招牌菜。"
	elif not order.targets.is_empty():
		var spot:Vector2i=order.targets.front()
		hint="入口线索   ·   %s %d 格，深 %d 米"%["东" if spot.x>=0 else "西",absi(spot.x),spot.y]
	line(790,428,Meals.BANDS[rank]+("  ·  还需复燃 %d 处遗灶"%order.left if order.left else "  ·  炉火已齐"),23,TEAL)
	line(790,468,hint,21,FADE)
	line(790,514,"当日鲜味上桌  ·  "+dish,23,INK)
	Cast.item(self,Vector2(804,556),gift[0],1.6)
	line(834,565,"回礼  "+Game.item_name(gift[0])+" ×"+str(gift[1])+"    ·    每晚一封",20,RED)
