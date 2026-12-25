shader_type canvas_item;
render_mode unshaded;
// A neon-lit glass panel: nearly black, a little frosted, with a lit tube round
// its edge. The tube is hot in the middle, colours the glass beside it and
// throws light outside the panel, falling away exponentially both ways like the
// glow in the arena. The engine already keeps smaller, blurred copies of the
// screen (mip levels), so the frosting costs nine small samples, and only inside
// the panel. All lengths are in viewport units.
global uniform float hdr_peak;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(100.0);
uniform float pad = 60.0;
uniform float radius = 40.0;
// The glass, top left to bottom right. The alpha is how much of the arena it hides.
uniform vec4 tint : source_color = vec4(0.050, 0.022, 0.150, 0.84);
uniform vec4 tint2 : source_color = vec4(0.008, 0.010, 0.055, 0.90);
// The tube, likewise. The alpha is its strength.
uniform vec4 rim : source_color = vec4(1.0, 0.36, 0.78, 1.0);
uniform vec4 rim2 : source_color = vec4(0.28, 0.72, 1.0, 1.0);
uniform float rim_w = 4.0;
uniform float halo = 0.55;      // light outside the panel
uniform float wash = 0.34;      // light on the glass inside
uniform float light = 0.22;     // how much of the screen's HDR brightness the tube takes
uniform float blur = 40.0;
uniform float refr = 16.0;
uniform float edge = 46.0;
uniform float sat = 1.4;
uniform float cap = 0.09;       // brightest the picture behind may get, so text stays readable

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
	float across = clamp(0.5 + 0.5 * (p.x / b.x * 0.72 + p.y / b.y * 0.28), 0.0, 1.0);
	vec4 tube = mix(rim, rim2, across);
	float boost = 1.0 + (max(hdr_peak, 1.0) - 1.0) * light;
	// Outside: the light the tube throws, over a little shade that lifts the
	// panel off whatever is behind it.
	float far = max(d, 0.0);
	float fade = smoothstep(pad, pad * 0.35, far);
	float glow = halo * tube.a * (0.72 * exp(-far / 7.0) + 0.28 * exp(-far / 24.0)) * fade;
	float shade = 0.55 * exp(-far / 26.0) * fade;
	float al = glow + shade * (1.0 - glow);
	vec3 col = tube.rgb * boost * glow / max(al, 1e-4);
	if (inside > 0.0) {
		vec2 n = normalize(vec2(box(p + vec2(1.0, 0.0), b, r) - box(p - vec2(1.0, 0.0), b, r),
				box(p + vec2(0.0, 1.0), b, r) - box(p - vec2(0.0, 1.0), b, r)) + 1e-5);
		float e = clamp(1.0 + d / edge, 0.0, 1.0);
		vec2 to_uv = SCREEN_PIXEL_SIZE / px;
		vec2 uv = SCREEN_UV - n * e * e * e * refr * to_uv;
		float lod = max(log2(blur * 0.55 / px), 0.0);
		vec2 s = blur * to_uv;
		vec3 a = textureLod(screen_tex, uv, lod).rgb * 2.0;
		for (int i = 0; i < 8; i++) {
			float t = float(i) * 0.785398 + 0.39;
			a += textureLod(screen_tex, uv + vec2(cos(t), sin(t)) * s * (i % 2 == 0 ? 0.62 : 1.0), lod).rgb;
		}
		a = min(a / 10.0, vec3(1.6));
		a = max(mix(vec3(dot(a, vec3(0.2126, 0.7152, 0.0722))), a, sat), 0.0);
		a *= min(1.0, cap / max(dot(a, vec3(0.2126, 0.7152, 0.0722)), 1e-3));
		vec4 body = mix(tint, tint2, clamp(0.5 + 0.5 * (p.y / b.y * 0.8 + p.x / b.x * 0.2), 0.0, 1.0));
		vec3 pane = mix(a, body.rgb, body.a);
		// The tube's light on the glass beside it.
		pane += tube.rgb * tube.a * wash * (0.75 * exp(d / 9.0) + 0.25 * exp(d / 34.0));
		// The tube itself: colour at its sides, close to white in the middle.
		float at = abs(d + rim_w * 0.5 + px * 0.5) / rim_w;
		float line = smoothstep(0.5 + px / rim_w, 0.0, at);
		vec3 hot = mix(tube.rgb, vec3(1.0), 0.55 * smoothstep(0.35, 0.0, at)) * boost;
		pane = mix(pane, hot, line * tube.a);
		col = mix(col, pane, inside);
		al = mix(al, 1.0, inside);
	}
	COLOR = vec4(col, al);
}
