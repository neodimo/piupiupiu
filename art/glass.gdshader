shader_type canvas_item;
render_mode unshaded;
// Frosted glass over the game. What is behind it stays visible as soft colour:
// sixteen samples of the smaller, blurred copies of the screen the engine already
// keeps, turned a little at every pixel, which gives the fine grain of real
// frosted glass and hides the steps between the samples. Bright things behind it
// are held to a level that white text stays readable on. The edge is a bevel that
// bends and gathers the picture, with a thin line of light along it, brightest
// towards the top left. Nothing glows; a soft shadow lifts it off the game.
// All lengths are in viewport units.
global uniform float hdr_peak;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(100.0);
uniform float pad = 60.0;
uniform float radius = 40.0;
// The colour of the glass, top left to bottom right. The alpha is how milky it is.
uniform vec4 tint : source_color = vec4(0.44, 0.42, 0.62, 0.30);
uniform vec4 tint2 : source_color = vec4(0.24, 0.24, 0.44, 0.36);
// The line of light, left to right. The alpha is its strength.
uniform vec4 rim : source_color = vec4(0.96, 0.92, 1.0, 1.0);
uniform vec4 rim2 : source_color = vec4(0.86, 0.94, 1.0, 1.0);
uniform float rim_w = 3.0;
uniform float light = 0.12;     // how much of the screen's HDR brightness the line takes
uniform float shade = 0.42;     // the shadow
uniform float blur = 26.0;
uniform float bevel = 26.0;
uniform float refr = 30.0;
uniform float gain = 3.4;       // light the glass gathers
uniform float cap = 0.155;       // brightest the picture behind may get, so text stays readable
uniform float sat = 1.35;

const vec3 LUM = vec3(0.2126, 0.7152, 0.0722);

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
	float below = max(box(p - vec2(0.0, 12.0), b, r), 0.0);
	float al = shade * exp(-below / 15.0) * smoothstep(pad, pad * 0.3, below);
	vec3 col = vec3(0.0);
	if (inside > 0.0) {
		vec2 n = normalize(vec2(box(p + vec2(1.0, 0.0), b, r) - box(p - vec2(1.0, 0.0), b, r),
				box(p + vec2(0.0, 1.0), b, r) - box(p - vec2(0.0, 1.0), b, r)) + 1e-5);
		float e = clamp(1.0 + d / min(bevel, min(b.x, b.y) * 0.6), 0.0, 1.0);
		e *= e;
		vec2 to_uv = SCREEN_PIXEL_SIZE / px;
		vec2 uv = SCREEN_UV - n * e * refr * to_uv;
		float lod = max(log2(blur * 0.34 / px), 0.0);
		float turn = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		vec3 a = vec3(0.0);
		float all = 0.0;
		for (int i = 0; i < 16; i++) {
			float t = float(i) * 2.3999632 + turn * 1.6;
			float out_by = (float(i) + 0.5) / 16.0;
			float far = sqrt(out_by) * blur * 1.35;
			float much = exp(-2.0 * out_by);
			all += much;
			a += much * min(textureLod(screen_tex, uv + vec2(cos(t), sin(t)) * far * to_uv, lod).rgb, vec3(1.6));
		}
		a *= gain / all;
		float lum = dot(a, LUM);
		a = max(mix(vec3(lum), a, sat), 0.0) * cap / (cap + lum);
		vec4 milk = mix(tint, tint2, clamp(0.5 + 0.5 * (p.y / b.y * 0.7 + p.x / b.x * 0.3), 0.0, 1.0));
		vec3 pane = mix(a, milk.rgb, milk.a);
		// The bevel, lit from above and to the left.
		float up = dot(n, vec2(-0.5, -0.866));
		pane *= 1.0 + e * (0.55 * up + 0.25);
		pane += (turn - 0.5) * 0.006;
		vec4 line = mix(rim, rim2, clamp(0.5 + 0.5 * p.x / b.x, 0.0, 1.0));
		float at = abs(d + rim_w * 0.5 + px * 0.25);
		float on = smoothstep(rim_w * 0.5 + px * 0.5, rim_w * 0.5 - px * 0.5, at);
		float boost = 1.0 + (max(hdr_peak, 1.0) - 1.0) * light;
		on *= line.a * (0.34 + 0.62 * max(up, 0.0) + 0.24 * max(-up, 0.0));
		pane = mix(pane, line.rgb * boost, on);
		col = pane;
		al = mix(al, 1.0, inside);
	}
	COLOR = vec4(col, al);
}
