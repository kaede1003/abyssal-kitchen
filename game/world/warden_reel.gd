extends RefCounted
## Select whole-body frames in simulation time. The export tool calls the
## same sampling functions as the game. Each frame carries the entire pose.
const Reel=preload("res://game/art/keepers/assault/strip.gd")
const Combo=preload("res://game/world/warden_combo_pose.gd")
const Stride=preload("res://game/world/warden_stride.gd")
const Transition=preload("res://game/world/warden_transition.gd")
const Motion=preload("res://game/world/warden_locomotion.gd")
const Sickle=preload("res://game/world/warden_sickle.gd")
const Fracture=preload("res://game/world/warden_fracture_pose.gd")
const Folder:="res://game/art/keepers/assault/"
const STYLES:={"shears":3,"pursue":3,"frost":8,"talons":13}
const HEIGHTS:=[-24.,10.,48.]
const FOLD:=36
static var _reels:Dictionary={}
static var _pages:Dictionary={}
static var _keys:Array=[]
static var _issued:Dictionary={}
static var _frame:=-1
static var _loading:Dictionary={}


static func name_for(n:int,style:String,level:int=0)->String:
	var variant:=(n==3 and STYLES.has(style)) or (style=="shatter" and Motion.overhead(n))
	var suffix:="_"+str(level) if variant else ""
	return "B%03d_"%n+style+suffix


static func times(style:String,n:=0)->PackedInt32Array:
	if style in Motion.MODES:return Motion.times(n,style)
	var ticks:=PackedInt32Array()
	if style=="fold":
		for i in FOLD+1:ticks.append(i)
	elif STYLES.has(style):
		var beats:Array=Combo.SCORES[style]
		var end:=ceili(60.*(float(beats[-1][0])+float(beats[-1][1])+.34))
		for tick in range(-54,end+1):
			var full:=false
			for hit in beats:
				if tick>=floori(hit[0]*60.)-4 and tick<=ceili((hit[0]+hit[1])*60.)+4:full=true
			if full or tick%2==0 or tick==end:ticks.append(tick)
	else:
		for tick in range(-60,23):
			if (tick< -12 and tick%3!=0) or (tick>12 and tick%2!=0):continue
			ticks.append(tick)
	return ticks


static func nearest(ticks:PackedInt32Array,tick:float)->int:
	var pos:=ticks.bsearch(ceili(tick))
	if pos==0:return 0
	if pos==ticks.size() or tick-ticks[pos-1]<ticks[pos]-tick:return pos-1
	return pos


static func reel(key:String)->Reel:
	if not _reels.has(key):
		var path:=Folder+key+".res"
		if not ResourceLoader.exists(path):return null
		_reels[key]=load(path)
	return _reels[key]


static func _remember(id:String,page:Texture2D)->void:
	_pages[id]=page
	_keys.push_back(id)
	if _keys.size()>3:_pages.erase(_keys.pop_front())


## Stream the two pages of a long combo together, not at the instant a
## blade crosses their boundary. A cold page can be reconstructed exactly
## from the stored frame joints until the GPU texture arrives.
static func warm(key:String)->bool:
	for pending in _loading.keys():
		var path:String=_loading[pending]
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		_loading.erase(pending)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			_remember(pending,ResourceLoader.load_threaded_get(path))
	var clip:=reel(key)
	if not clip:return false
	var ready:=true
	for page in clip.locations[-7]+1:
		var id:=key+"_%02d"%page
		if _pages.has(id):continue
		ready=false
		if _loading.has(id):continue
		var path:=Folder+id+".png"
		if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:_loading[id]=path
	return ready


static func texture(key:String,page:int)->Texture2D:
	# A player can see old and new textures on the same tick (afterimages,
	# the twins, or multiple actors). The renderer consumes these RIDs later.
	var now:=Engine.get_process_frames()
	if _frame!=now:
		_frame=now
		_issued.clear()
	var id:=key+"_%02d"%page
	if _issued.has(id):return _issued[id]
	if not _pages.has(id):
		var path:=Folder+id+".png"
		if not ResourceLoader.exists(path):return null
		if _loading.has(id):
			_loading.erase(id)
			_remember(id,ResourceLoader.load_threaded_get(path))
		else:_remember(id,load(path))
	_issued[id]=_pages[id]
	return _pages[id]


## The strike phase is expressed relative to the first contact, even
## when an encounter delays its projectile beyond the initial charge.
static func take(n:int,s:Dictionary,m:Dictionary)->void:
	if not s.has("gait") or n==14:return
	Motion.select(n,s,m)
	if s.has("take"):return
	var style:="cast"
	var tick:=0.
	var level:=0
	if s.has("combo"):
		style=s.combo.style
		tick=60.*s.combo.clock
		if tick< -45. and m.get("duration",0.)>.90:
			tick=remap(tick,-60.*m.duration,-45.,-54.,-45.)
		if n==3:level=0 if s.combo.low< -7. else (2 if s.combo.low>=29. else 1)
	elif s.has("carapace"):
		if s.carapace.fold>=.999:return
		style="fold"
		tick=FOLD*s.carapace.fold
	elif s.has("beat") and n not in [2,14]:
		var duration:float=maxf(.01,m.get("duration",1.))
		var age:float=s.beat.age
		var delay:=0.
		if m.state=="resonance":duration=maxf(.1,duration-.33)
		elif not m.get("lanes",[]).is_empty():
			delay=m.lanes[0].delay
			for l in m.lanes:delay=minf(delay,l.delay)
		age-=delay
		if age<-.2:age=remap(age,-duration-delay,-.2,-1.,-.2)
		# Separate pulses from a single fan. Let the body rock continuously
		# from follow-through into the backswing of the next full stroke.
		if age>.04:
			var previous:=0.
			var following:=INF
			var lanes:Array=m.get("lanes",[]) if m.state!="resonance" else []
			for i in lanes.size():
				var candidate:=INF
				for l in lanes:
					var offset:float=l.delay-delay
					if offset>=previous+.32:candidate=minf(candidate,offset)
				if candidate>age:
					following=candidate
					break
				previous=candidate
			age-=previous
			var gap:=following-previous
			if gap<.72 and age>.04:
				age=lerpf(.04,-.135,smoothstep(.04,gap-.135,age)) if age<gap-.135 else age-gap
			elif gap<INF and age>gap-.34:
				age=remap(age-gap,-.34,-.15,-1.,-.15) if age<gap-.15 else age-gap
			elif age>.36:return
		tick=60.*age
	else:return
	var a:={"style":style,"level":level,"tick":tick}
	s.take=a


static func index_of(n:int,s:Dictionary)->Vector2i:
	var action:Dictionary=s.take
	var clip:=reel(name_for(n,action.style,action.level))
	if clip==null:return Vector2i(-1,0)
	var index:=nearest(clip.ticks,action.tick)
	return Vector2i(index,clip.ticks[index])


static func phase(n:int,style:String,tick:int,level:int)->Dictionary:
	if style in Motion.MODES:return Motion.exposure(n,style,tick,level)
	var age:=tick/60.
	var data:={"walk":0.,"open":0.,"q":0.,"hit":0.,"spin":0.}
	if style=="fold":
		data.q=tick/float(FOLD)
		data.carapace={"fold":data.q}
	elif STYLES.has(style):
		var v:=Combo.transfer(age,Combo.SCORES[style])
		data.q=v.x
		data.hit=v.y
		var flash:=0.
		var bursts:Array={"shears":[],"pursue":[[.52,.83]],"frost":[[-.04,.127],[.82,.972]],
			"talons":[[-.04,.119],[.87,1.03],[1.18,1.31]]}[style]
		for range_pair in bursts:
			flash+=sin(PI*smoothstep(range_pair[0],range_pair[1],age))
		data.combo={"style":style,"clock":age,"low":HEIGHTS[level],"flash":flash}
	else:
		var mock:={"state":"charge" if tick<0 else "strike","window":.4,"duration":1.,"timer":-age if tick<0 else .4-age}
		preload("res://game/world/warden_performance.gd").cues(mock,data,minf(1.,1.+age))
	return data


static func clock(style:String,tick:int)->float:
	if style in Motion.MODES:return Motion.clock(style,tick)
	# Match entry and exit breathing at the seam.
	if style=="fold":return .42
	var duration:=1.36
	var start:=-1.
	if STYLES.has(style):
		var last:Array=Combo.SCORES[style][-1]
		start=-.9
		duration=last[0]+last[1]+.34-start
	var k:=clampf((tick/60.-start)/duration,0.,1.)
	return .42+sin(PI*k)*.49


static func root(n:int,s:Dictionary,center:Vector2,face:float,tilt:bool)->Transform2D:
	var g:Dictionary=s.gait
	var anchor:=center
	if n in [11,111]:anchor+=Stride.twin_offsets(g,face)[0 if n==11 else 1]
	return Transform2D(float(g.angle)+s.spin if tilt else 0.,Vector2(-face,1.)*float(g.scale),0.,anchor)


static func frame(n:int,s:Dictionary)->Dictionary:
	var id:=index_of(n,s)
	if id.x<0:return s
	var stage:=phase(n,s.take.style,id.y,s.take.level)
	# Afterimages already contain solved bones. Only live samples carry
	# terrain and stance data; attaching the current stance would also
	# change the silhouette of a saved pose during a turn.
	for field in ["gait","x","height","crush"]:
		if s.has(field):stage[field]=s[field]
	return stage


static func solve(n:int,r,s:Dictionary,center:Vector2,face:float)->Array[Transform2D]:
	var id:=index_of(n,s)
	if id.x<0:return []
	var clip:=reel(name_for(n,s.take.style,s.take.level))
	assert(clip.joints==r.bones.size())
	var bones:=clip.read(id.x,root(n,s,center,face,true))
	if n==3 and s.has("crush"):
		# The second blade can meet a different tile. Move the hinges
		# onto the surveyed surface, then keep the projected blade rigid.
		Fracture.align_blades(r,bones,s,center)
		for hand in 2:
			Sickle._rock(r,bones,s,center,hand)
			bones[r.bones.find("barb_l" if hand==0 else "barb_r")]=bones[r.bones.find("blade_l" if hand==0 else "blade_r")]
	if Stride.supports(n) and s.take.style!="fold":
		Stride.plant(n,r,bones,root(n,s,center,face,false),frame(n,s),center)
	return bones


static func draw(c:CanvasItem,n:int,r,bones:Array[Transform2D],s:Dictionary,center:Vector2,face:float,ink:Color)->bool:
	var id:=index_of(n,s)
	if id.x<0:return false
	var key:=name_for(n,s.take.style,s.take.level)
	var clip:=reel(key)
	if not warm(key) or Transition.weight(s)<1.:return false
	if n==3 and s.has("crush"):
		var age:float=s.crush.clock-s.crush.hit
		if age>-.128 and age<s.crush.follow+.146:return false
	var base:=root(n,s,center,face,true)
	if Stride.supports(n) and s.take.style!="fold":
		# On uneven ground only, recompose this same recorded frame with
		# the IK contact chain. Never bend the flattened image to fit a step.
		var recorded:=clip.read(id.x,base)
		var shift:=Vector2.ZERO
		var pinned:=false
		for toe in Stride.contacts(n,r):
			var point:Vector2=r.tip[toe]
			var foot:Vector2=bones[toe]*point
			var delta:=foot-recorded[toe]*point
			if delta.length_squared()>1.69:return false
			if not s.gait.grounded:continue
			var floor_y:float=center.y+Stride.ground(s.gait,foot.x-center.x)-s.height
			if absf(foot.y-floor_y)>.05:continue
			# Quantising the stride leaves a sub-frame horizontal remainder.
			# Translate a flat cel only when all planted soles agree on it.
			if pinned and shift.distance_squared_to(delta)>.0004:return false
			if absf(delta.y)>.02 or absf(delta.x)>.82:return false
			shift=delta
			pinned=true
		base.origin+=shift
	var k:=7*id.x
	var loc:=clip.locations
	var sheet:=texture(key,loc[k])
	if not sheet:return false
	var rect:=Rect2(loc[k+1],loc[k+2],loc[k+3],loc[k+4])
	var at:=Vector2(loc[k+5],loc[k+6])
	c.draw_set_transform_matrix(base)
	c.draw_texture_rect_region(sheet,Rect2(-at/clip.unit,rect.size/clip.unit),rect,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true
