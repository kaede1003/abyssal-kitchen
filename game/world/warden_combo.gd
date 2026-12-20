extends RefCounted
## Committed approach followed by local, moving weapon contacts. The
## rig supplies the points for both the blade edge and its fading trail.
## Every saved value is a scalar or an array of scalars. Transient skin
## snapshots belong to the renderer and are never used to decide a hit.
const Rig = preload("res://game/world/warden_rig.gd")
const Voice = preload("res://game/world/warden_sound.gd")
const Pose = preload("res://game/world/warden_combo_pose.gd")
const Traversal = preload("res://game/world/warden_traversal.gd")
const Edges := {
	3:[["blade_l",145,142,76,213,32,305,25,409],["blade_r",446,138,498,208,523,314,518,408]],
	8:[["antler",106,252,115,162,154,71,200,44]],
	13:[["talon",212,411,158,463,134,494,119,505],["talon_far",160,387,120,402,96,417,72,437]]
}
const SIZES:={3:11.,8:14.,13:12.}


## Build a route around the last seen position, never the moving player.
## Truncate every leg before launch, then respect newly placed obstacles
## independently in Traversal.pose. A blink has a real swept body.
static func _stop(d,route:Array,at:Vector2,time:float,face:float,flash:=false)->void:
	var last:Array=route.back()
	var start:=Vector2(last[1],last[2])
	var p:=Traversal._sweep(d,start,at)
	route.append([time,p.x,p.y,face,flash])


static func _route(b,d,m:Dictionary,style:String,dir:float)->Array:
	var a:Vector2=m.p
	var p:Vector2=m.target
	var k:float=m.gait.scale
	var route:=[[-m.duration,a.x,a.y,dir,false]]
	var body:=Vector2(a.x-6.*k*dir,a.y)
	_stop(d,route,body,-.04,dir)
	if b.no==3:
		# The longer pass steps through the mark, checks its momentum,
		# then strikes from behind. The short one plants for a cross-cut.
		var short:=style=="shears"
		var y:=a.y
		_stop(d,route,Vector2(p.x-48.*k*dir,y),.18 if short else .29,dir)
		_stop(d,route,Vector2(p.x-42.*k*dir,y),.37 if short else .52,dir)
		if short:
			_stop(d,route,Vector2(p.x-29.*k*dir,y),.59,dir)
			_stop(d,route,Vector2(p.x-52.*k*dir,y),1.07,dir)
			_stop(d,route,Vector2(p.x-38.*k*dir,y),1.34,dir)
			_stop(d,route,Vector2(p.x-49.*k*dir,y),1.64,dir)
		else:
			_stop(d,route,Vector2(p.x+50.*k*dir,y),.83,dir,true)
			if (float(route.back()[1])-p.x)*dir>10.*k:dir*=-1.
			_stop(d,route,Vector2(p.x-30.*k*dir,y),.99,dir)
			_stop(d,route,Vector2(p.x-41.*k*dir,y),1.31,dir)
			_stop(d,route,Vector2(p.x-62.*k*dir,y),1.82,dir)
			_stop(d,route,Vector2(p.x-37.*k*dir,y),2.09,dir)
	elif b.no==8:
		# Two crystalline lunges. Stop half a body-length away before
		# lowering the antlers. Clear ground permits a return cut.
		_stop(d,route,Vector2(p.x-dir*k*56.,a.y),.127,dir,true)
		var stop:Array=route.back()
		_stop(d,route,Vector2(stop[1],stop[2]),.31,dir)
		_stop(d,route,Vector2(p.x-dir*k*39.,a.y),.51,dir)
		_stop(d,route,Vector2(p.x-dir*k*58.,a.y),.82,dir)
		_stop(d,route,Vector2(p.x+dir*k*54.,a.y),.972,dir,true)
		if (float(route.back()[1])-p.x)*dir>12.*k:dir*=-1.
		stop=route.back()
		_stop(d,route,Vector2(stop[1],stop[2]),1.20,dir)
		_stop(d,route,Vector2(p.x-dir*k*39.,a.y),1.38,dir)
	else:
		# A high dive, offset to the other talon, then a descending clap.
		var perch:=p+Vector2(-28.*dir,-36.)*k
		_stop(d,route,perch,.119,dir,true)
		_stop(d,route,perch,.28,dir)
		_stop(d,route,p+Vector2(-33.*dir,-24.)*k,.43,dir)
		_stop(d,route,p+Vector2(-47.*dir,-32.)*k,.71,dir)
		_stop(d,route,p+Vector2(-41.*dir,-28.)*k,.87,dir)
		_stop(d,route,p+Vector2(-28.*dir,-72.)*k,1.03,dir,true)
		_stop(d,route,p+Vector2(-28.*dir,-72.)*k,1.18,dir)
		_stop(d,route,p+Vector2(-28.*dir,-30.)*k,1.31,dir,true)
		_stop(d,route,p+Vector2(-42.*dir,-58.)*k,1.69,dir)
	return route


static func prepare(b,f,m:Dictionary)->bool:
	m.erase("combo")
	if not Edges.has(b.no) or not m.has("gait") or m.get("field_chasing",false):return false
	var field:=m.has("field_boss")
	var gate:=m.has("gate_pool") and m.has("hunt_turn")
	# Keep even turns for the guardian's original pursuit and terrain
	# attacks. One of the three native turns still uses the classic cast.
	if gate:
		if int(m.hunt_turn)%6 not in [0,2]:return false
		m.hunt_turn+=1
		if b.no in [3,13]:m.flow=1 if int(m.hunt_turn)%4==1 else -1
	elif field:
		if int(m.round)%6 not in [1,3]:return false
	elif m.round<3 or int(m.round)%3==1:return false
	var index:=int(m.get("combo_count",0))
	m.combo_count=index+1
	var style:String="frost" if b.no==8 else "talons" if b.no==13 else "shears" if index%2==0 else "pursue"
	var dir:=1. if m.target.x>=m.p.x else -1.
	if b.has_meta("combo_skin"):b.remove_meta("combo_skin")
	m.duration=(1.06 if b.no==3 else .88)+(.11 if not m.phase2 else 0.)
	m.timer=m.duration
	var score:Array=Pose.SCORES[style]
	m.window=float(score[-1][0])+float(score[-1][1])+.34
	m.tactic_air=b.no==13
	m.combo={"style":style, "clock":-m.duration, "flash":0., "face":dir, "paid":0,
		"low":(m.target.y-m.p.y)/m.gait.scale, "previous":[], "active":-1,
		"route":_route(b,f.dive,m,style,dir)}
	return true


static func tick(b,d,m:Dictionary,dt:float)->void:
	if not m.has("combo"):return
	var combo:Dictionary=m.combo
	var previous:float=combo.clock
	var clock:float=m.window-m.timer if m.state=="strike" else -m.timer
	combo.clock=clock
	var route:Array=combo.route
	for i in range(1,route.size()):
		var a:Array=route[i-1]
		var q:Array=route[i]
		if q[4] and dt>0. and previous<a[0] and clock>=a[0] and Vector2(q[1]-a[1],q[2]-a[2]).length()>6.:
			Voice.play(b.no,"dash",Vector2(a[1],a[2]),d.actor,-2.)
		var u:=smoothstep(a[0],q[0],clock)
		m.p=Vector2(a[1],a[2]).lerp(Vector2(q[1],q[2]),u)
		b.face=q[3]
		combo.face=b.face
		combo.flash=sin(u*PI) if q[4] else 0.
		if u<1.:break
	if m.has("hunt_face"):m.hunt_face=b.face
	if m.has("field_boss"):m.facing=int(b.face)


static func _edges(no:int,r,bones:Array[Transform2D],combo:Dictionary)->Array:
	var points:=[]
	if no==8:
		# The hart grows a short frost horn from its brow only during
		# the downswing. These same facets form the visible ice edge.
		var id:int=r.bones.find("face")
		var origin:Vector2=bones[id]*r.tip[id]
		var beat:=Pose._drive(combo.clock,Pose.SCORES[combo.style],1)
		var dir:=Vector2.from_angle(lerpf(-.91,1.98,beat.y))*Vector2(combo.face,1.)
		var scale:float=bones[id].x.length()
		var rim:=dir.orthogonal()*float(combo.face)
		var edge:=[]
		for i in 5:
			var u:=i/4.
			var at:=origin+(dir*39.*u+rim*4.*sin(PI*u))*scale
			edge.append([at.x,at.y])
		return [edge]
	for arm in Edges[no]:
		var matrix:=bones[r.bones.find(arm[0])]
		var chain:=[]
		for j in range(1,arm.size(),2):
			var point:Vector2=matrix*((Vector2(arm[j],arm[j+1])-r.center)*r.unit)
			chain.append([point.x,point.y])
		points.append(chain)
	return points


static func _nearest(player:Vector2,chain:Array,previous:Array)->Vector2:
	var near:=Vector2.INF
	for i in range(1,chain.size()):
		var a:=Vector2(chain[i-1][0],chain[i-1][1])
		var end:=Vector2(chain[i][0],chain[i][1])
		var p:=a if a==end else Geometry2D.get_closest_point_to_segment(player,a,end)
		if p.distance_squared_to(player)<near.distance_squared_to(player):near=p
		if previous.is_empty():continue
		var last:=Vector2(previous[i][0],previous[i][1])
		if last==end:continue
		var swept:=Geometry2D.get_closest_point_to_segment(player,last,end)
		if swept.distance_squared_to(player)<near.distance_squared_to(player):near=swept
	return near


static func _damage(b,d,m:Dictionary,index:int,at:Vector2)->void:
	var hit:Dictionary=m.combo
	if hit.paid&(1<<index) or m.brace or d.hp<=0.:return
	if "invincible" in d and d.invincible>0.:return
	if not d.rope.clear(m.p,at,Vector2(.5,.5)) or not d.rope.clear(at,d.actor,Vector2(.5,.5)):return
	hit.paid|=1<<index
	# A fresh blade crossing the attacking hand between two strikes can
	# end the sequence even if the original charge was not parried.
	if "firing_duration" in d and d.firing_weapon=="blade" and d.firing>0. and d.firing_duration-d.firing<.156 and d.aim.dot(d.actor.direction_to(m.p))>.05:
		m.brace=true
		m.opening=maxf(m.get("opening",0.),m.timer+1.08)
		m.opening_span=m.opening
		d.view.burst(at,Color("8effde"),12,74.)
		Sound.fx("riposte")
		return
	var hp_max:float=d.hp_max if "hp_max" in d else 100.
	var before:float=d.hp
	# Respect the ordinary invulnerability interval. The final strokes
	# cannot drain a critically injured player who already took a hit.
	if m.grazed and before<hp_max*.29:return
	var force:=minf(hp_max*.17,(15. if b.no==3 else 18.)*m.get("damage_scale",1.))
	if before<hp_max*.29:force=minf(force,before*.42)
	if force<1.:return
	d.hurt(floorf(force),m.p,"遭遇"+b.title())
	if d.hp>=before:
		m.brace=true
		return
	Voice.play(b.no,"impact",at,d.actor,-1. if index>0 else -3.)
	m.grazed=true
	d.vel=Vector2(b.face*(91. if b.no==3 else 148.),-115. if index>0 else -76.)
	if "grounded" in d:d.grounded=false
	if "impact_lock" in d:d.impact_lock=.12
	d.view.quake(2.4)
	d.view.burst(at,Color("ffe9c9"),8,83.)


static func contacts(b,d,m:Dictionary,dt:float)->void:
	if not m.has("combo") or m.state not in ["charge","strike"] or dt<=0.:return
	var combo:Dictionary=m.combo
	var score:Array=Pose.SCORES[combo.style]
	var stage:=Rig.cues(b,m)
	var r:=Rig.skeleton(b.no,stage)
	var bones:=Rig.solve(b.no,stage,d.elapsed,m.p,b.face)
	var points:=_edges(b.no,r,bones,combo)
	var previous:Array=combo.previous
	combo.previous=points
	var last:int=combo.active
	combo.active=-1
	var hands:=0
	for i in score.size():
		var beat:Array=score[i]
		if combo.clock<beat[0] or combo.clock>beat[0]+beat[1]:continue
		combo.active=i
		hands=beat[2]
		if not m.fired&(1<<i):
			m.fired|=1<<i
			var gain:=1. if i==score.size()-1 else (-.5 if hands==3 else -2.)
			Voice.play(b.no,"slash",m.p,d.actor,gain-(4. if m.brace else 0.))
		for j in points.size():
			if not hands&(1<<j):continue
			var near:=_nearest(d.actor,points[j],previous[j] if last==i and previous.size()>j else [])
			var radius:=6.+(float(SIZES[b.no])-6.)*float(m.gait.scale)
			if d.actor.distance_to(near)<=radius:_damage(b,d,m,i,near)
		break
	if not b.has_meta("combo_skin"):b.set_meta("combo_skin",[])
	var frames:Array=b.get_meta("combo_skin")
	frames.append({"p":m.p,"bones":bones,"points":points,"hands":hands,
		"time":combo.clock,"flash":combo.flash,"beat":combo.active,"t":d.elapsed,
		"pose":{"take":stage.take,"combo":{"style":combo.style,"clock":combo.clock,"low":combo.low,"flash":combo.flash}}})
	while frames.size()>13:frames.pop_front()


static func trail(b,c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	if not m.has("combo") or m.state!="strike" or not b.has_meta("combo_skin"):return
	if not Game.settings.get("motion",true):return
	var frames:Array=b.get_meta("combo_skin")
	var r:=Rig.rig(b.no,true)
	var tint:=Color("ffc47c") if b.no==3 else Color("8eb7ff") if b.no==8 else Color("54fcff")
	var current:float=m.combo.clock
	var drawn:=0
	# Re-skin three real, historical poses. Nothing drifts behind an
	# unmoving caster, even if the player pans or reloads during a pause.
	for i in range(frames.size()-2,-1,-1):
		var sample:Dictionary=frames[i]
		var elapsed:float=current-sample.time
		if elapsed>.205 or drawn>=3:break
		if sample.flash<.13 or elapsed<.042*(drawn+1) or sample.p.distance_to(m.p)<7.:continue
		var bones:Array[Transform2D]=sample.bones.duplicate()
		for j in bones.size():bones[j].origin-=cam
		var ink:=Color(tint,(1.-smoothstep(.035,.21,elapsed))*.49)
		Rig.paint_layers(c,b.no,r,bones,sample.pose,sample.t,ink)
		drawn+=1
		for j in 5:
			var start:Vector2=sample.p-cam+Vector2(8.*sin(11.*t+j),float(j-2)*8.)
			var toward:Vector2=sample.p.direction_to(m.p)
			var tip:=start+toward*(6.+j*3.)
			c.draw_line(start,tip,Color(tint,ink.a),.9)


static func _band(c:CanvasItem,edge:PackedVector2Array,width:PackedVector2Array,shade:Color)->void:
	var vertices:=PackedVector2Array()
	var ink:=PackedColorArray()
	var indices:=PackedInt32Array()
	for i in edge.size():
		var age:=1.-float(i)/maxi(1,edge.size()-1)
		vertices.append(edge[i])
		vertices.append(edge[i]+width[i]*age)
		ink.append(Color(shade,.88*age))
		ink.append(Color(shade,.022*age))
		if i>0:
			var j:=2*i
			indices.append_array(PackedInt32Array([j-2,j-1,j,j,j-1,j+1]))
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,vertices,ink)


static func _curve(samples:PackedVector2Array)->PackedVector2Array:
	# Keep the exact sampled tips but round the joins in fast 60 Hz cuts.
	var out:=PackedVector2Array()
	for i in samples.size()-1:
		out.append(samples[i])
		out.append(samples[i].cubic_interpolate(samples[i+1],samples[maxi(0,i-1)],samples[mini(samples.size()-1,i+2)],.5))
	out.append(samples[-1])
	return out


static func _cut(c:CanvasItem,frames:Array,index:int,cam:Vector2,hue:Color,time:float,no:int)->void:
	var edge:=PackedVector2Array()
	var width:=PackedVector2Array()
	var beat:=-1
	var axis:=Vector2.ZERO
	for i in range(frames.size()-1,-1,-1):
		var pose:Dictionary=frames[i]
		if time-pose.time>.14:break
		if not pose.hands&(1<<index):
			if not edge.is_empty():break
			continue
		if beat>=0 and beat!=pose.beat:break
		beat=pose.beat
		var chain:Array=pose.points[index]
		var tip:=Vector2(chain[-1][0],chain[-1][1])-cam
		var base:=Vector2(chain[1][0],chain[1][1])-cam
		edge.append(tip)
		axis=tip.direction_to(base)
		width.append((base-tip)*.67)
	if edge.size()<2:return
	var alpha:=clampf(edge.size()/4.,.12,1.)
	edge=_curve(edge)
	width=_curve(width)
	_band(c,edge,width,hue)
	var wake:=PackedVector2Array()
	for i in edge.size():wake.append(edge[i]+width[i]*.34)
	c.draw_polyline(wake,Color(hue,.58*alpha),1.25)
	c.draw_polyline(edge,Color(hue,.51*alpha),3.7)
	c.draw_polyline(edge,Color("fff6d3",alpha),1.22)
	if no==13:
		var fork:=edge.duplicate()
		for i in fork.size():fork[i]+=axis*(5.+sin(9.*i+time*76.)*1.7)
		c.draw_polyline(fork,Color("aafcfe",alpha),1.3)
	if frames.back().beat!=beat:return
	for j in range(1,edge.size(),4):
		var at:=edge[j]-width[j]*absf(sin(j*3.2+time*9.))*.24
		var dir:=edge[j].direction_to(edge[j-1])
		c.draw_line(at-dir*(2.+j*.21),at,Color(hue,.66*alpha),1.2)
		c.draw_rect(Rect2(at.round(),Vector2(1.2,1.2)),Color("fffadd",alpha))


static func _ice(c:CanvasItem,frame:Dictionary,cam:Vector2)->void:
	if frame.beat<0:return
	var line:=PackedVector2Array()
	for point:Array in frame.points[0]:line.append(Vector2(point[0],point[1])-cam)
	var axis:=line[0].direction_to(line[-1]).orthogonal()
	for i in 4:
		var p:=line[i]
		var q:=line[i+1]
		var half:=axis*(4.-i)
		c.draw_colored_polygon(PackedVector2Array([p-half,q,p+half]),Color("c4faff"))
		c.draw_colored_polygon(PackedVector2Array([p+half,q,q+half*.66]),Color("7999ff"))
	c.draw_polyline(line,Color("e7edff"),1.6)
	c.draw_line(line[-1]+axis*3.,line[-1]-axis*3.,Color.WHITE,1.)


static func draw(b,c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	if not m.has("combo") or m.state!="strike" or not b.has_meta("combo_skin"):return
	var frames:Array=b.get_meta("combo_skin")
	if frames.is_empty():return
	if b.no==8:_ice(c,frames.back(),cam)
	for j in Edges[b.no].size():
		var hue:=Color("ff8652") if j==0 else Color("ffda74")
		if b.no==8:hue=Color("8dafff")
		if b.no==13:hue=Color("41e8ff") if j==0 else Color("ff6f70")
		if m.brace:hue=Color("94ffdc")
		_cut(c,frames,j,cam,hue,m.combo.clock,b.no)
