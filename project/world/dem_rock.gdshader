shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_burley;
uniform sampler2D terrain_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D terrain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D terrain_roughness : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool winter = false;
varying vec3 local_pos;
varying vec3 local_normal;
void vertex() {
    local_pos = VERTEX;
    local_normal = NORMAL;
}
void fragment() {
    vec3 n = normalize(local_normal);
    vec3 w = pow(abs(n),vec3(4.0));
    w /= max(dot(w,vec3(1.0)),0.001);
    // Object-space projection avoids vertical smearing on cliff faces.
    vec3 p = local_pos * 0.075;
    vec3 rock = texture(rock_detail,p.yz).rgb*w.x
              + texture(rock_detail,p.xz).rgb*w.y
              + texture(rock_detail,p.xy).rgb*w.z;
    float rock_l = dot(rock,vec3(0.2126,0.7152,0.0722));
    vec3 base = texture(terrain_color,UV).rgb;
    float cliff = smoothstep(0.18,0.64,1.0-abs(n.y));
    float detail = clamp(0.65 + rock_l*2.1,0.62,1.55);
    vec3 cliff_color = rock*(winter ? vec3(0.72,0.82,0.95) : vec3(1.03,1.00,0.88));
    float exposed = winter ? cliff*0.65 : cliff*0.50;
    ALBEDO = mix(base*mix(1.0,detail,0.45),cliff_color,exposed);
    NORMAL_MAP=texture(terrain_normal,UV).rgb;
    NORMAL_MAP_DEPTH=0.56;
    ROUGHNESS=clamp(texture(terrain_roughness,UV).r,0.87,1.0);
    METALLIC=0.0;
    SPECULAR=0.0;
}
