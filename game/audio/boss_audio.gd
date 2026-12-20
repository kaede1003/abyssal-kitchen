extends RefCounted
## Eight authored one-shots for every cave guardian.
const CUES:=["attack","break","death","windup","impact","summon","slash","dash"]
const FOLDER:="res://game/audio/guardians/"
static var _loaded:Dictionary={}


static func stream(no:int,cue:String)->AudioStream:
	if no<1 or no>16 or cue not in CUES:return null
	var path:=FOLDER+"B%03d_%s.ogg"%[no,cue]
	if not _loaded.has(path):
		if not ResourceLoader.exists(path):return null
		var clip:=load(path) as AudioStreamOggVorbis
		if not clip:return null
		_loaded[path]=clip
	return _loaded[path]


static func play(no:int,cue:String,pan:float=0.,gain_db:float=0.)->void:
	if Sound._shutdown_at>=0 or Sound._master<=0. or Sound._fx_level<=0.:return
	var clip:=stream(no,cue)
	if clip:Sound.guardian(clip,cue,pan,gain_db)
