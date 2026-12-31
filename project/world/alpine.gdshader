shader_type sky;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

float cloud(vec2 p) {
	float a = texture(noise_map,p).r;
	a += 0.48*texture(noise_map,p*2.41+0.5).r;
	a += 0.24*texture(noise_map,p*5.9).r;
	return smoothstep(0.74,1.19,a);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sun = normalize(vec3(-0.554,0.35,-1.0));
	float h = max(0.0,d.y);
	float facing = clamp(dot(d,sun),0.0,1.0);
	vec3 horizon = mix(vec3(0.39,0.42,0.54),vec3(1.20,0.584,0.255),pow(facing,5.0));
	vec3 blue = mix(vec3(0.19,0.39,0.62),vec3(0.021,0.113,0.29),smoothstep(0.2,0.95,h));
	vec3 sky = mix(horizon,blue,1.0-exp(-h*5.8));
	vec2 p = d.xz/max(0.06,h+0.069)*vec2(0.067,0.15);
	float density = cloud(p)*smoothstep(0.015,0.18,h);
	vec3 vapour = mix(vec3(0.59,0.57,0.64),vec3(1.46,0.99,0.61),pow(facing,8.0));
	float rim = max(0.0,density-cloud(p+vec2(0.004,0.008)));
	sky = mix(sky,vapour*(1.07-0.32*density),0.82*density);
	sky += rim*vec3(0.73,0.51,0.28)*pow(facing,3.0);
	sky += vec3(1.0,0.57,0.21)*(pow(facing,24.0)*0.63+pow(facing,250.0)*2.4);
	sky += vec3(8.0,6.4,4.0)*smoothstep(0.99970,0.99982,facing);
	COLOR = mix(vec3(0.079,0.074,0.058),sky,smoothstep(-0.18,0.0,d.y));
}
