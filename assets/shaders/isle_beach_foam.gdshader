shader_type canvas_item;
render_mode unshaded;
// Espuma da praia (isle_ground.gd). R: distância até a areia (0 = 24 px para dentro, 1 = 34 px na água);
// G e B: ruído. Anda em passos de 6 por segundo, como a espuma dos paredões, sem meio-tom de pixel.

void fragment() {
	vec4 data = texture(TEXTURE, UV);
	if (data.a < 0.5) {
		discard;
	}
	float step_time = floor(TIME * 6.0) / 6.0;
	float shore = data.r * 58.0 - 24.0;
	float wave = sin(step_time * 0.9 + data.g * 14.0);
	float reach = 5.0 + wave * 6.0 + (data.b - 0.5) * 5.0;
	float front = abs(shore - reach);
	float outer = abs(shore - (19.0 + sin(step_time * 0.7 + data.g * 11.0 + 2.0) * 4.0 + (data.b - 0.5) * 8.0));
	float broken = step(0.30, fract(data.b * 7.0 + step_time * 0.08));
	float alpha = 0.0;
	vec3 tone = vec3(0.72, 0.80, 0.70);
	if (front < 1.3) {
		alpha = 0.72 * mix(0.45, 1.0, broken);
	} else if (shore > reach - 5.0 && shore < reach) {
		alpha = 0.16;
	} else if (outer < 1.0 && broken > 0.5) {
		alpha = 0.34;
		tone = vec3(0.48, 0.66, 0.61);
	}
	COLOR = vec4(tone, alpha);
}
