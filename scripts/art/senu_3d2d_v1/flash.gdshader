shader_type canvas_item;
// Clarão branco de impacto: troca a cor do sprite por branco mantendo a silhueta (1-2 quadros).
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	COLOR = vec4(mix(paint.rgb, vec3(1.0, 0.98, 0.92), step(0.5, flash)), paint.a);
}
