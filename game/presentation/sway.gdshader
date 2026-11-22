// Grass, flowers, vines and roots: the free end of each 8x8 sprite bends with
// the wind. Floor sprites bend at the top; ceiling sprites (atlas columns 13
// and up) bend at the bottom.
shader_type canvas_item;
render_mode unshaded;

uniform float strength = 1.0;

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float gust = sin(TIME * 1.9 + w.x * 0.06) * 1.1 + sin(TIME * 4.3 + w.x * 0.19) * 0.5;
	float column = floor(UV.x * 16.0 + 0.001);
	bool hanging = column >= 13.0;
	float free_end = hanging ? step(0.5, UV.y) : 1.0 - step(0.5, UV.y);
	VERTEX.x += floor(gust * strength * free_end + 0.5);
}
