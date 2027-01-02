shader_type spatial;
render_mode cull_disabled;
uniform float dampness = 0.0;
#include "shape.gdshaderinc"
uniform sampler2D crowns : source_color, filter_linear_mipmap, repeat_disable;
uniform bool winter;
uniform sampler2D bark : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D boughs : source_color,filter_linear_mipmap,repeat_disable;
void vertex() {
	shape(VERTEX, NORMAL);
}
void fragment() {
	if(COLOR.a<0.3) {
		if(COLOR.a<0.12) {
			ALBEDO=texture(bark,UV).rgb*COLOR.rgb;
			ALPHA=1.0;
		} else {
			vec4 needles=texture(boughs,UV);
			ALBEDO=needles.rgb*COLOR.rgb;
			ALPHA=needles.a;
			if(winter) {
				float snow=smoothstep(0.10,0.27,needles.g)*(0.30+0.48*float(FRONT_FACING));
				ALBEDO=mix(ALBEDO*0.56,vec3(0.62,0.68,0.72),snow);
			}
		}
		ALPHA_SCISSOR_THRESHOLD=0.43;
		ROUGHNESS=0.94;
		SPECULAR=0.22;
		BACKLIGHT=ALBEDO*0.24;
	} else {
	vec4 pine = texture(crowns, UV);
	ALPHA = pine.a;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	float light = 0.83+0.27*(1.0-UV.y);
	ALBEDO = pine.rgb*COLOR.rgb*light;
	BACKLIGHT = ALBEDO * 0.18;
	if (winter) {
		// Snow sits on the exposed tips. Keep the underside of each spray dark.
		vec4 under = texture(crowns,UV+vec2(0.0,0.004));
		float exposed = pine.g+0.43*(pine.g-under.g)+0.035*(1.0-UV.y);
		float snow = smoothstep(0.075,0.25,exposed)*0.83;
		float branch = fract(2.0*UV.x)-0.5;
		float open_sky = clamp(0.55+0.53*(1.0-UV.y)+abs(branch)*0.38,0.42,1.0);
		vec3 pine_green = pine.rgb*vec3(0.58,0.76,0.67);
		ALBEDO = mix(pine_green,vec3(0.68,0.73,0.78),snow)*COLOR.rgb*open_sky;
		// A rounded crown catches rim light without exposing the crossed planes.
		vec3 n = normalize(vec3(branch*2.9,0.41+snow*0.65,0.64));
		NORMAL = n;
		BACKLIGHT = ALBEDO*0.24;
		ALPHA_SCISSOR_THRESHOLD = 0.32;
	}
	ROUGHNESS = 0.92;
	}
	ALBEDO *= 1.0-0.18*dampness;
	ROUGHNESS -= dampness*0.31;
	BACKLIGHT *= 1.0-0.12*dampness;
}
