shader_type spatial;
render_mode cull_disabled;
uniform bool restored=false;
varying vec3 p;
void vertex() {
	p=VERTEX;
	if(!OUTPUT_IS_SRGB) COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
}
void fragment() {
	float rubber=1.0-step(0.75,COLOR.a);
	float radius=length(p.yz);
	float angle=atan(p.z,p.y);
	float grooves=0.5+0.5*cos(angle*64.0+abs(p.x)*35.0);
	float rib=0.5+0.5*sin(radius*510.0);
	float near_detail=1.0-smoothstep(0.005,0.021,length(fwidth(p)));
	float grain=0.5+0.5*sin(atan(p.y,p.z)*87.0+p.x*370.0);
	float tread=smoothstep(0.313,0.345,radius);
	vec3 rubber_color=COLOR.rgb*(0.74+0.29*mix(0.5,grooves,tread)*near_detail+0.1*rib*near_detail);
	vec3 metal_color=COLOR.rgb*(0.87+0.16*grain*near_detail);
	ALBEDO=mix(metal_color,rubber_color,rubber);
	ROUGHNESS=mix(restored?0.23:0.46,0.88+0.08*grooves,rubber);
	METALLIC=mix(restored?0.77:0.62,0.0,rubber);
	SPECULAR=mix(0.45,0.19,rubber);
	AO=mix(0.82+0.18*clamp(radius/0.21,0.0,1.0),1.0,rubber);
}
