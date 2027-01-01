shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D flowers : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	shape(VERTEX,NORMAL);
}
void fragment() {
	vec4 spray = texture(flowers,UV);
	ALPHA = spray.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = spray.rgb*COLOR.rgb*(1.08-0.42*UV.y);
	if (COLOR.a<0.75) {
		ALBEDO = COLOR.rgb*mix(0.064,0.56,spray.g)*(1.0-0.55*UV.y);
	}
	ROUGHNESS = 0.92;
	BACKLIGHT = ALBEDO*vec3(0.73,0.58,0.55);
	EMISSION = ALBEDO*vec3(0.20,0.15,0.21);
}
