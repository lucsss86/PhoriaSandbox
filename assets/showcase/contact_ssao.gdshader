shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool mobile_quality = false;
uniform float radius : hint_range(0.1, 1.0) = 0.36;
uniform float strength : hint_range(0.0, 3.0) = 1.1;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
vec3 view_pos(vec2 uv, float depth, mat4 inv_proj) {
	vec4 p = inv_proj * vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	return p.xyz / p.w;
}
float read_depth(vec2 uv) { return texture(scene_depth, uv).r; }
bool inside(vec2 uv) { return all(greaterThan(uv,vec2(0.0))) && all(lessThan(uv,vec2(1.0))); }
// Choose the derivative on the same surface, not the far side of a silhouette.
vec3 surface_delta(vec2 uv, vec2 offset, vec3 p, mat4 inv_proj) {
	vec2 a = uv - offset;
	vec2 b = uv + offset;
	float da = inside(a) ? read_depth(a) : 0.0;
	float db = inside(b) ? read_depth(b) : 0.0;
	vec3 left = vec3(0.0);
	vec3 right = vec3(0.0);
	if (da > 0.000001) { left = p - view_pos(a,da,inv_proj); }
	if (db > 0.000001) { right = view_pos(b,db,inv_proj) - p; }
	if (da <= 0.000001) { return right; }
	if (db <= 0.000001) { return left; }
	return abs(left.z) < abs(right.z) ? left : right;
}
void fragment() {
	vec2 uv = SCREEN_UV;
	float d = read_depth(uv);
	float ao = 0.0;
	if (d > 0.000001) {
		vec3 p = view_pos(uv,d,INV_PROJECTION_MATRIX);
		vec2 px = 1.0 / VIEWPORT_SIZE;
		vec3 dx = surface_delta(uv,vec2(px.x,0.0),p,INV_PROJECTION_MATRIX);
		vec3 dy = surface_delta(uv,vec2(0.0,px.y),p,INV_PROJECTION_MATRIX);
		vec3 cross_n = cross(dx,dy);
		float nlen = length(cross_n);
		if (nlen > 0.00000001 && -p.z > 0.08) {
			vec3 n = cross_n / nlen;
			if (dot(n,-p)<0.0) { n = -n; }
			float projected = radius * abs(PROJECTION_MATRIX[1][1]) * 0.5 / max(-p.z,0.15);
			vec2 r = min(projected,0.065)*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.0);
			// Interleaved directions + continuous falloff, rather than two copied rings.
			float angle_offset = 6.2831853 * fract(dot(floor(FRAGCOORD.xy),vec2(0.06711056,0.00583715)));
			int rays = mobile_quality ? 4 : 6;
			int rings = mobile_quality ? 3 : 4;
			float sum = 0.0;
			for (int i=0;i<6;i++) {
				if (i>=rays) { break; }
				float a = angle_offset + float(i)*6.2831853/float(rays);
				vec2 axis = vec2(cos(a),sin(a));
				float horizon = 0.0;
				for (int j=0;j<4;j++) {
					if(j>=rings) { break; }
					float t = (float(j)+0.65)/float(rings);
					vec2 q = uv + axis*r*t;
					if (!inside(q)) { continue; }
					float z = read_depth(q);
					if (z<=0.000001) { continue; }
					vec3 v = view_pos(q,z,INV_PROJECTION_MATRIX)-p;
					float dist = length(v);
					// Reject unrelated depth layers and subpixel/self intersections.
					if (dist<0.008 || dist>=radius) { continue; }
					float height = dot(n,v);
					float hemi = smoothstep(0.012,0.065,height)*max(height/dist-0.08,0.0);
					float range_weight = 1.0-smoothstep(radius*0.18,radius,dist);
					horizon = max(horizon,hemi*range_weight);
				}
				sum += horizon;
			}
			float edge = min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y));
			ao = clamp(sum*strength/float(rays),0.0,0.38)*smoothstep(0.0,0.025,edge)*(1.0-smoothstep(24.0,45.0,-p.z));
		}
	}
	ALBEDO = vec3(0.025);
	ALPHA = ao;
}
