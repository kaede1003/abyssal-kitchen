extends Control
## A survey workbench in the live surface scene. The drill head determines
## which layer can be crossed, independently of the powered drill's speed.
signal closed
signal combat_requested
signal source_requested(index:int,choice:int)
signal report_requested(key:String)
const Salvage=preload("res://game/screen/material_source.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Cave = preload("res://game/world/caverns.gd")
const Art = preload("res://game/field/artwork.gd")
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const L = preload("res://game/ui/ledger.gd")
const Dial = preload("res://game/ui/instruments.gd")
const ICON := {"bit":"P015","mask":"P113","rod":"P130","lamp":"P083","shell":"P143"}
const ACCENT := {"bit":Color("ffbb68"),"mask":Color("b3eb7c"),"rod":Color("b7a7ff"),
	"lamp":Color("ffe5a0"),"shell":Color("ff8f77"),"jet":Color("7befe9")}
const DETAIL := {
	"bit":"特殊钻头能穿透下一段岩层。实际深度还受绳长、井口和绕行影响。",
	"mask":"一级阻断环境毒雾，二级免疫反应毒雾，三级才能抵挡毒水。升级也能降低额外耗氧。",
	"jet":"双脚着地后才开始回充。升级能延长连喷时间，缩短落地等待，提高回充速度。",
	"rod":"落雷前会锁定位置。离开电圈能躲避，避雷针可吸收电击。",
	"lamp":"扩大实时照明与地图勘察半径。岩墙仍会遮住背后的区域。",
	"shell":"隔热甲吸收高温岩层的辐射热，不能抵挡直接接触熔岩。"
}
const STAT := {"bit":"岩层上限","rod":"每次雷击伤害","lamp":"照明半径增量","shell":"每次辐射伤害"}
const RISK := {"mask":"20 m 起  ·  孢林、腐地和毒沼",
	"jet":"着地后回充  ·  空中不恢复",
	"rod":"40 m 起  ·  鸣晶、磁脊和古械层","lamp":"照亮视野内的岩壁和通道",
	"shell":"60 m 起  ·  熔岩地狱和星核裂隙"}
const MID := Vector2(669,344)
var selected := "bit"
var use_core:=false
var lead:Dictionary={}
var frame: Control
var purchase_button: Button
var entries := {}
var stock := {}
var clock := 0.0
var plate: Control
var leaving := false


# Mirrored twin tanks and a pressure dial. The blue exhaust below each
# nozzle is drawn separately so the idle preview can breathe.
const JET_PALETTE:={
	"#":Color("161930"),"d":Color("23345a"),"b":Color("375380"),"a":Color("779aca"),
	"w":Color("fcfbec"),"i":Color("b6dbff"),"o":Color("e97631"),"g":Color("ffbb48"),
	"y":Color("ffe588"),"r":Color("a03831"),"s":Color("703047"),"m":Color("78ffff"),
	"t":Color("20c4cb"),"v":Color("2b6b95")}
const JET_SHELL:=[
	"            #####",
	"           #awwii",
	"    ####   #ib###",
	"   #wiib#  #d#ggg",
	"  #wyggor##dgoyyy",
	" #yggoorrs#gowyyg",
	" #ywgoorrs#ggoggo",
	"##bbdddbb##rr##dd",
	"#wwiaaaaa#gg#aiww",
	"#wiabaaab#oo#a#dd",
	"#wibdabad#og#d#m#",
	"#iidmdabd#go#d#tm",
	"#aibmdabd#oo#d#vt",
	"#aibtdabd#or#b###",
	"#aibvdabd#ro#bbai",
	"#aabddabd#rsr#ddd",
	"#babbbbdd#sroorrs",
	"##yggggoor#dd##rr",
	" #gorrrorr#aibddd",
	"###dddddd##abbwww",
	"#wiiaaabd#bbbdbaa",
	"##ddbbddd####dddb",
	" #maaaavv#   ####",
	"#iimmtttv#       ",
	"##bbbbbd##       ",
	"  ######         "]
static var _jet:ImageTexture


static func _jet_icon(c:CanvasItem,p:Vector2,scale_px:int,t:float)->void:
	if _jet==null:
		var sheet:=Image.create(34,26,false,Image.FORMAT_RGBA8)
		for y in JET_SHELL.size():
			var row:String=JET_SHELL[y]
			for x in row.length():
				var key:=row[x]
				if key==" ":continue
				sheet.set_pixel(x,y,JET_PALETTE[key])
				sheet.set_pixel(33-x,y,JET_PALETTE[key])
		_jet=ImageTexture.create_from_image(sheet)
	var start:Vector2=(p-Vector2(17,16)*scale_px).round()
	for side:int in [5,29]:
		var nozzle:=start+Vector2(side,25)*scale_px
		var height:=6+roundi(sin(t*14+side)*1.2)
		for y in height:
			var w:=maxi(1,roundi(4.*(height-y)/height))
			var pos:=nozzle+Vector2(0,y*scale_px)
			c.draw_rect(Rect2(pos-Vector2.RIGHT*w*scale_px,Vector2(2*w,1)*scale_px),Color("2ebaff"))
			if y<height-2:
				c.draw_rect(Rect2(pos-Vector2.RIGHT*(w-1)*scale_px,Vector2(2*w-2,1)*scale_px),Color("b1fff2"))
	c.draw_texture_rect(_jet,Rect2(start,Vector2(34,26)*scale_px),false)


static func entry(camp) -> void:
	if not Outfit.enabled(Game.s):
		return
	Ink.backplate(camp.hud,Rect2(477,693,97,102))
	var b:=Ink.tile(camp.hud,Rect2(486,699,79,91),"armor","防护",camp.open_device.bind("protection"),
		"井下防护    U\n破层钻头、喷气背包、随行探灯和环境防护")
	b.name="Protection"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	size = UI.RECT.size
	_refresh()


func handle_back() -> bool:
	if not leaving:
		leaving = true
		closed.emit()
	return true


func _process(dt: float) -> void:
	if Game.settings.motion:
		clock += dt
		plate.queue_redraw()


func key_pressed(code: Key) -> void:
	if code==KEY_6 and Game.s.world.get("journey",false):
		combat_requested.emit()
	elif code==KEY_F and not lead.is_empty():
		source_requested.emit(lead.index,lead.choice)
	elif code==KEY_X and _can_switch():
		_switch_recipe()
	elif code in [KEY_UP,KEY_DOWN]:
		var next := posmod(Outfit.IDS.find(selected)+(1 if code==KEY_DOWN else -1),Outfit.IDS.size())
		_select(Outfit.IDS[next])
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not purchase_button.disabled:
		_buy()
	elif code in [KEY_U,KEY_BACKSPACE]:
		handle_back()


func _select(id: String) -> void:
	if selected == id:
		return
	selected = id
	_refresh()


func _can_switch()->bool:
	return selected=="bit" and Game.Journey.blueprint(Game.s,Outfit.level(Game.s,selected)+1)


func _switch_recipe()->void:
	use_core=not use_core
	Sound.fx("select")
	_refresh()


func _buy() -> void:
	if not Outfit.purchase(selected,use_core):
		Sound.fx("deny")
	else:
		use_core=false
	_refresh()


func _replenish(id: String) -> void:
	if not Outfit.restock(selected,id,use_core):
		Sound.fx("deny")
	_refresh()


func _refresh() -> void:
	if is_instance_valid(frame):
		remove_child(frame)
		frame.queue_free()
	frame=UI.layer(self)
	entries.clear()
	stock.clear()
	lead={}
	L.shade(frame,742,887,.26)
	Ink.backplate(frame,Rect2(34,39,364,732),.86)
	Ink.backplate(frame,Rect2(939,39,466,73),.86)
	Ink.backplate(frame,Rect2(939,128,466,643),.87)
	L.label(frame,"井下防护",67,65,208,61,32,Ink.White)
	var owned:=0
	for i in Outfit.IDS.size():
		var id:String=Outfit.IDS[i]
		owned+=int(Outfit.level(Game.s,id)>0)
		var row:=Ink.key(frame,Rect2(55,146+90*i,322,87),_select.bind(id),
			Outfit.LABEL[id]+"    ·    ↑ ↓\n"+DETAIL[id],_row.bind(id))
		if id=="jet":row.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		row.name="Kit_"+id
		entries[id]=row
	L.label(frame,"已装 %d 项"%owned,255,71,109,54,21,Ink.Aqua,UI.RIGHT)
	L.rule(frame,69,137,292)
	L.rule(frame,69,697,292)
	UI.icon(frame,"rope",Vector2(88,732),3)
	L.label(frame,"绳长",123,704,105,56,22,Ink.Fog)
	L.label(frame,"%d m"%Game.attr("rope"),225,704,137,56,25,Ink.Gold,UI.RIGHT)
	plate=UI.layer(frame,Rect2(414,103,510,476))
	if selected=="jet":plate.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	plate.draw.connect(_instrument)
	UI.tip(plate,DETAIL[selected]+("\n按住 F 喷气。" if selected=="jet" else ""))
	_ruler()
	UI.icon(frame,"coin",Vector2(985,75),3.4)
	var funds:=str(Game.s.credits)
	L.label(frame,funds,1017,45,157,59,26 if funds.length()<9 else 20,Ink.Gold)
	if Game.s.world.get("journey",false):
		L.action(frame,"BattleKit",Rect2(1167,39,161,72),"blade","战备",combat_requested.emit,
			"长战整备    6  ·  手柄 Y\n探索图纸、制作与切换战备。")
	Dial.key(frame,"close",Rect2(1337,45,56,58),handle_back,"返回营地    Esc","","plain",1.22)
	_order()


func _row(b: Button, id: String) -> void:
	var on:=id==selected
	var hot:=b.is_hovered()
	var c:Color=ACCENT[id]
	var p:=Vector2(48,42)
	if hot:
		p.y-=2
	if on or hot:
		L._glow(b,p,48,Color(c,.42 if on else .18))
		if on:
			L._diamond(b,Vector2(4,47),5,c)
	if id=="jet":
		_jet_icon(b,p,2,0.)
	else:b.draw_texture_rect(Art.texture(ICON[id]),Rect2(p-Vector2(36,36),Vector2(72,72)),false)
	var lv:=Outfit.level(Game.s,id)
	Ink.text(b,Vector2(101,46),Outfit.LABEL[id],25,c if on else Ink.White,157)
	Ink.text(b,Vector2(248,46),"%d 级"%lv,21,Ink.Fog,59,UI.RIGHT)
	var n:int=Outfit.PRICES[id].size()
	var w:=floori(206.0/n)
	for i in n:
		b.draw_rect(Rect2(102+i*w,64,w-4,5),c if lv>i else Color("3b5066"))


func _instrument() -> void:
	var p:=MID-plate.position
	var c:Color=ACCENT[selected]
	L._glow(plate,p,255,Color("05182adf"))
	plate.draw_circle(p,168,Color("08182bd0"),true,-1,true)
	plate.draw_arc(p,167,.0,TAU,92,Color("8ec5da8e"),2.0,true)
	plate.draw_arc(p,137,.0,TAU,92,Color(c,.27),1.0,true)
	for i in 48:
		var d:=Vector2.from_angle(PI*2*i/48.0)
		plate.draw_line(p+d*(150.0 if i%4==0 else 156.0),p+d*161,Color(c,.68 if i%4==0 else .36),2.0,true)
	for i in 4:
		var a:=i*PI*.5+clock*.16
		plate.draw_arc(p,176,a,a+.82,24,c,2.0,true)
		L._diamond(plate,p+Vector2.from_angle(a)*176,5,c)
	L._glow(plate,p,136,Color(c,.29))
	var bob:=roundf(3.0*sin(clock*1.9))
	if selected=="jet":
		_jet_icon(plate,p+Vector2(0,bob),6,clock)
	else:plate.draw_texture_rect(Art.texture(ICON[selected]),Rect2(p+Vector2(-126,-126+bob),Vector2(252,252)),false)


func _ruler() -> void:
	var x:=444
	var w:=449
	Ink.backplate(frame,Rect2(421,598,495,150),.84)
	L.label(frame,"可下探",x,608,122,44,22,Ink.Fog)
	var cap:=Outfit.depth_limit(Game.s)
	var rope:=int(Game.attr("rope"))
	var world_depth:=Cave.dimensions(Game.cave_seed(),Game.s.world.continent.story).y
	var reach:=mini(world_depth,mini(cap,rope))
	var status:=L.label(frame,"%d m"%reach,x+169,607,w-169,44,25,Ink.Aqua,UI.RIGHT)
	UI.tip(status,"直井估算 · 本星球深 %d m\n钻头可到 %d m，牵引绳长 %d m。绕岩会多用绳长。"%[world_depth,cap,rope])
	var line:=UI.layer(frame,Rect2(x,655,w,78))
	line.draw.connect(func():
		var tone:=Ink.Aqua
		var span:float=Outfit.LIMIT.back()
		for i in Outfit.LIMIT.size():
			var start:int=Outfit.LIMIT[i-1] if i else 0
			var end:int=Outfit.LIMIT[i]
			var x0:=roundi(start*w/span)
			var x1:=roundi(end*w/span)
			var color:=Color("485b72") if start<world_depth else Color("2b3649")
			line.draw_rect(Rect2(x0,13,x1-x0-3,9),color)
			if reach>start:
				var fill:=roundi((mini(end,reach)-start)*w/span)
				line.draw_rect(Rect2(x0,13,maxi(1,fill-3),9),tone)
			var shade:=Ink.Fog if end<=world_depth else L.BLUE.darkened(.25)
			Ink.text(line,Vector2(x1-39,56),str(end),17,shade,40,UI.RIGHT)
		L._diamond(line,Vector2(roundi(reach*w/span)-2,17),7,Ink.Gold)
	)
	UI.tip(line,"直井深度   ·   单位为米\n破层钻头和牵引绳共同限制下探距离。")


func _figure(lv: int) -> String:
	match selected:
		"bit": return "%d m" % Outfit.LIMIT[lv]
		"rod": return str(Outfit.SHOCK[lv])
		"lamp": return "+%d m" % lv
		"shell": return str(Outfit.HEAT[lv])
	return ""


func _specification(lv:int)->Array:
	if selected=="jet":
		return [
			["连续喷射","%.2f 秒"%Outfit.JET[lv]],
			["落地等待","%.2f 秒"%Outfit.SETTLE[lv]],
			["每秒回充","%.2f 秒"%Outfit.CHARGE[lv]]]
	return [
		["环境毒雾","阻断" if lv>0 else "未防护"],
		["毒水每秒伤害",str(Outfit.POISON[lv])],
		["反应毒雾每秒伤害",str(Outfit.FUME[lv])],
		["每秒额外耗氧","%.2f 秒"%Outfit.FILTER[lv]]]


func _compare(x:int,lv:int,maxed:bool)->void:
	L.rule(frame,x,242,398)
	var current:=_specification(lv)
	var next:=_specification(lv+1) if not maxed else []
	var stride:=48 if current.size()==3 else 36
	for i in current.size():
		var y:=249+i*stride
		var label:=L.label(frame,current[i][0],x,y,176,stride,20,Ink.Fog)
		UI.tip(label,DETAIL[selected])
		var value:=L.label(frame,current[i][1],x+178,y,220 if maxed else 86,stride,21,Ink.White,UI.RIGHT)
		value.name="Current"+str(i)
		if maxed:continue
		L.label(frame,"→",x+268,y,36,stride,20,Ink.Fog,UI.CENTER)
		var improved:bool=current[i][1]!=next[i][1]
		var after:=L.label(frame,next[i][1],x+306,y,92,stride,21,Ink.Aqua if improved else Ink.Fog,UI.RIGHT)
		after.name="Next"+str(i)


func _order() -> void:
	var bill:=Outfit.cost(Game.s,selected,use_core)
	var lv:=Outfit.level(Game.s,selected)
	var maxed:=bill.is_empty()
	var color:Color=ACCENT[selected]
	var x:=971
	var width:=398
	var title:=L.label(frame,Outfit.LABEL[selected],x,149,275,60,33,color)
	UI.tip(title,DETAIL[selected])
	L.label(frame,"满级" if maxed else "升至 %d 级"%(lv+1),x+257,153,141,54,22,Ink.Fog,UI.RIGHT)
	var risk:String=RISK.get(selected,"")
	if selected=="bit":
		var next:int=Outfit.LIMIT[lv+1] if not maxed else Outfit.LIMIT[lv]
		var depth:=Cave.dimensions(Game.cave_seed(),Game.s.world.continent.story).y
		if Outfit.LIMIT[lv]>=depth:
			risk="钻头已覆盖本星球全部岩层"
		elif next>Game.attr("rope"):
			risk="破层后仍受绳长限制"
		else:
			risk="可抵达本星球最深层" if next>=depth else "贯穿到第 %d 米岩层"%next
	var multi:=selected in ["jet","mask"]
	var field:=L.label(frame,risk,x,201 if multi else 212,width,35 if multi else 42,21,Ink.Fog)
	UI.tip(field,DETAIL[selected])
	if multi:
		_compare(x,lv,maxed)
	else:
		L.rule(frame,x,272,width)
		var stat:=L.label(frame,STAT[selected],x,284,width,42,22,Ink.Fog)
		UI.tip(stat,DETAIL[selected])
		if _can_switch():
			var note:="改用模组，保留一枚甲核" if use_core else "改用甲核，保留一份模组"
			var word:="甲核工艺" if use_core else "模组工艺"
			L.link(frame,"Recipe",Rect2(x+225,281,175,48),"",word+"  ⇄",_switch_recipe,note+"    X",Ink.Gold,20)
		elif selected=="bit" and Game.Journey.DRILLS.has(lv+1) and Game.s.world.get("journey",false):
			var clue:int=Game.Journey.DRILLS[lv+1]
			var recipe_note:=L.label(frame,"替代配方",x+232,284,166,42,21,Ink.Fog,UI.RIGHT)
			UI.tip(recipe_note,Game.Journey.HINTS[clue]+"\n完成其一可用模组代替甲核。查看黑匣子    P")
		L.label(frame,_figure(lv),x,327,145,63,35,Ink.White)
		if not maxed:
			L.label(frame,"→",x+144,327,60,63,30,Ink.Fog,UI.CENTER)
			L.label(frame,_figure(lv+1),x+217,327,181,63,35,Ink.Aqua,UI.RIGHT)
	L.rule(frame,x,401,width)
	if maxed:
		L.label(frame,"已全部装配",x,452,width,62,26,Ink.Aqua)
		L.para(frame,DETAIL[selected],Rect2(x,525,width,96),21,Ink.Fog)
		purchase_button=L.action(frame,"Complete",Rect2(x,660,width,76),"armor","已满级",Callable(),"已装配最高等级",false)
		return
	var requirement:=Outfit.requirement(Game.s,selected)
	if selected=="bit" and requirement.is_empty():
		lead=_find_parts(bill)
		if not lead.is_empty():
			Ink.backplate(frame,Rect2(421,39,495,72),.88)
			var station:String=lead.title+"   ·   "+Game.cost_text(lead.useful)
			var info:String=lead.method+"    F\n查看可达的材料来源，不会扣款或移动飞船。"
			L.link(frame,"Route",Rect2(446,43,462,61),"journal",station,
				source_requested.emit.bind(lead.index,lead.choice),info,Ink.Aqua,20)
	var ready:=Game.has(bill) and requirement.is_empty()
	var price:int=bill.credits
	UI.icon(frame,"coin",Vector2(x+17,440),2.8)
	L.label(frame,"装配费",x+52,416,146,46,22,Ink.White)
	L.label(frame,str(price),x+219,416,179,46,25,Ink.Gold if Game.s.credits>=price else Ink.Pink,UI.RIGHT)
	var y:=470
	for part in bill:
		if part=="credits":
			continue
		_material(part,int(bill[part]),x,y)
		y+=55
	var caption:="装配" if lv==0 else "升级"
	var hint:="装配%s    Enter\n%s" % [Outfit.LABEL[selected],Game.cost_text(bill)]
	if not requirement.is_empty():
		Ink.backplate(frame,Rect2(421,35,495,92),.91)
		UI.icon(frame,"journal",Vector2(461,81),3.5)
		L.label(frame,"图纸来源",497,44,318,32,19,Ink.Gold)
		var source:=L.label(frame,requirement,497,76,403,40,21,Ink.White)
		source.name="Blueprint"
		caption="未得图纸"
		hint=requirement
	elif not ready:
		caption="材料不足" if price<=Game.s.credits else "星币不足"
		hint="还缺 "+Game.cost_text(bill,true)
	purchase_button=L.action(frame,"Purchase",Rect2(x,658,width,76),"repair",caption,_buy,hint,ready)


# Compare only what is missing in the chosen recipe. Keep the ship, the
# bag and the storage account untouched until the player actually returns.
func _find_parts(bill:Dictionary)->Dictionary:
	var best:={}
	var best_value:=0
	for row in Game.Chapters.manifest(Game.s):
		if row.done or row.port>Game.Districts.unlocked(Game.s):continue
		if Outfit.depth_limit(Game.s)<=row.y or Game.attr("rope")<=row.y:continue
		if row.index==2 and (Game.s.gear.rope<3 or Outfit.level(Game.s,"lamp")==0):continue
		if row.index==3 and Outfit.level(Game.s,"mask")==0:continue
		for choice in 2:
			var parcel:Dictionary=Game.Chapters.GIFTS[row.index][choice]
			var value:=0
			var useful:={}
			for id in parcel:
				var n:=mini(parcel[id],int(bill.get(id,0))-Game.count(id))
				if n<=0:continue
				useful[id]=n
				value+=n*(10000 if id in Outfit.FIELD_ONLY else int(Game.Catalog.ITEMS[id][4]))
			if value>best_value:
				best_value=value
				best={"index":row.index,"title":row.title,"method":row.choices[choice],"useful":useful,"choice":choice}
	return best


func _material(id: String, need: int, x: int, y: int) -> void:
	var available:=Game.count(id)
	var missing:=Outfit.shortage(selected,id,use_core)
	var field_only:=Outfit.FIELD_ONLY.has(id)
	var title:=Game.item_name(id)
	var icon:=UI.icon(frame,id,Vector2(x+17,y+24),2.91)
	if Game.Catalog.ITEMS.has(id):
		UI.tip(icon,Salvage.hint(id) if id in Game.Catalog.SALVAGE else Game.item_tip(id))
	L.label(frame,title,x+45,y,90,46,21,Ink.White)
	var count:="%d / %d"%[available,need]
	if available>999:
		count="999+ / %d"%need
	L.label(frame,count,x+132,y,104,46,21,Ink.Aqua if not missing else Ink.Pink,UI.RIGHT)
	if not missing:
		L.label(frame,"已备齐",x+273,y,125,46,20,Ink.Aqua,UI.RIGHT)
		return
	if id in Game.Catalog.SALVAGE:
		Salvage.draw(frame,id,Rect2(x+246,y,155,47),report_requested)
		return
	if field_only:
		var source:Array=Game.bit_source(Outfit.level(Game.s,"bit")+1)
		var location:=L.label(frame,source[0],x+239,y,159,46,20,Ink.Gold,UI.RIGHT)
		var detail:="装备防毒面具后，在毒沼采集琥珀。" if id=="antitoxin" else "击败%s，次日可再战。\n掉落物可升级钻头，也可用于修船。"%source[1]
		UI.tip(location,detail+"\n"+source[0]+"  ·  非卖品")
		UI.tip(icon,location.get_meta(&"hover_text"))
		return
	var total:int=Game.Catalog.ITEMS[id][4]*missing
	var tip:="按仓库价补齐 %s ×%d    ·    %d 星币\n%s"%[Game.item_name(id),missing,total,Game.item_tip(id)]
	var b:=Ink.key(frame,Rect2(x+246,y,155,47),_replenish.bind(id),tip,func(row):
		var tint:=Ink.Gold if row.is_hovered() else Ink.White
		Ink.text(row,Vector2(12,31),"买入",20,tint,49)
		UI.Cast.item(row,Vector2(78,23),"coin",2.15)
		Ink.text(row,Vector2(92,31),str(total),21,Ink.Gold,60,UI.RIGHT)
	)
	b.name="Restock_"+id
	stock[id]=L.enable(b,Game.s.credits>=total)
