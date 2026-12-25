shader_type canvas_item;
// Rounds the corners of a small scene. `box` is its place on the screen in pixels.
uniform vec4 box;
uniform float radius = 30.0;

void fragment() {
	vec2 d = abs(FRAGCOORD.xy - box.xy - box.zw * 0.5) - box.zw * 0.5 + radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.5, length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - radius);
}
