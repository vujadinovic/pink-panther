shader_type canvas_item;
// Full-screen game-feel effects (ScreenFx, scripts/world/screen_fx.gd): blur, wobble, chromatic aberration, speed
// lines, a color tint, an edge vignette and a flash. Every effect is off at 0. GL Compatibility: plain texture()
// taps only (no mipmaps of the screen texture).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
// 0..1: blur radius up to `blur_radius_px`.
uniform float blur = 0.0;
uniform float blur_radius_px = 14.0;
// 0..1: the picture waves like wet paint.
uniform float wobble = 0.0;
// Chromatic aberration at the screen edge (px).
uniform float aberration = 0.0;
// 0..1: radial speed lines at the screen edge.
uniform float speed_lines = 0.0;
uniform vec4 speed_line_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 0.45, 0.75, 1.0);
uniform float tint = 0.0;
uniform vec4 vignette_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float vignette = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash = 0.0;
uniform float time_s = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

vec3 sample_blur(vec2 uv, vec2 px) {
	vec3 sum = texture(screen_tex, uv).rgb;
	float r = blur * blur_radius_px;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec2 d = vec2(cos(a), sin(a)) * px;
		sum += texture(screen_tex, uv + d * r * 0.5).rgb;
		sum += texture(screen_tex, uv + vec2(d.x * 0.92 - d.y * 0.38, d.x * 0.38 + d.y * 0.92) * r).rgb;
	}
	return sum / 17.0;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float aspect = px.y / px.x;
	if (wobble > 0.001) {
		uv += vec2(sin(uv.y * 23.0 + time_s * 9.0), cos(uv.x * 17.0 + time_s * 7.0)) * 0.007 * wobble;
	}
	vec3 col;
	if (blur > 0.001) {
		col = sample_blur(uv, px);
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	if (aberration > 0.01) {
		vec2 shift = c * 2.0 * aberration * px;
		col.r = mix(col.r, texture(screen_tex, uv + shift).r, 0.85);
		col.b = mix(col.b, texture(screen_tex, uv - shift).b, 0.85);
	}
	vec2 round_c = vec2(c.x * aspect, c.y);
	float dist = length(round_c) / length(vec2(0.5 * aspect, 0.5));
	if (speed_lines > 0.001) {
		float angle = atan(c.y, c.x);
		float ray = floor((angle + 3.14159) / 6.28318 * 120.0);
		float frame = floor(time_s * 14.0);
		float on = step(0.62, hash(ray * 7.13 + frame * 3.71));
		float reach = mix(0.55, 0.8, hash(ray * 1.37 + frame));
		float line = on * smoothstep(reach, reach + 0.2, dist);
		col = mix(col, speed_line_color.rgb, line * speed_lines * 0.45);
	}
	col = mix(col, col * tint_color.rgb * 1.25 + tint_color.rgb * 0.08, clamp(tint, 0.0, 1.0));
	float edge = smoothstep(0.45, 1.0, dist);
	col = mix(col, vignette_color.rgb, clamp(edge * vignette, 0.0, 1.0));
	col = mix(col, flash_color.rgb, clamp(flash, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
