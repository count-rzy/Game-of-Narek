shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){
	p = VERTEX;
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
	float oxide=smoothstep(0.54,0.59,v+(1.0-smoothstep(0.25,0.86,p.y))*0.12);
	vec3 iron=mix(vec3(0.045,0.019,0.012),vec3(0.26,0.083,0.025),grain);
	ALBEDO=mix(vec3(0.54,0.129,0.042)*(0.74+0.5*v),iron,oxide);
	ROUGHNESS=mix(0.46,0.96,oxide);
	METALLIC=0.18;
}
