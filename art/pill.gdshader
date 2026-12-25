shader_type canvas_item;
render_mode unshaded;
// A solid rounded shape: a soft gradient, a line of light along its edge that is
// brightest at the top, and a small shadow. Reads nothing behind it, so it is
// cheap, and it may sit on glass.
global uniform float hdr_peak;
uniform vec2 size = vec2(100.0);
uniform float pad = 60.0;
uniform float radius = 40.0;
uniform vec4 top : source_color = vec4(1.0);
uniform vec4 bot : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(1.0, 1.0, 1.0, 0.5);
uniform float shade = 0.0;
uniform float light = 0.0;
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
	float boost = 1.0 + (max(hdr_peak, 1.0) - 1.0) * light;
	vec4 c = mix(top, bot, v);
	c.rgb *= boost;
	float line = smoothstep(1.4 + px, 1.4 - px, abs(d + 1.4 + px * 0.25)) * rim.a * mix(1.0, 0.4, v);
	c = mix(c, vec4(rim.rgb * boost, 1.0), line);
	float below = max(box(p - vec2(0.0, 6.0), b, r), 0.0);
	float al = mix(shade * exp(-below / 9.0) * smoothstep(pad, pad * 0.3, below), c.a, inside);
	COLOR = vec4(c.rgb * inside, al);
}
