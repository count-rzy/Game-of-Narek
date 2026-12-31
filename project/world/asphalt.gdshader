shader_type spatial;
#include "shape.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 road_uv;
void vertex(){
	road_uv = VERTEX.xz;
	shape(VERTEX, NORMAL);
}
void fragment(){
	vec3 stone = texture(aggregate,road_uv*0.2).rgb;
	float wear = texture(aggregate,road_uv.yx*vec2(0.04,0.16)).r;
	float lane = abs(abs(road_uv.x)-2.45);
	float strip = 0.70+0.30*smoothstep(0.02,0.46,abs(lane-0.85));
	float dust = smoothstep(4.45,5.25,abs(road_uv.x));
	ALBEDO = (0.012 + stone*vec3(0.54,0.57,0.63)) * (0.78+wear*1.65)*strip+vec3(0.08,0.052,0.02)*dust;
	ROUGHNESS = clamp(0.54+0.22*strip+0.32*stone.r,0.51,0.94);
}
