extends RefCounted
## AK replay 1. One independent Zstd block per segment, followed by a
## bounded directory, its SHA-256, its length and an end marker. Hashes
## detect corruption, never grant permission to run code or write saves.
const Values=preload("res://game/replay/tape_values.gd")
const Snapshot=preload("res://game/replay/snapshot.gd")
const Storage=preload("res://game/core/storage.gd")
const VERSION:=1
const MAGIC:="AKREPLAY"
const END:="AKREPEND"
const HEADER:=12
const FOOTER:=44
const MAX_FILE:=4*1024*1024*1024
const MAX_INDEX:=16*1024*1024
const MAX_PARTS:=32768
const MAX_TICKS:=60*3600*48
const MAX_EVENTS:=300000
const MAX_PAYLOAD:=4096
const MAX_MARKERS:=256
var info:Dictionary={}
var error:=""
var _file:FileAccess
var _path:=""
var _tmp:=""
var _blocks:Array=[]
var _storage:=Storage.new()


func close()->void:
	if _file:_file.close()
	_file=null
	if not _tmp.is_empty() and FileAccess.file_exists(_tmp):
		DirAccess.remove_absolute(_tmp)
	_tmp=""
	_path=""
	_blocks=[]


func _fail(reason:String,stop:=false)->bool:
	error=reason
	if stop:
		close()
		info={}
	return false


func _reset(path:String)->bool:
	close()
	info={}
	error=""
	if path.get_extension().to_lower()!="akrep" or path.begins_with("res://") or not path.is_absolute_path():
		return _fail("请选择 .akrep 录像文件")
	_path=ProjectSettings.globalize_path(path).simplify_path()
	return true


static func _title(value:Variant)->bool:
	if not value is String or value.length()>128 or value.strip_edges().is_empty():return false
	for i in value.length():
		var u:int=value.unicode_at(i)
		if u<32 or (u>=127 and u<=159) or (u>=0x202a and u<=0x202e) or (u>=0x2066 and u<=0x2069):return false
	return true


static func _seed(value:Variant)->bool:
	return value is int and value>=1 and value<=99999999


static func _hash(bytes:PackedByteArray)->PackedByteArray:
	var digest:=HashingContext.new()
	if digest.start(HashingContext.HASH_SHA256)!=OK or digest.update(bytes)!=OK:return PackedByteArray()
	return digest.finish()


static func _version()->String:
	return str(ProjectSettings.get_setting("application/config/version",""))


func create(path:String,title:String,seed:int)->bool:
	if not _reset(path):return false
	if not _title(title) or not _seed(seed):return _fail("片名或星球编号无效")
	if DirAccess.make_dir_recursive_absolute(_path.get_base_dir())!=OK:return _fail("无法新建录像目录")
	var temporary:=_path+".partial-%d-%d-%d"%[OS.get_process_id(),get_instance_id(),Time.get_ticks_usec()]
	if FileAccess.file_exists(temporary):return _fail("录像临时文件冲突")
	_file=FileAccess.open(temporary,FileAccess.WRITE)
	if not _file:return _fail("录像文件无法写入")
	_tmp=temporary
	_file.store_buffer(MAGIC.to_ascii_buffer())
	_file.store_32(VERSION)
	if _file.get_error()!=OK or _file.get_position()!=HEADER:return _fail("录像文件头写入失败",true)
	info={"title":title,"seed":seed,"version":VERSION,"game_version":_version(),"total":0,"parts":[]}
	return true


static func _op(value:Variant)->bool:
	if not value is String or value.length()<1 or value.length()>32:return false
	for i in value.length():
		var u:int=value.unicode_at(i)
		if not (u in [45,46,95] or (u>=48 and u<=57) or (u>=65 and u<=90) or (u>=97 and u<=122)):return false
	return true


static func _plain(value:Variant,depth:int)->bool:
	if depth>15:return false
	match typeof(value):
		TYPE_NIL,TYPE_BOOL,TYPE_INT:return true
		TYPE_FLOAT:return is_finite(value)
		TYPE_STRING,TYPE_STRING_NAME:return String(value).length()<=65536
		TYPE_DICTIONARY:
			if value.size()>MAX_PAYLOAD:return false
			for k in value:
				if not (k is String or k is StringName) or String(k).length()>512 or not _plain(value[k],depth+1):return false
			return true
		TYPE_ARRAY:
			if value.size()>MAX_PAYLOAD:return false
			for entry in value:
				if not _plain(entry,depth+1):return false
			return true
	return false


static func _markers_valid(list:Variant,max_tick:int)->bool:
	if not list is Array or list.size()>MAX_MARKERS:return false
	for item in list:
		if not item is Dictionary:return false
		for k in item:
			if k not in ["tick","kind","label"]:return false
		if not item.get("tick") is int or item.tick<0 or item.tick>max_tick:return false
		if item.get("kind") not in ["boss","elite"]:return false
		if not _title(item.get("label")):return false
	return true


func _part_valid(part:Dictionary)->bool:
	if not _title(part.get("title")) or part.get("phase") not in Storage.PHASES:return false
	if not part.get("ticks") is int or part.ticks<1 or part.ticks>MAX_TICKS:return false
	if not part.get("state") is Dictionary or not part.get("events") is Array or part.events.size()>MAX_EVENTS:return false
	if not part.get("extra",{}) is Dictionary:return false
	var extra:Dictionary=part.get("extra",{})
	if extra.has("markers") and not _markers_valid(extra.markers,part.ticks):return false
	for key in part:
		if key not in ["state","events","title","phase","ticks","extra"]:return false
	var prior:=0
	for e in part.events:
		if not e is Array or e.size()!=3 or not e[0] is int or e[0]<prior or e[0]>part.ticks:return false
		if not _op(e[1]) or not e[2] is Array or not _plain(e[2],0):return false
		prior=e[0]
	var s:Dictionary=part.state
	if part.phase!=s.get("phase") or not _seed(s.get("seed_id")):return false
	return Snapshot.valid(s) and _storage._valid(s)


func append(part:Dictionary)->bool:
	error=""
	if _tmp.is_empty() or not _file:return _fail("请先开始录制")
	if _blocks.size()>=MAX_PARTS:return _fail("录像段数已达上限")
	if not _part_valid(part):return _fail("录像段的存档或操作无效")
	if info.total+part.ticks>MAX_TICKS:return _fail("录像时长超过上限")
	var plain:=Values.new().encode(part)
	if plain.is_empty():return _fail("录像段过大或包含不支持的数据")
	var compressed:=plain.compress(FileAccess.COMPRESSION_ZSTD)
	var offset:=_file.get_position()
	if compressed.is_empty() or compressed.size()>Values.MAX_RAW or offset+compressed.size()+MAX_INDEX+FOOTER>MAX_FILE:
		return _fail("录像容量已达上限")
	var digest:=_hash(compressed)
	if digest.size()!=32:return _fail("无法校验录像段")
	_file.store_buffer(compressed)
	_file.flush()
	if _file.get_error()!=OK or _file.get_position()!=offset+compressed.size():
		return _fail("录像写入失败，请检查可用空间",true)
	_blocks.append([offset,compressed.size(),plain.size(),digest])
	var meta:={"title":part.title,"phase":part.phase,"ticks":part.ticks,"seed":part.state.seed_id}
	var raw_markers:Variant=part.get("extra",{}).get("markers",[])
	if raw_markers is Array and not raw_markers.is_empty():
		meta["markers"]=raw_markers.duplicate(true)
	info.parts.append(meta)
	info.total+=part.ticks
	return true


func finish(title:String="")->bool:
	error=""
	if _tmp.is_empty() or not _file:return _fail("没有在录的录像")
	if _blocks.is_empty():return _fail("录像没有内容")
	if not title.is_empty():
		if not _title(title):return _fail("片名无效")
		info.title=title
	var index:=Values.new().encode({"info":info,"blocks":_blocks,"schema":Storage.VERSION})
	if index.is_empty() or index.size()>MAX_INDEX:return _fail("录像索引过大")
	var check:=_hash(index)
	if check.size()!=32:return _fail("索引校验失败")
	var size:=_file.get_position()+index.size()+FOOTER
	_file.store_buffer(index)
	_file.store_buffer(check)
	_file.store_32(index.size())
	_file.store_buffer(END.to_ascii_buffer())
	_file.flush()
	if _file.get_error()!=OK or _file.get_position()!=size:return _fail("索引写入失败",true)
	_file.close()
	_file=null
	if DirAccess.rename_absolute(_tmp,_path)!=OK:return _fail("无法保存录像",true)
	_tmp=""
	close()
	return true


func open(path:String)->bool:
	if not _reset(path):return false
	_file=FileAccess.open(_path,FileAccess.READ)
	if not _file:return _fail("无法读取录像",true)
	var size:=_file.get_length()
	if size<HEADER+FOOTER+1 or size>MAX_FILE:return _fail("录像大小无效",true)
	if _file.get_buffer(8)!=MAGIC.to_ascii_buffer():return _fail("文件不是深渊厨房录像",true)
	if _file.get_32()!=VERSION:return _fail("录像格式版本不兼容",true)
	_file.seek(size-FOOTER)
	var check:=_file.get_buffer(32)
	var length:=_file.get_32()
	var start:=size-FOOTER-length
	if _file.get_buffer(8)!=END.to_ascii_buffer() or length<=0 or length>MAX_INDEX or start<=HEADER:
		return _fail("录像结尾缺失或损坏",true)
	_file.seek(start)
	var bytes:=_file.get_buffer(length)
	if bytes.size()!=length or _hash(bytes)!=check:return _fail("录像索引校验失败",true)
	var index:=Values.new().decode(bytes)
	if not index.get("info") is Dictionary or not index.get("blocks") is Array:return _fail("录像索引无效",true)
	info=index.info
	_blocks=index.blocks
	if info.get("version")!=VERSION or index.get("schema")!=Storage.VERSION or info.get("game_version")!=_version():
		return _fail("请使用录制时的游戏版本",true)
	if not _valid_index(start):return _fail("录像段目录无效",true)
	return true


func _valid_index(end:int)->bool:
	if not _title(info.get("title")) or not _seed(info.get("seed")) or not info.get("total") is int:return false
	if not info.get("parts") is Array or _blocks.is_empty() or _blocks.size()>MAX_PARTS or info.parts.size()!=_blocks.size():return false
	var pos:=HEADER
	var total:=0
	for i in _blocks.size():
		var meta:Variant=info.parts[i]
		var page:Variant=_blocks[i]
		if not meta is Dictionary or not _title(meta.get("title")) or not _seed(meta.get("seed")):return false
		if meta.get("phase") not in Storage.PHASES or not meta.get("ticks") is int or meta.ticks<1 or meta.ticks>MAX_TICKS:return false
		if meta.has("markers") and not _markers_valid(meta.markers,meta.ticks):return false
		if not page is Array or page.size()!=4 or not page[0] is int or page[0]!=pos:return false
		for j in [1,2]:
			if not page[j] is int or page[j]<1 or page[j]>Values.MAX_RAW:return false
		if not page[3] is PackedByteArray or page[3].size()!=32:return false
		pos+=page[1]
		total+=meta.ticks
	return pos==end and total<=MAX_TICKS and total==info.total


func get_part(i:int)->Dictionary:
	error=""
	if not _file or not _tmp.is_empty() or i<0 or i>=_blocks.size():
		_fail("录像段不存在")
		return {}
	var page:Array=_blocks[i]
	_file.seek(page[0])
	var body:=_file.get_buffer(page[1])
	if body.size()!=page[1] or _hash(body)!=page[3]:
		_fail("录像段校验失败")
		return {}
	var raw:=body.decompress(page[2],FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=page[2]:
		_fail("录像段解压失败")
		return {}
	var part:=Values.new().decode(raw)
	var meta:Dictionary=info.parts[i]
	var pm:Variant=part.get("extra",{}).get("markers",[])
	var mm:Variant=meta.get("markers",[])
	if not _part_valid(part) or part.phase!=meta.phase or part.title!=meta.title or part.ticks!=meta.ticks or part.state.seed_id!=meta.seed or pm!=mm:
		_fail("录像段存档或操作损坏")
		return {}
	return part
