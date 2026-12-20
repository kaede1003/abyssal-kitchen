extends RefCounted
## Local beam geometry. The visibility pass already owns an opaque copy of
## the world. Only pixels currently in sight receive this light, and the
## light never modifies surveyed terrain or the player's effective range.
const LIMIT:=16
const HALF:=5
const BEAM:="""
uniform vec4 survey_lens;
uniform vec4 survey_focus = vec4(0.0);
uniform int survey_rock[11];
uniform int survey_count = 0;
uniform vec4 survey_body[16];

bool blocked_cell(ivec2 at) {
	if (abs(at.x)>5 || abs(at.y)>5) { return true; }
	return (survey_rock[at.y+5] & (1 << (at.x+5))) != 0;
}

// Walk the actual tile boundaries in order. Return negative for a hidden
// fragment, zero in open water/air, positive only inside the first face.
float rock_face(vec2 v, vec2 ray, float dist) {
	vec2 start=mod(survey_lens.xy,20.0);
	ivec2 goal=ivec2(floor((start+v)/20.0));
	ivec2 cell=ivec2(0);
	ivec2 step_cell=ivec2(sign(ray));
	vec2 gap=20.0/max(abs(ray),vec2(0.000001));
	vec2 edge=mix(start,20.0-start,step(vec2(0.0),ray))*gap/20.0;
	for (int j=0;j<11;j++) {
		if (all(equal(cell,goal))) { break; }
		float first=min(edge.x,edge.y);
		float incidence;
		if (abs(edge.x-edge.y)<0.0001) {
			if (blocked_cell(cell+ivec2(step_cell.x,0)) && blocked_cell(cell+ivec2(0,step_cell.y))) {
				return -1.0;
			}
			cell+=step_cell;
			edge+=gap;
			incidence=max(abs(ray.x),abs(ray.y));
		} else if (edge.x<edge.y) {
			cell.x+=step_cell.x;
			edge.x+=gap.x;
			incidence=abs(ray.x);
		} else {
			cell.y+=step_cell.y;
			edge.y+=gap.y;
			incidence=abs(ray.y);
		}
		if (blocked_cell(cell)) {
			if (any(notEqual(cell,goal))) { return -1.0; }
			float thickness=max(0.0,dist-first);
			if (thickness>10.0) { return -1.0; }
			return (0.55+0.45*incidence)*(0.12+0.88*exp(-0.30*thickness));
		}
	}
	return 0.0;
}

// Oriented towards the source, a solid receives a warm edge and a cooler
// far contour. Its shadow widens with distance from the lamp. Negative
// width denotes the rounded volume of a living stem or moving creature.
vec2 object_face(vec2 ray, float dist) {
	float first=1000.0;
	float last=1000.0;
	float opacity=0.0;
	for (int j=0;j<16;j++) {
		if (j>=survey_count) { break; }
		vec4 shape=survey_body[j];
		vec2 half_size=abs(shape.zw);
		float enter;
		float leave;
		float cover=1.0;
		if (shape.z<0.0) {
			vec2 local=shape.xy/half_size;
			vec2 dir=ray/half_size;
			float len=dot(dir,dir);
			float projection=dot(local,dir)/len;
			vec2 radial=local-dir*projection;
			float depth=1.0-dot(radial,radial);
			if (depth<=0.0) { continue; }
			float r=sqrt(depth/len);
			enter=projection-r;
			leave=projection+r;
			cover=0.78*smoothstep(0.0,0.25,depth);
		} else {
			vec2 inv=mix(vec2(-1.0),vec2(1.0),step(vec2(0.0),ray))/max(abs(ray),vec2(0.000001));
			vec2 a=(shape.xy-half_size)*inv;
			vec2 b=(shape.xy+half_size)*inv;
			enter=max(min(a.x,b.x),min(a.y,b.y));
			leave=min(max(a.x,b.x),max(a.y,b.y));
			if (enter>leave) { continue; }
			cover=smoothstep(0.0,1.0,leave-enter);
		}
		if (enter>0.0 && enter<=dist && enter<first) {
			first=enter;
			last=leave;
			opacity=cover;
		}
	}
	if (first>dist) { return vec2(0.0); }
	float depth=(dist-first)/max(0.01,last-first);
	float reflection=1.0-smoothstep(0.0,0.75,depth);
	return vec2(opacity*reflection,opacity*smoothstep(0.25,1.0,depth));
}

vec3 survey(vec3 rgb,vec2 world) {
	vec2 v=world-survey_lens.xy;
	vec2 axis=survey_lens.zw;
	float reach=survey_focus.x;
	float along=dot(axis,v);
	if (reach<=0.0 || along<2.8 || along>=reach) { return rgb; }
	float side=dot(v,vec2(-axis.y,axis.x));
	float slope=side/(2.65+along*0.337);
	float dist=length(v);
	if (abs(slope)>=1.0 || dist>=reach) { return rgb; }
	vec2 ray=v/dist;
	float rock=rock_face(v,ray,dist);
	if (rock<0.0) { return rgb; }
	vec2 body=object_face(ray,dist);
	float pupil=smoothstep(0.77,1.19,length((world-survey_focus.zw)/vec2(8.1,12.7)));
	float u=dist/reach;
	float edge=1.0-smoothstep(0.16,1.0,abs(slope));
	float power=pupil*smoothstep(3.3,6.0,dist)*edge*(1.0-0.48*u)*(1.0-smoothstep(0.57,1.0,u));
	float shadow=body.y;
	float contact=max(rock,body.x);
	float narrow=exp(-13.0*slope*slope);
	float dust=sin(28.0*slope+survey_focus.y*0.63)*sin(15.0*slope-survey_focus.y*0.4);
	float shaft=(0.353+0.162*narrow+0.032*dust)*(1.0-smoothstep(0.0,0.32,contact));
	float luminance=dot(rgb,vec3(0.25,0.59,0.16));
	vec3 amber=mix(vec3(1.0,0.69,0.35),vec3(1.0,0.92,0.68),0.26+0.64*narrow);
	vec3 reflection=(rgb*vec3(1.55,1.27,0.89)+amber*(0.21+0.88*contact))*sqrt(contact);
	vec3 gain=(shaft*amber+reflection)*(1.0-0.66*luminance);
	vec3 out_rgb=rgb*vec3(1.0-power*shadow*0.34,1.0-power*shadow*0.27,1.0-power*shadow*0.16);
	return out_rgb+(1.0-out_rgb)*gain*power*(1.0-shadow);
}
"""
var rows:=PackedInt32Array()
var hulls:=PackedVector4Array()
var count:=0
var _center:=Vector2i.MAX
var _revision:=-1


func _init()->void:
	rows.resize(HALF*2+1)
	hulls.resize(LIMIT)


func _rock(d,origin:Vector2)->void:
	var center:Vector2i=d.tile_at(origin)
	var change:int=d.cave._art.revision
	if center==_center and change==_revision:return
	_center=center
	_revision=change
	for j in rows.size():
		var bits:=0
		for x in rows.size():
			if d.cave.solid(center.x+x-HALF,center.y+j-HALF):bits|=1<<x
		rows[j]=bits


func _add(orb,at:Vector2,extent:Vector2,round_body:bool)->void:
	if count>=LIMIT or extent.x<=0. or extent.y<=0.:return
	var v:Vector2=at-orb.position
	var ahead:float=orb.axis.dot(v)
	var bound:=extent.length()
	if ahead < -bound or ahead>orb.reach()+bound:return
	if absf(v.cross(orb.axis))>3.+ahead*.34+bound*1.07:return
	hulls[count]=Vector4(v.x,v.y,-extent.x if round_body else extent.x,extent.y)
	count+=1


func collect(d,orb)->void:
	_rock(d,orb.position)
	count=0
	for item in d.caches:
		var fruit:bool=item.kind=="fruit"
		_add(orb,d.cache_pos(item),Vector2(4,4) if fruit else Vector2(8,7.5),fruit)
	for m in d.fauna.mobs:
		if m.hp<=0.:continue
		var size:=Vector2(12,10) if m.kind=="mole" else Vector2(9,8)
		if m.kind=="boss":
			if not m.get("field_boss",false) and not d.fauna.boss_active:continue
			if m.has("plates"):
				var worm=d.fauna.free_guard.body if m.get("field_boss",false) else d.fauna.wyrm
				if worm:
					for i in range(1,worm.spine.size(),2):
						if not worm._disabled[i]:_add(orb,worm.spine[i].origin,Vector2(13,10),true)
			size=Vector2(21,18)
		elif m.has("hunt"):size=Vector2(19,16)
		elif m.elite:size*=1.56
		_add(orb,m.p,size,true)
	if count>=LIMIT:return
	if d.life and not d.fauna.boss_active and d.fauna.free_guard.active.is_empty():
		for creature in d.life.actors:
			if creature.awake:_add(orb,creature.p,Vector2(creature.size)*.43,true)
	if not d.flora or count>=LIMIT:return
	for stem in d.flora._within(Rect2(orb.position-Vector2(116,160),Vector2(232,320))):
		if d.flora._standing(d.cave,stem):
			_add(orb,stem.point(.5),Vector2(minf(stem.radius*.54,6.5),stem.height*.5),true)


func project(mat:ShaderMaterial,d,orb)->void:
	if not orb.active:
		mat.set_shader_parameter("survey_focus",Vector4.ZERO)
		return
	collect(d,orb)
	var p:Vector2=orb.position
	mat.set_shader_parameter("survey_lens",Vector4(p.x,p.y,orb.axis.x,orb.axis.y))
	mat.set_shader_parameter("survey_focus",Vector4(orb.reach(),orb.clock,d.actor.x,d.actor.y-2.))
	mat.set_shader_parameter("survey_rock",rows)
	mat.set_shader_parameter("survey_count",count)
	if count:mat.set_shader_parameter("survey_body",hulls)
