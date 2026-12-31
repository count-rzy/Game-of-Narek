shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"

void vertex() {
	shape(VERTEX, NORMAL);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.91;
}
