shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool winter;
uniform float squall = 0.0;
uniform float clock;
uniform float travel;
varying float opacity;
varying float flutter;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float phase = s.a*6.2832;
	float angle = clock*(1.0+s.b)+phase;
	float drift = sin(angle)*0.37+sin(clock*0.48+phase);
	// Vary gust amplitude, never multiply absolute time by intensity:
	// otherwise a late squall teleports the entire field of flakes.
	drift += squall*(1.15*sin(clock*0.67+s.g)+0.25*cos(angle*2.3));
	float drop = (winter ? 1.5 : 0.78)*(0.74+0.53*s.a);
	float z = mod(s.b*44.0+travel,44.0)-36.0;
	vec3 centre = vec3((s.r-0.5)*50.0+drift,mod(s.g*16.0-clock*drop,16.0)-2.0,z);
	vec4 eye = MODELVIEW_MATRIX*vec4(centre,1.0);
	opacity = smoothstep(1.1,4.5,-eye.z)*(1.0-smoothstep(25.0,35.0,-eye.z));
	float size = (winter ? 0.058 : 0.09)*(0.55+s.a);
	flutter = cos(angle*1.91);
	vec2 corner = VERTEX.xy;
	if (!winter) {
		corner.x *= 0.36+0.46*abs(flutter);
		corner = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*corner;
	}
	eye.xy += corner*size;
	POSITION = PROJECTION_MATRIX*eye;
}

void fragment() {
	float radius = length(UV*2.0-1.0);
	ALBEDO = winter ? vec3(1.3,1.4,1.5) : vec3(1.5,0.54+0.24*flutter,0.73);
	ALPHA = (1.0-smoothstep(winter ? 0.20 : 0.72,1.0,radius))*opacity*0.88;
}
