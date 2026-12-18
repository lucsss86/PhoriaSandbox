shader_type canvas_item;
// Bright neutral showcase: retain the actual scene lighting and team colors.
// Single texture sample; no screen reads, depth reads or extra passes.
void fragment() {
    vec4 src = texture(TEXTURE, UV);
    COLOR = src;
}
