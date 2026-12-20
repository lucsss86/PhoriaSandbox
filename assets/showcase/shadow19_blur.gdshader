shader_type canvas_item;
render_mode unshaded;
uniform sampler2D mask_texture : filter_linear, repeat_disable;
uniform vec2 axis = vec2(1.0, 0.0);
float mask_at(vec2 p) {
 if (any(lessThan(p, vec2(0.0))) || any(greaterThan(p, vec2(1.0)))) { return 0.0; }
 return texture(mask_texture, p).r;
}
void fragment() {
 // Separable form of the approved normalized 6×6 Gaussian kernel.
 vec2 step_size = axis / 256.0;
 float sum = 0.0;
 float weights = 0.0;
 for (int i = 0; i < 6; i++) {
  float offset_px = -10.0 + 4.0 * float(i);
  float w = exp(-(offset_px * offset_px) / 36.0);
  sum += mask_at(UV + step_size * offset_px) * w;
  weights += w;
 }
 COLOR = vec4(vec3(sum / weights), 1.0);
}
