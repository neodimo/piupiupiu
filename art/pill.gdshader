shader_type canvas_item;
render_mode unshaded;
// A solid rounded shape with a soft gradient and a lit rim. Reads nothing behind it.
uniform vec2 size = vec2(100.0);
uniform float pad = 60.0;
uniform float radius = 40.0;
uniform vec4 top : source_color = vec4(1.0);
uniform vec4 bot : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(1.0, 1.0, 1.0, 0.5);
uniform float glow = 0.0;
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 b = size * 0.5 - pad;
	float r = min(radius, min(b.x, b.y));
	float d = box(p, b, r);
	float px = max(fwidth(p.x), 1e-4);
	float inside = 1.0 - smoothstep(-px, px * 0.4, d);
	float v = clamp((p.y / b.y + p.x / b.x * 0.35) * 0.37 + 0.5, 0.0, 1.0);
	vec4 c = mix(top, bot, v);
	float line = smoothstep(3.0 + px, 0.0, abs(d + 1.5));
	c = mix(c, vec4(rim.rgb, 1.0), line * rim.a * (0.4 + 0.6 * smoothstep(b.y, -b.y, p.y)));
	float h = glow * exp(-max(box(p - vec2(0.0, 10.0), b, r), 0.0) / 18.0) * smoothstep(pad, pad * 0.4, max(d, 0.0));
	float al = inside * c.a + h * (1.0 - inside);
	COLOR = vec4(mix(bot.rgb, c.rgb, inside), al);
}
