shader_type spatial;
render_mode cull_disabled;
#include "dent.gdshaderinc"
uniform float wetness=0.0;
uniform vec4 base_color : source_color = vec4(0.04,0.05,0.06,1.0);
uniform float metallic=0.0;
uniform float roughness=0.4;
uniform float specular=0.5;
uniform float coat=0.0;
uniform float coat_roughness=0.12;
uniform bool vertex_tint=false;
uniform int optical_role=0;
uniform int lens_type=0;
uniform float braking=0.0;
varying float damage;
varying vec3 panel;
void vertex(){
	panel=VERTEX;
	damage=crumple(VERTEX);
	if(vertex_tint && !OUTPUT_IS_SRGB) COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
	vec3 pigment=vertex_tint ? COLOR.rgb : base_color.rgb;
	float scuff=smoothstep(0.08,0.36,damage);
	float scars=pow(0.5+0.5*sin(panel.y*157.0+panel.x*22.0+sin(panel.z*48.0)),18.0)*scuff;
	ALBEDO=mix(pigment,pigment*0.37+vec3(0.12)*scars,scuff);
	METALLIC=metallic*(1.0-0.35*scuff);
	ROUGHNESS=mix(roughness,0.82,scuff);
	SPECULAR=specular;
	CLEARCOAT=coat*(1.0-scuff);
	CLEARCOAT_ROUGHNESS=coat_roughness;
	if(optical_role==0){
		ALBEDO*=1.0-0.12*wetness*(1.0-metallic);
		ROUGHNESS*=1.0-0.27*wetness;
		CLEARCOAT=mix(CLEARCOAT,1.0,0.10*wetness*(1.0-scuff));
	} else {
		vec3 tint=vec3(1.0,0.02,0.045);
		float amount=0.72+braking*2.8;
		if(optical_role==1) {
			// Amber option retains a legal red stop signal under braking.
			if(lens_type==1)tint=mix(vec3(1.0,0.32,0.022),tint,braking);
			if(lens_type==2){tint=vec3(1.0,0.012,0.075);amount+=0.52;}
		} else if(optical_role==2){
			tint=lens_type==0?vec3(1.0,0.84,0.63):(lens_type==1?vec3(1.0,0.55,0.09):vec3(0.62,0.84,1.0));
			amount=lens_type==2?2.4:1.5;
		} else {
			tint=vec3(1.0,0.22,0.018);
			amount=lens_type==1?0.52:0.15;
		}
		ALBEDO=mix(pigment,tint,0.55)*(1.0-0.88*scuff);
		EMISSION=tint*amount*(1.0-0.91*scuff);
	}
}
