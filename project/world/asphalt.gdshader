shader_type spatial;
#include "shape.gdshaderinc"
varying vec2 road_uv;
void vertex(){
	road_uv = VERTEX.xz;
	shape(VERTEX, NORMAL);
}
void fragment(){
	vec2 p = floor(road_uv*62.0);
	float grain = fract(52.9829189*fract(dot(p, vec2(0.06711056,0.00583715))));
	float rough = mix(0.70+grain*0.6,1.0,smoothstep(3.0,21.0,length(VERTEX)));
	float lane = abs(abs(road_uv.x)-2.45);
	float strip = 0.85+0.15*smoothstep(0.02,0.52,abs(lane-0.85));
	ALBEDO = vec3(0.087,0.089,0.097)*rough*strip;
	ROUGHNESS = 0.86;
}
