extends RefCounted
## The seven optional encounters have their own recording bank. Only
## the FX mixer, panning buses and voice pool are shared with other foes.
enum { RAM=1, BELL, MOTH, FORGE, SHRIMP, OWL, CITADEL }
const DENS:={"ram":RAM,"bell":BELL,"moth":MOTH}
const CUES:=["windup","attack","impact","death","dash","slash","break"]
const FOLDER:="res://game/audio/side/"
const HOLD:={"windup":10,"attack":5,"impact":6,"death":20,"dash":5,"slash":5,"break":9,"armor":7}
static var _loaded:Dictionary={}
static var _recent:Dictionary={}


static func stream(no:int,cue:String)->AudioStream:
	if no<RAM or no>CITADEL or cue not in CUES:return null
	var path:=FOLDER+"S%03d_%s.ogg"%[no,cue]
	if not _loaded.has(path):
		var clip:=load(path) as AudioStreamOggVorbis
		if not clip:return null
		_loaded[path]=clip
	return _loaded[path]


static func play(no:int,cue:String,at:Vector2,player:Vector2,gain_db:=0.,group:="")->void:
	if Sound._shutdown_at>=0 or Sound._master<=0. or Sound._fx_level<=0.:return
	var offset:=at-player
	var distance:=offset.length()
	if distance>510.:return
	var frame:=Engine.get_physics_frames()
	var channel:=cue if group.is_empty() else group
	var key:=str(no)+channel
	var age:=frame-int(_recent.get(key,-100))
	if age<int(HOLD.get(channel,5)):return
	var clip:=stream(no,cue)
	if not clip:return
	_recent[key]=frame
	var db:=gain_db-22.*smoothstep(98.,490.,distance)
	if age<16:db-=3.5*(1.-smoothstep(4.,16.,age))
	Sound.guardian(clip,cue,clampf(offset.x/191.,-1.,1.),db)
