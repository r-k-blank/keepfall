// Multiplies the scene by the tile light map. The map is sampled with linear
// filtering and quantised per art pixel, which gives soft but stepped
// pixel-art lighting. `ambient` keeps the deepest caves faintly readable.
shader_type canvas_item;
render_mode blend_mul, unshaded;

uniform float steps = 7.0;
uniform float ambient = 0.16;
uniform vec3 shadow = vec3(0.10, 0.09, 0.17);

void fragment() {
	float l = texture(TEXTURE, UV).r;
	l = floor(l * steps + 0.5) / steps;
	l = max(l, ambient);
	COLOR = vec4(mix(shadow, vec3(1.0), l), 1.0);
}
