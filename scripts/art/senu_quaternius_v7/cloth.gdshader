shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth_positions : filter_nearest, repeat_disable;
uniform sampler2D cloth_normals : filter_nearest, repeat_disable;
uniform sampler2D cloth_albedo : source_color, filter_nearest, repeat_disable;
uniform vec4 cloth_color : source_color = vec4(1.0);
uniform int cloth_width = 1024;
uniform int cloth_vertex_count = 425;
uniform int cloth_frame = 0;
vec3 cached(sampler2D data, int frame, int index) {
	int flat_index = frame * cloth_vertex_count + index;
	return texelFetch(data, ivec2(flat_index % cloth_width, flat_index / cloth_width), 0).xyz;
}
void vertex() {
	int index = clamp(int(UV2.x * float(cloth_vertex_count)), 0, cloth_vertex_count - 1);
	VERTEX = cached(cloth_positions, cloth_frame, index);
	NORMAL = normalize(cached(cloth_normals, cloth_frame, index));
}
void fragment() {
	ALBEDO = texture(cloth_albedo, UV).rgb * cloth_color.rgb + vec3(0.004, 0.014, 0.012);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
