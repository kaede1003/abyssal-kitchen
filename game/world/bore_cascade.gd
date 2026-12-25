extends RefCounted
## A narrow, breakable seam pinned to the ceiling. The passage of the
## drill is the trigger: a short run cannot hit an unreachable column.
const RED := Color("ff8454")
const Voice=preload("res://game/world/warden_sound.gd")
const GOLD := Color("fff1af")
const SAFE := Color("7bfbd4")


static func book(f, m: Dictionary) -> void:
	m.erase("seam")
	# The field drill alternates laser / dive. The first pass through a
	# new tunnel always shows the unmodified drill route.
	var field := m.has("field_boss")
	if (m.round%4!=3 if field else (not m.has("gate_pool") or m.round%2!=0)):return
	var d=f.dive
	var start:=Vector2(m.anchor_x,m.anchor_y)
	var mark:Vector2=d.actor
	var axis:=start.direction_to(m.target)
	if (mark-start).dot(axis)<18. or (m.target-mark).dot(axis)<4.:return
	var roof:Vector2=f._trace(mark,Vector2.UP,136.)
	var cell:Vector2i=d.tile_at(roof+Vector2.UP*2.)
	if not d.cave.solid(cell.x,cell.y):return
	var head:=Vector2(cell.x*20.+10.,(cell.y+1)*20.+2.)
	if not f._visible(mark,head):return
	var foot:Vector2=f._trace(head,Vector2.DOWN,117.)
	if foot.y-head.y<32.:return
	m.seam={"x":cell.x,"y":cell.y,"u":head.x,"top":head.y,"bottom":foot.y-1.,"age":-1.,
		"along":(mark-start).dot(axis)}


static func update(f,m:Dictionary,dt:float) -> void:
	if not m.has("seam") or m.pattern!="bore" or m.state not in ["charge","strike"]:return
	var d=f.dive
	var link:Dictionary=m.seam
	var a:=Vector2(link.u,link.top)
	if link.age<0.:
		if not d.cave.solid(link.x,link.y):
			m.erase("seam")
			if m.state=="charge":
				m.opening=maxf(m.get("opening",0.),m.timer+1.33)
				m.opening_span=m.opening
				d.view.burst(a,SAFE,8,45.)
				d.hud.float_text(a,"破绽",SAFE)
			return
		if m.state!="strike" or m.p.distance_to(Vector2(m.anchor_x,m.anchor_y))<link.along:return
		link.age=0.
		Voice.play(14,"slash",a,d.actor,-1.)
		d.view.burst(a,GOLD,6,55.)
	var span:float=link.bottom-link.top
	if link.age>=.22:return
	var before:=a+Vector2.DOWN*span*clampf(link.age/.22,0.,1.)
	link.age+=dt
	var tip:Vector2=f._trace(a,Vector2.DOWN,span*clampf(link.age/.22,0.,1.))
	if tip.y<before.y:
		m.erase("seam")
		return
	var near:=before if before==tip else Geometry2D.get_closest_point_to_segment(d.actor,before,tip)
	if not m.bore_hit and not m.brace and d.actor.distance_to(near)<10. and f._visible(near,d.actor):
		m.bore_hit=true
		d.hurt(roundf(24.*f._difficulty*m.damage_scale),tip,"断层地刺")
	if link.age>=.22 or tip.y+.5<a.y+span*clampf(link.age/.22,0.,1.):
		d.view.burst(tip,RED,8,56.)
		m.erase("seam")


static func paint(c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	if not m.has("seam") or m.state not in ["charge","strike"]:return
	const Stage=preload("res://game/world/warden_stage.gd")
	var link:Dictionary=m.seam
	var head:=Vector2(link.u,link.top)-cam
	var end:=Vector2(link.u,link.bottom)-cam
	var hue:=SAFE if m.brace else RED
	if link.age<0. or m.state!="strike":return
	var u:=clampf(link.age/.22,0.,1.)
	var shift:=head.lerp(end,u)
	var frame:=posmod(int(link.x)+int(link.y),3)
	Stage.halo(c,shift,15.,hue,.58*(1.-u*.35))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%(frame),shift-Vector2(0,6),Vector2.ONE*(16.+10.*u),t*2.,Color(hue.lerp(Color("45312d"),.5),.42*(1.-u*.5)))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%frame,shift,Vector2(18.,18.),t*9.+u*5.,Color.WHITE.lerp(hue,.28))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",shift,Vector2.ONE*(13.+5.*sin(t*18.)),t*4.,Color(GOLD,.65))
