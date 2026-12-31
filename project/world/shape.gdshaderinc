// Local geometry extends from z=0 to -span. Coefficients change only
// when the sector is recycled, so no buffers are rebuilt while driving.
uniform vec4 bend;
uniform vec4 rise;
uniform float span;
vec2 curve_at(float t) {
	vec4 powers = vec4(1.0, t, t*t, t*t*t);
	return vec2(dot(bend,powers),dot(rise,powers));
}
void shape(inout vec3 vertex, inout vec3 normal) {
	float t = -vertex.z/span;
	vertex.xy += curve_at(t);
	vec4 deriv = vec4(0.0,1.0,2.0*t,3.0*t*t);
	normal.z += dot(normal.xy, vec2(dot(bend,deriv),dot(rise,deriv))) / span;
	normal = normalize(normal);
}
