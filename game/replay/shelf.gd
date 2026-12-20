extends RefCounted
## Only the user's named files and published reels beside the executable
## enter the catalogue. Never follow directory links or expose a live take.
const Tape=preload("res://game/replay/tape.gd")
const USER:="user://replays"
var error:=""
var files:Array[Dictionary]=[]
var extra:=PackedStringArray()
var home:=ProjectSettings.globalize_path(USER)
var executable:=OS.get_executable_path()


static func beside(exe:String)->String:
	var directory:=exe.replace("\\","/").get_base_dir()
	if directory.ends_with(".app/Contents/MacOS"):
		directory=directory.trim_suffix("/Contents/MacOS").get_base_dir()
	return directory.path_join("Replays")


static func duration(ticks:int)->String:
	var s:=maxi(0,floori(ticks/60.))
	return "%d:%02d:%02d"%[s/3600,(s/60)%60,s%60] if s>=3600 else "%02d:%02d"%[s/60,s%60]


static func accepts(name:String)->bool:
	return not name.get_file().begins_with(".") and name.get_extension().to_lower()=="akrep" and not name.get_file().get_basename().is_empty()


static func safe_name(title:String)->String:
	var stem:=title.strip_edges().validate_filename().left(52)
	while stem.begins_with("."):stem=stem.substr(1)
	stem=stem.strip_edges().trim_suffix(".")
	if stem.is_empty():return "Replay"
	var word:=stem.get_slice(".",0).to_upper()
	if word in ["AUX","CON","NUL","PRN"] or ((word.begins_with("COM") or word.begins_with("LPT")) and word.substr(3).is_valid_int()):
		return "_"+stem
	return stem


func unused(title:String)->String:
	var stem:=safe_name(title)
	var path:=home.path_join(stem+".akrep")
	var i:=1
	while FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		i+=1
		path=home.path_join("%s (%d).akrep"%[stem,i])
	return path


func _add(path:String,where:String,seen:Dictionary)->void:
	if not accepts(path) or seen.has(path) or not FileAccess.file_exists(path):return
	seen[path]=true
	files.append({"path":path,"source":where,"stamp":FileAccess.get_modified_time(path)})


func _scan(root:String,who:String,seen:Dictionary)->void:
	var pending:=[root]
	while not pending.is_empty():
		var path:String=pending.pop_back()
		var dir:=DirAccess.open(path)
		if not dir:continue
		var suffix:=path.trim_prefix(root).trim_prefix("/")
		var where:=who if suffix.is_empty() else who+"  ·  "+suffix
		for file in dir.get_files():
			if not file.begins_with(".") and not dir.is_link(file):
				_add(path.path_join(file),where,seen)
		for sub in dir.get_directories():
			if not sub.begins_with(".") and not dir.is_link(sub):pending.append(path.path_join(sub))


func scan()->void:
	files.clear()
	error=""
	if DirAccess.make_dir_recursive_absolute(home)!=OK:error="无法打开个人录像目录"
	var seen:={}
	_scan(home,"我的录像",seen)
	_scan(beside(executable),"随船录像",seen)
	for path in extra:_add(path,"自选目录",seen)
	files.sort_custom(func(a,b):
		if a.stamp==b.stamp:return a.path.naturalnocasecmp_to(b.path)<0
		return a.stamp>b.stamp)


func index(path:String)->int:
	for i in files.size():
		if files[i].path==path:return i
	return -1


func inspect(path:String)->Dictionary:
	error=""
	var tape:=Tape.new()
	var ok:=tape.open(path)
	var info:={}
	if ok:
		# Keep a bounded summary even for a recording with thousands of cuts.
		info={"title":tape.info.title,"seed":tape.info.seed,"total":tape.info.total,
			"count":tape.info.parts.size(),"parts":tape.info.parts.slice(0,3)}
	var issue:=tape.error
	tape.close()
	if not ok:error=issue if not issue.is_empty() else "无法读取录像"
	return info


func row(i:int)->Dictionary:
	var entry:Dictionary=files[i]
	if not entry.has("info"):
		entry.info=inspect(entry.path)
		entry.issue=error
	return entry


func ingest(raw:String)->String:
	error=""
	var path:=ProjectSettings.globalize_path(raw).simplify_path()
	if not accepts(path) or not path.is_absolute_path() or not FileAccess.file_exists(path):
		error="请选择有效的 .akrep 文件"
		return ""
	if inspect(path).is_empty():return ""
	if index(path)>=0:return path
	var dest:=unused(path.get_file().get_basename())
	if DirAccess.copy_absolute(path,dest)!=OK:
		error="无法复制到个人录像目录"
		return ""
	return dest
