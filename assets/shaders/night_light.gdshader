shader_type canvas_item;
// Luz da noite (night_light.gd): multiplica o mundo pela cor da hora e a devolve em
// volta de cada luminária, em degraus com retícula para não parecer um borrão.
// Fica no espaço do mundo, então acompanha a câmera sem atraso.
render_mode blend_mul, unshaded;

const int MAX_LAMPS = 48;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.80, 0.50, 1.0);
// x, y no chão; z raio; w força.
uniform vec4 lamps[MAX_LAMPS];
// Altura da chama acima do chão.
uniform float heights[MAX_LAMPS];
uniform int lamp_count = 0;
uniform vec2 hero;
uniform float hero_light = 0.0;
varying vec2 world;

void vertex() {
	world = VERTEX;
}

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int v = i.x + i.y * 4;
	const float grid[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (grid[v] + 0.5) / 16.0;
}

void fragment() {
	vec2 at = floor(world) + 0.5;
	float glow = 0.0;
	for (int i = 0; i < lamp_count; i++) {
		vec4 lamp = lamps[i];
		// Poça no chão, achatada como o piso isométrico.
		vec2 ground = (at - lamp.xy) * vec2(1.0, 1.75);
		float pool = max(0.0, 1.0 - length(ground) / lamp.z);
		// Claridade em volta da chama, que alcança paredes e quem passa.
		vec2 air = (at - lamp.xy + vec2(0.0, heights[i])) * vec2(1.0, 1.1);
		float halo = max(0.0, 1.0 - length(air) / (lamp.z * 0.72));
		float both = pool * pool * 1.25 + halo * halo * 0.9;
		glow = glow + both * lamp.w * (1.0 - glow * 0.45);
	}
	glow = clamp(glow, 0.0, 1.0);
	const float steps = 10.0;
	glow = floor(glow * steps + bayer(at)) / steps;
	vec2 near = (at - hero) * vec2(1.0, 1.6);
	float moon = max(0.0, 1.0 - length(near) / 120.0) * hero_light;
	moon = floor(moon * 6.0 + bayer(at)) / 6.0;
	// Nunca escurece: de tarde a chama só aquece o que o sol ainda não clareia.
	vec3 fire = max(tint.rgb, warm.rgb * 1.12);
	vec3 light = mix(tint.rgb, fire, min(glow, 1.0)) + vec3(0.12, 0.15, 0.17) * moon;
	COLOR = vec4(min(light, vec3(1.0)), 1.0);
}
