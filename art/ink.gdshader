shader_type canvas_item;
render_mode unshaded;
// Words and icons. Beside shots several times brighter than white, plain white
// reads as grey, so on an HDR screen the display is printed a little above it.
global uniform float hdr_peak;
void fragment() {
	COLOR.rgb *= 1.0 + (max(hdr_peak, 1.0) - 1.0) * 0.2;
}
