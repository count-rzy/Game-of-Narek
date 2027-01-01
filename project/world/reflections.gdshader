shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled, shadows_disabled;
#include "shape.gdshaderinc"

// A second pass over asphalt only. Follow a reflected ray through the opaque
// depth buffer, refine the first crossing and fade off-screen/disoccluded hits.
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform bool winter;
uniform float weather_wetness=0.0;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
	shape(VERTEX,NORMAL);
	VERTEX.y += 0.0025;
}

vec2 project_point(vec3 pos, vec2 scale) {
	return 0.5-pos.xy*scale/pos.z;
}

float scene_distance(vec2 uv, vec2 depth_range) {
	float d = textureLod(depths,uv,0.0).r;
	return depth_range.x/max(0.00001,d+depth_range.y);
}

void fragment() {
	if (-VERTEX.z>43.0) { discard; }
	float pool = texture(noise_map,p*vec2(0.080,0.040)).r;
	vec2 grit = texture(road_normal,p*vec2(0.32,0.24)).xy*2.0-1.0;
	float frost = abs(abs(abs(p.x)-2.45)-0.82);
	float film = winter ? 1.0-smoothstep(0.08,0.54,frost+0.12*pool) : smoothstep(0.19,0.69,pool+grit.x*0.21);
	film=mix(film,max(film,pool),weather_wetness*(winter?0.25:0.7));
	if (film<0.02) { discard; }
	vec3 n = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grit.x,0.0,grit.y)*(0.055-0.039*film));
	vec3 dir = reflect(normalize(VERTEX),n);
	vec2 scale = vec2(PROJECTION_MATRIX[0].x,PROJECTION_MATRIX[1].y)*0.5;
	vec2 depth_range = vec2(PROJECTION_MATRIX[3].z,PROJECTION_MATRIX[2].z);
	float previous = 0.0;
	float t = 0.28;
	float confidence = 0.0;
	vec2 uv = vec2(0.0);
	// Geometrically increasing steps concentrate precision near the car.
	for (int i=0; i<15; i++) {
		vec3 point = VERTEX+dir*t;
		uv = project_point(point,scale);
		if (max(abs(uv.x-0.5),abs(uv.y-0.5))>=0.5) { break; }
		float dz = -point.z-scene_distance(uv,depth_range);
		if (dz>0.0) {
			for (int k=0; k<3; k++) {
				float mid = 0.5*(previous+t);
				point = VERTEX+dir*mid;
				vec2 probe = project_point(point,scale);
				float error = -point.z-scene_distance(probe,depth_range);
				if (error>0.0) {
					uv = probe;
					t = mid;
					dz = error;
				} else {
					previous = mid;
				}
			}
			confidence = (1.0-smoothstep(0.34,1.3+t*0.065,dz))*smoothstep(0.14,0.5,t);
			break;
		}
		previous = t;
		t = t*1.32+0.14;
	}
	vec2 border = min(uv,1.0-uv);
	confidence *= smoothstep(0.0,0.05,min(border.x,border.y))*(1.0-smoothstep(21.0,43.0,-VERTEX.z));
	ALBEDO = textureLod(scene,uv,0.0).rgb;
	ALPHA = confidence*film*(winter ? 0.18+0.05*weather_wetness : 0.29+0.12*weather_wetness);
}
