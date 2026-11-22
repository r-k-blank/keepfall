// Multiplies the scene by the tile light map. The map is sampled with linear
// filtering and quantised per art pixel, which gives soft but stepped
// pixel-art lighting. R is sky light (tinted by the time of day), G is the
// warm, gently flickering glow of torches and crystals. `ambient` keeps the
// deepest caves faintly readable.
shader_type canvas_item;
render_mode blend_mul, unshaded;

uniform float steps = 8.0;
uniform float ambient = 0.17;
uniform vec3 shadow = vec3(0.10, 0.09, 0.17);
uniform vec3 tint = vec3(1.0);
uniform vec3 warm = vec3(1.0, 0.86, 0.62);

void fragment() {
	vec2 l = texture(TEXTURE, UV).rg;
	float flicker = 1.0 + 0.04 * sin(TIME * 9.0 + UV.x * 310.0) + 0.03 * sin(TIME * 15.7 + UV.y * 190.0);
	float sky = floor(l.r * steps + 0.5) / steps;
	float glow = floor(l.g * flicker * steps + 0.5) / steps;
	float level = max(max(sky, glow), ambient);
	float warmth = clamp(glow - sky * dot(tint, vec3(0.33)) * 0.9, 0.0, 1.0);
	vec3 lit = mix(tint, warm, clamp(warmth * 1.6, 0.0, 1.0));
	COLOR = vec4(mix(shadow, lit, level), 1.0);
}
