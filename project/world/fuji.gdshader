shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 p = point.xy;
	float f = texture(noise_map,p*vec2(0.008,0.024)).r;
	float g = texture(noise_map,p*0.057).r;
	float valley = 1.0-smoothstep(12.0,88.0,p.y+f*19.0+g*3.0);
	float sun = length(normalize(point)-normalize(vec3(0.0955,0.117,-1.0)));
	float glow = exp(-7.0*sun);
	vec3 shade = vec3(0.076,0.045,0.098);
	if (point.z < -438.0) {
		float t = (p.x+89.0)/max(22.0,135.0-p.y);
		float ribs = texture(noise_map,vec2(t*0.37+f*0.019,0.005*p.y)).r;
		float light = smoothstep(-0.18,0.40,t+1.3*(ribs-0.5));
		float cap = smoothstep(0.32,0.76,COLOR.r+(ribs-0.5)*0.62+0.18*g);
		shade = mix(vec3(0.15,0.066,0.132),vec3(0.60,0.18,0.088),light);
		shade = mix(shade, mix(vec3(0.63,0.32,0.29),vec3(1.6,0.74,0.28),light),cap);
		shade *= 0.80+0.28*f+0.13*g;
	} else {
		shade += vec3(0.10,0.042,0.05)*step(400.0,-point.z);
		valley *= 0.50;
	}
	ALBEDO = shade+vec3(0.47,0.17,0.055)*valley+vec3(1.8,0.71,0.12)*glow;
}
