shader_type canvas_item;
render_mode unshaded;
// Softens the live demo behind the title and settings, using the engine's own
// smaller copies of the screen: four samples a pixel.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// Softness in viewport units.
uniform float softness : hint_range(0.0, 40.0) = 5.0;
uniform vec4 tint : source_color = vec4(0.012, 0.006, 0.05, 0.34);

void fragment() {
	float px = max(fwidth(VERTEX.x), 1e-4);
	float lod = max(log2(softness / px), 0.0);
	vec2 s = SCREEN_PIXEL_SIZE * softness / px * 0.7;
	vec3 c = textureLod(screen_tex, SCREEN_UV + vec2(-s.x, -s.y), lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(s.x, -s.y), lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-s.x, s.y), lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(s.x, s.y), lod).rgb;
	// Words sit on this, so nothing in it goes past ordinary white.
	COLOR = vec4(mix(min(c * 0.32, 1.0), tint.rgb, tint.a), 1.0);
}
