shader_type canvas_item;
// Luz do teatro de sombras: um clarão em faixas, com pontilhado entre elas, na grade de 640 × 360.
uniform vec2 centre = vec2(320.0, 200.0);
uniform float radius = 380.0;
uniform vec3 tones[5];
uniform float stops[5];
uniform float lamp = 1.0;
const float BANDS = 27.0;

float bayer(vec2 cell) {
	ivec2 c = ivec2(mod(cell, 4.0));
	int order[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(order[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 at = floor(UV * vec2(640.0, 360.0));
	float reach = distance(at, centre) / (radius * mix(0.55, 1.0, lamp));
	reach = floor(clamp(reach, 0.0, 1.0) * BANDS + bayer(at)) / BANDS;
	vec3 tone = tones[0];
	for (int i = 1; i < 5; i++) tone = mix(tone, tones[i], clamp((reach - stops[i - 1]) / (stops[i] - stops[i - 1]), 0.0, 1.0));
	COLOR = vec4(tone * mix(0.18, 1.0, lamp), 1.0);
}
