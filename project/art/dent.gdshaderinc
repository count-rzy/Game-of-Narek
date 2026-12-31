uniform vec2 wear = vec2(0.0);
float crumple(inout vec3 p) {
	float side = p.x < 0.0 ? wear.x : wear.y;
	float power = smoothstep(0.22,0.85,abs(p.x))*smoothstep(0.45,2.0,p.z)*side;
	float buckle = 0.65+0.35*cos(p.x*18.0+p.y*17.0);
	p.z -= power*(0.11+0.17*buckle);
	p.y -= power*(0.052+0.12*buckle);
	p.x *= 1.0-power*0.135;
	return power;
}
