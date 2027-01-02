shader_type spatial;
#include "../world/pbr.gdshaderinc"
uniform sampler2D aggregate : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
// Oil, rubber, worn concrete and static contact visibility, unique to this bay.
uniform sampler2D floor_masks : filter_linear_mipmap,repeat_disable;
uniform vec2 car_yaw = vec2(1.0,0.0);
varying vec2 floor_position;

void vertex() { floor_position=VERTEX.xz; }

void fragment() {
	vec2 p = floor_position;
	vec4 masks = texture(floor_masks,p/vec2(20.0,12.0)+0.5);
	vec2 uv = p*0.51;
	vec4 mat = sample_surface(uv,3);
	float grain = sample_surface_color(uv,3);
	float grit = texture(aggregate,mat2(vec2(0.29,0.13),vec2(-0.13,0.29))*p).r;
	float micro = texture(aggregate,p*1.32+vec2(0.32,0.17)).r;
	float wear = masks.b;
	float oil = masks.r;
	vec3 concrete = vec3(0.108,0.114,0.115);
	concrete *= (0.57+grain*0.84)*(0.62+wear*0.74);
	concrete *= (0.78+grit*1.19)*(0.83+micro*0.7);
	vec2 seam = abs(fract((p+vec2(0.4,0.18))/vec2(2.8,2.4)+0.5)-0.5);
	float joint = 1.0-smoothstep(0.001,0.005,min(seam.x,seam.y));
	concrete *= 1.0-0.37*joint;
	concrete *= 1.0-0.40*masks.g;
	concrete = mix(concrete,concrete*vec3(0.31,0.235,0.18),oil);

	// The coupe turns on the spot. Keep the shadow and the four contact
	// patches aligned with the axles, including during touch drags.
	vec2 car = abs(mat2(car_yaw,vec2(-car_yaw.y,car_yaw.x))*p);
	vec2 edge = max(car-vec2(0.64,1.69),vec2(0.0));
	float under = 1.0-smoothstep(0.0,0.66,length(edge));
	float wheels = 1.0-smoothstep(0.28,1.0,length((car-vec2(0.86,1.39))/vec2(0.25,0.25)));
	float visibility = masks.a*(1.0-0.56*under)*(1.0-0.83*wheels);

	float side = (1.0-smoothstep(0.023,0.046,abs(abs(p.x)-2.75)))*(1.0-smoothstep(3.80,3.88,abs(p.y)));
	float end = (1.0-smoothstep(0.025,0.045,abs(abs(p.y)-3.84)))*(1.0-smoothstep(0.48,0.54,abs(abs(p.x)-2.27)));
	float paint = max(side,end)*smoothstep(0.15,0.53,wear*0.56+micro*1.5);
	concrete = mix(concrete,vec3(0.39,0.245,0.058)*(0.7+0.3*grain),paint*0.8);
	ALBEDO = concrete*visibility;
	ROUGHNESS = clamp(mix(0.58,mat.b,0.38)+(wear-0.50)*0.34-oil*0.44-paint*0.08,0.22,0.94);
	METALLIC = 0.02;
	SPECULAR = 0.35;
	AO = mix(1.0,mat.a,0.60)*mix(1.0,visibility,0.46);
	NORMAL = surface_normal(NORMAL,VERTEX,uv,mat.rg*2.0-1.0,0.43-0.30*oil);
}
