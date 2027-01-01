shader_type spatial;
render_mode cull_disabled;
#include "dent.gdshaderinc"
#include "reflect.gdshaderinc"
uniform vec4 enamel : source_color = vec4(0.749,0.357,0.165,1.0);
uniform float finish_level = 0.0;
uniform bool indoor = false;
uniform sampler2D forest : source_color,filter_linear_mipmap,repeat_enable;
uniform float travel;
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
	float grain=mix(noise(uv*154.0),0.48,smoothstep(0.004,0.014,length(fwidth(uv))));
	float v=noise(uv*3.3)*0.56+noise(uv*14.0)*0.28+noise(uv*47.0)*0.10+grain*0.06;
	float oxide=smoothstep(0.562,0.608,v+(1.0-smoothstep(0.25,0.86,p.y))*0.14);
	vec3 iron=mix(vec3(0.041,0.014,0.007),vec3(0.27,0.072,0.017),grain);
	float rim=smoothstep(0.49,0.58,v)*(1.0-oxide)*(1.0-step(0.5,finish_level));
	float scratch = smoothstep(0.13,0.35,damage)*smoothstep(0.42,0.62,noise(vec2(p.x*12.0,p.z*110.0+p.y*41.0)));
	oxide *= 1.0-step(0.5,finish_level);
	float polished = step(1.5,finish_level);
	float clean = step(0.5,finish_level);
	float chip = smoothstep(0.55,0.72,noise(uv*84.0))*oxide;
	float road_dirt=(1.0-smoothstep(0.24,0.68,p.y))*noise(uv*11.0)*(1.0-clean)*0.51;
	vec3 pigment=enamel.rgb*mix(0.78+0.40*v,0.97+0.06*grain,clean);
	iron=mix(iron,vec3(0.14,0.052,0.019),chip);
	ALBEDO=mix(mix(pigment,iron,oxide),vec3(0.28,0.27,0.23)*grain,scratch);
	ALBEDO=mix(ALBEDO,vec3(0.073,0.051,0.036),road_dirt);
	ALBEDO *= (1.0-0.38*rim)*(0.61+0.39*smoothstep(0.14,0.73,p.y));
	float micro = noise(uv*87.0);
	ROUGHNESS=clamp(mix(0.46-clean*0.09-polished*0.19+0.11*(micro-0.5),0.86+0.12*grain,oxide)+road_dirt*0.3+scratch*0.23,0.16,0.98);
	AO=1.0-0.23*oxide*chip-0.15*road_dirt;
	SPECULAR=mix(0.48,0.22,oxide);
	// Normal perturbation for pitted rust and fine orange-peel paint.
	vec3 tangent=normalize(dFdx(VERTEX)+vec3(0.00001));
	vec3 bitangent=normalize(cross(NORMAL,tangent)+vec3(0.00001));
	float relief=(micro-0.5)*(0.035+0.15*oxide);
	NORMAL=normalize(NORMAL+tangent*relief+bitangent*(grain-0.5)*(0.03+0.11*oxide));
	METALLIC=mix(0.20+polished*0.22,0.03,oxide);
	CLEARCOAT=(0.23+clean*0.22+polished*0.48)*(1.0-oxide)*(1.0-road_dirt);
	CLEARCOAT_ROUGHNESS=mix(0.36,0.13,polished);
	if (indoor) {
		vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float shape = abs(r.y-0.28+0.18*r.x+0.05*p.z);
		float band = 1.0-smoothstep(0.01,0.085,shape);
		float highlight = 1.0-smoothstep(0.0,0.23,abs(r.y-0.64));
		EMISSION=(vec3(0.7,0.84,1.0)*band+vec3(0.92,0.76,0.56)*highlight*0.54)
			*(1.0-oxide)*(0.065+polished*0.32);
	} else {
		vec3 n=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(p.x*0.2,0.0,p.z*0.07));
		vec3 dir=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
		float fres=pow(1.0-clamp(abs(dot(n,VIEW)),0.0,1.0),3.0);
		float coat=(1.0-oxide)*(1.0-scratch)*(0.095+0.24*polished)*(1.0-road_dirt);
		if (route!=0) {
			vec3 scene=reflected_landscape(dir,travel,forest);
			float above=smoothstep(-0.23,0.11,dir.y);
			vec3 ground=route==1 ? vec3(0.21,0.29,0.41) : vec3(0.10,0.05,0.04);
			EMISSION=mix(ground,scene,above)*coat*(0.17+0.64*fres);
		} else {
			vec2 st=vec2(dir.x*1.42+dir.z*0.41+travel,clamp(1.04-dir.y-abs(p.x)*0.3,0.0,1.0));
			float trees=texture(forest,st,1.5).a;
			vec3 reflected=mix(vec3(0.25,0.39,0.52),vec3(0.012,0.026,0.025),trees);
			EMISSION=reflected*coat*(0.24+fres);
			ALBEDO*=1.0-0.42*trees*coat;
		}
	}
}
