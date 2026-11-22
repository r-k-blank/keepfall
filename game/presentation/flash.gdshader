// Whitens a sprite for hit feedback (modulate cannot brighten in LDR).
shader_type canvas_item;
render_mode unshaded;

uniform float flash = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(c.rgb, vec3(1.0, 0.98, 0.94), flash), c.a);
}
