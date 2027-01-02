shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "dent.gdshaderinc"
uniform float wetness=0.0;
uniform vec4 base_color : source_color = vec4(0.04,0.07,0.10,0.15);
uniform float metallic=0.02;
uniform float roughness=0.2;
void vertex(){crumple(VERTEX);}
void fragment(){
	ALBEDO=base_color.rgb;
	METALLIC=metallic;
	ROUGHNESS=roughness*(1.0-0.30*wetness);
	float f=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),4.0);
	ALPHA=base_color.a+(0.15+0.05*wetness)*f;
}
