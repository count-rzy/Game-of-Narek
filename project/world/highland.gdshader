shader_type spatial;
render_mode cull_disabled;
uniform sampler2D rock : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D soil : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap,repeat_enable;
varying vec3 land;
varying vec3 local_normal;
void vertex(){
	land=VERTEX;
	local_normal=NORMAL;
}
void fragment(){
	vec3 n=normalize(local_normal);
	vec3 weights=pow(abs(n),vec3(3.0));
	weights/=max(dot(weights,vec3(1.0)),0.001);
	vec3 p=land*0.13;
	vec3 stone=texture(rock,p.yz).rgb*weights.x+texture(rock,p.xz).rgb*weights.y+texture(rock,p.xy).rgb*weights.z;
	float macro=texture(noise_map,land.xz*0.008).r;
	float variation=texture(noise_map,land.xz*0.027).r;
	vec3 moss=texture(soil,land.xz*0.095).rgb*vec3(0.76,0.95,0.64);
	float cliff=smoothstep(0.24,0.69,1.0-abs(n.y)+(macro-0.5)*0.38+smoothstep(46.0,110.0,land.y)*0.18);
	ALBEDO=mix(vec3(0.048,0.062,0.034)+moss*0.65,vec3(0.09,0.078,0.066)+stone*0.75,cliff)*(0.74+variation*0.45);
	ROUGHNESS=0.94;
	SPECULAR=0.17;
}
