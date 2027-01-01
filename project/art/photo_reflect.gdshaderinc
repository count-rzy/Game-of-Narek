// Existing licensed panoramic photographs, already resident for each route.
// Match the sky shader's horizon and solar azimuth without a live cubemap pass.
uniform sampler2D sky_alpine : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D sky_winter : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D sky_japan : source_color,filter_linear_mipmap,repeat_enable;
vec3 photo_reflection(vec3 d,float lod) {
	d=normalize(d);
	float shift=route==1 ? 0.435 : (route==2 ? 0.330 : 0.453);
	vec2 uv=vec2(fract(atan(d.z,d.x)/TAU+0.5+shift),clamp(0.475+(acos(clamp(d.y,-1.0,1.0))/PI-0.5)*1.35,0.0,1.0));
	vec3 photo=textureLod(sky_alpine,uv,lod).rgb;
	if(route==1) photo=textureLod(sky_winter,uv,lod).rgb;
	if(route==2) photo=textureLod(sky_japan,uv,lod).rgb;
	vec3 ground=route==1?vec3(0.18,0.24,0.29):(route==2?vec3(0.12,0.086,0.064):vec3(0.072,0.084,0.055));
	return mix(ground,photo,smoothstep(-0.19,0.11,d.y));
}
