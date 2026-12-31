shader_type spatial;
render_mode cull_disabled;
#include "dent.gdshaderinc"
uniform bool lamps = false;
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
	ROUGHNESS = mix(0.34,0.81,bent);
	METALLIC = 0.36;
	if(lamps) {
		ALBEDO *= 1.0-0.95*bent;
		EMISSION = vec3(0.96,0.015,0.002)*(0.12+2.8*braking)*(1.0-bent);
	}
}
