shader_type canvas_item;
// Junta as duas cenas do teatro. A nova abre a partir da luz, em pontos; no fim, o teatro
// inteiro abre do mesmo jeito e deixa ver o porto do jogo, que está por baixo.
uniform sampler2D before : filter_nearest;
uniform sampler2D after : filter_nearest;
uniform vec2 heart = vec2(320.0, 200.0);
uniform float opening = 1.0;
uniform float leaving = 0.0;
uniform float darkness = 0.0;

float bayer(vec2 cell) {
	ivec2 c = ivec2(mod(cell, 4.0));
	int order[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(order[c.y * 4 + c.x]) + 0.5) / 16.0;
}

bool reached(vec2 at, vec2 from, float amount) {
	float edge = distance(at, from) / 640.0;
	return amount * 1.35 - edge > bayer(at) * 0.3;
}

void fragment() {
	vec2 at = floor(UV * vec2(640.0, 360.0));
	vec2 uv = (at + 0.5) / vec2(640.0, 360.0);
	vec3 tone = opening >= 1.0 || reached(at, heart, opening) ? texture(after, uv).rgb : texture(before, uv).rgb;
	// Trama do pano, quase invisível, e a base escura onde fica a legenda.
	tone *= 1.0 - 0.022 * mod(at.x + at.y, 2.0) - 0.02 * step(2.5, mod(at.y, 4.0));
	float base = smoothstep(264.0, 304.0, at.y + (bayer(at) - 0.5) * 9.0);
	tone = mix(tone, tone * 0.16, base);
	float side = smoothstep(210.0, 335.0, abs(at.x - 320.0) + (bayer(at) - 0.5) * 12.0);
	tone *= 1.0 - 0.45 * side;
	float shown = leaving > 0.0 && reached(at, heart, leaving) ? 0.0 : 1.0;
	COLOR = vec4(tone * (1.0 - darkness), shown);
}
