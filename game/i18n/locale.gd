extends Node
## Locale preference lives outside campaign slots and input recordings.
## Native Translation handles text at draw time. A small listener sizes
## only display controls, never writes their text and ignores editors.
signal changed(code:String)
const CODES:=["zh_CN","zh_TW","en","ja","ko","fr","de","es","pt_BR","ru"]
const NAMES:=["简体中文","繁體中文","English","日本語","한국어","Français","Deutsch","Español","Português (Brasil)","Русский"]
const PATH:="user://locale.cfg"
const Book=preload("res://game/i18n/catalogue.gd")
const FACE=preload("res://game/assets/fonts/NotoSC-Bold.otf")
const PIXEL=preload("res://game/assets/fonts/ArkPixel12.ttf")
const FALLBACK=preload("res://game/assets/fonts/CelestialFallback-Bold.otf")
var current:="zh_CN"
var _book
var _tables:Array=[]
var _nodes:={}
var _fields:={}
var _refresh:=0.
var _dirty:=false


# The detected system language and the player's saved preference are
# separate. Headless runs keep the original deterministic text by default.
static func resolve(system:String,preference:="",headless:=false)->String:
	if preference in CODES:return preference
	if headless:return "zh_CN"
	var pieces:=system.to_lower().get_slice(".",0).get_slice("@",0).replace("-","_").split("_")
	var primary:=pieces[0]
	if primary=="zh":
		for region in ["tw","hk","mo","hant"]:
			if region in pieces:return "zh_TW"
		return "zh_CN"
	if primary=="pt":return "pt_BR"
	return primary if primary in CODES else "zh_CN"


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_priority=80
	var broad:Array[Font]=[FALLBACK]
	var normal:Array[Font]=[FACE]
	if FACE.fallbacks.is_empty():FACE.set_fallbacks(broad)
	if PIXEL.fallbacks.is_empty():PIXEL.set_fallbacks(normal)
	var language:=""
	if FileAccess.file_exists(PATH):
		var cfg:=FileAccess.open(PATH,FileAccess.READ)
		if cfg and cfg.get_length()<=30:language=cfg.get_line().strip_edges()
	var headless:=DisplayServer.get_name()=="headless"
	if language.is_empty() and not headless and Steam and Steam.initialized:
		var steam_loc:String=Steam.preferred_locale()
		if steam_loc in CODES:
			language=steam_loc
	get_tree().node_added.connect(_watch)
	get_tree().node_removed.connect(_forget)
	_activate(resolve(OS.get_locale(),language,headless))


func _exit_tree()->void:
	_clear()


func _clear()->void:
	if _book:
		TranslationServer.remove_translation(_book)
		_book=null


func _load_tables()->void:
	if not _tables.is_empty():return
	var names:=DirAccess.get_files_at("res://game/i18n")
	names.sort()
	for file in names:
		if not file.ends_with(".json"):continue
		var text:=FileAccess.get_file_as_string("res://game/i18n/"+file)
		var table:Variant=JSON.parse_string(text)
		if table is Dictionary:_tables.append(table)
		else:push_warning("Unreadable language table "+file)


func _activate(code:String)->void:
	_clear()
	current=code
	if code!="zh_CN":
		_load_tables()
		_book=Book.new()
		_book.setup(code,CODES.find(code)-1,_tables)
		TranslationServer.add_translation(_book)
	TranslationServer.set_locale(code)
	# Custom canvas drawing does not receive Label's automatic refresh,
	# particularly when the paused screen belongs to a replay.
	if is_inside_tree():
		for item in get_tree().root.find_children("*","CanvasItem",true,false):
			item.queue_redraw()
	for field in _fields:field.placeholder_text=t(_fields[field])
	for rec in _nodes.values():
		rec.last=null
		_size_to_fit(rec)
	_dirty=true
	changed.emit(code)


func choose(code:String)->bool:
	if code not in CODES:return false
	if current!=code:_activate(code)
	var user_dir := ProjectSettings.globalize_path("user://")
	if not user_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(user_dir)
	var file:=FileAccess.open(PATH,FileAccess.WRITE)
	if not file:
		push_warning("L10n.choose failed to open %s for writing" % PATH)
		return false
	file.store_line(code)
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK:
		push_warning("L10n.choose failed writing %s (err=%d)" % [PATH, err])
	return err==OK


func t(text:String)->String:
	if not _book:return text
	return _book.translate_text(text)


func fit(font:Font,text:String,width:float,px:int,minimum:=11)->int:
	if not _book or width<=1 or px<=minimum or text.is_empty():return px
	var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if w<=width:return px
	var adjusted:=clampi(floori(px*width/w),minimum,px)
	while adjusted>minimum and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,adjusted).x>width:
		adjusted-=1
	return adjusted


func _watch(node:Node)->void:
	if node is LineEdit or node is TextEdit:
		node.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		if not node.placeholder_text.is_empty():
			_fields[node]=node.placeholder_text
			node.placeholder_text=t(_fields[node])
		return
	if not (node is Label or node is Button):return
	_nodes[node.get_instance_id()]={"node":node,"last":null,"size":Vector2.ZERO,"used":0,"base":0,"override":false}
	if _book:_dirty=true


func _forget(node:Node)->void:
	_nodes.erase(node.get_instance_id())
	_fields.erase(node)


func _process(dt:float)->void:
	if not _dirty:
		if not _book:return
		_refresh-=dt
		if _refresh>0:return
	_refresh=.10
	_dirty=false
	for rec in _nodes.values():_size_to_fit(rec)


func _size_to_fit(rec:Dictionary)->void:
	var node:Control=rec.node
	if not is_instance_valid(node) or not node.is_inside_tree():return
	if node.auto_translate_mode==Node.AUTO_TRANSLATE_MODE_DISABLED:return
	if _book and not node.is_visible_in_tree():return
	var px:=node.get_theme_font_size("font_size")
	var src:String=node.text
	if rec.last==src and rec.size==node.size and px==rec.used:return
	if rec.used!=px:
		rec.base=px
		rec.override=node.has_theme_font_size_override("font_size")
	rec.last=src
	rec.size=node.size
	var target:int=rec.base
	if _book and not src.is_empty() and node.size.x>2:
		var words:=String(node.atr(src))
		if words!=src:
			var font:=node.get_theme_font("font")
			var w:=node.size.x-(10. if node is Button else 1.)
			if node is Label and node.autowrap_mode!=TextServer.AUTOWRAP_OFF:
				var h:=node.size.y+1.
				while target>12 and font.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,w,target,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE).y>h:
					target-=1
			else:
				for line in words.split("\n"):target=fit(font,line,w,target)
	rec.used=target
	if target==px:return
	if target==rec.base and not rec.override:node.remove_theme_font_size_override("font_size")
	else:node.add_theme_font_size_override("font_size",target)
