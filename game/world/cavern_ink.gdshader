shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ridge: source_color, filter_linear, repeat_disable;
uniform vec2 drift;
varying vec4 grade;
void vertex(){
	grade=COLOR;
}
void fragment(){
	// Sample the native 836x470 painted biome plate smoothly without 1.5x downsampling,
	// giving atmospheric depth separation behind crisp foreground strata and actors.
	vec3 detail = texture(TEXTURE, UV).rgb;
	vec3 far = texture(ridge, UV + drift).rgb;
	// Gentle atmospheric depth separation: keep painted stonework and foliage
	// legible without overpowering foreground rocks or creating blocky stair-steps.
	float l = dot(detail, vec3(.26, .62, .12));
	float haze = smoothstep(.05, .38, l);
	vec3 softened = mix(vec3(l), detail, .80);
	vec3 lit = far * (.16 + .24 * haze) + softened * (.74 - .20 * haze);
	vec3 c = vec3(.018, .017, .042) + lit * grade.rgb * .94;
	COLOR = vec4(c, grade.a);
}

