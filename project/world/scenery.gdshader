shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local;
uniform bool street;
uniform bool winter;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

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
	if ((street || winter) && COLOR.a<0.35) {
		float ribs = 0.8+0.20*cos(local.y*105.0);
		if (COLOR.a<0.15) {
			float edge = pow(1.0-abs(dot(VIEW,NORMAL)),1.6);
			ALBEDO *= 0.18;
			EMISSION = vec3(2.7,0.68,0.053)*ribs*(1.0-0.62*edge);
		} else {
			float lamp = 0.5+0.23*sin(local.y*2.43)+0.17*sin(local.z*2.9);
			EMISSION = vec3(1.6,0.62,0.09)*lamp;
		}
	} else if (street && local.y>0.03) {
		// The Japanese scenery batch packs material IDs in vertex alpha.
		vec2 wall = vec2(local.x+local.z,local.y);
		float grain = texture(aggregate,wall*0.86).r;
		if (COLOR.a<0.55) {
			float tile = cos(local.z*34.0);
			float row = smoothstep(0.86,0.98,cos(local.y*43.0));
			ALBEDO *= (0.91+0.20*tile-0.28*row)*(0.87+grain);
			ROUGHNESS = 0.42+0.12*tile;
		} else if (COLOR.a<0.82) {
			float ripple = texture(noise_map,wall*vec2(0.87,0.052)).r;
			float rings = sin(wall.x*151.0+13.0*ripple);
			ALBEDO *= 0.56+0.62*ripple+0.11*rings+grain;
			ROUGHNESS = 0.6+0.18*ripple;
		} else if (COLOR.a<0.88) {
			vec2 stone = wall*vec2(1.14,3.8);
			stone.x += 0.5*mod(floor(stone.y),2.0);
			vec2 edge = abs(fract(stone)-0.5);
			ALBEDO *= (0.70+grain*1.4)*(1.0-0.4*smoothstep(0.45,0.49,max(edge.x,edge.y)));
		} else if (COLOR.a<0.94) {
			ALBEDO *= 0.78+grain*1.2;
		} else if (local.y<0.16 && abs(local.x)<5.75) {
			vec2 slab = local.xz*vec2(1.75,1.0);
			slab.y += 0.5*mod(floor(slab.x),2.0);
			vec2 joint = abs(fract(slab)-0.5);
			float sand = texture(aggregate,local.xz).r;
			ALBEDO *= (0.55+sand*1.4)*(1.0-0.58*smoothstep(0.465,0.50,max(joint.x,joint.y)));
			ALBEDO *= 1.0-0.64*smoothstep(4.7,5.76,abs(local.x));
			ROUGHNESS = 0.48+0.37*sand;
		} else {
			ALBEDO *= 0.82+grain*1.18;
			ROUGHNESS = 0.51;
		}
		ALBEDO *= 0.62+0.38*smoothstep(0.13,0.62,local.y);
	} else if (winter && local.y>0.03 && abs(local.x)>7.9) {
		vec2 wall = vec2(local.x+local.z,local.y);
		float grain = texture(aggregate,wall*0.65).r;
		float grain2 = texture(noise_map,wall*vec2(0.065,0.88)).r;
		ALBEDO *= (0.51+grain*1.3+0.4*grain2)*(0.5+0.50*smoothstep(0.0,1.3,local.y));
	} else if(local.y < 0.03) {
		float grit=texture(aggregate,local.xz*0.43).r;
		ALBEDO*=0.64+grit*1.65;
		if (street || winter) { ALBEDO *= 0.66+0.29*texture(noise_map,local.xz*0.9).r; }
		if(abs(local.x)>5.22){ ALBEDO*=0.40+1.8*grit; }
	} else if(abs(abs(local.x)-5.74)<0.09 && local.y>0.35 && local.y<0.74) {
		float rib=cos((local.y-0.46)*39.27);
		ALBEDO*=0.61+0.29*rib;
		METALLIC=0.55;
		ROUGHNESS=0.46;
		EMISSION=vec3(0.053,0.069,0.083)*smoothstep(0.56,0.95,rib);
	}
}
