shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local_pos;
varying float material;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
void vertex() {
	local_pos = VERTEX;
	material = COLOR.a;
	shape(VERTEX,NORMAL);
	if(!OUTPUT_IS_SRGB) { COLOR.rgb = pow(COLOR.rgb,vec3(2.2)); }
}
void fragment() {
	vec3 tint = COLOR.rgb;
	if (material<0.2) {
		vec2 uv = vec2(local_pos.z+local_pos.x*0.45,-local_pos.y+local_pos.z*0.11)*0.23;
		vec3 rock = mix(texture(cliff,uv).rgb,texture(cliff,local_pos.xy*0.27).rgb,0.42);
		vec2 bump = texture(stone_normal,uv).xy*2.0-1.0;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(0.0,bump.y,bump.x)*0.63);
		ALBEDO = rock*vec3(1.12,1.02,0.96)*(0.46+0.76*smoothstep(0.0,4.0,local_pos.y));
	} else if (material < 0.7) {
		vec3 mulch = texture(soil,local_pos.xz*0.25).rgb;
		float edge = smoothstep(5.7,12.0,abs(local_pos.x));
		ALBEDO = (0.58*mulch+mulch*tint*1.9)*(1.0-0.61*edge);
	} else {
		ALBEDO = tint*0.77;
	}
	ROUGHNESS = 0.94;
}
