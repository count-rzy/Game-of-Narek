shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	// A narrow trailing meniscus gives way to a round bead at the bottom.
	vec2 p = UV * 2.0 - 1.0;
	p.x *= 1.10 + 0.58 * max(0.0, -p.y);
	p.y = (p.y - 0.09) * 1.12;
	float r2 = dot(p,p);
	float mask = 1.0 - smoothstep(0.78, 0.99, r2);
	float rim = smoothstep(0.42, 0.91, r2);
	vec2 offset = -p * (0.009 + 0.016 * rim);
	offset.x *= SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	vec3 water = texture(scene, SCREEN_UV + offset).rgb;
	float glint = 1.0 - smoothstep(0.04, 0.24, length(p + vec2(0.32,0.45)));
	float caustic = smoothstep(0.48,0.84,p.y - p.x*0.16);
	water *= 0.95 - 0.37 * rim;
	water += vec3(0.77,0.90,1.0) * (0.58*glint + 0.36*caustic + 0.08*rim);
	COLOR = vec4(water, mask * COLOR.a * 0.88);
}
