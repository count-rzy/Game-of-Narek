shader_type spatial;
render_mode cull_disabled;
#include "../world/pbr.gdshaderinc"

uniform int surface_kind = 3;
uniform vec4 material_tint : source_color = vec4(1.0);
uniform vec2 material_scale = vec2(0.62, 0.62);
uniform float material_rough = 0.7;
uniform float material_metal = 0.0;
uniform float weathering = 0.5;
uniform float normal_strength = 0.52;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	vec3 axis = abs(normalize(local_normal));
	vec2 projection = axis.y > 0.62 ? local_pos.xz : (axis.x > axis.z ? local_pos.zy : local_pos.xy);
	vec2 uv = projection * material_scale;
	vec4 pbr = sample_surface(uv, surface_kind);
	float grain = sample_surface_color(uv, surface_kind);
	float broad = sample_surface_color(uv * 0.17 + vec2(0.31,0.67),surface_kind);
	float low = (1.0-smoothstep(0.1,1.6,local_pos.y))*weathering;
	float stain = smoothstep(0.31,0.65,broad);
	// Worn painted steel / real concrete from the existing licensed atlas.
	// Small irregularities, restrained colour shifts and dark floor junctions.
	ALBEDO = COLOR.rgb * material_tint.rgb * mix(1.0,0.58 + 0.84 * grain,weathering);
	ALBEDO *= mix(1.0,0.79+0.31*stain,weathering);
	ALBEDO *= 1.0-low*0.20;
	ROUGHNESS = clamp(mix(material_rough,pbr.b,weathering*0.55),0.25,0.98);
	METALLIC = material_metal;
	SPECULAR = 0.37;
	AO = mix(1.0,pbr.a,weathering*0.65);
	NORMAL = surface_normal(NORMAL,VERTEX,uv,pbr.rg*2.0-1.0,weathering*normal_strength);
}
