shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local_pos;
varying float material;
void vertex() {
	local_pos = VERTEX;
	material = COLOR.a;
	shape(VERTEX,NORMAL);
	if(!OUTPUT_IS_SRGB) { COLOR.rgb = pow(COLOR.rgb,vec3(2.2)); }
}
void fragment() {
	vec3 tint = COLOR.rgb;
	if (material<0.2) {
		vec2 uv = local_pos.zy*0.15+local_pos.xy*0.092;
		vec3 rock = texture(cliff,uv).rgb;
		ALBEDO = rock*vec3(0.83,0.76,0.67)*(0.56+0.51*smoothstep(0.0,4.0,local_pos.y));
	} else if (material < 0.7) {
		vec3 mulch = texture(soil,local_pos.xz*0.25).rgb;
		float edge = smoothstep(5.7,12.0,abs(local_pos.x));
		ALBEDO = (0.58*mulch+mulch*tint*1.9)*(1.0-0.61*edge);
	} else {
		ALBEDO = tint*0.77;
	}
	ROUGHNESS = 0.94;
}
