shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

uniform vec3 sun_direction;
uniform bool winter;
uniform float overcast=0.0;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
varying vec2 light_uv;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.0,1.0);
	vec4 sun_clip = PROJECTION_MATRIX*VIEW_MATRIX*vec4(sun_direction,0.0);
	light_uv = sun_clip.xy/sun_clip.w*0.5+0.5;
}

void fragment() {
	vec2 offset = SCREEN_UV-light_uv;
	vec2 aspect = vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.0);
	float radius = length(offset*aspect);
	float haze = 0.0;
	float streak = 0.0;
	// The reverse-Z sky has zero depth. Sample the actual silhouette between
	// the sun and this pixel so eaves, poles, trees and gates cut into the light.
	if (radius<0.45) {
		float phase = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00584))));
		float visibility = 0.0;
		for (int i=0;i<10;i++) {
			float f = (float(i)+phase)*0.1;
			vec2 probe = light_uv+offset*(0.035+0.965*f*f);
			float depth = textureLod(depths,probe,0.0).r;
			visibility += (1.0-step(0.00002,depth))*(1.0-f*0.70);
		}
		visibility = clamp(visibility/6.5,0.0,1.0);
		float fade = 1.0-smoothstep(0.22,0.45,radius);
		haze = visibility*fade*exp(-radius*6.2)*(winter ? 0.17 : 0.27);
		streak = visibility*fade*exp(-140.0*abs(offset.y)-radius*10.0)*0.097;
	}
	float vignette = 0.25*smoothstep(0.27,0.72,length(SCREEN_UV-0.5));
	float opacity = haze+streak+vignette;
	vec3 tint = winter ? vec3(1.18,0.82,0.54) : vec3(1.4,0.62,0.13);
	ALBEDO = (tint*(haze+streak)+vec3(0.006,0.008,0.018)*vignette)/max(opacity,0.001);
	ALPHA = opacity*(1.0-0.87*overcast);
}
