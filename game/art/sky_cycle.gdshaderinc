// Parameters are local to each CanvasItem material. Only the two climate
// atlases enter this pass. Every sprite, sky effect and UI uses normal ink.
uniform vec4 sky_rect = vec4(0.); // origin, ground in texels, climate + 1
uniform vec4 sky_sun = vec4(0.);  // sidereal fraction, night, dawn, sunset
uniform vec4 sky_air = vec4(0.);  // seconds, storm strength, cloud drift, flash

vec2 sky_pixel(vec2 p, int id) {
	float t = sky_air.x;
	float gust = sky_air.y;
	vec2 d = vec2(0.);
	// Only displace material that can flow. No rock silhouette, deck or
	// user interface belongs to the water / aurora / cloud motion field.
	if (id == 1) {
		float bank = smoothstep(.52,.95,p.x) * (1.-smoothstep(.20,.83,p.y));
		d.x = bank * (2.+6.*gust)*sin(14.*p.y + 3.*p.x + 1.4*t);
		d.y = bank * (1.+4.*gust)*sin(9.*p.x - 8.*p.y + 1.1*t);
	} else if (id == 3) {
		float sheet = (1.-smoothstep(.20,.42,p.y)) * (1.-smoothstep(.57,.78,p.x));
		d.x = 5.*sheet*sin(10.*p.x + 2.*p.y + t*.67);
		d.y = 5.*sheet*sin(12.*p.x - t*.82);
	} else if (id == 4) {
		float crest = (1.-smoothstep(.27,.47,p.x)) * (1.-smoothstep(.70,.86,p.y));
		float surf = smoothstep(.71,.82,p.y);
		d.y = (5.+5.*gust)*crest*sin(9.*p.x+t*1.6) + surf*(1.+gust)*sin(26.*p.x+21.*p.y-t*4.);
		d.x = crest*6.*cos(t*1.29+8.*p.y)+surf*4.*sin(p.y*36.+t*3.);
	} else if (id == 5) {
		vec2 v = (p - vec2(.545,.13))*vec2(1.,.6);
		float eye = 1.-smoothstep(.07,.25,length(v));
		d = vec2(-v.y,v.x) * eye * (20.+19.*gust) * sin(t*1.13 + 35.*length(v));
	} else if (id == 7) {
		float plume = (1.-smoothstep(.07,.17,abs(p.x-.233))) * (1.-smoothstep(.16,.46,p.y));
		d.x = plume*5.*sin(p.y*12.+t*1.4);
		d.y = plume*4.*sin(p.x*16.-t*2.);
	}
	return d * smoothstep(.0,.04,min(p.y,1.-p.y));
}

vec3 sky_light(vec3 rgb, vec2 p, int id) {
	float t=sky_air.x, force=sky_air.y;
	float night=sky_sun.y;
	float light=1.-night;
	float sun=max(sky_sun.z,sky_sun.w);
	float storm=smoothstep(.21,.96,force);
	float top=1.-smoothstep(.28,.96,p.y);
	// The plateau painting contains three white meteor tracks. Rebuild
	// only those thin streaks as cobalt air; the live meteors pass in
	// front of this area on a sidereal clock.
	if (id==0 && p.x>.18 && p.x<.51 && p.y<.29) {
		vec2 pixel=p*vec2(832.,387.);
		float track=pixel.y + pixel.x*.46;
		float path=min(abs(track-145.), min(abs(track-167.),abs(track-224.)));
		float trail=1.-smoothstep(7.,18.,path);
		trail*=smoothstep(.19,.22,p.x)*(1.-smoothstep(.45,.50,p.x));
		trail*=1.-smoothstep(.26,.29,p.y);
		trail*=smoothstep(.15,.30,p.x-.31*p.y+.11);
		vec3 air=vec3(.012,.34,.957) + vec3(.155,.132,.032)*smoothstep(.0,.32,p.y);
		rgb=mix(rgb,air,trail);
	}
	float luma=dot(rgb,vec3(.28,.54,.18));
	// The cool colour ramp preserves the warm rock's reflected luminance
	// instead of simply multiplying red by blue and producing black ground.
	vec3 cold=vec3(.035,.063,.15)+vec3(.28,.41,.67)*luma*luma;
	cold += rgb * vec3(.105,.09,.14);
	vec3 day=rgb;
	if(id==3 || id==5 || id==7) {
		day += vec3(.14,.105,.108)*top*(1.-luma);
	}
	vec3 lit = mix(day,cold,night);
	float dusk = (.22+.78*smoothstep(.05,.7,p.y)) * sun;
	lit = mix(lit,mix(vec3(.31,.075,.24),vec3(1.,.58,.31),luma),.39*dusk);
	lit += vec3(.20,.09,.035)*dusk*luma;
	// Gradual passing shadow moves across the far side of the valley.
	float shade=sin(p.x*8.+p.y*3.8+sky_air.z*.021);
	lit *= 1.-(.037+.067*force)*(.5+.5*shade)*light;
	lit *= mix(vec3(1.), vec3(.54,.66,.82),storm*(.37+.63*top));
	if (id==0) {
		// The ringed giant catches the sun; a thin moving glint travels
		// around the inner bands and disappears under the cloud front.
		float line=p.y + .405*p.x;
		float bands=smoothstep(.4,.78,rgb.r)*smoothstep(.48,.55,p.x)*(1.-smoothstep(.055,.115,abs(line-.58)));
		lit += bands*(1.-storm)*vec3(.22,.19,.13)*(.42+.39*cos(p.x*26.-t*1.6));
	} else if (id==1) {
		float disk=1.-smoothstep(.10,.119,length((p-vec2(.241,.305))*vec2(1.,.46)));
		lit += disk*light*vec3(.27,.139,.044)*(.94-storm*.71);
	} else if (id==2) {
		float vapor=smoothstep(.34,.80,rgb.b)*smoothstep(.4,.78,rgb.g)*smoothstep(.29,.66,p.y);
		lit += vec3(.12,.24,.22)*vapor*(.4+.3*sin(p.y*76.-t*9.+p.x*19.));
	} else if (id==3) {
		float aurora=top*(1.-smoothstep(.26,.5,p.y))*smoothstep(.43,.91,max(rgb.g,rgb.b));
		lit += aurora*rgb*(.26+.54*night)*(.7+.3*sin(p.x*37.-2.3*t))*(1.-storm*.55);
	} else if (id==4) {
		lit += vec3(.09,.21,.24)*smoothstep(.63,.97,luma)*(.56+.43*sin(p.x*57.+p.y*25.+3.*t));
	} else if (id==5) {
		float discharge=sky_air.w;
		float arcs=top*smoothstep(.53,.89,luma);
		lit *= 1.-arcs*.6*(1.-discharge);
		lit += vec3(.44,.53,.95)*(discharge*(arcs+.21*top)+.068*top*(.5+.5*sin(t*3.)));
	} else if (id==6) {
		float lamp=smoothstep(.21,.52,rgb.r-rgb.g)*rgb.b;
		lit += vec3(.61,.16,.69)*lamp*(.56+.41*sin(t*3.5+38.*p.x));
	} else if (id==7) {
		float heat=smoothstep(.4,.82,rgb.r-rgb.b)*rgb.r;
		lit += vec3(.64,.136,.035)*heat*(.75*night+.12+.105*cos(t*2.8+34.*p.y));
	}
	return lit;
}
