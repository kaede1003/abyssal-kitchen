extends RefCounted
## Combat sounds are emitted by simulation events, never by drawing.
## These short, transient lockouts are not part of a monster's save.
const Audio=preload("res://game/audio/boss_audio.gd")
const LOCKOUT:={"windup":10,"attack":5,"break":8,"impact":6,"summon":11,"slash":4,"dash":5,"death":20,
	"escort":7,"armor":7,"volley":11}
static var _recent:Dictionary={}


static func number(m:Dictionary)->int:
	return int(str(m.get("warden","B014")).substr(1))


static func play(no:int,cue:String,at:Vector2,player:Vector2,gain_db:=0.,group:="")->void:
	var offset:=at-player
	var far:=offset.length()
	if far>510.:return
	var tick:=Engine.get_physics_frames()
	# A weak escort or pellet shouldn't mute a subsequent primary attack.
	var channel:String=cue if group.is_empty() else group
	var tag:=str(no)+channel
	var age:=tick-int(_recent.get(tag,-100))
	if age<int(LOCKOUT[channel]):return
	_recent[tag]=tick
	var pan:=clampf(offset.x/191.,-1.,1.)
	var db:=gain_db-smoothstep(98.,490.,far)*22.
	# Preserve the first transient and recede subsequent rain or rock hits.
	if age<16:db-=3.5*(1.-smoothstep(4.,16.,age))
	Audio.play(no,cue,pan,db)


static func lane(no:int,m:Dictionary,index:int,at:Vector2,player:Vector2)->void:
	var part:Dictionary=m.lanes[index]
	# Each sample of a moving shock front has its own collision window.
	# Give that front a single release, including on reloaded casts.
	if part.has("sweep") and part.has("prev"):
		var previous:Dictionary=m.lanes[part.prev]
		if previous.has("sweep") and previous.shape==part.shape:
			# The pendulum reversing direction is a second stroke.
			var before:=Vector2(previous.u-previous.x,previous.v-previous.y)
			if before.dot(Vector2(part.u-part.x,part.v-part.y))>=0.:return
	var cue:="attack"
	match part.shape:
		"vine","tongue","bone","shell":cue="slash"
		"shadow","roll","suction":cue="dash"
		"rock","berry","cap","cinder","shard":cue="impact"
	var gain:=.0 if index==0 else (-1. if part.r>=16. else -3.5)
	if m.get("brace",false):gain-=4.
	play(no,cue,at,player,gain)


static func rock(no:int,at:Vector2,player:Vector2,count:=1)->void:
	if count<1:return
	play(no,"break",at,player,clampf(-5.+1.5*count,-3.5,1.5))
