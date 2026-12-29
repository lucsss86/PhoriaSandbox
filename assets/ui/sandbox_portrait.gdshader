shader_type canvas_item;
render_mode unshaded;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float alpha = 1.0 - smoothstep(0.96,1.0,length(p));
	vec4 model = texture(TEXTURE,UV);
	vec3 bg = mix(vec3(.10,.15,.20),vec3(.30,.39,.45),clamp(1.0-length(p+vec2(.12,.22)),0.,1.));
	COLOR = vec4(mix(bg,model.rgb,model.a),alpha);
}
