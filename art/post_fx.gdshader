shader_type canvas_item;
// The last pass over the finished arena, glow included: edge colour fringes, the
// player's own picture settings, and the fit to what the screen can show.
//
// The arena is drawn in light with no upper limit: a line at full strength is
// 1.0, a shot or a spark is several times that. `hdr_peak` is how bright this
// screen may go, where 1.0 is ordinary white (see scripts/HdrOutput.gd). On an
// HDR screen, sparks and shots keep the extra light. On any other they round off
// just below white, so nothing is cut off flat.

global uniform float hdr_peak;
// The arena, drawn past every edge of the screen as far as the lens can look.
uniform sampler2D stage : repeat_disable, filter_linear;
uniform vec2 reach = vec2(1.0);
uniform float dim = 0.0; // while a menu is up
uniform float aberration : hint_range(0.0, 6.0) = 2.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.55;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float contrast : hint_range(0.5, 1.8) = 1.0;
uniform float brightness : hint_range(-0.25, 0.25) = 0.0;
uniform float lens_distortion : hint_range(-0.35, 0.35) = 0.0;

// Contrast turns around this level: darker gets darker, brighter gets brighter.
const float PIVOT = 0.16;
// Up to here the picture is shown as drawn. Everything brighter is spread over
// what is left, up to hdr_peak.
const float KNEE = 0.62;
const float RISE = 1.9;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float dist = length(dir);
	// Radial lens control: positive values barrel-distort, negative values
	// pincushion-distort. Keep the edge sampling stable when pushed hard.
	float r2 = dot(dir, dir);
	vec2 lens_uv = vec2(0.5) + dir * (1.0 + lens_distortion * r2 * 3.0);
	// chromatic aberration grows toward the edges
	vec2 off = dir * dist * aberration * 0.012;
	vec3 col;
	lens_uv = 0.5 + (lens_uv - 0.5) / reach;
	off /= reach;
	col.r = texture(stage, lens_uv + off).r;
	col.g = texture(stage, lens_uv).g;
	col.b = texture(stage, lens_uv - off).b;

	float luminance = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(mix(vec3(luminance), col, saturation), 0.0) * exp2(brightness * 4.0);
	// Contrast by powers, so black stays black however far it is pushed. Above
	// the pivot it works at half strength, or highlights would run away.
	vec3 step_up = step(vec3(PIVOT), col);
	col = PIVOT * pow(col / PIVOT, mix(vec3(contrast), vec3(0.5 + 0.5 * contrast), step_up));
	// vignette
	col *= mix(1.0, smoothstep(0.85, 0.25, dist), vignette_strength);
	// Fit the bright end to the screen. Each colour on its own, so the hottest
	// light turns towards white the way real neon does.
	// Behind a menu nothing may outshine the menu, so the HDR room closes too.
	float room = mix(max(hdr_peak, 1.0), 1.0, clamp(dim * 2.4, 0.0, 1.0)) - KNEE;
	vec3 over = max(col - KNEE, 0.0);
	col = min(col, KNEE) + room * (1.0 - exp(-over * RISE / room));
	col = mix(col, vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), 0.25 * dim) * (1.0 - 0.78 * dim);
	// animated grain
	float n = fract(sin(dot(uv * (TIME * 60.0 + 1.0), vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
