shader_type spatial;
render_mode cull_disabled;
uniform float dampness = 0.0;
#include "shape.gdshaderinc"
#include "pbr.gdshaderinc"
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local_pos;
varying float material;
uniform bool winter;
uniform bool street;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
void vertex() {
	local_pos = VERTEX;
	material = COLOR.a;
	shape(VERTEX,NORMAL);
	if(!OUTPUT_IS_SRGB) { COLOR.rgb = pow(COLOR.rgb,vec3(2.2)); }
}
void fragment() {
	vec3 tint = COLOR.rgb;
	float root_ao=1.0;
	float drainage=0.5;
	// Dedicated water ID in the existing terrain batch (not the road shader).
	// Calm river/irrigation reflections: procedural normal ripples and specular
	// response, no extra screen texture, full-screen pass or geometry nodes.
	if (material>0.925 && material<0.955) {
		vec2 p = local_pos.xz;
		float a=sin(p.x*0.48+p.y*2.3+TIME*1.15+0.8*sin(p.x*0.17-p.y*0.31));
		float b=sin(p.x*1.4-p.y*1.05-TIME*0.87+0.6*cos(p.x*0.37+p.y*0.15));
		float c=sin(p.x*0.24+p.y*0.59+TIME*0.52);
		vec3 wave=vec3(a*0.026,0.0,b*0.033);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*wave);
		ALBEDO=tint*(0.79+0.055*a+0.045*b+0.06*c);
		ROUGHNESS=0.46+0.07*abs(b);
		SPECULAR=0.33;
		METALLIC=0.02;
	} else {
	if (winter && material<0.2) {
		// Choose dominant projections by slope. Rock striations wrap around
		// ledges instead of stretching across the faces parallel to the road.
		vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec3 w = n*n;
		w *= w;
		w /= max(0.001,w.x+w.y+w.z);
		vec3 p = local_pos*vec3(0.19,0.25,0.19);
		float grain = texture(cliff,p.zy).r*w.x+texture(cliff,p.xz).r*w.y+texture(cliff,p.xy).r*w.z;
		vec2 yz = texture(stone_normal,p.zy).xy*2.0-1.0;
		vec2 xy = texture(stone_normal,p.xy).xy*2.0-1.0;
		vec3 bump = vec3(xy.x,xy.y,0.0)*w.z+vec3(0.0,yz.y,yz.x)*w.x;
		float frost = smoothstep(0.19,0.57,n.y+1.3*(grain-0.09)+0.44*bump.y);
		vec3 shale = (0.012+grain*0.81)*vec3(0.55,0.70,0.91);
		ALBEDO = mix(shale,vec3(0.53,0.66,0.82),frost)*mix(0.60,1.0,smoothstep(0.0,2.4,local_pos.y));
		NORMAL = normalize(mat3(VIEW_MATRIX)*(n+bump*mix(0.91,0.21,frost)));
	} else if (material<0.2) {
		vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec3 w=pow(abs(n),vec3(4.0));
		w/=max(0.001,w.x+w.y+w.z);
		vec3 p=local_pos*vec3(0.46,0.58,0.46);
		vec3 rock=texture(cliff,p.zy).rgb*w.x+texture(cliff,p.xz).rgb*w.y+texture(cliff,p.xy).rgb*w.z;
		vec2 yz=texture(stone_normal,p.zy).xy*2.0-1.0;
		vec2 xy=texture(stone_normal,p.xy).xy*2.0-1.0;
		vec2 xz=texture(stone_normal,p.xz).xy*2.0-1.0;
		vec3 bump=vec3(0.0,yz.y,yz.x)*w.x+vec3(xz.x,0.0,xz.y)*w.y+vec3(xy.x,xy.y,0.0)*w.z;
		NORMAL=normalize(mat3(VIEW_MATRIX)*(n+bump*0.68));
		float strata=sin(local_pos.y*3.3+local_pos.z*0.31+local_pos.x*0.4);
		float damp=texture(noise_map,local_pos.xz*0.075+vec2(0.51,0.23)).r;
		float crevice=smoothstep(-0.94,-0.55,strata);
		float moss=smoothstep(0.26,0.67,n.y+(damp-0.5)*0.6)*(1.0-smoothstep(0.8,3.8,local_pos.y));
		vec3 stone=rock*vec3(0.96,1.04,1.09)*(0.82+0.31*crevice)*(0.66+0.42*smoothstep(-0.2,2.4,local_pos.y));
		ALBEDO=mix(stone,stone*vec3(0.67,0.90,0.45),moss*0.59);
	} else if (winter && material<0.7) {
		float detail = texture(soil,local_pos.xz*0.25).g;
		float drift = texture(soil,local_pos.xz*vec2(0.12,0.04)).r;
		float rim = smoothstep(0.03,0.86,local_pos.y);
		float edge = smoothstep(5.7,6.7,abs(local_pos.x)+0.4*detail);
		ALBEDO = tint*(vec3(0.44,0.49,0.57)+0.08*rim+detail*0.52+drift*0.34)*(0.63+0.37*edge);
		vec2 grain = texture(stone_normal,local_pos.xz*0.68).xy*2.0-1.0;
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grain.x,0.0,grain.y)*0.23);
	} else if (material < 0.7) {
		vec3 mulch = texture(soil,local_pos.xz*0.25).rgb;
		float edge = smoothstep(5.7,12.0,abs(local_pos.x));
		float damp=texture(soil,local_pos.xz*0.047).r;
		float patches=smoothstep(0.10,0.29,damp+0.04*sin(local_pos.z*0.13));
		vec3 moss=mulch*vec3(0.67,0.93,0.55);
		vec3 earth=mulch*vec3(0.83,0.72,0.59);
		ALBEDO=mix(earth,moss,patches)*(0.71+0.29*tint)*(0.86-0.27*edge);
		if (!street) {
			float macro=texture(noise_map,local_pos.xz*0.022+vec2(0.31,0.17)).r;
			drainage=smoothstep(0.22,0.76,macro);
			float ref=OUTPUT_IS_SRGB ? 0.43 : pow(0.43,2.2);
			root_ao=clamp(max(tint.g,tint.r)/ref,0.53,1.0);
			float meadow=smoothstep(0.32,0.69,macro*0.7+patches*0.3);
			ALBEDO=mix(earth*0.86,moss*1.09,meadow)*(0.76+0.24*tint)*(0.87-0.25*edge)*(0.60+0.40*root_ao);
		}
	} else {
		ALBEDO = tint*0.77;
	}
	float fade=1.0-smoothstep(24.0,70.0,length(VERTEX));
	vec2 uv=material<0.2 ? vec2(local_pos.z+local_pos.x*0.45,-local_pos.y+local_pos.z*0.11)*0.23 : local_pos.xz*0.25;
	vec4 pbr=sample_surface(uv,material<0.2 ? 7 : 5);
	AO=mix(1.0,pbr.a,0.65*fade)*root_ao;
	ROUGHNESS=mix(0.92,clamp(pbr.b,0.65,0.97),0.66*fade);
	if (!winter && material>=0.2 && material<0.7) {
		if (!street) ROUGHNESS=mix(0.77,0.98,drainage);
		NORMAL=surface_normal(NORMAL,VERTEX,uv,pbr.rg*2.0-1.0,0.72*fade);
	}
	// Saturated low ground drains slower. The river above is unaffected.
	float film=dampness*(0.92-0.27*drainage)*(0.7+0.30*pbr.a);
	ALBEDO*=1.0-0.36*film;
	ROUGHNESS=mix(ROUGHNESS,material<0.2 ? 0.29 : 0.48,film);
	if (winter && material>=0.2 && material<0.7) {
		// Wind-packed snow and matte powder; subtle grains, not glitter.
		float drift=texture(soil,local_pos.xz*0.31).r;
		ROUGHNESS=mix(0.68,0.96,smoothstep(0.12,0.55,drift));
	}
	}
}
