shader_type spatial;
render_mode cull_disabled;
#include "dent.gdshaderinc"
#include "reflect.gdshaderinc"
#include "photo_reflect.gdshaderinc"
uniform vec4 enamel : source_color = vec4(0.749,0.357,0.165,1.0);
uniform float finish_level = 0.0;
uniform bool indoor = false;
uniform float wetness = 0.0;
uniform float weather_cloud = 0.0;
uniform sampler2D forest : source_color,filter_linear_mipmap,repeat_enable;
uniform float travel;
uniform sampler2D corrosion : filter_linear_mipmap,repeat_enable;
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
	// Corrosion grows around lower seams and wheel lips, not random camouflage.
	float axle_gap=min(abs(p.z-1.39),abs(p.z+1.39));
	float arch_radius=length(vec2(axle_gap,p.y-0.348));
	float arch_edge=(1.0-smoothstep(0.009,0.050,abs(arch_radius-0.446)))*smoothstep(0.78,0.92,abs(p.x));
	float tide_height=0.37+(noise(uv*6.3)-0.5)*0.19+(noise(uv*19.0)-0.5)*0.065;
	float sill=1.0-smoothstep(tide_height-0.065,tide_height+0.046,p.y);
	float location=clamp(sill*0.81+arch_edge*0.65,0.0,1.0);
	// Real photographic corrosion aligned to the panel; procedural mask controls
	// where moisture accumulates rather than drawing blotchy artificial blobs.
	vec2 coat_uv=vec2(p.z*1.42+p.x*0.51,p.y*1.38);
	vec4 surface=texture(corrosion,coat_uv);
	float spots=clamp(surface.a*0.74+0.15*noise(uv*26.0)+0.11*noise(uv*62.0),0.0,1.0);
	// Flaked enamel forms an irregular hard edge, broken into islands.
	float broken=spots+location*0.21+0.11*(noise(uv*39.0)-0.5);
	float oxide=smoothstep(0.54,0.69,broken)*(0.02+0.96*location);
	float pinholes=smoothstep(0.76,0.89,noise(uv*71.0))*smoothstep(0.52,0.69,v);
	oxide=max(oxide,pinholes*0.13*(0.26+0.74*location));
	vec3 iron=mix(vec3(0.23,0.080,0.024),vec3(0.055,0.023,0.010),smoothstep(0.40,0.96,spots));
	float rim=smoothstep(0.49,0.56,broken)*(1.0-smoothstep(0.60,0.72,broken))*location*(1.0-step(0.5,finish_level));
	float scratch = smoothstep(0.13,0.35,damage)*smoothstep(0.42,0.62,noise(vec2(p.x*12.0,p.z*110.0+p.y*41.0)));
	oxide *= 1.0-step(0.5,finish_level);
	float polished = step(1.5,finish_level);
	float clean = step(0.5,finish_level);
	float chip = smoothstep(0.55,0.72,noise(uv*84.0))*oxide;
	float road_dirt=(1.0-smoothstep(0.20,0.57,p.y))*noise(uv*11.0)*(1.0-clean)*0.28;
	vec3 pigment=enamel.rgb*mix(0.89+0.12*v,0.97+0.035*grain,clean);
	iron=mix(iron,vec3(0.14,0.052,0.019),chip);
	ALBEDO=mix(mix(pigment,iron,oxide),vec3(0.28,0.27,0.23)*grain,scratch);
	ALBEDO=mix(ALBEDO,vec3(0.073,0.051,0.036),road_dirt);
	ALBEDO *= (1.0-0.38*rim)*(0.88+0.12*smoothstep(0.14,0.73,p.y));
	float micro = noise(uv*87.0);
	ROUGHNESS=clamp(mix(0.42-clean*0.09-polished*0.16+0.08*(micro-0.5),clamp(surface.b+0.15,0.79,0.99),oxide)+road_dirt*0.3+scratch*0.23,0.16,0.98);
	AO=1.0-0.23*oxide*chip-0.15*road_dirt;
	SPECULAR=mix(0.51,0.16,oxide);
	// Normal perturbation for pitted rust and fine orange-peel paint.
	vec3 tangent=normalize(dFdx(VERTEX)+vec3(0.00001));
	vec3 bitangent=normalize(cross(NORMAL,tangent)+vec3(0.00001));
	float relief=(micro-0.5)*(0.028+0.04*oxide);
	vec2 real_bump=surface.rg*2.0-1.0;
	NORMAL=normalize(NORMAL+(tangent*real_bump.x+bitangent*real_bump.y)*oxide*0.52);
	NORMAL=normalize(NORMAL+tangent*relief*0.3+bitangent*(grain-0.5)*(0.008+0.04*oxide));
	METALLIC=mix(0.12+polished*0.11,0.028,oxide);
	// Restored enamel has a restrained optical clear coat. Unrestored paint
	// and exposed oxide stay satin/matte.
	CLEARCOAT=(0.02+clean*0.38+polished*0.18)*pow(1.0-oxide,2.0)*(1.0-road_dirt);
	CLEARCOAT_ROUGHNESS=0.42-clean*0.21-polished*0.065;
	vec3 dir=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
	float fres=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),4.0);
	float coat=(1.0-oxide)*(1.0-scratch)*(0.07+0.12*clean+0.14*polished)*(1.0-road_dirt);
	float moisture=indoor?0.0:wetness;
	float droplets=smoothstep(0.43,0.72,noise(vec2(uv.x*32.0,uv.y*69.0)));
	float film=moisture*(0.66+0.34*droplets)*(1.0-oxide);
	// Wet enamel darkens and develops a thin optical water film; oxidized
	// iron remains rough. This does not purchase the permanent clear coat.
	ALBEDO*=1.0-moisture*(0.12+0.17*oxide);
	ROUGHNESS=mix(ROUGHNESS,max(0.20,ROUGHNESS*0.68),film*0.72);
	SPECULAR=mix(SPECULAR,0.57,film*0.55);
	CLEARCOAT=min(0.65,CLEARCOAT+0.10*film);
	coat+=0.18*film;
	if(indoor) {
		// Two broad softbox reflections are aligned across the actual curved
		// panels, not painted metallic stripes. Direct garage lights remain PBR.
		float softbox=1.0-smoothstep(0.018,0.15,abs(dir.y-0.27+0.15*dir.x));
		float second=1.0-smoothstep(0.025,0.23,abs(dir.y-0.71));
		EMISSION=(vec3(0.73,0.83,0.94)*softbox+vec3(0.64,0.51,0.35)*second*0.66)*coat*(0.31+0.69*fres);
	} else {
		vec3 scene=photo_reflection(dir,mix(2.8,0.8,polished));
		if(route!=0) scene=mix(scene,reflected_landscape(dir,travel,forest),0.42);
		else {
			vec2 st=vec2(dir.x*1.42+dir.z*0.41+travel,clamp(1.04-dir.y,0.003,0.997));
			float trees=texture(forest,st,1.8).a*smoothstep(0.08,0.55,abs(dir.x));
			scene=mix(scene,vec3(0.034,0.055,0.034),trees*0.78);
		}
		scene=mix(scene,vec3(0.32,0.39,0.45)*(0.52+0.48*smoothstep(-0.12,0.6,dir.y)),weather_cloud*0.64);
		EMISSION=scene*coat*(0.16+0.70*fres);
	}
}
