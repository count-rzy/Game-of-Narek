shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock=0.0;
uniform float travel=0.0;
uniform float strength=0.0;
varying float opacity;
void vertex(){
	vec4 s=INSTANCE_CUSTOM;
	float fall=9.0+6.0*s.a;
	float h=mod(s.g*14.0-clock*fall,14.0)-1.8;
	float x=(s.r-0.5)*30.0+0.10*h+sin(s.a*6.283+clock*0.6)*0.31;
	float z=mod(s.b*32.0+travel,32.0)-24.0;
	vec4 eye=MODELVIEW_MATRIX*vec4(x,h,z,1.0);
	float depth=-eye.z;
	opacity=smoothstep(1.5,3.6,depth)*(1.0-smoothstep(17.0,26.0,depth));
	// Screen-facing thin drops with wind slant and depth fade.
	vec2 c=VERTEX.xy;
	eye.xy+=vec2(c.x*(0.014+s.a*0.012)+c.y*0.065,c.y*(0.23+0.30*s.a));
	POSITION=PROJECTION_MATRIX*eye;
}
void fragment(){
	float width=1.0-smoothstep(0.20,1.0,abs(UV.x*2.0-1.0));
	float tail=smoothstep(0.0,0.24,UV.y)*(1.0-smoothstep(0.52,1.0,UV.y));
	ALBEDO=vec3(0.75,0.85,0.97);
	ALPHA=width*tail*opacity*(0.27+0.38*strength);
}
