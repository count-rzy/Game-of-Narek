// Intersect the reflected view ray with the actual rows of ceiling lamps and
// the two rear windows in bay.gd. No screen-space capture or extra render pass.
vec3 workshop_reflection(vec3 world, vec3 dir, float blur) {
	vec2 hit = world.xz + dir.xz*((4.11-world.y)/max(dir.y,0.02));
	float dx = min(abs(abs(hit.x)-1.88),abs(abs(hit.x)-5.72));
	float dz = min(abs(hit.y+4.20),min(abs(hit.y+0.46),abs(hit.y-3.45)));
	float bar = max(dx-1.40,dz-0.095);
	float lamp = (1.0-smoothstep(-0.04,blur,bar))*smoothstep(0.04,0.28,dir.y);
	vec2 wall = world.xy + dir.xy*((5.21+world.z)/max(-dir.z,0.02));
	float pane = max(abs(abs(wall.x)-5.12)-1.64,abs(wall.y-3.42)-0.43);
	float window = (1.0-smoothstep(-0.02,blur+0.20,pane))*smoothstep(0.08,0.29,-dir.z);
	return vec3(1.00,0.81,0.56)*lamp + vec3(0.48,0.72,0.95)*window;
}
