extends Node
## Codec and random-access tests. They never set a slot, enter a campaign
## or write a user profile. --history=/... additionally reads real entry
## saves under B001/entry.sav … B016/entry.sav as immutable test inputs.
const Tape=preload("res://game/replay/tape.gd")
const Values=Tape.Values
var checks:=0
var failures:=0
var dir:=""
var part:Dictionary
var history:=""
var imports:=""


func expect(ok:bool,why:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)
	return ok


func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--history="):history=arg.trim_prefix("--history=")
		if arg.begins_with("--imports="):imports=arg.trim_prefix("--imports=")
	var archive:=Game.s.duplicate(true)
	var prior:=Game.slot
	var folder:String=Game.storage.folder
	dir="user://tape-test-%s-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var s:Dictionary=Game._initial("story",42)
	part={"state":s,"title":"从陨石带归来","ticks":36000,"phase":"intro","events":[
		[0,"input",[1,-3,.25,1.0,null,{"name":"餐厅","tags":[true,false]}]],
		[0,"d",[-1,true,false,-.001928747,2.1,1.0,.3,false,true]],
		[36000,"skip",[]]],"extra":{"cursor":Vector2(22,35.25),"cell":Vector2i(-16,9),
		"mask":PackedByteArray([0,1,255]),"sequence":PackedInt32Array([-3,4]),
		"path":PackedVector2Array([Vector2(-5,0),Vector2(112.25,4)])}}
	_trial()
	_invalid_parts()
	_bad_files()
	_trace()
	if not history.is_empty():_historical()
	if not imports.is_empty():_imports()
	expect(archive==Game.s and Game.slot==prior and Game.storage.folder==folder,"No mutation of profile, storage or current run")
	for name in DirAccess.get_files_at(dir):DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	await Sound.shutdown()
	print("TAPE · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))


func _trial()->void:
	var path:=dir.path_join("长航.akrep")
	var w=Tape.new()
	expect(w.create(path,"航线",42),w.error)
	var metadata:={}
	metadata.label=&"story"
	var normalized:=Values.new().decode(Values.new().encode(metadata))
	expect(normalized.keys()==["label"] and normalized.label is String and normalized.label=="story","Interned keys and values normalize to text")
	var pos:=Time.get_ticks_msec()
	for i in 120:
		part.title="第 %d 站"%i
		if not expect(w.append(part),"append "+w.error):return
	expect(not FileAccess.file_exists(path),"No uncommitted replay appears")
	if not expect(w.finish("二十小时"),w.error):return
	var written:=Time.get_ticks_msec()
	var r=Tape.new()
	if not expect(r.open(path),r.error):return
	var opened:=Time.get_ticks_msec()
	expect(r.info.title=="二十小时" and r.info.total==4320000 and r.info.parts.size()==120,"20 hours at 60 Hz")
	expect(r.info.seed==42 and r.info.parts[119].phase=="intro" and r.info.parts[0].title=="第 0 站","Separate metadata and snapshot titles")
	var loaded:Dictionary=r.get_part(119)
	if expect(loaded==part,"Exact segment data "+r.error):
		expect(loaded.events[0][2][3] is float and loaded.events[0][2][1] is int and loaded.events[0][0] is int,"Integer and floating types kept distinct")
		loaded.state.day+=6
		expect(r.get_part(119).state.day==1 and r.get_part(0).title=="第 0 站","Seeking creates a fresh snapshot")
	expect(r.get_part(-1).is_empty() and r.get_part(120).is_empty(),"Index bounds")
	print("SPARSE frames=",r.info.total," entries=",r.info.parts.size()," bytes=",FileAccess.get_file_as_bytes(path).size()," write_ms=",written-pos," open_ms=",opened-written)
	r.close()
	expect(r.get_part(0).is_empty(),"Closed handles expose no stale segments")
	var sha:=FileAccess.get_sha256(path)
	expect(w.create(path,"取消",42) and w.append(part),"Start a replacement")
	w.close()
	expect(FileAccess.get_sha256(path)==sha,"Interrupted capture preserves the old file")
	expect(w.create(path,"新旅程",42) and w.append(part) and w.finish(),"Atomic replacement")
	expect(r.open(path) and r.info.title=="新旅程" and r.info.parts.size()==1,"Replay reopened")
	r.close()


func _invalid_parts()->void:
	var path:=dir.path_join("reject.akrep")
	var w=Tape.new()
	expect(not w.create(dir.path_join("voyage-1.sav"),"x",42),"No save destination")
	expect(not w.create(path,"x\ny",42) and not w.create(path,"x",-1),"Invalid metadata")
	expect(w.create(path,"测试",42),"Open reject fixture")
	expect(not w.finish(),"No empty reels")
	for events in [[[-1,"a",[]]],[[36001,"a",[]]],[[2,"a",[]],[1,"b",[]]],[[2.2,"a",[]]],[[1,"a",{}]],[[1,"a",[INF]]],[[1,"a",[self]]],[[1,"../load",[]]],[[0,"",[]]]]:
		var p:=part.duplicate()
		p.events=events
		expect(not w.append(p),"Reject wrong event shape, time or opcode")
	for tick in [0,-1,1.5,Tape.MAX_TICKS+1]:
		var p:=part.duplicate()
		p.ticks=tick
		expect(not w.append(p),"Bad duration")
	var broken:=part.duplicate(true)
	broken.state.gear.oxygen=50
	expect(not w.append(broken),"Snapshot fails save validation")
	broken=part.duplicate(true)
	broken.phase="space"
	expect(not w.append(broken),"Reject mismatched phase")
	broken=part.duplicate(true)
	broken.extra.unsafe=Callable(self,"_ready")
	expect(not w.append(broken),"No callables in extras")
	var nest=[]
	for j in Values.MAX_DEPTH+1:nest=[nest]
	broken=part.duplicate(true)
	broken.extra.too_far=nest
	expect(not w.append(broken),"Bounded nesting")
	var limit:=part.duplicate()
	limit.ticks=Tape.MAX_TICKS
	expect(w.append(limit) and not w.append(part),"Bounded total duration")
	w.close()
	expect(not FileAccess.file_exists(path),"Discard without finalizing")


func _save(path:String,data:PackedByteArray)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


func _bad_files()->void:
	var path:=dir.path_join("damage.akrep")
	var w=Tape.new()
	if not expect(w.create(path,"校验",42) and w.append(part) and w.append(part) and w.finish(),w.error):return
	var valid:=FileAccess.get_file_as_bytes(path)
	var reader=Tape.new()
	for offset in [0,8,valid.size()-1,valid.size()-8,valid.size()-11,valid.size()-Tape.FOOTER-1]:
		var changed:=valid.duplicate()
		changed[offset]^=0x21
		_save(path,changed)
		expect(not reader.open(path) and not reader.error.is_empty(),"Bad magic, format, footer or directory")
	for limit in [1,12,valid.size()-3]:
		_save(path,valid.slice(0,limit))
		expect(not reader.open(path),"Truncated take")
	var damaged:=valid.duplicate()
	damaged[Tape.HEADER]^=0x43
	_save(path,damaged)
	expect(reader.open(path),"Catalogue does not read payloads")
	expect(reader.get_part(0).is_empty() and not reader.error.is_empty(),"Reject damaged block before decoding")
	expect(reader.get_part(1)==part,"A different intact block remains seekable")
	reader.close()
	# A checksum can be recomputed by a file author. Decode and validate
	# scene data even when both integrity checks and the index are correct.
	var offset:=valid.size()-Tape.FOOTER-valid.decode_u32(valid.size()-12)
	var catalogue:=Values.new().decode(valid.slice(offset,valid.size()-Tape.FOOTER))
	catalogue.blocks.resize(1)
	catalogue.info.parts.resize(1)
	catalogue.info.total=part.ticks
	var fixture:=part.duplicate(true)
	fixture.state.dive.rope=[[]]
	var payload:=Values.new().encode(fixture)
	var packed:=payload.compress(FileAccess.COMPRESSION_ZSTD)
	catalogue.blocks[0]=[Tape.HEADER,packed.size(),payload.size(),Tape._hash(packed)]
	var index:=Values.new().encode(catalogue)
	var output:=FileAccess.open(path,FileAccess.WRITE)
	output.store_buffer(valid.slice(0,Tape.HEADER))
	output.store_buffer(packed)
	output.store_buffer(index)
	output.store_buffer(Tape._hash(index))
	output.store_32(index.size())
	output.store_buffer(Tape.END.to_ascii_buffer())
	output.close()
	expect(reader.open(path) and reader.get_part(0).is_empty(),"Reject intact envelope with malformed rope")
	reader.close()
	for value in [PackedByteArray([252]),PackedByteArray([Values.MAP,255,255,255,255]),PackedByteArray([Values.MAP,1,0,0,0,Values.TEXT,4,0,0,0,1])]:
		expect(Values.new().decode(value).is_empty(),"Unknown tags, oversized maps and truncated strings fail closed")


func _trace()->void:
	var path:=dir.path_join("burst.akrep")
	var w=Tape.new()
	var p:=part.duplicate(true)
	p.events.clear()
	var frames:=6000
	for i in frames:p.events.append([i,"d",[-1,true,false,.2,sin(i),1.,cos(i),false,true]])
	var started:=Time.get_ticks_msec()
	if not expect(w.create(path,"持续输入",42) and w.append(p) and w.finish(),w.error):return
	var written:=Time.get_ticks_msec()
	expect(w.open(path) and w.get_part(0)==p,"Exact continuous movement and aim")
	print("BURST frames=",frames," bytes=",FileAccess.get_file_as_bytes(path).size()," write_ms=",written-started," read_ms=",Time.get_ticks_msec()-written)
	w.close()


func _historical()->void:
	var path:=dir.path_join("story.akrep")
	var w=Tape.new()
	var store:=Tape.Storage.new()
	if not expect(w.create(path,"古门",42),w.error):return
	var hashes:=[]
	for i in range(1,17):
		var id:="B%03d"%i
		var save:=history.path_join(id).path_join("entry.sav")
		var s:Dictionary=store._read_file(save)
		if not expect(not s.is_empty(),"Load "+id):return
		hashes.append(FileAccess.get_sha256(save))
		var p:={"state":s,"title":id,"phase":"dive","ticks":60,"events":[]}
		if not expect(w.append(p),id+" "+w.error):return
	expect(w.finish() and w.open(path),w.error)
	for i in range(16,0,-1):
		var id:="B%03d"%i
		var save:=history.path_join(id).path_join("entry.sav")
		var loaded:Dictionary=w.get_part(i-1)
		expect(loaded.get("state",{})==store._read_file(save),id+" "+w.error)
		expect(hashes[i-1]==FileAccess.get_sha256(save),"Snapshot read-only")
	print("REAL 16 independent vault saves bytes=",FileAccess.get_file_as_bytes(path).size())
	w.close()

func _imports()->void:
	var reader=Tape.new()
	var n:=0
	for name in DirAccess.get_files_at(imports):
		if name.get_extension().to_lower()!="akrep":continue
		if not expect(reader.open(imports.path_join(name)),name+" "+reader.error):continue
		for i in reader.info.parts.size():
			if not expect(not reader.get_part(i).is_empty(),name+" segment "+str(i)+" "+reader.error):break
			n+=1
		reader.close()
	expect(n>0,"Imported playable segments")
	print("IMPORT segments=",n)
