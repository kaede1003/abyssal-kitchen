extends RefCounted
## Our restricted Bézier motion3 clips drive both axial movement and distal
## swing. Movement uses distance, the strike uses its telegraphed release,
## and respiration uses simulation time. No clip clock is tied to rendering.
const DIR := "res://game/art/keeper_motion/"
const CHANNELS := {"ParamSway":"sway","ParamRise":"rise","ParamTilt":"tilt",
	"ParamSquash":"squash","ParamSwing":"swing","ParamBreath":"breath"}
const STEP := ["","leap","stomp","coil","stomp","coil","coil","wing","gallop",
	"coil","wing","prowl","coil","wing","coil","stomp","coil"]
const CAST := ["","thrust","recoil","thrust","heave","thrust","heave","recoil","thrust",
	"heave","recoil","thrust","heave","thrust","thrust","heave","recoil"]
const HEIGHT := [0.,2.7,2.1,3.8,3.3,2.5,1.3,4.6,3.2,2.3,4.7,2.4,1.7,4.1,1.,3.6,1.7]
static var _clips := {}


static func clip(key:String) -> Dictionary:
	if _clips.has(key):return _clips[key]
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+key+".motion3.json"))
	# All bundled curves have eight equal-duration, restricted cubic
	# segments. Time controls at thirds allow direct evaluation of y(u).
	assert(data.Version==3 and data.Meta.AreBeziersRestricted)
	var out:Dictionary={}
	for curve in data.Curves:
		var points:=PackedFloat32Array()
		var flat:Array=curve.Segments
		for i in range(2,flat.size(),7):
			assert(flat[i]==1 and is_equal_approx(float(flat[i+5]),(points.size()+4)/32.))
			points.append_array(PackedFloat32Array([flat[i-1],flat[i+2],flat[i+4],flat[i+6]]))
		out[CHANNELS[curve.Id]]=points
	_clips[key]=out
	return out


static func value(points:PackedFloat32Array,t:float) -> float:
	var pos:=clampf(t,0.,1.)*8.
	var index:=mini(7,floori(pos))
	var u:=pos-index
	var i:=index*4
	return bezier_interpolate(points[i],points[i+1],points[i+2],points[i+3],u)


static func sample(no:int,g:Dictionary,t:float) -> Dictionary:
	var rest:=clip("rest")
	var stride:=clip(STEP[no])
	var cast:=clip(CAST[no])
	var cycle:=fposmod(t*(.41+no%5*.055)+no*.143,1.)
	var walk:=smoothstep(2.,72.,g.speed)
	var strike:bool=g.action=="strike"
	var attacking:bool=strike or g.action=="windup"
	var u:float=(.625+.375*g.progress if strike else g.progress*.625)
	var out:Dictionary={}
	for key in rest:
		var v:=value(rest[key],cycle)
		if key!="breath":
			v=lerpf(v*.26,value(stride[key],g.phase/TAU),walk)
			if attacking:v=v*(1.-sin(PI*u)) + value(cast[key],u)
		out[key]=v
	out.sway*=3.9 if attacking else 1.65
	out.rise*=HEIGHT[no]*(1.52 if attacking else 1.)
	out.tilt*=.119 if attacking else .046
	out.squash*=.083 if attacking else .043
	return out
