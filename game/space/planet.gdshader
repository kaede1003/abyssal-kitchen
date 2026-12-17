shader_type canvas_item;
render_mode unshaded;

// A seeded rotating sphere, sampled on a fixed pixel grid with terraced
// color ramps. No geometry, normal maps or filtered surface images.
uniform int kind = 0;
uniform int variant = 0;
uniform float world_seed = 0.0;
uniform float tick = 0.0;
uniform float pixel_radius = 50.0;
uniform vec2 sun_dir = vec2(-0.7,-0.7);
uniform bool ring = false;

float weight(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(.1031,.1189,.0973) + world_seed*.0017);
	v += dot(v, v.yzx + 30.17);
	return fract((v.x+v.y)*v.z);
}
float cloud(vec2 p) {
	vec2 a = floor(p);
	vec2 b = fract(p);
	vec2 s = b*b*(3.-2.*b);
	return mix(mix(weight(a),weight(a+vec2(1.,0.)),s.x),
		mix(weight(a+vec2(0.,1.)),weight(a+1.),s.x),s.y);
}
float landmass(vec2 p) {
	return .53*cloud(p)+.25*cloud(p*2.13)+.14*cloud(p*4.17)+.08*cloud(p*8.15);
}
vec3 rock(float h, vec2 p) {
	if (kind==0) {
		if (h<.31) return vec3(.44,.16,.25);
		if (h<.36) return vec3(.62,.22,.24);
		if (h<.42) return vec3(.85,.32,.19);
		if (h<.56) return vec3(1.,.54,.25);
		if (h<.67) return vec3(1.,.73,.37);
		return vec3(1.,.88,.64);
	}
	if (kind==1) {
		if (h<.35) return vec3(.07,.23,.44);
		if (h<.45) return vec3(.10,.41,.58);
		if (h<.48) return vec3(.26,.74,.74);
		if (h<.52) return vec3(.74,.81,.40);
		if (h<.61) return vec3(.34,.72,.45);
		return vec3(.10,.49,.34);
	}
	if (kind==2) {
		if (h<.30) return vec3(.15,.12,.46);
		if (h<.39) return vec3(.31,.26,.65);
		if (h<.53) return vec3(.46,.44,.84);
		if (h<.63) return vec3(.44,.74,.93);
		if (h<.69) return vec3(.59,.92,.99);
		return vec3(.89,1.,1.);
	}
	if (kind==3) {
		float layer=floor(h*7.)/7.;
		return mix(vec3(.23,.17,.23),vec3(.92,.86,.80),layer);
	}
	return vec3(1.);
}
void fragment() {
	vec2 p=(UV-.5)*4.0;
	p=(floor(p*pixel_radius)+.5)/pixel_radius;
	float d=length(p);
	vec3 edge = kind==2 ? vec3(.45,.77,1.) : (kind==1 ? vec3(.40,1.,.81) : vec3(1.,.61,.31));
	vec3 col=edge;
	float opacity = 0.;
	if (kind==4) {
		float a=atan(p.y,p.x);
		float flicker=cloud(vec2(a*16.,tick*.72));
		float plume=pow(flicker,4.)*.13;
		float corona=1.0-smoothstep(.913,1.03+plume,d);
		col=vec3(1.,.47,.10);
		opacity=clamp(.9*exp(-max(0.,d-1.0)*5.6)+corona,0.,1.);
		if (d<1.0+plume) {
			float light=landmass(p*vec2(8.,12.)+vec2(tick*.19,-tick*.31));
			float heat=floor((light+(1.-d)*.66)*8.)/8.;
			col=mix(vec3(1.,.25,.06),vec3(1.,1.,.79),smoothstep(.05,.82,heat));
			if (d>.95) col=vec3(1.,.91,.46);
			if (d<.92 && light>.72) col=vec3(1.,1.,.97);
			opacity=1.;
		}
	} else {
		float spin=tick*(.052+.03*fract(world_seed*.13))+world_seed;
		float rr=d;
		if (kind==3) {
			rr=d+.18*(landmass(p*3.+world_seed)-.44);
			edge=vec3(.57,.55,.65);
		}
		if (rr<=1.) {
			float z=sqrt(max(0.,1.-d*d));
			float sx=p.x*cos(spin)+z*sin(spin);
			float sz=-p.x*sin(spin)+z*cos(spin);
			vec2 coord=vec2(sx*.96+.46*sz,p.y*.92+.24*sz);
			float h=landmass(coord*4.8+world_seed*.39);
			float vapor=landmass(vec2(sx*2.+sz+tick*.043,p.y*11.+h*2.));
			float lat=abs(p.y+.18*sx);
			if (kind==2) h=0.75*h+0.37*vapor+.22*pow(lat,4.);
			if (kind==0) h=.82*h+.18*cloud(vec2(sz*4.,16.*p.y+h*3.));
			vec3 base=rock(h,p);
			if (variant==1) {
				if (kind==0) base=mix(base,base*vec3(.98,.69,1.50)+vec3(.0,.0,.19),.89);
				if (kind==1) base=base*vec3(.54,.94,1.34);
				if (kind==2) base=mix(base,base.zyx*.87+vec3(.0,.0,.19),.53);
			} else if (variant==2) {
				if (kind==0) base=mix(base,base*vec3(1.,1.22,1.34)+vec3(.09,.08,.08),.88);
				if (kind==1) base=base*vec3(1.55,1.,.8);
				if (kind==2) base=base*vec3(.72,1.28,1.);
			}
			if (kind!=3) {
				float cover=(kind==0 ? .695 : .636);
				if (vapor>cover) base=mix(base,vec3(1.,1.,.96),vapor>cover+.086 ? .86 : .55);
				if (lat>.82+h*.17) base=mix(base,vec3(1.),.84);
			}
			vec3 light=normalize(vec3(sun_dir,.48));
			float facing=dot(vec3(p,z),light);
			float t=floor(8.*smoothstep(-.17,.88,facing))/8.;
			col=mix(vec3(.038,.057,.12)+base*.14,base*1.14,t);
			if (kind==1 && h>.48 && h<.54 && facing<-.1 && weight(floor(p*177.))>.89)
				col=vec3(1.,.75,.29);
			float atmosphere=smoothstep(.80,1.,rr);
			col+=edge*atmosphere*(.25+.30*t);
			if (rr>.98 && facing>.0) col=mix(col,vec3(.94,1.,1.),.7);
			opacity=1.;
		} else if (kind!=3) {
			opacity=exp((1.-d)*10.)*.46;
		}
		if (ring) {
			vec2 v=mat2(vec2(.947,.32),vec2(-.32,.947))*p;
			float rad=length(v*vec2(1.,4.6));
			if (rad>1.18 && rad<1.76 && (v.y>0. || rr>1.)) {
				float strength=weight(vec2(floor(rad*66.),0.));
				if (rad<1.50 || (rad>1.54 && rad<1.67) || rad>1.73) {
					col=mix(edge,vec3(1.,.90,.76),.67)*(v.x<.12 ? .98 : .81);
					opacity=.4+.56*strength;
				}
			}
		}
	}
	COLOR=vec4(col,opacity);
}
