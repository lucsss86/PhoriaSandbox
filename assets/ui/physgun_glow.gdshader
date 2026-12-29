shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float charge : hint_range(0,1) = 0.;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(UV*2.-1.);
	float soft=pow(max(0.,1.-r),2.7);
	ALBEDO=vec3(1.,.36,.055);
	EMISSION=vec3(1.,.24,.025)*.6;
	ALPHA=soft*charge*.72;
}
