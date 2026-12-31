shader_type spatial;
#include "shape.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 road_uv;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
void vertex(){
	road_uv = VERTEX.xz;
	shape(VERTEX, NORMAL);
}
void fragment(){
	vec3 stone = texture(aggregate,road_uv*0.2).rgb;
	float wear = texture(aggregate,road_uv.yx*vec2(0.04,0.16)).r;
	float lane = abs(abs(road_uv.x)-2.45);
	float strip = 0.65+0.35*smoothstep(0.015,0.44,abs(lane-0.85+wear*0.18));
	float dust = smoothstep(4.55,5.25,abs(road_uv.x)+wear*0.33);
	ALBEDO = (0.012 + stone*vec3(0.54,0.57,0.63)) * (0.78+wear*1.65)*strip+vec3(0.08,0.052,0.02)*dust;
	vec2 bump = texture(road_normal,road_uv*0.2).xy*2.0-1.0;
	float fade=1.0-smoothstep(7.0,42.0,length(VERTEX));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.0,-bump.y)*0.38*fade);
	ROUGHNESS = clamp(0.44+0.29*strip+0.42*stone.r,0.54,0.96);
	SPECULAR = 0.27;
}
