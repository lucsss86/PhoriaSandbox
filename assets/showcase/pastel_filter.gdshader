shader_type canvas_item;
// Viewport-only grading, deliberately no screen read or extra render target.
void fragment(){
	vec4 source = texture(TEXTURE, UV);
	vec3 c = source.rgb;
	float lum = dot(c,vec3(0.2126,0.7152,0.0722));
	c = mix(c,vec3(lum),0.075);
	c = (c-0.5)*0.94+0.5;
	float dark = 1.0-smoothstep(0.12,0.62,lum);
	c += vec3(-0.018,0.003,0.035)*dark;
	c = mix(c,vec3(0.91,0.93,0.97),0.025);
	COLOR = vec4(clamp(c,0.0,1.0),source.a);
}
