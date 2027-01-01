shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
float imprint(vec2 p,vec2 c,vec2 r) {
	float d=length((p-c)/r);
	return 1.0-smoothstep(0.30,1.0,d);
}
void fragment() {
	vec2 p=(UV-0.5)*vec2(2.76,5.5);
	// Broad undercarriage occlusion, concentrated chassis keel and four tight
	// contact footprints. No desktop SSAO pass or floating purple ellipse.
	float hull=1.0-smoothstep(0.53,1.0,length(vec2(p.x/1.07,p.y/2.38)));
	float keel=imprint(p,vec2(0.0,0.04),vec2(0.69,2.00));
	float wheel=0.0;
	wheel=max(wheel,imprint(p,vec2(0.746,1.39),vec2(0.19,0.29)));
	wheel=max(wheel,imprint(p,vec2(-0.746,1.39),vec2(0.19,0.29)));
	wheel=max(wheel,imprint(p,vec2(0.711,-1.39),vec2(0.19,0.29)));
	wheel=max(wheel,imprint(p,vec2(-0.711,-1.39),vec2(0.19,0.29)));
	ALBEDO=vec3(0.010,0.012,0.012);
	ALPHA=clamp(0.45*hull+0.31*keel+0.49*wheel,0.0,0.90);
}
