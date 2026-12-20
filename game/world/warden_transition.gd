extends RefCounted
## Store only a few clip addresses in simulation state. A save in a
## transition can be replayed without a viewport, texture or cached rig.
const REST:={"style":"rest","level":0,"tick":0.}


static func advance(m:Dictionary,s:Dictionary,dt:float)->void:
	if dt<=0. or not s.has("gait"):return
	var g:Dictionary=s.gait
	if s.has("carapace") and not s.has("take"):
		g.erase("join")
		g.erase("clip")
		return
	var current:Dictionary=s.get("take",REST)
	var last:Dictionary=g.get("clip",current)
	if last.style!=current.style:
		var span:=.14
		if current.style=="shatter":span=minf(.122,m.crush.hit*.42)
		elif current.style=="bound" or last.style=="bound":span=.094
		elif current.style=="rest":span=.17
		elif current.style=="fold" or last.style=="fold":span=.083
		# If the pilot interrupts a step or a swing, retain the dominant
		# exposure. A short idle gap must not insert a rest-frame flash.
		if g.has("join") and g.join.time<g.join.span*.5:last=g.join.source
		g.join={"source":last,"target":current.style,"time":0.,"span":span}
	g.clip=current
	if g.has("join"):
		g.join.time+=dt
		if g.join.time>=g.join.span:g.erase("join")


static func weight(s:Dictionary)->float:
	if not s.has("gait") or not s.gait.has("join"):return 1.
	var cross:Dictionary=s.gait.join
	if cross.target!=s.get("take",REST).style:return 1.
	var u:float=cross.time/cross.span
	# Synthetic contact samples, a replay seek or a long physics step can
	# jump straight past the blend. A hit must have its unblended pose.
	if s.has("crush"):u=maxf(u,s.crush.clock/cross.span)
	if s.has("combo") and s.combo.clock>=-.38:return 1.
	if s.has("beat") and s.beat.age>=-.17:return 1.
	return smoothstep(0.,1.,u)


## Interpolate the orientation around each bone's own hinge. Interpolating
## offsets at the image origin would pull long arms out of their sockets.
static func mix_pose(r,from:Array[Transform2D],to:Array[Transform2D],u:float)->void:
	var start:=from.duplicate()
	var end:=to.duplicate()
	for i in to.size():
		var joint:Vector2=r.pivot[i]
		var a:Transform2D=start[i]
		var b:Transform2D=end[i]
		var at:Vector2=(a*joint).lerp(b*joint,u)
		var parent:int=r.parent[i]
		if parent>=0:
			var socket:Vector2=to[parent]*joint
			at=socket+((a*joint)-(start[parent]*joint)).lerp((b*joint)-(end[parent]*joint),u)
		var pose:=a.interpolate_with(b,u)
		to[i]=pose.translated(at-pose*joint)
