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
	vec3 p=vec3(land.x+0.14*land.y,land.y*1.10,land.z-0.1*land.y)*0.095;
	vec3 stone=texture(rock,p.yz).rgb*weights.x+texture(rock,p.xz).rgb*weights.y+texture(rock,p.xy).rgb*weights.z;
	float macro=texture(noise_map,land.xz*0.009).r;
	float variation=texture(noise_map,land.xz*0.027).r;
	float strata=texture(rock,vec2(land.x+land.z*0.34,land.y-land.z*0.16)*0.024).r;
	vec3 moss=texture(soil,land.xz*0.095).rgb*vec3(0.67,0.87,0.53);
	float bands=sin(land.y*0.62+land.z*0.088+land.x*0.055+macro*7.0);
	float cliff=smoothstep(0.17,0.55,1.0-abs(n.y)+(macro-0.5)*0.38+smoothstep(56.0,130.0,land.y)*0.22);
	float forest=(1.0-cliff)*(1.0-smoothstep(48.0,92.0,land.y+(macro-0.5)*32.0))*smoothstep(0.24,0.61,variation);
	vec3 pasture=vec3(0.048,0.062,0.034)+moss*0.65;
	vec3 canopy=vec3(0.021,0.047,0.025)+moss*0.32;
	vec3 face=(vec3(0.064,0.069,0.075)+stone*0.88)*(0.80+0.60*strata);
	vec3 color=mix(mix(pasture,canopy,forest*0.65),face,cliff)*(0.70+variation*0.56);
	color*=1.0-cliff*0.17*(1.0-smoothstep(-0.89,-0.3,bands));
	ALBEDO=mix(color,vec3(0.080,0.107,0.129),(1.0-COLOR.r)*0.045);
	ROUGHNESS=mix(0.94,0.83,cliff*variation);
	SPECULAR=0.17;
}
