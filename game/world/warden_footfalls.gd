extends RefCounted
## Called once from the physics step. A pin holds the offset of a real
## footprint from the neutral stance. During support its world coordinate
## stays fixed even when velocity changes, the actor brakes or backs up.
## Values are ordinary arrays so a save never needs a live Skeleton/RID.
const Stride=preload("res://game/world/warden_stride.gd")


static func _clear(g:Dictionary)->void:
	g.erase("pins")
	g.erase("release")
	g.erase("stop_time")
	g.erase("release_gap")
	g.erase("foot_travel")


static func _plant(g:Dictionary,no:int,lag:float,delta:float,spacing:float)->void:
	var id:=str(no*100+roundi(lag*100.))
	var u:=Stride.cycle(no,g,lag)
	var span:float=g.stride/g.scale
	var previous:=fposmod(u-delta/span,1.)
	if previous>.9999999:previous=0.
	var support:float=Stride.SUPPORT[no]
	var ideal:=Stride.step_at(no,g,lag)
	var last:Array=g.pins.get(id,[0.,0.,0.])
	var x:float=last[0]+delta+spacing
	if u>support or previous>support:
		# Blend out the first, short stride *in the air*. When walking
		# backwards the departure and landing ends of the curve swap.
		var backwards:=delta<0.
		var a:=clampf((previous-support)/(1.-support),0.,1.)
		var b:=clampf((u-support)/(1.-support),0.,1.)
		var old_x:float=(previous-support*.5-a*a*a*(10.+a*(-15.+6.*a)))*span
		var remain:=0.
		if u>support:
			if previous<=support:remain=1.
			elif backwards:remain=clampf(b/maxf(.001,a),0.,1.)
			else:remain=clampf((1.-b)/maxf(.001,1.-a),0.,1.)
		x=ideal.x+(last[0]+spacing-old_x)*remain*remain
	var blend:=smoothstep(.0,span*.23,g.foot_travel)
	g.pins[id]=[x,ideal.y*blend,ideal.z*blend]


static func _stop(g:Dictionary,dt:float,old_speed:float)->void:
	if not g.has("pins"):return
	if not g.has("release"):
		g.release=g.pins.duplicate(true)
		g.stop_time=0.
		g.release_gap=2.*minf(1.,old_speed/140.)
	g.stop_time+=dt
	if g.stop_time>=.34:
		_clear(g)
		return
	for id in g.pins:
		var from:Array=g.release[id]
		# Lower the feet already in the air first. Then lift the other
		# pair just enough to return under the pelvis without sliding.
		var delay:=.0 if from[1]>.02 else .155
		var t:=smoothstep(delay,delay+.181,g.stop_time)
		var paired:=0.
		if g.kind=="pack":
			paired=(2.*minf(1.,g.speed/140.)-g.release_gap)*(1. if int(id)<10000 else -1.)
		var lift:=sin(PI*t)*(.18+.21*smoothstep(.3,6.,absf(from[0])))
		var horizontal:=1.-smoothstep(.06,.94,t)
		g.pins[id]=[(from[0]+paired)*horizontal,maxf(from[1]*(1.-t),lift),from[2]*(1.-t)]


static func advance(no:int,g:Dictionary,dx:float,face:float,dt:float,old_speed:float)->void:
	if dt<=0.:return
	var delta:float=dx*face/g.scale
	g.signed_phase=true
	if absf(delta)>.00001:g.direction=signf(delta)
	g.phase=fposmod(g.phase+TAU*dx*face/g.stride,TAU)
	if not g.grounded or g.get("pin_face",face)!=face or absf(dx)>g.stride*.42:_clear(g)
	g.pin_face=face
	if not g.grounded:return
	if absf(delta)<.00001:
		_stop(g,dt,old_speed)
		return
	g.erase("release")
	g.erase("stop_time")
	if not g.has("pins"):
		g.pins={}
		g.foot_travel=0.
	g.foot_travel=minf(g.stride,g.foot_travel+absf(delta))
	if no==3:
		for row in Stride.STILTS:_plant(g,no,row[3],delta,0.)
		return
	for limb in Stride.LEGS[no]:
		var gap:=.0
		if no==11:gap=2.*(minf(1.,g.speed/140.)-minf(1.,old_speed/140.))
		_plant(g,no,limb[11],delta,gap)
	if no==11:
		var spacing:=2.*(minf(1.,g.speed/140.)-minf(1.,old_speed/140.))
		for limb in Stride.LEGS[111]:_plant(g,111,limb[11],delta,-spacing)
