shader_type spatial;
render_mode cull_disabled;
#include "dent.gdshaderinc"
uniform int route = 0;
uniform bool lamps = false;
uniform bool rectangular_lenses = false;
uniform bool sculpted_lenses = false;
uniform bool premium_trim = false;
uniform int lens_type = 0;
uniform float braking = 0.0;
varying float damage;
varying vec3 local;
void vertex() {
	local = VERTEX;
	damage = crumple(VERTEX);
	if (!OUTPUT_IS_SRGB) { COLOR.rgb = pow(COLOR.rgb, vec3(2.2)); }
}
void fragment() {
	float patchiness = sin(local.x*19.0+2.1*sin(local.y*38.0));
	float scars = smoothstep(0.81,0.96,sin(local.y*186.0+local.x*17.0+patchiness))*max(patchiness,0.0);
	float bent = smoothstep(0.035,0.25,damage)*smoothstep(0.27,0.71,abs(local.x));
	ALBEDO = mix(COLOR.rgb,COLOR.rgb*0.18+scars*vec3(0.33,0.35,0.34),bent);
	float bright = smoothstep(0.16,0.55,COLOR.g);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float rim = 0.15+smoothstep(-0.21,0.35,ray.y)*0.85;
	float strip = 0.5+0.5*sin(local.y*46.0+sin(local.x*0.6));
	ALBEDO *= mix(1.0,0.59+0.36*strip,bright);
	EMISSION = bright*rim*(0.075+0.22*strip)*vec3(0.83,0.91,1.0)*(1.0-bent);
	if (route!=0 && !lamps) {
		vec3 tint = route==1 ? vec3(0.61,0.81,1.0) : vec3(1.0,0.55,0.25);
		float glint = 1.0-smoothstep(0.008,0.12,abs(ray.y+0.16*ray.x-0.12));
		EMISSION = bright*(1.0-bent)*tint*(rim*(0.06+0.24*strip)+0.29*glint);
	}
	ROUGHNESS = mix(0.49-0.27*bright,0.81,bent);
	METALLIC = 0.23+0.49*bright;
	float rubber=1.0-smoothstep(0.012,0.045,max(COLOR.r,max(COLOR.g,COLOR.b)));
	METALLIC*=1.0-rubber;
	ROUGHNESS=mix(ROUGHNESS,0.86,rubber);
	if(premium_trim && !lamps) {
		float metal=smoothstep(0.10,0.47,max(COLOR.r,max(COLOR.g,COLOR.b)));
		float patina=0.5+0.5*sin(local.x*35.0+local.z*57.0+local.y*110.0);
		METALLIC=metal*0.88*(1.0-bent*0.65);
		ROUGHNESS=mix(0.79,0.23+0.18*patina,metal)+0.21*bent;
		vec3 horizon=route==2?vec3(0.61,0.32,0.16):(route==1?vec3(0.37,0.48,0.60):vec3(0.36,0.43,0.38));
		EMISSION=horizon*metal*(0.07+0.12*rim)*(1.0-bent);
	}
	// Only the player's actual wheel-well liner and chassis undercoat are
	// tagged with this vertex alpha. Surface remains opaque; do not shade
	// these dark cavity parts like stainless trim. All optics stay separate.
	if(premium_trim && !lamps && COLOR.a<0.50) {
		ALBEDO=vec3(0.005,0.007,0.009);
		ROUGHNESS=0.97;
		METALLIC=0.0;
		SPECULAR=0.06;
		AO=0.52;
		EMISSION=vec3(0.0);
	}
	if(lamps) {
		ALBEDO *= 1.0-0.95*bent;
		float ring = abs(length(vec2(abs(abs(local.x)-0.567)-0.135,local.y-0.712))-0.081);
		float reflector = 1.0-smoothstep(0.003,0.021,ring);
		if(rectangular_lenses) reflector=0.40+0.60*pow(0.5+0.5*cos(local.y*168.0),4.0);
		EMISSION = vec3(1.0,0.012,0.001)*(0.06+0.42*reflector+braking*(1.0+3.0*reflector))*(1.0-bent);
		if (lens_type!=0) {
			vec3 glow = lens_type==1 ? vec3(1.0,0.28,0.012) : vec3(1.0,0.008,0.07);
			EMISSION += glow*(0.27+1.75*reflector)*(1.0-bent);
		}
		if(rectangular_lenses && abs(local.x)>0.708) {
			EMISSION=vec3(0.49,0.13,0.012)*(0.26+0.25*reflector)*(1.0-bent);
		}
		METALLIC=0.0;
		ROUGHNESS=0.27;
		if(sculpted_lenses) {
			// Prismatic lens colours are material roles, not absolute x positions.
			float ribs=0.72+0.28*pow(0.5+0.5*cos(local.y*190.0+local.x*8.0),6.0);
			float cells=0.86+0.14*cos(local.x*132.0);
			ALBEDO=COLOR.rgb*ribs*cells*(1.0-0.89*bent);
			bool amber=COLOR.a<0.72;
			bool clear=COLOR.a>=0.72 && COLOR.a<0.92;
			vec3 tint=amber?vec3(0.75,0.27,0.017):(clear?vec3(0.43,0.47,0.42):vec3(0.95,0.016,0.006));
			// Discernible running lamps even in deep shadow; braking is brighter.
			float optical_glint=pow(0.5+0.5*cos(local.x*46.0+local.y*16.0),8.0);
			EMISSION=tint*(amber?0.075+0.055*optical_glint:(clear?0.045+0.075*optical_glint:0.19+0.09*ribs+braking*(0.85+1.45*ribs)))*(1.0-bent);
			if(!amber && !clear && lens_type!=0) EMISSION+=tint*(lens_type==1?0.32:0.64)*(1.0-bent);
			ROUGHNESS=0.21+0.11*(1.0-ribs)+0.24*bent;
			SPECULAR=0.53;
		}
	}
	if(!lamps && premium_trim && COLOR.a>0.93 && COLOR.a<0.97 && local.z < -2.26 && local.y>0.53) {
		METALLIC=0.07;
		ROUGHNESS=0.23;
		ALBEDO=COLOR.rgb;
		EMISSION=vec3(0.36,0.40,0.42)*(0.06+0.10*rim)*(1.0-bent);
		if(lens_type!=0) EMISSION+=(lens_type==1?vec3(1.4,0.66,0.06):vec3(0.87,1.19,1.63))*(1.0-bent);
	} else if(!lamps && !premium_trim && lens_type!=0 && local.z < -2.318 && local.y > 0.523 && abs(local.x)>0.462){
		EMISSION += lens_type==1 ? vec3(2.6,1.1,0.06) : vec3(1.72,2.37,3.25);
	}
}
