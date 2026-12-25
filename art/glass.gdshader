shader_type canvas_item;
render_mode unshaded;
// Frosted glass: a rounded panel that blurs, tints and bends what is behind it,
// with a lit rim and a soft shadow. The engine already keeps smaller, blurred
// copies of the screen (mip levels), so the frosting costs nine small samples,
// and only inside the panel. All lengths are in viewport units.
global uniform float hdr_peak;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(100.0);
uniform float pad = 60.0;
uniform float radius = 40.0;
uniform vec4 tint : source_color = vec4(0.045, 0.030, 0.150, 0.60);
uniform float blur = 26.0;
uniform vec4 rim : source_color = vec4(0.84, 0.82, 1.0, 0.85);
uniform float rim_w = 2.6;
uniform float refr = 16.0;
uniform float edge = 46.0;
uniform float sat = 1.5;
uniform float lift = 1.1;
uniform float cap = 0.10; // brightest the picture behind may get, so white text stays readable
uniform vec4 shadow : source_color = vec4(0.01, 0.0, 0.06, 0.45);
uniform float sheen = 0.03;
uniform float light = 0.0; // how much HDR brightness the rim takes, for the one main button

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
	vec2 n = normalize(vec2(box(p + vec2(1.0, 0.0), b, r) - box(p - vec2(1.0, 0.0), b, r),
			box(p + vec2(0.0, 1.0), b, r) - box(p - vec2(0.0, 1.0), b, r)) + 1e-5);
	float inside = 1.0 - smoothstep(-px, px * 0.4, d);
	float sd = box(p - vec2(0.0, 14.0), b, r);
	float sh = shadow.a * exp(-max(sd, 0.0) / 17.0) * smoothstep(pad, pad * 0.45, max(d, 0.0));
	vec3 col = vec3(0.0);
	if (inside > 0.0) {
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
		a = max(mix(vec3(dot(a, vec3(0.2126, 0.7152, 0.0722))), a, sat), 0.0) * lift;
		a *= min(1.0, cap / max(dot(a, vec3(0.2126, 0.7152, 0.0722)), 1e-3));
		col = mix(a, tint.rgb, tint.a);
		float lit = dot(n, normalize(vec2(-0.45, -1.0)));
		col += sheen * (1.0 - UV.y) * (1.0 - UV.y) * rim.rgb;
		float line = smoothstep(rim_w + px, 0.0, abs(d + rim_w * 0.5 + px * 0.5));
		float k = 0.22 + 0.78 * smoothstep(-0.1, 1.0, lit) + 0.35 * smoothstep(0.55, 1.0, -lit);
		vec3 rc = rim.rgb * (1.0 + (max(hdr_peak, 1.0) - 1.0) * light);
		col += rc * pow(e, 4.0) * 0.12 * rim.a * k;
		col = mix(col, rc, line * rim.a * k);
	}
	float al = inside + sh * (1.0 - inside);
	COLOR = vec4(mix(shadow.rgb, col, inside / max(al, 1e-4)), al);
}
