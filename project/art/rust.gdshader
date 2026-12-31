shader_type spatial;
render_mode cull_disabled;
#include "dent.gdshaderinc"
varying float damage;
varying vec3 p;
void vertex(){
	p = VERTEX;
	damage = crumple(VERTEX);
}
float hash(vec2 v){
	vec3 q = fract(vec3(v.xyx)*vec3(0.1031,0.11369,0.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 v){
	vec2 f=fract(v), i=floor(v);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void fragment(){
	vec2 uv=vec2(p.x+0.76*p.z,p.y+0.55*p.z-0.24*p.x);
	float grain=noise(uv*190.0);
	float v=noise(uv*3.3)*0.56+noise(uv*14.0)*0.28+noise(uv*47.0)*0.10+grain*0.06;
	float oxide=smoothstep(0.562,0.608,v+(1.0-smoothstep(0.25,0.86,p.y))*0.14);
	vec3 iron=mix(vec3(0.045,0.019,0.012),vec3(0.26,0.083,0.025),grain);
	float scratch = smoothstep(0.13,0.35,damage)*smoothstep(0.42,0.62,noise(vec2(p.x*12.0,p.z*110.0+p.y*41.0)));
	ALBEDO=mix(mix(vec3(0.52,0.104,0.023)*(0.74+0.5*v),iron,oxide),vec3(0.28,0.27,0.23)*grain,scratch);
	ROUGHNESS=mix(0.30,0.96,oxide);
	METALLIC=mix(0.32,0.04,oxide);
	CLEARCOAT=0.36*(1.0-oxide);
	CLEARCOAT_ROUGHNESS=0.33;
}
