shader_type spatial;
render_mode unshaded, fog_disabled;
void fragment() {
	vec2 v = abs(UV-0.5)*2.0;
	ALBEDO = vec3(0.009,0.004,0.013);
	ALPHA = 0.86*(1.0-smoothstep(0.55,1.0,length(v*v)));
}
