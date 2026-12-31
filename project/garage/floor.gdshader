shader_type spatial;
uniform sampler2D concrete : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 local;
void vertex() {
	local=VERTEX;
}
void fragment(){
	vec2 p=local.xz;
	vec3 base=texture(concrete,p*0.22).rgb;
	float tile=step(0.006,min(fract(p.x*0.62),fract(p.y*0.62)));
	float grime=clamp(base.r*2.5,0.0,1.0);
	float r=length(p);
	float bay=1.0-smoothstep(2.86,2.91,r);
	vec3 c=mix(vec3(0.075,0.094,0.115),vec3(0.145,0.169,0.18),bay);
	c*=0.48+grime*0.67;
	c*=0.45+0.55*tile;
	c*=0.57+0.43*smoothstep(1.09,2.85,r);
	float edge=abs(r-2.81);
	float ring=(1.0-smoothstep(0.022,0.027,edge))*step(0.11,fract(atan(p.y,p.x)*1.91+0.25));
	c=mix(c,vec3(0.87,0.44,0.065)*(.58+grime*.31),ring);
	ALBEDO=c;
	float pool=exp(-abs(abs(p.x)-2.85)*4.8)*smoothstep(-3.1,1.8,p.y);
	EMISSION=mix(vec3(0.21,0.119,0.03),vec3(0.066,0.14,0.21),step(0.0,p.x))*pool*(0.6+grime);
	ROUGHNESS=0.38+grime*0.32;
	METALLIC=0.16;
}
