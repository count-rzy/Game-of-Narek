shader_type spatial;
render_mode cull_disabled;
uniform bool restored=false;
varying vec3 p;
void vertex(){ p=VERTEX; if(!OUTPUT_IS_SRGB) COLOR.rgb=pow(COLOR.rgb,vec3(2.2)); }
void fragment(){
	float rubber=1.0-step(0.75,COLOR.a);
	float radius=length(p.yz);
	float angle=atan(p.z,p.y);
	float near=1.0-smoothstep(0.006,0.019,length(fwidth(p)));
	float tread=smoothstep(0.320,0.342,radius);
	float lateral=abs(p.x);
	float blocks=1.0-smoothstep(0.02,0.14,abs(fract(angle*10.8+sign(p.x)*lateral*8.0)-0.5));
	float grooves=0.62+0.38*blocks;
	float rib=0.92+0.08*cos(radius*545.0);
	float scuff=0.86+0.14*sin(angle*17.0+radius*110.0);
	vec3 tyre=COLOR.rgb*mix(1.0,scuff*mix(rib,grooves,tread),near);
	tyre=mix(tyre,tyre+vec3(0.028,0.020,0.012),(1.0-smoothstep(0.0,0.11,lateral))*tread*0.32);
	float brush=0.91+0.09*cos(radius*720.0+angle*3.4)*near;
	vec3 alloy=COLOR.rgb*brush;
	ALBEDO=mix(alloy,tyre,rubber);
	ROUGHNESS=mix(restored?0.24:0.38,0.88+0.06*scuff,rubber);
	METALLIC=mix(restored?0.83:0.76,0.0,rubber);
	SPECULAR=mix(0.48,0.22,rubber);
	AO=mix(0.79+0.21*smoothstep(0.08,0.23,radius),0.90+0.1*scuff,rubber);
}
