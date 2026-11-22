// Leaf clusters sway in the wind (whole art pixels, so nothing blurs) and fade
// around the focused player while they sit inside a crown.
shader_type canvas_item;
render_mode unshaded;

uniform vec2 focus = vec2(-9999.0, -9999.0);
uniform float radius = 30.0;
uniform float strength = 1.0;
varying vec2 world_pos;

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float phase = w.x * 0.043 + w.y * 0.021;
	float sway = sin(TIME * 1.5 + phase) * 1.2 + sin(TIME * 3.9 + phase * 2.7) * 0.45;
	VERTEX.x += floor(sway * strength + 0.5);
	world_pos = w;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float d = distance(floor(world_pos), focus);
	c.a *= mix(0.22, 1.0, smoothstep(radius * 0.6, radius, d));
	COLOR = c;
}
