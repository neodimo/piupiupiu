shader_type canvas_item;
render_mode unshaded;
// Slow fields of violet, blue and plum far behind the arena. They give the
// frosted panels something to pick up where nothing is happening.

uniform vec2 view = vec2(1080.0, 1920.0);
uniform vec2 cam = vec2(0.0);
uniform vec3 top : source_color = vec3(0.039, 0.027, 0.133);
uniform vec3 bottom : source_color = vec3(0.051, 0.031, 0.188);
uniform vec3 violet : source_color = vec3(0.227, 0.102, 0.447);
uniform vec3 blue : source_color = vec3(0.063, 0.188, 0.478);
uniform vec3 plum : source_color = vec3(0.361, 0.094, 0.345);

float blob(vec2 p, vec2 o, vec2 r) {
	vec2 q = (p - o) / r;
	return 0.85 * exp(-dot(q, q));
}

void fragment() {
	vec2 p = (UV - 0.5) * view + cam * 0.35;
	float t = TIME * 0.12;
	vec2 w = p + 150.0 * vec2(sin(p.y * 0.0021 + t * 3.0), cos(p.x * 0.0019 - t * 2.0));
	vec3 col = mix(top, bottom, clamp(p.y / 2600.0 + 0.5, 0.0, 1.0));
	col = mix(col, violet, blob(w, vec2(-520.0 + 90.0 * sin(t * 2.0), -430.0), vec2(640.0, 620.0)));
	col = mix(col, blue, blob(w, vec2(560.0, 60.0 + 100.0 * cos(t * 1.7)), vec2(620.0, 700.0)));
	col = mix(col, plum, blob(w, vec2(-260.0, 860.0), vec2(760.0, 560.0)));
	COLOR = vec4(col, 1.0);
}
