shader_type spatial;
render_mode cull_disabled;

uniform sampler2D cliff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
varying vec3 mountain;

void vertex() {
	mountain = VERTEX;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float near_range = COLOR.r;
	// The projection follows the mountain, independent of the moving road origin.
	vec2 p = vec2(mountain.x+0.28*mountain.z, mountain.y-0.3*mountain.z);
	float cloud = texture(noise_map,p*vec2(0.0013,0.0042)).r;
	float fold = texture(noise_map,p*vec2(0.006,0.0024)).r-0.5;
	vec2 fault = vec2(p.x-0.45*p.y+fold*5.0,p.y+3.0*cloud);
	float shale = texture(cliff,fault*vec2(0.014,-0.026)).r;
	float seams = texture(cliff,fault.yx*vec2(-0.061,0.084)).r;
	float scree = texture(soil,p*vec2(0.13,0.055)).g;
	float relief = (shale-0.105)*1.6+(seams-0.105)*1.12+fold*0.28;
	float snowline = smoothstep(16.0,86.0,mountain.y+cloud*16.0);
	float ice = smoothstep(0.64,0.80,n.y+relief*1.45+0.046*snowline-0.16*near_range);
	vec3 slate = vec3(0.038,0.059,0.10)*(0.44+3.8*shale+2.1*seams+scree);
	vec3 snow = vec3(0.60,0.71,0.93)*clamp(0.72+0.81*relief+scree,0.53,1.0);
	vec3 surface = mix(slate,snow,ice);
	// A cold band of haze settles in the valley, clear air above the snowline.
	float mist = (1.0-smoothstep(2.0,57.0,mountain.y+28.0*cloud-15.0))*(1.0-0.6*near_range);
	ALBEDO = surface*(1.0-0.28*mist);
	float peaks = smoothstep(48.0,127.0,mountain.y+cloud*13.0);
	float alpenglow = peaks*(0.26+0.74*max(0.0,-n.x))*ice;
	EMISSION = vec3(0.115,0.19,0.325)*mist+vec3(0.63,0.25,0.095)*alpenglow;
	vec3 bump = vec3(1.7*(seams-shale),relief,0.0)*(1.0-0.56*ice);
	NORMAL = normalize(mat3(VIEW_MATRIX)*(n+bump));
	ROUGHNESS = 0.95;
}
