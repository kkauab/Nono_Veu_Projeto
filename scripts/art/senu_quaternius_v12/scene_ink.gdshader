shader_type canvas_item;
render_mode unshaded;

void fragment() {
	ivec2 limit = textureSize(TEXTURE, 0) - ivec2(1);
	ivec2 cell = clamp(ivec2(UV * vec2(limit + ivec2(1))), ivec2(0), limit);
	vec4 paint = texelFetch(TEXTURE, cell, 0);
	if (paint.a < 0.5) {
		COLOR = vec4(0.0);
	} else {
		float right = texelFetch(TEXTURE, min(cell + ivec2(1, 0), limit), 0).a;
		float below = texelFetch(TEXTURE, min(cell + ivec2(0, 1), limit), 0).a;
		float left = texelFetch(TEXTURE, max(cell - ivec2(1, 0), ivec2(0)), 0).a;
		float above = texelFetch(TEXTURE, max(cell - ivec2(0, 1), ivec2(0)), 0).a;
		// Use the same warm rim and narrow dark edge as the painted stone.
		float shadow_edge = max(0.30 * (1.0 - step(0.5, right)), 0.38 * (1.0 - step(0.5, below)));
		float rim = 0.055 * max(1.0 - step(0.5, left), 1.0 - step(0.5, above));
		vec3 rgb = clamp(paint.rgb * (1.0 - shadow_edge) + vec3(1.0, 0.83, 0.58) * rim * (1.0 - shadow_edge), 0.0, 1.0);
		COLOR = vec4(floor(rgb * 42.0 + 0.5) / 42.0, 1.0);
	}
}
