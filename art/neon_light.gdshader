shader_type canvas_item;
render_mode unshaded;
// For neon art that sits above the arena, like the logo: on an HDR screen its
// brightest strokes light up, and on any other it looks exactly as drawn.

global uniform float hdr_peak;
// How much of the screen's extra brightness it uses.
uniform float share : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	float hot = smoothstep(0.35, 1.0, dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) * COLOR.a);
	COLOR.rgb *= 1.0 + (max(hdr_peak, 1.0) - 1.0) * share * hot;
}
