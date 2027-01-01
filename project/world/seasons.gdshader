shader_type sky;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform bool winter;

float clouds(vec2 p) {
	float n = texture(noise_map,p).r;
	n += texture(noise_map,p*2.63+0.32).r*0.46;
	n += texture(noise_map,p*6.11+0.7).r*0.22;
	n += texture(noise_map,p*14.2).r*0.11;
	return smoothstep(0.73,1.23,n);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sun = normalize(winter ? vec3(-0.466,0.304,-1.0) : vec3(0.0955,0.117,-1.0));
	float h = max(d.y,0.0);
	float r = length(d-sun);
	float facing = max(dot(d,sun),0.0);
	vec3 horizon = winter ? vec3(0.84,0.95,1.17) : vec3(1.02,0.56,0.27);
	vec3 zenith = winter ? vec3(0.019,0.125,0.34) : vec3(0.035,0.06,0.20);
	vec3 base = mix(horizon,zenith,1.0-exp(-h*(winter ? 5.9 : 4.9)));
	vec2 uv = d.xz*vec2(0.061,0.106)/(h+0.07);
	float cloud = clouds(uv)*smoothstep(0.01,0.12,h);
	float edge = max(0.0,cloud-clouds(uv+vec2(0.004,0.018)));
	vec3 mist = winter ? vec3(0.55,0.69,0.88) : mix(vec3(0.26,0.096,0.12),vec3(0.77,0.39,0.21),pow(facing,20.0));
	base = mix(base,mist*(1.14-0.47*cloud),cloud*0.90);
	base += edge*(winter ? vec3(0.95,0.88,0.72) : vec3(0.94,0.59,0.29));
	if (winter) {
		base += vec3(1.0,0.60,0.27)*(pow(facing,12.0)*0.50+pow(facing,165.0)*1.8);
	} else {
		// Broad amber airglow, a narrow yellow corona and the solar disc.
		base += vec3(0.72,0.36,0.16)*exp(-r*4.7)*(1.0-0.24*cloud);
		base += vec3(1.25,0.75,0.32)*exp(-r*16.0);
		base += vec3(3.8,2.5,1.4)*exp(-r*43.0);
	}
	base += vec3(14.0,11.0,6.8)*(1.0-smoothstep(0.020,0.023,r));
	COLOR = mix(winter ? vec3(0.22,0.31,0.49) : vec3(0.046,0.033,0.072),base,smoothstep(-0.19,0.0,d.y));
}
