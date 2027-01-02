shader_type spatial;
render_mode cull_disabled;
uniform sampler2D rock : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D rock_normal : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D soil : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap,repeat_enable;
uniform bool snow_route = false;
varying vec3 land;
varying vec3 local_normal;

void vertex(){
	land=VERTEX;
	local_normal=NORMAL;
}

void fragment(){
	vec3 n=normalize(local_normal);
	vec3 weights=pow(abs(n),vec3(4.0));
	weights/=max(dot(weights,vec3(1.0)),0.001);
	float near_range=COLOR.r;
	// Rock coordinates remain anchored to the geometry when the road origin
	// shifts. Oblique strata shear with height rather than repeating bands.
	float broad=texture(noise_map,land.xz*0.006+vec2(0.17,0.29)).r;
	float wind=texture(noise_map,(land.xz+land.y*vec2(-0.44,0.73))*0.026).r;
	vec3 p=vec3(land.x+0.26*land.y,land.y*1.23,land.z-0.13*land.y)*0.114;
	vec3 stone=texture(rock,p.yz).rgb*weights.x+
		texture(rock,p.xz).rgb*weights.y+texture(rock,p.xy).rgb*weights.z;
	float fracture=texture(rock,vec2(land.x+land.z*0.33,land.y*0.83-land.z*0.14)*0.038).r;
	vec3 soil_sample=texture(soil,land.xz*0.075).rgb;
	float steep=1.0-clamp(n.y,0.0,1.0);
	float seams=sin(land.y*0.61+land.z*0.13+land.x*0.09+broad*8.0);
	float shelves=smoothstep(0.35,0.78,steep+(wind-0.5)*0.24);
	float cliff=smoothstep(0.18,0.52,steep+(broad-0.5)*0.26+smoothstep(63.0,145.0,land.y)*0.25);
	float tree_line=1.0-smoothstep(51.0,102.0,land.y+(broad-0.5)*40.0);
	float woodland=tree_line*(1.0-cliff)*smoothstep(0.24,0.56,wind);
	vec3 face=vec3(0.058,0.063,0.065)+stone*vec3(0.76,0.77,0.76);
	face*=0.65+0.49*fracture+0.32*wind;
	face*=1.0-shelves*0.19*(1.0-smoothstep(-0.85,-0.26,seams));
	vec3 pasture=vec3(0.057,0.078,0.039)+soil_sample*vec3(0.55,0.74,0.39);
	vec3 canopy=vec3(0.019,0.048,0.027)*(0.72+wind*0.78)+soil_sample*vec3(0.18,0.32,0.18);
	vec3 surface=mix(mix(pasture,canopy,woodland*0.91),face,cliff);
	float snow=0.0;
	if(snow_route){
		// Snow lies in sheltered shelves/gullies while steep fractured
		// stone stays exposed. White peaks are no longer smooth blobs.
		float pockets=(broad-0.5)*0.31+(wind-0.5)*0.21;
		snow=smoothstep(0.42,0.79,n.y+pockets+(fracture-0.14)*0.48);
		snow=max(snow,smoothstep(106.0,188.0,land.y+wind*33.0)*smoothstep(0.48,0.82,n.y)*0.8);
		vec3 slate=face*vec3(0.77,0.85,1.02)+vec3(0.009,0.015,0.026);
		vec3 ice=vec3(0.70,0.76,0.80)*(0.76+0.22*fracture+0.18*wind);
		surface=mix(slate,ice,snow);
	}else{
		float scree=smoothstep(86.0,158.0,land.y+(wind-0.5)*20.0)*(1.0-woodland);
		surface=mix(surface,face*vec3(1.08,1.06,1.0),scree*0.32);
	}
	// Colour temperatures separate the massifs. Atmospheric fog then
	// provides real depth, without a painted wall or heavy emissive veil.
	vec3 cool=vec3(0.070,0.097,0.115);
	float aerial=(1.0-near_range)*0.10;
	surface=mix(surface,cool,aerial);
	ALBEDO=surface;
	// Tangent-space detail projected across all three faces. Reproject onto
	// the actual smooth geometric normal so the light follows the cliff.
	vec3 sx=texture(rock_normal,p.yz).xyz*2.0-1.0;
	vec3 sy=texture(rock_normal,p.xz).xyz*2.0-1.0;
	vec3 sz=texture(rock_normal,p.xy).xyz*2.0-1.0;
	vec3 bump=vec3(0.0,sx.x,sx.y)*weights.x+
		vec3(sy.x,0.0,sy.y)*weights.y+vec3(sz.x,sz.y,0.0)*weights.z;
	bump-=n*dot(bump,n);
	float strength=mix(0.13,0.38,cliff)*(1.0-0.72*snow);
	NORMAL=normalize(mat3(VIEW_MATRIX)*(n+bump*strength));
	ROUGHNESS=clamp(mix(0.92,0.79,cliff)+0.09*(wind-0.5)+snow*0.10,0.70,0.98);
	SPECULAR=mix(0.17,0.29,cliff)*(1.0-0.43*snow);
}
