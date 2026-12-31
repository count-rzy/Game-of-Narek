shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local;

void vertex() {
	local = VERTEX;
	shape(VERTEX, NORMAL);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.91;
	if(local.y < 0.03) {
		float grit=texture(aggregate,local.xz*0.43).r;
		ALBEDO*=0.64+grit*1.65;
		if(abs(local.x)>5.22){ ALBEDO*=0.40+1.8*grit; }
	} else if(abs(abs(local.x)-5.74)<0.09 && local.y>0.35 && local.y<0.74) {
		float rib=cos((local.y-0.46)*39.27);
		ALBEDO*=0.61+0.29*rib;
		METALLIC=0.55;
		ROUGHNESS=0.46;
		EMISSION=vec3(0.053,0.069,0.083)*smoothstep(0.56,0.95,rib);
	}
}
