shader_type canvas_item;
render_mode unshaded;
#include "res://game/art/sky_cycle.gdshaderinc"

// Resolution-adaptive sharp-bilinear pixel-art filter.
// Keeps texel interiors 100% crisp at any display resolution (720p..4K+)
// while anti-aliasing only the single physical pixel straddling a texel edge,
// eliminating both bilinear Vaseline blur and non-integer nearest-neighbor warp.
varying vec4 pigment;
// Only the travelling guardian pass supplies this small, cell-aligned
// visibility mask. Foreground rock hides the far side of a moving limb.
uniform bool cave_masked = false;
uniform sampler2D cave_cells : filter_nearest, repeat_disable;
uniform vec4 cave_mapping;
// The dining room mixes small articulated figures, the fixed hull and
// soft lights in one CanvasItem. Resolve the painted figures only.
uniform ivec2 guest_atlas = ivec2(0);
uniform ivec2 chef_atlas = ivec2(0);
varying vec2 cave_uv;

void vertex() {
	pigment = COLOR;
	vec2 canvas = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	cave_uv = canvas * cave_mapping.xy + cave_mapping.zw;
}

void fragment() {
	// All fragments in a quad must participate, including alpha-cut edges.
	vec2 dx = dFdx(UV) * 0.28;
	vec2 dy = dFdy(UV) * 0.28;
	// Untextured primitives (draw_rect/draw_line/draw_circle) bind a 1x1 white texture.
	if (TEXTURE_PIXEL_SIZE.x > 0.5 && TEXTURE_PIXEL_SIZE.y > 0.5) {
		COLOR = pigment;
	} else {
		vec2 texel = UV / TEXTURE_PIXEL_SIZE;
		vec2 fw = fwidth(texel);
		bool planetary = sky_rect.w > 0. && all(equal(textureSize(TEXTURE,0),ivec2(1672,941)));
		vec2 sky_uv = vec2(0.);
		int weather = int(sky_rect.w)-1;
		if (planetary) {
			sky_uv = (texel - sky_rect.xy) / vec2(832., sky_rect.z);
			if (sky_uv.y < 1.) texel += sky_pixel(sky_uv,weather);
		}
		vec2 width = clamp(fw, vec2(0.001), vec2(1.0));
		vec2 d = fract(texel) - 0.5;
		vec2 uv = (floor(texel) + 0.5 + sign(d) * max((abs(d) - 0.5) / width + 0.5, vec2(0.0))) * TEXTURE_PIXEL_SIZE;
		vec4 col = texture(TEXTURE, uv);
		// Only lightly supersample when strongly minified (e.g. 128x112 sprites at 720p)
		// so 1px ink outlines do not drop out; completely inactive at 1440p/4K magnification.
		float minify = smoothstep(1.18, 2.0, max(fw.x, fw.y));
		if (minify > 0.001 && TEXTURE_PIXEL_SIZE.x < 0.08 && col.a > 0.01) {
			vec4 c0 = textureLod(TEXTURE, uv - dx - dy, 0.0);
			vec4 c1 = textureLod(TEXTURE, uv + dx - dy, 0.0);
			vec4 c2 = textureLod(TEXTURE, uv - dx + dy, 0.0);
			vec4 c3 = textureLod(TEXTURE, uv + dx + dy, 0.0);
			float wsum = c0.a + c1.a + c2.a + c3.a;
			if (wsum > 0.02) {
				vec3 avg = (c0.rgb * c0.a + c1.rgb * c1.a + c2.rgb * c2.a + c3.rgb * c3.a) / wsum;
				col.rgb = mix(col.rgb, avg, minify * 0.55);
				col.a = mix(col.a, wsum * 0.25, minify * 0.45);
			}
		}
		if (guest_atlas.x > 0 && col.a > 0.05) {
			ivec2 sheet = textureSize(TEXTURE, 0);
			if (sheet == guest_atlas || sheet == chef_atlas) {
				// Restore local ink contrast without pushing transparent texels
				// into the silhouette. This stays on the original level of detail.
				vec2 px = TEXTURE_PIXEL_SIZE;
				vec4 blur = textureLod(TEXTURE, uv + vec2(px.x,0.0), 0.0)
					+ textureLod(TEXTURE, uv - vec2(px.x,0.0), 0.0)
					+ textureLod(TEXTURE, uv + vec2(0.0,px.y), 0.0)
					+ textureLod(TEXTURE, uv - vec2(0.0,px.y), 0.0);
				float strength = mix(0.18,0.52,smoothstep(0.45,1.35,max(fw.x,fw.y)));
				col.rgb = clamp(col.rgb + (col.rgb - blur.rgb * .25)
					* (strength * smoothstep(2.5,4.0,blur.a)), vec3(0.0), vec3(1.0));
			}
		}
		if (planetary && sky_uv.y<1.) col.rgb=sky_light(col.rgb,sky_uv,weather);
		COLOR = col * pigment;
	}
	if (cave_masked) {
		COLOR.a *= texture(cave_cells,cave_uv).r;
	}
}
