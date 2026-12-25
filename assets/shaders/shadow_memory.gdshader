shader_type canvas_item;
// O porto do jogo visto primeiro como sombra e ouro. A cor volta em círculo, a partir de Senu.
uniform float colour = 0.0;
uniform vec2 heart = vec2(320.0, 200.0);

float bayer(vec2 cell) {
	ivec2 c = ivec2(mod(cell, 4.0));
	int order[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(order[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void fragment() {
	vec4 real = texture(TEXTURE, UV);
	vec2 at = floor(UV * vec2(640.0, 360.0));
	float away = distance(at, heart) / 400.0;
	float light = pow(clamp(dot(real.rgb, vec3(0.3, 0.55, 0.15)) * 1.5, 0.0, 1.0), 1.15) * (1.25 - 0.75 * away);
	light = floor(clamp(light, 0.0, 1.0) * 9.0 + bayer(at)) / 9.0;
	vec3 shade = mix(vec3(0.043, 0.035, 0.031), vec3(0.35, 0.24, 0.17), smoothstep(0.0, 0.3, light));
	shade = mix(shade, vec3(0.80, 0.55, 0.30), smoothstep(0.28, 0.62, light));
	shade = mix(shade, vec3(1.0, 0.92, 0.70), smoothstep(0.6, 1.0, light));
	float back = smoothstep(0.0, 0.42, colour * 1.75 - away + (bayer(at) - 0.5) * 0.12);
	COLOR = vec4(mix(shade, real.rgb, back), real.a);
}
