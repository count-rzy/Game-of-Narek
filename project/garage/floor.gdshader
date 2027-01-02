shader_type spatial;
#include "../world/pbr.gdshaderinc"
uniform sampler2D aggregate : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 local;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(0.1031,0.11369,0.13787));
	q += dot(q,q.yzx + 19.19);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
float blot(vec2 p, vec2 center, vec2 scale, float rough) {
	vec2 v=(p-center)/scale;
	float n=noise(p*7.2)*0.7+noise(p*23.0)*0.3;
	return 1.0-smoothstep(0.30,1.04,length(v)+(n-0.5)*rough);
}

void vertex() { local=VERTEX; }
void fragment() {
	vec2 p = local.xz;
	vec2 uv = p*0.62;
	float grain = sample_surface_color(uv,3);
	float grit = texture(aggregate,p*0.41).r;
	float micro = texture(aggregate,p*1.32+vec2(0.32,0.17)).r;
	vec4 mat = sample_surface(uv,3);
	float broad = noise(p*0.59);
	float smudge = noise(p*2.1);
	vec3 concrete = vec3(0.073,0.082,0.083);
	concrete *= (0.42+grain*1.16)*(0.66+broad*0.51);
	concrete *= (0.78 + grit*1.20) * (0.89 + micro*0.34);
	// Saw-cut slab joints; no glossy coloured tile grid.
	vec2 seam = abs(fract((p+vec2(0.4,0.18))/vec2(2.8,2.4)+0.5)-0.5);
	float joint = 1.0-smoothstep(0.002,0.008,min(seam.x,seam.y));
	concrete *= 1.0-0.48*joint;
	// Wheel paths, old fluid stains and cleaning variation are deliberately subtle.
	float track = exp(-pow((abs(p.x)-0.9)*8.0,2.0)) * (0.19+0.44*noise(vec2(p.y*0.75,p.x*6.1)));
	float oil = max(blot(p,vec2(-0.22,-0.48),vec2(0.61,0.87),0.54),blot(p,vec2(2.24,-2.37),vec2(0.47,0.29),0.6));
	oil=max(oil,blot(p,vec2(-3.65,-3.48),vec2(0.98,0.48),0.75));
	oil=max(oil,blot(p,vec2(-2.31,1.97),vec2(0.66,0.40),0.89)*0.64);
	oil=max(oil,blot(p,vec2(1.87,3.1),vec2(0.44,0.25),1.1)*0.55);
	float curved = abs(p.x-0.45*sin(p.y*0.43))-1.18;
	track=max(track,exp(-pow(curved*6.4,2.0))*smoothstep(0.67,1.8,p.y)*(0.18+0.41*smudge));
	oil *= 0.53+smudge*0.47;
	concrete *= 1.0-0.34*track-0.46*oil;
	// Dark contact band directly below the car, plus the real key-light shadow.
	float contact = exp(-pow(abs(p.x)*1.15,4.0)-pow(abs(p.y)*0.43,4.0));
	concrete *= 1.0-0.33*contact;
	// Original, worn industrial paint markings rather than a neon circle.
	float side = (1.0-smoothstep(0.023,0.046,abs(abs(p.x)-2.75))) * (1.0-smoothstep(3.80,3.88,abs(p.y)));
	float end = (1.0-smoothstep(0.025,0.045,abs(abs(p.y)-3.84))) * (1.0-smoothstep(0.48,0.54,abs(abs(p.x)-2.27)));
	float paint = max(side,end)*(0.55+0.45*smoothstep(0.26,0.64,noise(p*37.0)));
	concrete = mix(concrete,vec3(0.49,0.33,0.072)*(0.7+0.3*grain),paint*0.84);
	ALBEDO=concrete;
	ROUGHNESS=clamp(mix(0.69,mat.b,0.45)-oil*0.12-paint*0.11,0.48,0.94);
	METALLIC=0.02;
	SPECULAR=0.30;
	AO=mix(1.0,mat.a,0.6)*(1.0-contact*0.15);
	NORMAL=surface_normal(NORMAL,VERTEX,uv,mat.rg*2.0-1.0,0.54);
}
