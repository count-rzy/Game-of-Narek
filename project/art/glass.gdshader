shader_type spatial;
render_mode cull_disabled, unshaded, depth_prepass_alpha;
#include "dent.gdshaderinc"
#include "reflect.gdshaderinc"
#include "photo_reflect.gdshaderinc"
uniform bool premium=false;
uniform bool kx81=false;
uniform sampler2D pines : source_color, filter_linear_mipmap, repeat_enable;
uniform float travel;
uniform bool indoor = false;
uniform float wetness = 0.0;
uniform float weather_cloud = 0.0;
uniform float roof_height = 1.4;
varying vec3 panel;
void vertex() {
	panel = VERTEX;
	if(kx81) crumple(VERTEX);
}
void fragment() {
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float h = smoothstep(0.92,roof_height,panel.y);
	float edge = abs(panel.x);
	float fresnel=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),4.0);
	ALPHA=0.54+0.36*fresnel;
	if(premium) {
		// Thin tinted automotive glass. Reflection increases at grazing angles,
		// while the real seats, dash and parcel shelf remain visible through it.
		ALPHA=0.35+0.52*fresnel;
		vec3 reflected=photo_reflection(ray,1.3);
		if(route!=0) reflected=mix(reflected,reflected_landscape(ray,travel,pines),0.45);
		else {
			vec2 uv=vec2(ray.x*1.42+ray.z*0.48+travel,clamp(1.02-ray.y,0.003,0.997));
			float trees=texture(pines,uv,1.1).a*smoothstep(0.0,0.54,abs(ray.x));
			reflected=mix(reflected,vec3(0.031,0.049,0.039),trees*0.82);
		}
		if(indoor) {
			float strip=1.0-smoothstep(0.035,0.16,abs(ray.y-0.30+0.13*ray.x));
			float second=1.0-smoothstep(0.05,0.26,abs(ray.y-0.68));
			reflected=vec3(0.035,0.052,0.066)+vec3(0.48,0.66,0.78)*strip+vec3(0.23,0.24,0.21)*second;
		}
		// Bright sky at a low chase angle: distinguish curved rear glass.
		float rear=smoothstep(0.72,1.22,panel.z)*(1.0-smoothstep(0.62,0.73,abs(panel.x)));
		vec3 daylight=route==2?vec3(0.48,0.29,0.17):(route==1?vec3(0.44,0.58,0.72):vec3(0.32,0.45,0.53));
		float sweep=smoothstep(0.05,0.52,ray.y+0.25)*(0.5+0.5*smoothstep(0.81,1.29,panel.y));
		float sky_strip=rear*(1.0-smoothstep(0.045,0.20,abs(ray.y+0.18*ray.x-0.12)));
		if(indoor) daylight=vec3(0.39,0.52,0.64);
		reflected=mix(reflected,daylight,0.18+0.21*sweep);
		ALPHA+=rear*(0.06+0.12*sky_strip);
		ALBEDO=vec3(0.025,0.041,0.052)+reflected*(0.25+0.52*fresnel)+daylight*sky_strip*0.34;
	} else if (indoor) {
		float strip = smoothstep(0.95,1.0,cos(ray.x*14.0+ray.z*5.0+panel.z));
		ALBEDO = vec3(0.012,0.028,0.044)*(1.0+h)+vec3(0.135,0.181,0.215)*strip;
	} else if (route!=0) {
		// Give the low-poly backlight a continuous, gently bowed reflection.
		if (panel.z>0.63 && edge<0.75) {
			ray = normalize(vec3(ray.x+panel.x*1.08,ray.y*0.4-0.27+h*0.46-edge*edge*0.26,ray.z));
		}
		vec3 scene = reflected_landscape(ray,travel,pines);
		ALBEDO = vec3(0.008,0.014,0.026)+scene*vec3(0.107,0.127,0.154)*(0.62+0.38*h);
	} else {
		float horizon = 0.36+0.62*h;
		float slide = mix(panel.x,panel.z,step(0.79,edge));
		vec2 uv = vec2(1.15*slide+ray.x*0.8+sign(panel.x)*travel,1.08-h*0.84-edge*0.45);
		float trees = texture(pines,uv).a*smoothstep(0.2,0.73,edge);
		vec3 reflection = mix(vec3(0.077,0.127,0.15),vec3(0.025,0.047,0.067),h);
		reflection += vec3(0.12,0.075,0.042)*smoothstep(0.31,0.84,-panel.x);
		ALBEDO = reflection*(1.0-0.66*trees)*horizon + vec3(0.003,0.005,0.008);
	}
	if(kx81){
		ALPHA=0.80+0.17*fresnel;
		if(!indoor) {
			ALBEDO=mix(ALBEDO,vec3(0.09,0.13,0.17)+ALBEDO*0.21,weather_cloud*0.32);
		}
		ALBEDO=ALBEDO*0.56;
		if(!indoor && route!=1 && wetness>0.0) {
			// Project along both sloping panes. Anchor beads to the car and fade
			// subpixel highlights before they can shimmer in the chase camera.
			vec2 grid=vec2(panel.x+panel.z*0.54,panel.y-0.50*abs(panel.z))*vec2(29.0,35.0);
			vec2 pixel=fwidth(grid);
			float footprint=max(pixel.x,pixel.y);
			vec3 seed=fract(floor(grid).xyx*vec3(0.1031,0.11369,0.13787));
			seed+=dot(seed,seed.yzx+19.19);
			seed=fract((seed.xxy+seed.yzz)*seed.zyx);
			vec2 g=(fract(grid)-mix(vec2(0.22),vec2(0.78),seed.xy))*vec2(1.0,0.76);
			float radius=0.08+0.09*seed.z;
			float blur=clamp(0.5*footprint,0.01,0.16);
			float bead=1.0-smoothstep(radius-blur,radius+blur,length(g));
			bead*=step(0.48,seed.z)*wetness*(1.0-smoothstep(0.38,0.85,footprint));
			ALBEDO+=vec3(0.23,0.31,0.36)*bead*(0.18+0.34*smoothstep(-radius,radius,g.y));
			ALPHA=mix(ALPHA,1.0,wetness*0.16+bead*0.36);
		}
	}
	if (!kx81 && panel.z>0.66 && abs(panel.x)<0.67 && roof_height<1.45) {
		float heater = smoothstep(0.94,1.0,cos(panel.z*56.0))*(1.0-smoothstep(0.004,0.014,abs(dFdx(panel.x))));
		ALBEDO *= 1.0-0.19*heater;
		if(premium) ALBEDO+=vec3(0.07,0.045,0.025)*heater;
	}
}
