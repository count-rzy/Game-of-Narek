shader_type spatial;
#include "shape.gdshaderinc"
#include "pbr.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 road_uv;
uniform bool winter;
uniform bool street;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
void vertex(){
	road_uv = VERTEX.xz;
	shape(VERTEX, NORMAL);
}
void fragment(){
	vec3 stone = texture(aggregate,road_uv*0.2).rgb;
	float wear = texture(aggregate,road_uv.yx*vec2(0.04,0.16)).r;
	float lane = abs(abs(road_uv.x)-(street ? 1.72 : 2.45));
	float strip = 0.65+0.35*smoothstep(0.015,0.44,abs(lane-0.85+wear*0.18));
	float dust = smoothstep(4.55,5.25,abs(road_uv.x)+wear*0.33);
	ALBEDO = (0.012 + stone*vec3(0.54,0.57,0.63)) * (0.78+wear*1.65)*strip+vec3(0.08,0.052,0.02)*dust;
	vec2 bump = texture(road_normal,road_uv*0.2).xy*2.0-1.0;
	float fade=1.0-smoothstep(7.0,42.0,length(VERTEX));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.0,-bump.y)*0.38*fade);
	ROUGHNESS = clamp(0.44+0.29*strip+0.42*stone.r,0.54,0.96);
	vec4 road_pbr=sample_surface(road_uv*0.2,6);
	AO=mix(1.0,road_pbr.a,0.52*fade);
	ROUGHNESS=mix(ROUGHNESS,clamp(road_pbr.b,0.58,0.98),0.65*fade);
	SPECULAR = 0.27;
	if (winter) {
		// Two sets of wheel tracks through compacted snow. UV periods divide a 100 m span.
		float grit = texture(aggregate,road_uv*vec2(0.39,0.10)).r;
		float powder = texture(noise_map,road_uv*vec2(0.17,0.04)).r;
		float offset = lane-0.82+(powder-0.5)*0.17+(grit-0.14)*0.46;
		float tracks = smoothstep(0.07,0.39,abs(offset));
		float tread = smoothstep(0.42,0.89,cos(6.283185*(road_uv.y*6.0+abs(offset)*3.1)))*fade;
		float banks = smoothstep(3.55,5.10,abs(road_uv.x)+grit*1.1);
		float patch = clamp((wear+grit)*1.25-0.13,0.0,1.0);
		float cover = clamp(0.035+tracks*(0.08+patch*0.69+powder*0.26)+banks*0.88,0.0,1.0);
		cover += (1.0-tracks)*0.052*tread*powder;
		ALBEDO = mix(stone*vec3(0.32,0.41,0.56)+vec3(0.018,0.028,0.043),vec3(0.59,0.66,0.74),cover);
		ROUGHNESS = mix(0.53,0.92,cover);
		SPECULAR = mix(0.17,0.26,cover);
	} else if (street) {
		float wet = smoothstep(0.21,0.73,texture(noise_map,road_uv*vec2(0.08,0.04)).r+bump.x*0.21);
		ALBEDO *= (0.94-0.52*wet)*vec3(0.80,0.77,0.89);
		ALBEDO *= 1.0-0.48*smoothstep(2.5,3.46,abs(road_uv.x));
		ROUGHNESS = mix(0.77,0.37,wet);
		SPECULAR = 0.36;
	}
}
