shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 pigment : source_color = vec4(1.0);
uniform sampler2D fabric : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_fabric = false;
uniform float width_scale = 1.0;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.x *= width_scale;
}

void fragment() {
	vec3 normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (!FRONT_FACING) {
		normal = -normal;
	}
	// Fixed world light. Left faces catch ochre light, right faces sit in olive fill.
	float light_amount = dot(normal, normalize(vec3(-0.59, 0.74, 0.32)));
	vec3 tone = vec3(0.45, 0.47, 0.42);
	if (light_amount > 0.15) {
		tone = vec3(0.82, 0.80, 0.70);
	}
	if (light_amount > 0.63) {
		tone = vec3(1.25, 1.16, 0.96);
	}
	vec3 base = pigment.rgb;
	if (has_fabric) {
		base *= texture(fabric, UV).rgb;
	}
	float value = dot(base, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(value), base, 0.90) * tone;
}

