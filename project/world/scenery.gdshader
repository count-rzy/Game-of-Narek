shader_type spatial;
render_mode cull_disabled;
uniform float dampness = 0.0;
#include "shape.gdshaderinc"
#include "pbr.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform bool street;
uniform bool winter;
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	shape(VERTEX, NORMAL);
	if (!OUTPUT_IS_SRGB) { COLOR.rgb = pow(COLOR.rgb,vec3(2.2)); }
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.87;
	SPECULAR = 0.29;
	if ((street || winter) && COLOR.a<0.35) {
		float ribs = 0.8+0.20*cos(local.y*105.0);
		if (COLOR.a<0.15) {
			float edge = pow(1.0-abs(dot(VIEW,NORMAL)),1.6);
			ALBEDO *= 0.18;
			EMISSION = vec3(1.45,0.51,0.14)*ribs*(1.0-0.62*edge);
		} else {
			float lamp = 0.5+0.23*sin(local.y*2.43)+0.17*sin(local.z*2.9);
			EMISSION = vec3(0.86,0.43,0.16)*lamp;
		}
	} else {
		vec3 axis = abs(normalize(local_normal));
		// Dominant planar projection avoids stretching wood grain onto end walls.
		vec2 wall = axis.x>axis.z ? local.zy : local.xy;
		vec2 uv = axis.y>0.62 ? local.xz : wall;
		int kind = 2;
		float normal_power = 0.58;
		float contrast = 0.66;
		float rough_min = 0.56;
		float metal = 0.0;
		bool rail = !street && abs(abs(local.x)-5.74)<0.16 && local.y>0.31 && local.y<0.78;
		bool bridge_steel=!street && abs(local.x)>6.1 && local.y>2.0 && COLOR.b>COLOR.r*1.10;
		if (rail || bridge_steel) {
			kind = 4; uv=wall*vec2(0.85,2.7); metal=0.72; rough_min=0.36;
		} else if (local.y < 0.12 && abs(local.x)<(street?3.45:5.25)) {
			// Paint stays readable rather than becoming gravel.
			kind=6; uv=local.xz*0.45; normal_power=0.25; contrast=0.22;
		} else if (street && COLOR.a<0.55) {
			kind=1; uv=local.zx*0.65; rough_min=0.55; normal_power=0.83;
		} else if ((street || winter) && COLOR.a<0.82) {
			kind=0; uv*=vec2(0.72,0.32); normal_power=0.87; contrast=0.97; rough_min=0.65;
		} else if (((street || winter) && COLOR.a<0.88) || (!street && (local.y<-0.12 || abs(COLOR.a-0.85)<0.018))) {
			kind=3; uv*=0.86; normal_power=0.94; rough_min=0.72;
		} else if (street && local.y<0.18 && abs(local.x)<5.76) {
			kind=3; uv=local.xz*0.9; normal_power=0.85;
			vec2 slab=local.xz*vec2(1.72,1.02);
			slab.y += 0.5*mod(floor(slab.x),2.0);
			vec2 seam=abs(fract(slab)-0.5);
			ALBEDO *= 1.0-0.36*smoothstep(0.46,0.5,max(seam.x,seam.y));
		} else if (winter && COLOR.a>0.95 && COLOR.r>0.62 && COLOR.b>0.61) {
			kind=2; uv*=1.3; normal_power=0.24; contrast=0.32; rough_min=0.84;
		} else if (local.y<0.04) {
			kind=6; uv=local.xz*0.48; normal_power=0.78;
		} else {
			kind=2; uv*=0.53; normal_power=0.57; rough_min=0.66;
		}
		float fade=1.0-smoothstep(22.0,66.0,length(VERTEX));
		vec4 mat=sample_surface(uv,kind);
		float pattern=sample_surface_color(uv,kind);
		float grit=mix(1.0,0.62+0.76*pattern,contrast*fade);
		ALBEDO *= grit;
		// Real surfaces weather unevenly: darker damp bases and broad mottling.
		float age=texture(noise_map,uv*0.17+vec2(0.7,0.12)).r;
		float stains=smoothstep(0.27,0.71,age);
		float wet_base=(1.0-smoothstep(0.1,1.15,local.y))*0.21;
		if ((street || winter) && local.y>0.1 && !rail && abs(local.x)>4.8) {
			ALBEDO *= (0.80+0.26*stains)*(1.0-wet_base);
			ROUGHNESS=max(ROUGHNESS,0.72);
		}
		AO=mix(1.0,mat.a,0.86*fade);
		ROUGHNESS=clamp(mix(rough_min,mat.b,0.66*fade),rough_min,0.97);
		METALLIC=metal;
		NORMAL=surface_normal(NORMAL,VERTEX,uv,mat.rg*2.0-1.0,normal_power*fade);
		if (street && local.y>0.12 && abs(local.x)>4.4)
			ALBEDO*=0.73+0.27*smoothstep(0.16,1.0,local.y);
		if (rail || bridge_steel) ALBEDO*=0.82+0.18*stains;
		if (!street && local.y>0.1 && abs(local.x)>5.3) {
			ALBEDO*=mix(0.78,1.09,stains)*(1.0-wet_base*0.55);
			ROUGHNESS=clamp(ROUGHNESS+0.14*(1.0-stains),rough_min,0.97);
		}
		// Runoff leaves less of a film on walls. Don't dim lights or lane paint.
		float film = dampness*(0.28+0.72*max(0.0,local_normal.y))*(0.60+0.4*stains);
		ALBEDO *= 1.0-film*(kind==6 ? 0.08 : 0.30);
		ROUGHNESS = mix(ROUGHNESS,0.24,film);
		SPECULAR += 0.12*film;
	}
}
