shader_type canvas_item;
render_mode unshaded;

// The original part atlas supplies the contour. Keep the damage front
// fixed to those texels even when the wing folds or the camera pans.
uniform float wear : hint_range(0, 1) = 0.0;
uniform vec4 rim : source_color = vec4(1.0);
uniform float flash : hint_range(0, 1) = 0.0;
varying vec4 dye;

float fleck(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void vertex() {
	dye = COLOR;
}

void fragment() {
	vec2 texel = UV / TEXTURE_PIXEL_SIZE;
	vec2 w = clamp(fwidth(texel),vec2(.001),vec2(1.0));
	vec2 d = fract(texel)-.5;
	vec2 crisp = (floor(texel)+.5+sign(d)*max((abs(d)-.5)/w+.5,vec2(0.)))*TEXTURE_PIXEL_SIZE;
	vec4 sprite = texture(TEXTURE,crisp);
	if (TEXTURE_PIXEL_SIZE.x > .5 && TEXTURE_PIXEL_SIZE.y > .5) {
		COLOR = dye;
	} else {
		vec4 flesh = sprite * dye;
		float mask = .65*fleck(floor(texel/8.0))+.35*fleck(floor(texel/3.0));
		float delta = mask-wear;
		float edge = (1.-smoothstep(.0,.105,delta))*smoothstep(.01,.18,wear);
		flesh.rgb = mix(flesh.rgb,rim.rgb,edge*.86);
		flesh.rgb = mix(flesh.rgb,vec3(1.,.94,.77),flash);
		flesh.a *= smoothstep(-.015,.01,delta);
		COLOR = flesh;
	}
}
