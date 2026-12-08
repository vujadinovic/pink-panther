shader_type canvas_item;
// The cartoon iris (UiTransition): everything outside a circle is INK, with a pink rim.
// progress 0 = fully open (nothing drawn), 1 = fully closed.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform vec2 screen_size = vec2(1920.0, 1080.0);
uniform vec4 ink_color : source_color = vec4(0.165, 0.082, 0.188, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.239, 0.588, 1.0);
uniform float rim_px = 14.0;

void fragment() {
	vec2 p = UV * screen_size;
	vec2 c = center * screen_size;
	float max_r = length(max(c, screen_size - c)) + rim_px;
	float r = max_r * (1.0 - progress);
	float d = distance(p, c);
	float aa = 1.5;
	float outside = smoothstep(r - aa, r + aa, d);
	float rim = smoothstep(r - rim_px - aa, r - rim_px + aa, d) * (1.0 - outside);
	vec4 col = mix(vec4(rim_color.rgb, rim), ink_color, outside);
	col.a = max(outside, rim) * (progress > 0.0 ? 1.0 : 0.0);
	COLOR = col;
}
