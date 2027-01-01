shader_type spatial;
render_mode cull_disabled;
#include "shape.gdshaderinc"
uniform sampler2D crowns : source_color, filter_linear_mipmap, repeat_disable;
uniform bool winter;
uniform sampler2D boughs : source_color,filter_linear_mipmap,repeat_disable;
void vertex() {
	shape(VERTEX, NORMAL);
}
void fragment() {
	if(COLOR.a<0.3) {
		if(COLOR.a<0.12) {
			ALBEDO=COLOR.rgb;
			if(!OUTPUT_IS_SRGB) ALBEDO=pow(ALBEDO,vec3(2.2));
			ALPHA=1.0;
		} else {
			vec4 needles=texture(boughs,UV);
			ALBEDO=needles.rgb*COLOR.rgb;
			ALPHA=needles.a;
			if(winter) {
				float snow=smoothstep(0.07,0.23,needles.g)*(0.48+0.40*float(FRONT_FACING));
				ALBEDO=mix(ALBEDO*0.56,vec3(0.64,0.76,0.86),snow);
			}
		}
		ALPHA_SCISSOR_THRESHOLD=0.42;
		ROUGHNESS=0.94;
		SPECULAR=0.22;
		BACKLIGHT=ALBEDO*0.24;
	} else {
	vec4 pine = texture(crowns, UV);
	ALPHA = pine.a;
	ALPHA_SCISSOR_THRESHOLD = 0.44;
	float light = 0.67+0.55*(1.0-UV.y);
	ALBEDO = pine.rgb*COLOR.rgb*light;
	BACKLIGHT = ALBEDO * vec3(0.7,0.49,0.17);
	if (winter) {
		// Snow sits on the exposed tips. Keep the underside of each spray dark.
		vec4 under = texture(crowns,UV+vec2(0.0,0.004));
		float exposed = pine.g+0.43*(pine.g-under.g)+0.035*(1.0-UV.y);
		float snow = smoothstep(0.062,0.173,exposed);
		float branch = fract(2.0*UV.x)-0.5;
		float open_sky = clamp(0.55+0.53*(1.0-UV.y)+abs(branch)*0.38,0.42,1.0);
		vec3 pine_green = pine.rgb*vec3(0.49,0.85,0.84);
		ALBEDO = mix(pine_green,vec3(0.71,0.84,0.98),snow)*COLOR.rgb*open_sky;
		// A rounded crown catches rim light without exposing the crossed planes.
		vec3 n = normalize(vec3(branch*2.9,0.41+snow*0.65,0.64));
		NORMAL = n;
		BACKLIGHT = ALBEDO*0.24;
		ALPHA_SCISSOR_THRESHOLD = 0.36;
	}
	ROUGHNESS = 0.92;
	}
}
