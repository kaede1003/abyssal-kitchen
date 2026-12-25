extends Control
## Field notebook. IDs link every source to its harvest and its cooked or
## crafted output. Collecting a record is independent of carrying a specimen.
signal closed
signal navigate(section:String)
const Pen = preload("res://game/field/note_ink.gd")
const Folio = preload("res://game/field/note_folio.gd")
const Records = preload("res://game/field/note_records.gd")
const BOOK = preload("res://game/field/images/field-notes.png")
const BOOK_RECT := Rect2(77,18,1344,756)
const LEFT_X := 160
const RIGHT_X := 778
const INNER := 526
const Data=preload("res://game/field/records.gd")
const Biome=preload("res://game/world/habitats.gd")
const Ink=preload("res://game/ui/breeze.gd")
const UI=preload("res://game/ui/ui.gd")
const GROUPS:=["monsters","items","places","ruins","bosses","jobs"]
const NAMES:=["生物","物品","地形","遗迹","首领","委托"]
const TABS:=["全部","已收录","珍藏"]
const SIZE:=20

var group:=0
var page:=0
var mode:=0
var zone:=0
var pick:=""
var trail:Array=[]
var matches:Array=[]
var paper:Control
var query:LineEdit
var total:=0
var closing:=false
var return_tab: Button
var fold: Folio
var bookmarks: Array[Button] = []
var active_tab := -1
var _motion: Tween
var _pencil: ShaderMaterial
var _crisp: ShaderMaterial
var _sepia_ref: ShaderMaterial
var _live_plate: Control
var _anim_t := 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not Game.settings.motion:
		return
	if is_instance_valid(_live_plate):
		_anim_t += delta
		_live_plate.queue_redraw()


func _ready() -> void:
	size=UI.RECT.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_crisp=ShaderMaterial.new()
	_crisp.shader=preload("res://game/art/pixel_crisp.gdshader")
	_pencil=ShaderMaterial.new()
	_pencil.shader=Shader.new()
	_pencil.shader.code="""
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	// Inherit the coverage of the actual specimen, never its palette or
	// surface detail. The fine pencil hatching follows the page.
	float stripe = mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 7.0);
	float graphite = 0.395 + step(5.0, stripe)*0.045;
	COLOR = vec4(vec3(graphite),smoothstep(0.06,0.48,COLOR.a));
}
"""
	_sepia_ref=ShaderMaterial.new()
	_sepia_ref.shader=Shader.new()
	_sepia_ref.shader.code="""
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float a = smoothstep(0.08, 0.50, COLOR.a);
	COLOR = vec4(0.42, 0.30, 0.22, a * 0.54);
}
"""
	UI.swatch(self,UI.RECT,Color("160e07ce"))
	for i in GROUPS.size():
		var b := Ink.key(self,Rect2(22,149+i*76,120,64),_select_tab.bind(i),NAMES[i]+"索引",_tab_ink.bind(i))
		b.name="Group_%d" % i
		bookmarks.append(b)
	_strap("Pack",Rect2(190,680,157,76),"pack","背包","打开背包    B",_goto.bind("pack"),Color("1e625b"))
	_strap("Medals",Rect2(392,680,250,76),"achievement","勋章  %d / 96" % Game.s.book.earned.size(),"勋章册    H",_goto.bind("medals"),Color("8e4526"))
	_strap("Return",Rect2(1032,680,217,76),"journal","上一条","返回前一条记录    Esc",_back,Color("724166"))
	return_tab=get_node("Return")
	var image := TextureRect.new()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	image.texture=BOOK
	UI.place(self,image,BOOK_RECT)
	query=LineEdit.new()
	query.name="Search"
	query.placeholder_text="已遇见的名称或编号"
	query.add_theme_font_override("font",UI.FONT)
	query.add_theme_font_size_override("font_size",18)
	query.add_theme_color_override("font_color",Pen.INK)
	query.add_theme_color_override("font_placeholder_color",Color("986f51"))
	query.add_theme_color_override("caret_color",Pen.GREEN)
	query.add_theme_color_override("selection_color",Color("2a6867"))
	query.add_theme_color_override("font_selected_color",Pen.PAPER)
	query.add_theme_color_override("clear_button_color",Pen.CORAL)
	query.add_theme_color_override("clear_button_color_pressed",Pen.INK)
	query.max_length=32
	query.clear_button_enabled=true
	var style:=StyleBoxEmpty.new()
	style.content_margin_left=31
	style.content_margin_right=4
	query.add_theme_stylebox_override("normal",style)
	query.add_theme_stylebox_override("focus",style)
	UI.place(self,query,Rect2(483,71,219,40),Control.MOUSE_FILTER_STOP)
	query.text_changed.connect(_search)
	query.text_submitted.connect(func(_value:String):query.release_focus())
	query.draw.connect(_search_art)
	paper=UI.layer(self)
	fold=Folio.new()
	UI.place(self,fold,UI.RECT)
	Ink.key(self,Rect2(1343,55,54,54),_close,"收起手记    Esc",_draw_close).name="Close"
	_refresh()


func _draw_close(b: Button) -> void:
	var center := Vector2(27,27)
	b.draw_circle(center+Vector2(0,3),23,Color("69341b"))
	b.draw_circle(center,22,Color("ffcd70"))
	b.draw_circle(center,19,Color("ba4525") if b.is_hovered() else Color("844026"))
	for s in [-1,1]:
		var p := Vector2(7,7*s)
		b.draw_line(center-p,center+p,Pen.PAPER,3.5,true)


func _strap(key: String, r: Rect2, icon: String, title: String, hint: String, cb: Callable, color: Color) -> void:
	var b := Ink.key(self,r,cb,hint,func(c):
		var box := Rect2(0,-14,c.size.x,89)
		c.draw_rect(box,color.darkened(.46))
		c.draw_rect(box.grow(-3),color.lightened(.1) if c.is_hovered() else color)
		for x in range(9,int(c.size.x)-9,8):
			c.draw_rect(Rect2(x,65,4,2),Color("f7dd938e"))
		var start: float = (c.size.x-UI.FONT.get_string_size(title,0,-1,20).x-42)*.5
		UI.Cast.item(c,Vector2(start+17,44),icon,2.75)
		Pen.text(c,Vector2(start+42,52),title,c.size.x-start-46,20,Pen.PAPER)
	)
	b.name=key


func _search_art() -> void:
	var col := Pen.GREEN if query.has_focus() else Pen.FADED
	query.draw_arc(Vector2(12,18),7.5,0,TAU,21,col,2.4,true)
	query.draw_line(Vector2(17,24),Vector2(24,30),col,3.2,true)
	Pen.line(query,Vector2(0,39),Vector2(216,38),Color(col,.74),1.6)


func _tab_ink(b: Button, i: int) -> void:
	Pen.bookmark(b,i,NAMES[i],group==i)


func _tabs() -> void:
	if active_tab==group: return
	var animated: bool = Game.settings.motion and active_tab!=-1
	if _motion: _motion.kill()
	if animated:
		_motion=create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in bookmarks.size():
		var x := 5 if i==group else 22
		if animated:
			_motion.tween_property(bookmarks[i],"position:x",float(x),.28)
		else:
			bookmarks[i].position.x=x
		bookmarks[i].queue_redraw()
	active_tab=group


func _turn(delta:int) -> void:
	if delta!=0:
		fold.turn(delta)
		Sound.fx("open")


func _close()->void:
	if closing:return
	closing=true
	closed.emit()

func handle_back()->bool:
	if query.has_focus():
		query.release_focus()
		return true
	if not trail.is_empty():
		_back()
		return true
	_close()
	return true

func _goto(dest:String)->void:
	navigate.emit(dest)

func _search(_text:String)->void:
	page=0
	pick=""
	_refresh()

func _select_tab(i:int)->void:
	_turn(i-group)
	query.release_focus()
	group=i
	mode=0
	page=0
	pick=""
	trail=[]
	query.text=""
	_refresh()

func _filter(which:int)->void:
	mode=which
	page=0
	pick=""
	_refresh()

func _jump(delta:int)->void:
	var previous:=page
	page=clampi(page+delta,0,maxi(0,(matches.size()-1)/SIZE))
	if previous==page:return
	_turn(delta)
	pick=""
	_refresh()

func _change_zone(dir:int)->void:
	_turn(dir)
	zone=posmod(zone+dir,17)
	page=0
	pick=""
	_refresh()

func _reset()->void:
	zone=0
	_select_tab(group)

func _known(id:String)->bool:
	return Game.s.book.seen.has(id)

func _mark(id:String)->void:
	var stars:Dictionary=Game.s.book.stars
	if stars.has(id):
		stars.erase(id)
	else:
		stars[id]=true
	Game.save_game()
	_refresh()

func _open(id:String)->void:
	var k:=_group_of(id)
	if k<0:return
	var list_entries:Array=Data.db()[GROUPS[k]]
	var index:=list_entries.find(Data.row(id))
	if index<0 or pick==id:return
	_turn(1)
	query.release_focus()
	trail.append([group,zone,mode,query.text,pick,page])
	mode=0
	zone=0
	group=k
	pick=id
	query.text=""
	page=index/SIZE
	_refresh()

func _back()->void:
	if trail.is_empty():return
	_turn(-1)
	var a:Array=trail.pop_back()
	group=a[0]
	zone=a[1]
	mode=a[2]
	query.text=a[3]
	pick=a[4]
	page=a[5]
	_refresh()

func _group_of(id:String)->int:
	if id.is_empty() or Data.row(id).is_empty():return -1
	return {"C":0,"T":2,"R":3,"B":4,"Q":5}.get(id[0],1)

func _display(e:Dictionary)->String:
	return Records.name_of(e)

func _ranked()->Array:
	var a:Array=Data.db()[GROUPS[group]]
	var chosen:Array=[]
	total=0
	var term:=query.text.strip_edges().to_lower()
	for e in a:
		var got:=_known(e.id)
		if got:total+=1
		var exposed:=Records.encountered(e.id)
		if zone!=0 and (not exposed or e.zone!=zone):continue
		if mode==1 and not got:continue
		if mode==2 and not Game.s.book.stars.has(e.id):continue
		if not term.is_empty():
			if not exposed:continue
			# Query only fields already visible in the notebook. The raw
			# record also contains names of future drops, recipes and jobs.
			var haystack:String=e.id+" "+_display(e)
			if e.id.begins_with("Q"):haystack+=" "+_display(Data.row(e.target))
			if not haystack.to_lower().contains(term):continue
		chosen.append(e)
	return chosen

func _refresh() -> void:
	UI.clear(paper)
	return_tab.visible=not trail.is_empty()
	_tabs()
	matches=_ranked()
	var all:Array=Data.db()[GROUPS[group]]
	var fixed := UI.layer(paper)
	fixed.draw.connect(_heading.bind(fixed))
	Pen.label(paper,"星港手记",Rect2(231,59,186,58),32,Pen.TEAL)
	_arrow("PrevZone",Vector2(178,140),-1,_change_zone.bind(-1),"上一个生境")
	_arrow("NextZone",Vector2(354,140),1,_change_zone.bind(1),"下一个生境")
	Pen.label(paper,"全部生境" if zone==0 else Biome.NAMES[zone],Rect2(198,116,136,46),19,Pen.GREEN,UI.CENTER)
	for m in TABS.size():
		var box := Rect2(422+m*94,118,91,44)
		Ink.key(paper,box,_filter.bind(m),TABS[m],_mode_ink.bind(m)).name="Filter_%d"%m
	page=clampi(page,0,maxi(0,(matches.size()-1)/SIZE))
	var batch:=matches.slice(page*SIZE,(page+1)*SIZE)
	var collected := "%d / %d  已收录" % [total,all.size()]
	Pen.label(paper,collected,Rect2(LEFT_X+6,566,207,46),18,Pen.GREEN)
	if batch.is_empty():
		pick=""
		Pen.label(paper,"没有匹配的记录",Rect2(242,304,372,50),24,Pen.FADED,UI.CENTER)
		_plain("Reset",Rect2(324,383,202,53),"清除筛选",_reset,"显示全册")
		_empty()
		return
	var codes:Array=batch.map(func(e):return e.id)
	if not codes.has(pick):pick=batch[0].id
	for i in batch.size():
		var entry:Dictionary=batch[i]
		var r:=Rect2(LEFT_X+(i%5)*110,166+(i/5)*95,107,94)
		var info := _cell_tip(entry)
		var cell := Ink.key(paper,r,_focus.bind(entry.id),info,_draw_cell.bind(entry))
		cell.name="Entry_"+entry.id
		if not Records.encountered(entry.id):
			_silhouette(cell,entry,Vector2(53,33),Vector2(74,54))
		else:
			_specimen_cell(cell,entry)
	var pages:=maxi(1,ceili(float(matches.size())/SIZE))
	_arrow("Previous",Vector2(523,589),-1,_jump.bind(-1),"上一页    ←",page>0)
	_arrow("Next",Vector2(682,589),1,_jump.bind(1),"下一页    →",page<pages-1)
	Pen.label(paper,"%d / %d"%[page+1,pages],Rect2(549,565,106,46),21,Pen.BODY,UI.CENTER)
	_detail(Data.row(pick))


func _heading(c: Control) -> void:
	Pen.line(c,Vector2(161,161),Vector2(703,162),Color("a76d3a66"),1.4)
	Pen.line(c,Vector2(166,558),Vector2(698,558),Color("a76d3a66"),1.4)
	Pen.line(c,Vector2(227,107),Vector2(358,104),Color("af623296"),1.4)
	var h := int(Game.s.get("look",0))
	Pen.draw_portrait(c, Vector2(418.5, 86.5), 25.0, h)
	for i in 3:
		Pen.line(c,Vector2(449,77)+Vector2(0,i*4),Vector2(455+i%2*6,69+i*8),Pen.CORAL)


func _mode_ink(b: Button, i: int) -> void:
	var color := Pen.GREEN if i==mode or b.is_hovered() else Pen.FADED
	if i==mode:
		Pen.brush(b,Rect2(6,18,b.size.x-11,18),Color("ffb84f85"))
	Pen.text(b,Vector2(0,28),TABS[i],b.size.x,19,color,UI.CENTER)


func _plain(name_key: String, rect: Rect2, text: String, cb: Callable, tip: String) -> void:
	var button := Ink.key(paper,rect,cb,tip,func(b):
		var col := Pen.CORAL if b.is_hovered() else Pen.GREEN
		Pen.text(b,Vector2(0,b.size.y*.5+7),text,b.size.x,19,col,UI.CENTER)
		Pen.line(b,Vector2(8,b.size.y-7),Vector2(b.size.x-8,b.size.y-10),Color(col,.66))
	)
	button.name=name_key


func _arrow(name_key: String, p: Vector2, sign_x: int, cb: Callable, tip: String, enabled := true) -> void:
	var b := Ink.key(paper,Rect2(p-Vector2(20,21),Vector2(40,42)),cb,tip,func(c):
		var color := Pen.CORAL if c.is_hovered() else Pen.BODY
		var side := Vector2(sign_x*8,0)
		Pen.arrow(c,Vector2(20,21)-side*1.3,Vector2(20,21)+side,0,color)
	)
	b.name=name_key
	b.disabled=not enabled
	if not enabled:
		b.modulate.a=.32
		b.mouse_default_cursor_shape=Control.CURSOR_ARROW


func _focus(id:String) -> void:
	pick=id
	query.release_focus()
	Sound.fx("select")
	_refresh()


func _silhouette(host: Control,entry: Dictionary,mid:Vector2,span:Vector2) -> void:
	var mask:=UI.layer(host,Rect2(Vector2.ZERO,host.size))
	mask.name="Silhouette"
	mask.material=_pencil
	mask.draw.connect(Pen.specimen.bind(mask,entry,mid,span,Color.WHITE,false,0.0,true))


func _specimen_cell(host: Button, entry: Dictionary) -> void:
	var art:=UI.layer(host,Rect2(Vector2.ZERO,host.size))
	art.name="SpecimenArt"
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	art.material=null if Pen.Art.uses_smooth_art(entry.id) else _crisp
	art.draw.connect(func():
		var hot:=host.is_hovered()
		var lit:bool=entry.id==pick
		var center:=Vector2(53,33-(2 if hot else 0))
		var span:=Vector2(79,59) if hot or lit else Vector2(74,54)
		Pen.specimen(art,entry,center,span)
	)
	var fg:=UI.layer(host,Rect2(Vector2.ZERO,host.size))
	fg.name="CellMarks"
	fg.draw.connect(func():
		if _known(entry.id):
			fg.draw_circle(Vector2(12,9),6,Pen.GREEN)
			fg.draw_polyline(PackedVector2Array([Vector2(9,9),Vector2(11,11),Vector2(15,6)]),Pen.PAPER,2,true)
		if Game.s.book.stars.has(entry.id):
			Pen.star(fg,Vector2(92,12),9,true,Pen.CORAL)
	)
	host.mouse_entered.connect(art.queue_redraw)
	host.mouse_exited.connect(art.queue_redraw)


func _draw_cell(b: Button,e: Dictionary) -> void:
	var hot := b.is_hovered()
	var lit: bool = e.id==pick
	var known := _known(e.id)
	var center := Vector2(53,33-(2 if hot else 0))
	if lit or hot:
		Pen.splash(b,center,Vector2(43,31),Color("ffae388e") if lit else Color("649f994b"),int(e.id.substr(1)))
	if lit:
		Pen.arc(b,center,Vector2(46,31),Pen.CORAL,1.7)
		Pen.line(b,Vector2(23,89),Vector2(78,87),Pen.CORAL)
	if not Records.encountered(e.id):
		if known:
			b.draw_circle(Vector2(12,9),6,Pen.GREEN)
			b.draw_polyline(PackedVector2Array([Vector2(9,9),Vector2(11,11),Vector2(15,6)]),Pen.PAPER,2,true)
		if Game.s.book.stars.has(e.id):
			Pen.star(b,Vector2(92,12),9,true,Pen.CORAL)
	var col := Pen.CORAL if lit else Pen.GREEN if known or hot else Pen.BODY
	var title := _display(e)
	if group==5 and Records.encountered(e.id):title=_display(Data.row(e.target))
	Pen.text(b,Vector2(0,82),title,105,17,col,UI.CENTER)


func _cell_tip(e: Dictionary) -> String:
	if not Records.encountered(e.id):return Records.HIDDEN
	var caption := "%s    %s" % [e.id,_display(e)]
	if e.id.begins_with("Q"):caption+="    "+e.type
	var note := Records.hint(e)
	return caption+("\n"+note if not note.is_empty() else "")


func _empty() -> void:
	var sketch := UI.layer(paper)
	sketch.draw.connect(func():
		Pen.sprig(sketch,Vector2(1070,304),1.22)
		Pen.line(sketch,Vector2(891,394),Vector2(1198,388),Color("c2946384"))
	)
	Pen.label(paper,"这一页还没有笔记。",Rect2(816,315,446,55),22,Pen.FADED,UI.CENTER)


func _plate(c: Control, e: Dictionary, note_title: String) -> void:
	var tint := Color(Pen.WASHES[group])
	if e.has("tag"): tint=Color(e.tag)
	var is_creature: bool = e.id.length() > 0 and e.id[0] in ["C", "B"]
	var center := Vector2(932,272) if is_creature else Vector2(913,270)
	Pen.splash(c,center,Vector2(114,90) if is_creature else Vector2(124,99),Color(tint,.22),int(e.id.substr(1)))
	Pen.line(c,Vector2(782,145),Vector2(995,140),Color(Pen.CORAL,.51),2.6)
	if is_creature:
		Pen.arrow(c,Vector2(1062,198),Vector2(1038,214),10,Color(Pen.GREEN,.85))
	else:
		Pen.arrow(c,Vector2(1056,205),Vector2(1023,237),16,Color(Pen.GREEN,.93))
	Pen.pin(c,Vector2(1079,168))
	Pen.brush(c,Rect2(1064,249,16+21*note_title.length(),17),Color("efbd6fa8"))
	if is_creature:
		Pen.scale_stage(c, e, 362.0, 788.0, 818.0, 936.0, 1044.0)
	else:
		Pen.sprig(c,Vector2(833,370),.67,Color(tint.darkened(.36),.82))
		for i in 4:
			var p := Vector2(973+i*9,362+3*cos(i))
			Pen.line(c,p,p+Vector2(12,-9),Color(Pen.BODY,.42),1.5)
	Pen.line(c,Vector2(786,531),Vector2(1294,529),Color("a76d3a73"))
	var stamp := "已收录" if _known(e.id) else "已遇见"
	if group==5:stamp="已交付" if _known(e.id) else "委托中"
	if e.id==Game.s.warden: stamp="已击败" if Game.s.boss_dead else "本星球"
	Pen.stamp(c,Vector2(1175,102),stamp,_known(e.id))
	if Game.s.exhibit==e.id:Pen.stamp(c,Vector2(990,340),"陈列中",true)


func _favorite(c: Button, marked: bool) -> void:
	Pen.star(c,Vector2(28,28),23 if c.is_hovered() else 20,marked,Pen.CORAL if c.is_hovered() or marked else Pen.FADED)
	if marked:
		Pen.line(c,Vector2(19,24),Vector2(24,23),Pen.PAPER,2)


func _connection(c: Button, e: Dictionary, label: String, current: bool) -> void:
	var w := c.size.x
	var hot := c.is_hovered()
	var color := Pen.CORAL if hot or current else Pen.TEAL
	if Records.encountered(e.id):
		Pen.text(c,Vector2(1,18),label,w-2,16,Pen.FADED,UI.CENTER)
	Pen.text(c,Vector2(1,109),_display(e),w-2,19,color,UI.CENTER)
	if current or hot:
		Pen.line(c,Vector2(19,117),Vector2(w-19,114),Color(color,.66),2)


func _chain(items: Array) -> void:
	var n := items.size()
	var prior := -1.0
	for i in n:
		var at := 1038.0+(i-(n-1)*.5)*181.0
		if i:
			var a := Vector2(prior+48,446)
			var b := Vector2(at-51,442)
			var arrows := UI.layer(paper)
			arrows.draw.connect(Pen.arrow.bind(arrows,a,b,12 if i==1 else -13,Color("995037")))
		prior=at
		var pair: Array=items[i]
		var row:=Data.row(pair[0])
		if row.is_empty():continue
		var same: bool=row.id==pick
		var hint:=_cell_tip(row)
		var action := _open.bind(row.id) if not same else Callable()
		var btn:=Ink.key(paper,Rect2(at-77,388,154,122),action,hint,_connection.bind(row,pair[1],same))
		btn.name="Link_"+row.id
		if not Records.encountered(row.id):
			_silhouette(btn,row,Vector2(77,54),Vector2(74,61))
		else:
			var art:=UI.layer(btn,Rect2(Vector2.ZERO,btn.size))
			art.name="LinkArt"
			art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			art.material=null if Pen.Art.uses_smooth_art(row.id) else _crisp
			art.draw.connect(func():
				var mid:=Vector2(btn.size.x*.5,54-(3 if btn.is_hovered() else 0))
				Pen.specimen(art,row,mid,Vector2(74,61))
			)
			btn.mouse_entered.connect(art.queue_redraw)
			btn.mouse_exited.connect(art.queue_redraw)
		if same:btn.mouse_default_cursor_shape=Control.CURSOR_HELP


func _action(caption: String, cb: Callable, active: bool, hint: String, icon: String) -> void:
	var b:=Ink.key(paper,Rect2(1113,545,188,61),cb,hint,func(c):
		var hot:bool=c.is_hovered() and active
		var col:=Pen.CORAL if hot else Pen.GREEN if active else Color("a38463")
		Pen.brush(c,Rect2(0,2,c.size.x,55),col)
		Pen.line(c,Vector2(7,54),Vector2(c.size.x-9,52),col)
		UI.Cast.item(c,Vector2(30,32),icon,2.43)
		Pen.text(c,Vector2(51,38),caption,c.size.x-64,20,Pen.PAPER,UI.CENTER)
	)
	b.name="Action"
	b.disabled=not active
	if not active: b.mouse_default_cursor_shape=Control.CURSOR_HELP


func _caption(value: String) -> void:
	Pen.label(paper,value,Rect2(786,545,310,61),19,Pen.BODY)


func _craft(id: String) -> void:
	var recipe := Data.row(id)
	if not Records.encountered(recipe.rawId):
		_caption(Records.HIDDEN)
		return
	var count := Game.count(recipe.rawId)
	var complete: bool = recipe.type!="料理" and Game.count(recipe.outId)>0
	var affordable: bool = Game.s.credits>=recipe.cost
	var can: bool = Game.s.phase=="base" and count>0 and affordable and not complete
	var caption := "制作" if recipe.type=="料理" else "加工"
	var revealed:=Records.encountered(recipe.outId)
	if not revealed:caption="试制"
	var tip := "%s%s\n%s × 1    %d 星币" % [caption,Records.name_of(Data.row(recipe.outId)),recipe.item,recipe.cost]
	if complete:
		caption="已制作"
	elif Game.s.phase=="dive":
		tip+="\n带回地表后制作"
	elif not can:
		if count<1: tip+="\n"+Records.hint(recipe)
		elif not affordable: tip+="\n星币不足"
	var base:=Pen.label(paper,"%s × %d" % [recipe.item,count],Rect2(786,545,182,61),19,Pen.BODY if count>0 else Pen.CORAL)
	UI.tip(base,Records.hint(recipe))
	UI.icon(paper,"coin",Vector2(976,576),2.4)
	var val:=Pen.label(paper,str(int(recipe.cost)),Rect2(1000,545,78,61),20,Pen.BODY if affordable else Pen.CORAL)
	UI.tip(val,"制作花费    ·    持有 %d 星币" % Game.s.credits)
	_action(caption,_cook.bind(id),can,tip,"stove" if revealed and recipe.type=="料理" else "repair")


func _footer(e: Dictionary, v: Dictionary) -> void:
	if not v.exhibit.is_empty() and _known(e.id):
		var placed:bool=Game.s.exhibit==e.id
		_caption("永久收藏" if not placed else "已在舷梯旁陈列")
		_action("收起" if placed else "陈列",_display_item.bind(e.id),Game.s.phase=="base","在地表调整舷梯旁的展柜","star")
	elif not v.recipe.is_empty():
		_craft(v.recipe)
	elif v.hangar:
		_caption(v.foot)
		_action("舰队防护",_goto.bind("hangar"),Game.s.phase=="base","回到地表后安装防护装置","ship")
	elif not v.job.is_empty() and e.type!="访古":
		_caption(v.foot)
		var ready:bool = not _known(e.id) and v.ready and Game.s.phase=="base"
		_action("已交付" if _known(e.id) else "交付",_deliver.bind(e.id),ready,Records.hint(e),"coin")
	elif not v.visit.is_empty():
		if not Records.encountered(v.visit):
			_caption(v.foot)
			return
		var to:=Data.row(v.visit)
		var word: String={"C":"生物","T":"地貌","R":"遗迹","O":"矿材","A":"文物","K":"遗物"}.get(v.visit[0],"来源")
		_caption(v.foot)
		_action("查看"+word,_open.bind(v.visit),true,to.name+"\n"+Records.hint(e),"journal")
	elif not v.exhibit.is_empty():
		_caption("尚未收录")
		_action("查看来源",_open.bind(e.source),true,"查看来源","journal")


func _masked_page(e: Dictionary) -> void:
	_live_plate = null
	var plate:=UI.layer(paper)
	plate.draw.connect(func():
		Pen.stamp(plate,Vector2(1175,102),"未遇见",false)
		Pen.line(plate,Vector2(782,145),Vector2(958,143),Color(Pen.CORAL,.5),2.0)
		Pen.splash(plate,Vector2(1033,302),Vector2(170,116),Color("947a643c"))
		Pen.arc(plate,Vector2(1033,302),Vector2(180,130),Color("725c444f"),1.5)
		Pen.sprig(plate,Vector2(899,424),.82,Color("73645d97"))
		Pen.line(plate,Vector2(786,459),Vector2(1294,457),Color("a76d3a73"))
	)
	Pen.label(paper,Records.HIDDEN,Rect2(RIGHT_X,88,340,54),36,Pen.INK)
	_silhouette(plate,e,Vector2(1033,302),Vector2(280,215))
	for i in 3:
		var x:=799+i*172
		Pen.label(paper,["生境","类别","记录"][i],Rect2(x,474,140,44),19,Pen.FADED,UI.CENTER)
		Pen.label(paper,Records.HIDDEN,Rect2(x,514,140,54),24,Pen.BODY,UI.CENTER)


func _detail(e: Dictionary) -> void:
	_live_plate = null
	var marked:bool=Game.s.book.stars.has(e.id)
	var fav:=Ink.key(paper,Rect2(1247,72,56,56),_mark.bind(e.id),"移出珍藏" if marked else "加入珍藏",_favorite.bind(marked))
	fav.name="Star"
	if not Records.encountered(e.id):
		_masked_page(e)
		return
	var v := Records.build(e)
	var is_creature: bool = e.id.length() > 0 and e.id[0] in ["C", "B"]
	var image:=UI.layer(paper)
	image.draw.connect(_plate.bind(image,e,v.note_title))
	if is_creature:
		var chef_ref := UI.layer(paper)
		chef_ref.name = "ChefScaleRef"
		chef_ref.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		chef_ref.material = _sepia_ref
		var chef_look := int(Game.s.get("look", 0))
		chef_ref.draw.connect(func(): Pen.draw_chef_scale_ref(chef_ref, Vector2(818.0, 362.0), chef_look))
	var plate_art:=UI.layer(paper)
	plate_art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	plate_art.material=null if Pen.Art.uses_smooth_art(e.id) else _crisp
	if is_creature:
		if not Pen.Art.live_rig_kind(e.id).is_empty():
			_live_plate = plate_art
		plate_art.draw.connect(func():
			var anim_clock := _anim_t if Game.settings.motion else 0.0
			Pen.specimen_scaled(plate_art, e, 362.0, 936.0, 192.0, Color.WHITE, anim_clock, false)
		)
	else:
		plate_art.draw.connect(func():Pen.specimen(plate_art,e,Vector2(913,270),Vector2(249,203),Color.WHITE,true))
	var heading: String=e.id+"    ·    "+v.kind
	if Data.field_item(e.id):
		heading+="    ·    库存 %d" % Game.count(e.id)
	Pen.label(paper,heading,Rect2(RIGHT_X,59,335,35),17,Pen.FADED)
	Pen.label(paper,v.title,Rect2(RIGHT_X,88,340,54),36,Pen.INK)
	var target:=UI.layer(paper,Rect2(789,151,246,226))
	UI.tip(target,_cell_tip(e))
	Pen.label(paper,v.site,Rect2(1097,149,209,43),22,Pen.GREEN)
	var field:=Pen.label(paper,v.location,Rect2(1068,187,233,42),18,Pen.FADED)
	UI.tip(field,Records.hint(e))
	Pen.label(paper,v.note_title,Rect2(1069,230,221,42),20,Pen.CORAL)
	var note:=Pen.paragraph(paper,v.note,Rect2(1068,277,229,105),19)
	UI.tip(note,Records.hint(e))
	_chain(v.links)
	_footer(e,v)


func _cook(id:String)->void:
	if Game.process_sample(id):
		_refresh()

func _display_item(id:String)->void:
	if Game.display_item(id):_refresh()

func _deliver(id:String)->void:
	if Game.claim_job(id):
		_refresh()

func _unhandled_key_input(e:InputEvent)->void:
	if query.has_focus() or not is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo:return
	if e.keycode not in [KEY_PAGEUP,KEY_LEFT,KEY_PAGEDOWN,KEY_RIGHT,KEY_G,KEY_B,KEY_H]:
		return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_PAGEUP,KEY_LEFT:_jump(-1)
		KEY_PAGEDOWN,KEY_RIGHT:_jump(1)
		KEY_G:_close()
		KEY_B:_goto("pack")
		KEY_H:_goto("medals")

func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:_jump(1)
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:_jump(-1)
