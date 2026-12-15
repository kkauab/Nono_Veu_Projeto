shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 pigment : source_color = vec4(1.0);
uniform float grain = 0.18;

float fleck(vec2 cell) {
	return fract(sin(dot(cell, vec2(23.793, 91.683))) * 43758.5453);
}

void fragment() {
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (!FRONT_FACING) {
		normal = -normal;
	}
	float light_amount = dot(normal, normalize(vec3(-0.59, 0.74, 0.32)));
	vec3 tone = vec3(0.45, 0.47, 0.42);
	if (light_amount > 0.15) {
		tone = vec3(0.82, 0.80, 0.70);
	}
	if (light_amount > 0.63) {
		tone = vec3(1.25, 1.16, 0.96);
	}
	vec2 pixel = floor(FRAGCOORD.xy);
	float patch = fleck(floor(pixel / 13.0));
	float grit = fleck(pixel);
	float level = 1.0 + grain * (patch - 0.5) * 0.48;
	if (grit < 0.052) {
		level -= grain;
	}
	if (grit > 0.970) {
		level += grain * 0.71;
	}
	vec3 shade = pigment.rgb * tone * level;
	ALBEDO = floor(clamp(shade, 0.0, 1.0) * 52.0 + 0.5) / 52.0;
}
