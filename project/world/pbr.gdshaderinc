// Packed genuine photographic Poly Haven surface maps. RG = tangent normal XY,
// B = roughness, A = ambient occlusion. Color holds normalized source luminance.
// 8px wrap gutters per tile prevent seams and cross-material mip bleeding.
uniform sampler2D surface_color : filter_linear_mipmap, repeat_disable;
uniform sampler2D surface_pbr : filter_linear_mipmap, repeat_disable;

vec2 surface_coords(vec2 uv, int kind) {
	vec2 cell = vec2(float(kind % 4), float(kind / 4));
	return (cell * 256.0 + 8.0 + fract(uv) * 240.0) / vec2(1024.0, 512.0);
}

vec4 sample_surface(vec2 uv, int kind) {
	vec2 scale = vec2(240.0/1024.0, 240.0/512.0);
	// Cap the mip footprint at the gutter size; detail fades to the average
	// at distance before the lowest atlas levels can mix unrelated materials.
	vec2 dx = clamp(dFdx(uv), vec2(-0.032), vec2(0.032));
	vec2 dy = clamp(dFdy(uv), vec2(-0.032), vec2(0.032));
	return textureGrad(surface_pbr, surface_coords(uv,kind),dx*scale,dy*scale);
}

float sample_surface_color(vec2 uv, int kind) {
	vec2 scale = vec2(240.0/1024.0, 240.0/512.0);
	return textureGrad(surface_color, surface_coords(uv,kind),
		clamp(dFdx(uv),vec2(-0.032),vec2(0.032))*scale,
		clamp(dFdy(uv),vec2(-0.032),vec2(0.032))*scale).r;
}

// Derivative cotangent basis: correct for either wall, horizontal pavement or
// sloped roof, including curved sectors. No per-object tangent buffers needed.
vec3 surface_normal(vec3 n, vec3 pos, vec2 uv, vec2 xy, float strength) {
	vec3 dp1 = dFdx(pos);
	vec3 dp2 = dFdy(pos);
	vec2 duv1 = dFdx(uv), duv2 = dFdy(uv);
	vec3 t = cross(dp2,n)*duv1.x + cross(n,dp1)*duv2.x;
	vec3 b = cross(dp2,n)*duv1.y + cross(n,dp1)*duv2.y;
	float m = max(dot(t,t),dot(b,b));
	if (m < 1e-12) { return n; }
	return normalize(n + (t*xy.x+b*xy.y)*inversesqrt(m)*strength);
}
