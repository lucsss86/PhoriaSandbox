shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(0.91,0.91,0.91,1.0);
uniform vec4 grid_color : source_color = vec4(0.84,0.85,0.86,1.0);
uniform sampler2D surface_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool textured = false;
uniform bool grid = true;
uniform float tiles_per_metre : hint_range(0.1,16.0) = 1.0;
uniform float rotation_angle = 0.0;
uniform float roughness_value = 0.9;
uniform float metallic_value = 0.0;
uniform int shading = 0;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec2 rotated(vec2 p) {
    float c=cos(rotation_angle), s=sin(rotation_angle);
    return mat2(vec2(c,s),vec2(-s,c))*p*tiles_per_metre;
}
vec3 sample_surface(vec2 p) {
    vec2 uv = rotated(p);
    if (textured) { return texture(surface_texture,uv).rgb*tint.rgb; }
    vec2 dist = abs(fract(uv-0.5)-0.5);
    vec2 width = max(fwidth(uv),vec2(0.001));
    vec2 line = 1.0-smoothstep(vec2(0.025)-width,vec2(0.025)+width,dist);
    return mix(tint.rgb,grid_color.rgb,grid?max(line.x,line.y):0.0);
}
void fragment() {
    vec3 weights = pow(abs(normalize(world_normal)),vec3(8.0));
    weights /= max(dot(weights,vec3(1.0)),0.0001);
    vec3 col = sample_surface(world_pos.yz)*weights.x+sample_surface(world_pos.xz)*weights.y+sample_surface(world_pos.xy)*weights.z;
    ALBEDO=col;
    ROUGHNESS=roughness_value; METALLIC=metallic_value;
    if (shading==2) { EMISSION=col; ALBEDO=vec3(0.0); }
}
void light() {
    float ndl = max(dot(NORMAL,LIGHT),0.0);
    if (shading==1) { ndl = floor(ndl*3.0+0.001)/3.0; }
    if (shading!=2) { DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * ndl / PI; }
}
