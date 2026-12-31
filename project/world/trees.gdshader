shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D crowns : source_color, filter_linear_mipmap, repeat_disable;
void vertex() {
	shape(VERTEX, NORMAL);
}
void fragment() {
	vec4 pine = texture(crowns, UV);
	ALPHA = pine.a;
	ALPHA_SCISSOR_THRESHOLD = 0.44;
	float light = 0.67+0.55*(1.0-UV.y);
	ALBEDO = pine.rgb*COLOR.rgb*light;
	BACKLIGHT = ALBEDO * vec3(0.7,0.49,0.17);
	ROUGHNESS = 0.92;
}
