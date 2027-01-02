shader_type sky;
uniform sampler2D panorama : source_color,filter_linear_mipmap,repeat_enable;
uniform int route;
uniform vec2 solar_uv;
uniform vec3 solar_dir;
uniform float overcast=0.0;
void sky(){
	vec3 d=normalize(EYEDIR);
	float desired=atan(solar_dir.z,solar_dir.x)/TAU+0.5;
	float v=acos(clamp(d.y,-1.0,1.0))/PI;
	// Preserve the photographic horizon; gently open up the upper clouds in the chase camera.
	float sky_v=clamp(0.475+(v-0.5)*1.35,0.0,1.0);
	vec2 uv=vec2(fract(atan(d.z,d.x)/TAU+0.5+solar_uv.x-desired),sky_v);
	vec3 photo=texture(panorama,uv).rgb;
	// The upper hemisphere is a real photograph, aligned to the scene light.
	// Lower hemisphere gives subdued fill without a mirrored ground appearance.
	float ground=smoothstep(0.0,0.25,-d.y);
	photo=mix(photo,route==1?vec3(0.18,0.20,0.23):vec3(0.085,0.09,0.075),ground);
	vec3 tint=route==2?vec3(1.28,0.88,0.73):(route==1?vec3(0.91,1.0,1.10):vec3(1.02,1.0,0.97));
	float alignment=max(0.0,dot(d,solar_dir));
	float glow=pow(alignment,22.0);
	vec3 air=route==2?vec3(0.15,0.052,0.019):vec3(0.075,0.059,0.031);
	vec3 clear=photo*tint*0.70+air*glow*(route==1?0.12:0.40);
	float luma=dot(photo,vec3(0.2126,0.7152,0.0722));
	vec3 storm=vec3(0.085+0.44*luma)*vec3(0.83,0.95,1.08);
	storm=mix(storm,vec3(0.10,0.13,0.16),ground);
	COLOR=mix(clear,storm,overcast);
}
