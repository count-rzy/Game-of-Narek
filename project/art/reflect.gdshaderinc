// Low-resolution environment in reflection space. The animated details repeat
// in whole cycles over the 23 m travel uniform, independent of sector rebases.
uniform int route = 0;

vec3 reflected_landscape(vec3 ray, float phase, sampler2D conifers) {
	float side = abs(ray.x);
	if (route == 1) {
		vec3 sky = mix(vec3(0.83,0.92,1.08),vec3(0.08,0.26,0.57),smoothstep(0.06,0.61,ray.y));
		float sun = max(0.0,dot(ray,normalize(vec3(-0.466,0.304,-1.0))));
		sky += vec3(0.94,0.48,0.21)*smoothstep(0.73,1.0,sun);
		// Snow caps, a blue shadow face, and a closer moving stand of firs.
		float slope = fract(ray.x*2.3+0.27);
		float ridge = 0.12+0.28*abs(slope-0.5)+0.10*abs(fract(ray.x*6.7)-0.5);
		vec3 rock = mix(vec3(0.14,0.24,0.43),vec3(0.43,0.59,0.79),smoothstep(0.46,0.54,slope));
		rock += vec3(0.41,0.37,0.32)*smoothstep(ridge-0.09,ridge-0.03,ray.y);
		vec3 scene = mix(rock,sky,smoothstep(ridge-0.014,ridge+0.014,ray.y));
		vec2 st = vec2(side*2.25-phase+step(0.0,ray.x)*0.5,1.0-ray.y/(0.12+0.57*side));
		float trees = texture(conifers,vec2(st.x,clamp(st.y,0.003,0.997)),0.45).a;
		return mix(scene,vec3(0.055,0.12,0.19),trees*smoothstep(0.09,0.34,side));
	}

	vec3 sky = mix(vec3(0.92,0.32,0.11),vec3(0.15,0.13,0.32),smoothstep(0.10,0.58,ray.y));
	float sun = max(0.0,dot(ray,normalize(vec3(0.0955,0.117,-1.0))));
	sky += vec3(1.0,0.56,0.17)*(0.56*smoothstep(0.85,1.0,sun)+0.74*smoothstep(0.991,1.0,sun));
	// Project two rows of eaves and hanging lanterns onto the sides of the car.
	float depth = 1.0/max(side,0.16);
	float height = ray.y*depth;
	float bay = fract(phase*2.0-0.55*ray.z*depth+0.31*step(0.0,ray.x))-0.5;
	float roof = 0.62+0.58*bay*bay;
	float facade = (1.0-smoothstep(roof-0.04,roof+0.04,height))*smoothstep(0.16,0.38,side);
	vec2 lamp = vec2(bay*3.3,(height-0.24)*1.9);
	vec3 street = vec3(0.065,0.035,0.065)+vec3(1.30,0.47,0.09)*(1.0-smoothstep(0.01,0.21,dot(lamp,lamp)));
	return mix(sky,street,facade);
}
