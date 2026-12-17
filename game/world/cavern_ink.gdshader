shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ridge: source_color, filter_nearest, repeat_disable;
uniform vec2 drift;
varying vec4 grade;
void vertex(){
	grade=COLOR;
}
void fragment(){
	vec2 step_uv=TEXTURE_PIXEL_SIZE;
	vec2 sample_point=floor((UV/step_uv)/1.5)*1.5+.75;
	vec2 p=sample_point*step_uv;
	vec3 detail=texture(TEXTURE,p).rgb;
	vec3 far=texture(ridge,UV+drift).rgb;
	// Restrict secondary shapes to their lit planes and lower the contrast
	// of the smaller foliage. Preserve clean, dry pixel-art edges.
	float l=dot(detail,vec3(.26,.62,.12));
	float plane=floor(14.*l+.5)/14.;
	float haze=smoothstep(.045,.3,l);
	vec3 tint=detail*.54+.46*vec3(plane);
	vec3 lit=far*(.24+.49*haze)+tint*(.66-.36*haze);
	vec3 c=vec3(.019,.018,.044)+lit*grade.rgb*.94;
	COLOR=vec4(c,grade.a);
}
