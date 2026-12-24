extends Control
## Modal reading room and a separate non-modal transport. Only the host
## owns the game, the recording session, and the live playback state.
const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Shelf=preload("res://game/replay/shelf.gd")
const Projector=preload("res://game/replay/projector.gd")
const Transport=preload("res://game/replay/transport.gd")
const PAGE:=5
var host
var shelf:=Shelf.new()
var selected:=-1
var opened:=false
var drawer:Control
var transport:Transport
var picker:FileDialog
var field:LineEdit
var strip:Control
var message:Label
var artwork:Control
var clock:=0.
var output:=""
var title:=""
var abandon:=false
var _last:=[]


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=MOUSE_FILTER_IGNORE
	size=UI.RECT.size
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	get_window().files_dropped.connect(_dropped)


func setup(controller)->void:
	host=controller
	transport=Transport.new()
	UI.place(self,transport,UI.RECT)
	transport.setup(host)
	drawer=UI.layer(self,UI.RECT,true)
	drawer.name="Archive"
	drawer.hide()


func library()->void:
	opened=true
	abandon=false
	drawer.show()
	transport.hide()
	if not host.recording:
		output=""
		title=""
	_reload()
	if not host.error.is_empty():_say(host.error)


func hide_library()->void:
	opened=false
	if is_instance_valid(picker) and picker.visible:picker.hide()
	drawer.hide()
	UI.clear(drawer)
	transport.show()
	refresh()


func refresh()->void:
	if not is_instance_valid(transport):return
	if not opened:
		transport.sync()
		return
	var flags:=[host.recording,host.armed,host.error]
	if _last!=flags:
		_render()
		if not host.error.is_empty():_say(host.error)


func owns_pointer(viewport_position:Vector2)->bool:
	return opened or (is_instance_valid(transport) and transport.owns_pointer(viewport_position))


func _process(dt:float)->void:
	if opened and Game.settings.motion:
		clock+=dt
		if is_instance_valid(artwork):artwork.queue_redraw()
		if is_instance_valid(strip):strip.queue_redraw()
	elif not opened and is_instance_valid(transport) and (host.recording or host.armed):
		transport.sync()


func back()->bool:
	if not opened:return false
	if is_instance_valid(picker) and picker.visible:picker.hide()
	elif abandon:
		abandon=false
		_render()
	elif is_instance_valid(field) and field.has_focus():field.release_focus()
	else:host.close_library()
	return true


func _say(text:String,good:=false)->void:
	if not opened or not is_instance_valid(message):return
	message.text=text
	message.add_theme_color_override("font_color",Ink.Aqua if good else Ink.Pink)
	UI.tip(message,text)


func _reload(focus:="")->void:
	var prior:=focus
	if prior.is_empty() and selected>=0 and selected<shelf.files.size():prior=shelf.files[selected].path
	shelf.scan()
	var issue:=shelf.error
	selected=-1 if shelf.files.is_empty() else maxi(0,shelf.index(prior))
	_render()
	if issue:_say(issue)


func _select(i:int)->void:
	if i<0 or i>=shelf.files.size() or selected==i or abandon:return
	selected=i
	_render()


func _scroll(amount:int)->void:
	if shelf.files.is_empty():return
	_select(clampi(selected+amount,0,shelf.files.size()-1))


func _input(e:InputEvent)->void:
	if not opened or (is_instance_valid(picker) and picker.visible):return
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if Rect2(125,179,630,469).has_point(e.position):
			get_viewport().set_input_as_handled()
			_scroll(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if not e is InputEventKey or not e.pressed or e.echo:return
	if e.keycode in [KEY_ESCAPE,KEY_F8]:
		get_viewport().set_input_as_handled()
		back()
		return
	if abandon or (is_instance_valid(field) and field.has_focus()):return
	match e.keycode:
		KEY_UP:_scroll(-1)
		KEY_DOWN:_scroll(1)
		KEY_LEFT,KEY_PAGEUP:_scroll(-PAGE)
		KEY_RIGHT,KEY_PAGEDOWN:_scroll(PAGE)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if host.recording:_save()
			elif host.armed:host.close_library()
			else:_watch()
		KEY_I:_choose_file(false)
		KEY_R:
			if not host.recording and not host.armed:_start()
		KEY_F5:_reload()
		_:return
	get_viewport().set_input_as_handled()


func _start()->void:
	if host.recording or host.armed:return
	output=""
	title=""
	if not host.start_recording():_say(host.error)


func _watch()->void:
	if selected<0 or host.armed or host.recording:return
	var entry:=shelf.row(selected)
	if entry.info.is_empty():
		_say(entry.issue)
		return
	if not host.open_replay(entry.path):_say(host.error)


func _name_changed(text:String)->void:
	title=text


func _save()->void:
	if not host.recording:return
	var name_on_tape:=title.strip_edges()
	if name_on_tape.is_empty():
		_say("请填写片名")
		return
	var path:=shelf.unused(name_on_tape) if output.is_empty() else output
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		_say("文件已存在，请另选文件名")
		return
	if not host.save_recording(path,name_on_tape):
		_say(host.error)
		return
	if path.get_base_dir()!=shelf.home and not shelf.extra.has(path):shelf.extra.append(path)
	output=""
	title=""
	if opened:
		_reload(path)
		_say("已保存    "+path.get_file(),true)


func _discard()->void:
	if host.recording and not abandon:
		abandon=true
		_render()
		return
	abandon=false
	if not host.save_recording("",""):_say(host.error)
	elif opened:_reload()


func _directory()->void:
	if OS.shell_open(shelf.home)!=OK:_say(shelf.home)


func _choose_file(saving:bool)->void:
	if not is_instance_valid(picker):
		picker=FileDialog.new()
		picker.name="ReelFile"
		picker.access=FileDialog.ACCESS_FILESYSTEM
		picker.exclusive=true
		picker.transient=true
		picker.process_mode=Node.PROCESS_MODE_ALWAYS
		picker.filters=PackedStringArray([L10n.t("*.akrep,*.AKREP ; 深渊厨房录像")])
		picker.file_selected.connect(_picked)
		add_child(picker)
	picker.title="另存录像" if saving else "导入录像"
	picker.file_mode=FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	picker.current_dir=shelf.home if output.is_empty() else output.get_base_dir()
	picker.current_file=shelf.unused(title).get_file() if saving else ""
	picker.popup_centered_clamped(Vector2i(870,592),.92)


func _picked(path:String)->void:
	if picker.file_mode==FileDialog.FILE_MODE_SAVE_FILE:
		if path.get_extension().to_lower()!="akrep":path+=".akrep"
		if not Shelf.accepts(path) or FileAccess.file_exists(path):
			_say("请选择尚不存在的 .akrep 文件名")
			return
		output=path
		_render()
	else:_import(path)


func _dropped(paths:PackedStringArray)->void:
	if not opened or abandon or (is_instance_valid(picker) and picker.visible):return
	if paths.size()==1:_import(paths[0])
	else:_say("请逐个拖入 .akrep 录像")


func _import(raw:String)->void:
	var path:=shelf.ingest(raw)
	if path.is_empty():
		_say(shelf.error)
		return
	_reload(path)
	_say("已收录    "+path.get_file(),true)


func _tool(name_:String,icon:String,caption:String,rect:Rect2,call:Callable,hint:String,color:=Ink.Fog)->Button:
	var b:=Ink.key(drawer,rect,call,hint,func(node:Button):
		var tint:=Ink.Gold if node.is_hovered() else color
		var p:=Vector2(20,node.size.y*.5+int(node.button_pressed))
		Projector.glyph(node,icon,p,tint,.91)
		Ink.text(node,Vector2(47,p.y+8),caption,22,tint,node.size.x-47)
	)
	b.name=name_
	return b


func _render()->void:
	_last=[host.recording,host.armed,host.error]
	UI.clear(drawer)
	field=null
	strip=null
	L.shade(drawer,862,917,.33)
	Ink.backplate(drawer,Rect2(89,54,1262,700),.965)
	artwork=UI.layer(drawer)
	artwork.draw.connect(_deck)
	Dial.label(drawer,"录像舱",Rect2(214,78,238,66),36,Ink.White,HORIZONTAL_ALIGNMENT_LEFT,4)
	_tool("Import","import","导入录像",Rect2(798,81,178,58),_choose_file.bind(false),"导入 .akrep    I\n也可将录像拖入舱内。",Ink.Aqua)
	_tool("Directory","folder","个人目录",Rect2(984,81,168,58),_directory,shelf.home)
	_tool("Refresh","replay","",Rect2(1170,81,51,58),_reload,"刷新    F5")
	Dial.key(drawer,"close",Rect2(1247,80,59,59),back,"返回    Esc","","plain",1.18)
	L.rule(drawer,129,158,1180)
	L.rule(drawer,129,631,1180)
	_list()
	if host.recording or host.armed:_capture()
	else:_player()
	message=L.label(drawer,"",395,657,514,56,20,Ink.Pink,UI.CENTER)
	message.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS


func _deck()->void:
	Projector.lens(artwork,Vector2(162,113),clock)
	var x:=771
	for y in range(185,621,14):artwork.draw_rect(Rect2(x,y,2,6),Color("7d583088"))
	for y in [158,631]:L._diamond(artwork,Vector2(x,y),5,Ink.Gold)


# Only publisher-supplied titles are translation keys. Leave personal names
# untouched even if a player names a take after a built-in recording.
static func _display_title(entry:Dictionary,fallback:String)->String:
	if not entry.has("info") or not entry.info.has("title"):return fallback
	var value:String=entry.info.title
	return L10n.t(value) if str(entry.get("source","")).begins_with("随船录像") else value


func _list()->void:
	var n:=shelf.files.size()
	var from:=maxi(0,selected)/PAGE*PAGE
	L.label(drawer,"片库",141,178,103,45,23,Ink.White)
	L.label(drawer,"%d 部"%n,227,179,145,45,20,Ink.Fog)
	if n>PAGE:
		Dial.key(drawer,"left",Rect2(558,177,47,48),_scroll.bind(-PAGE),"上一页    ←")
		L.label(drawer,"第 %d 页"%(from/PAGE+1),605,176,85,48,19,Ink.Fog,UI.CENTER)
		Dial.key(drawer,"right",Rect2(691,177,47,48),_scroll.bind(PAGE),"下一页    →")
	for i in range(from,mini(from+PAGE,n)):
		var entry:=shelf.row(i)
		var label:=_display_title(entry,entry.path.get_file())
		var hint:=label+"\n"+str(entry.path)
		if entry.issue:hint+="\n"+str(entry.issue)
		var key:=Ink.key(drawer,Rect2(129,230+(i-from)*78,607,75),_select.bind(i),hint,_row.bind(i))
		key.name="Reel"+str(i)
	if n==0:
		UI.icon(drawer,"journal",Vector2(427,345),7.4)
		L.label(drawer,"还没有录像",158,406,538,53,27,Ink.White,UI.CENTER)
		L.label(drawer,"可以从这里开始第一次录制",158,461,538,42,20,Ink.Fog,UI.CENTER)


func _row(b:Button,i:int)->void:
	var entry:Dictionary=shelf.files[i]
	var info:Dictionary=entry.info
	var chosen:=i==selected
	var accent:=Ink.Gold if chosen or b.is_hovered() else Ink.White
	if chosen or b.is_hovered():
		Dial.badge(b,Rect2(0,0,b.size.x,b.size.y),Color("eed9aa") if chosen else Color("f6e7c4"))
		if chosen:L._diamond(b,Vector2(2,37),5,Ink.Gold)
	Projector.gear(b,Vector2(35,37),17,i*1.03,Ink.Pink if info.is_empty() else (Ink.Gold if chosen else L.BLUE))
	var name_on_tape:=_display_title(entry,entry.path.get_file())
	b.draw_string(UI.FONT,Vector2(72,31),_short(name_on_tape,22,399),HORIZONTAL_ALIGNMENT_LEFT,400,22,accent)
	var source:String=entry.source+"    ·    "+Time.get_date_string_from_unix_time(entry.stamp)
	Ink.text(b,Vector2(72,59),_short(source,17,422),17,Ink.Fog,431)
	var runtime:String="不可用" if info.is_empty() else Shelf.duration(info.total)
	Ink.text(b,Vector2(474,45),runtime,21,Ink.Pink if info.is_empty() else Ink.Aqua,108,UI.RIGHT)


static func _short(value:String,px:int,width:float)->String:
	if UI.FONT.get_string_size(value,0,-1,px).x<=width:return value
	var clipped:=value.left(48)
	while clipped and UI.FONT.get_string_size(clipped+"…",0,-1,px).x>width:clipped=clipped.left(-1)
	return clipped+"…"


func _leader(info:Dictionary)->void:
	strip=UI.layer(drawer,Rect2(814,185,493,187))
	strip.clip_contents=true
	var phase:String=info.parts[0].phase if not info.get("parts",[]).is_empty() else Game.s.get("phase","title")
	var number:int=info.get("seed",Game.s.get("seed_id",42))
	strip.draw.connect(func():Projector.strip(strip,clock,number,phase))


func _player()->void:
	var entry:=shelf.row(selected) if selected>=0 else {}
	var info:Dictionary=entry.get("info",{})
	_leader(info)
	var title_text:=_display_title(entry,"等待放映" if entry.is_empty() else "无法放映")
	var heading:=L.label(drawer,title_text,815,393,491,52,27,Ink.White)
	if not info.is_empty():heading.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.tip(heading,title_text)
	if not info.is_empty():
		L.label(drawer,"星球 "+str(info.seed)+"     ·     %d 段"%info.count,816,445,490,43,20,Ink.Aqua)
		for i in info.parts.size():
			var part:Dictionary=info.parts[i]
			var line:=L.label(drawer,part.title,850,492+40*i,341,39,19,Ink.Fog)
			line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			UI.tip(line,part.title)
			L.label(drawer,"%02d"%(i+1),815,492+40*i,31,39,17,L.BLUE)
			L.label(drawer,Shelf.duration(part.ticks),1195,492+40*i,106,39,19,Ink.White,UI.RIGHT)
	else:
		var note:String=entry.get("issue","录制下一段旅程，或导入 .akrep 文件。")
		L.para(drawer,note,Rect2(816,451,468,91),21,Ink.Fog if entry.is_empty() else Ink.Pink)
	_tool("Start","record","开始录制",Rect2(135,657,250,57),_start,"开始录制    R\n在标题页选择后，进入旅程即开始。",Ink.Pink)
	L.action(drawer,"Watch",Rect2(1005,649,299,75),"ship","播放录像",_watch,"开始回放    Enter",not info.is_empty())


func _capture()->void:
	_leader({})
	if abandon:
		L.label(drawer,"放弃本次录制？",815,401,488,51,27,Ink.Pink)
		L.label(drawer,"未保存的片段会丢失。",815,464,488,51,21,Ink.Fog)
		L.link(drawer,"Keep",Rect2(133,657,252,57),"arrow","保留录制",back,"返回    Esc")
		L.action(drawer,"Discard",Rect2(1005,649,299,75),"moon","确认放弃",_discard,"不保存本次录制")
		return
	if host.armed:
		L.label(drawer,"录制待命",815,399,488,50,27,Ink.Gold)
		L.label(drawer,"进入旅程后开始录制。",815,461,488,49,22,Ink.Fog)
		L.action(drawer,"Resume",Rect2(1005,649,299,75),"ship","返回",back,"返回    Esc")
	else:
		L.label(drawer,"正在录制",815,388,276,54,26,Ink.Pink)
		L.label(drawer,Shelf.duration(host.record_ticks),1127,388,174,54,25,Ink.Aqua,UI.RIGHT)
		if title.is_empty():title=L10n.t(str(Game.s.get("planet","旅程"))+"  ·  第 %d 天"%int(Game.s.get("day",1)))
		field=LineEdit.new()
		field.name="FilmTitle"
		field.placeholder_text=L10n.t("填写片名")
		field.max_length=60
		field.text=title
		for mode in ["normal","focus"]:
			var box:=UI.box(Color("fff8e6"),Color("7d5830") if mode=="normal" else Ink.Aqua,9,2)
			box.content_margin_left=13
			box.content_margin_right=13
			field.add_theme_stylebox_override(mode,box)
		field.add_theme_constant_override("minimum_character_width",1)
		field.add_theme_color_override("font_color",Ink.White)
		field.add_theme_color_override("font_placeholder_color",Ink.Fog)
		field.add_theme_color_override("caret_color",Ink.Aqua)
		field.text_changed.connect(_name_changed)
		field.text_submitted.connect(func(_s:String):field.release_focus())
		UI.place(drawer,field,Rect2(814,450,493,58),Control.MOUSE_FILTER_STOP)
		UI.tip(field,"录像片名")
		var label:String="个人目录" if output.is_empty() else _short(output.get_file(),19,231)
		var output_tip:String=shelf.home if output.is_empty() else output
		L.link(drawer,"Choose",Rect2(816,514,297,59),"pack",label,_choose_file.bind(true),output_tip+"\n选择其他保存位置",Ink.Fog,19)
		if not output.is_empty():L.link(drawer,"ResetPath",Rect2(1122,514,182,59),"","恢复默认",_reset_path,"保存到个人目录",Ink.Aqua,19)
		if host.record_ticks>0:
			L.action(drawer,"Save",Rect2(998,649,306,75),"repair","保存并结束",_save,"保存为 .akrep    Enter")
		else:L.action(drawer,"Resume",Rect2(998,649,306,75),"ship","继续录制",back,"返回    Esc")
	_tool("Cancel","leave","取消待命" if host.armed else "放弃录制",Rect2(135,657,245,58),_discard,"取消录制",Ink.Fog)


func _reset_path()->void:
	output=""
	_render()
