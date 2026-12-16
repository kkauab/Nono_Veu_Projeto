shader_type canvas_item;
render_mode unshaded;

// Ink ramps selected against the original sprite on the laboratory floor.
const vec3 INKS[39] = vec3[](
	// Sépia, pele e couro
	vec3(21.0, 17.0, 14.0), vec3(36.0, 25.0, 19.0), vec3(52.0, 35.0, 26.0), vec3(74.0, 48.0, 33.0), vec3(99.0, 62.0, 40.0), vec3(124.0, 76.0, 48.0), vec3(152.0, 97.0, 60.0), vec3(183.0, 125.0, 78.0), vec3(209.0, 153.0, 97.0), vec3(233.0, 181.0, 128.0),
	// Linho e ocre
	vec3(74.0, 62.0, 50.0), vec3(105.0, 86.0, 63.0), vec3(136.0, 115.0, 83.0), vec3(166.0, 138.0, 94.0), vec3(189.0, 163.0, 118.0), vec3(217.0, 189.0, 140.0), vec3(231.0, 209.0, 167.0), vec3(242.0, 224.0, 190.0),
	// Verde-petróleo
	vec3(23.0, 40.0, 43.0), vec3(35.0, 56.0, 60.0), vec3(51.0, 75.0, 77.0), vec3(72.0, 99.0, 102.0), vec3(99.0, 125.0, 124.0), vec3(132.0, 151.0, 147.0),
	// Vinho
	vec3(56.0, 36.0, 41.0), vec3(87.0, 50.0, 55.0), vec3(116.0, 63.0, 65.0), vec3(152.0, 79.0, 73.0), vec3(183.0, 110.0, 94.0),
	// Metal e bronze
	vec3(53.0, 55.0, 56.0), vec3(81.0, 88.0, 86.0), vec3(115.0, 124.0, 118.0), vec3(160.0, 166.0, 154.0), vec3(198.0, 200.0, 183.0), vec3(229.0, 231.0, 216.0), vec3(140.0, 96.0, 47.0), vec3(180.0, 131.0, 66.0), vec3(210.0, 164.0, 91.0), vec3(230.0, 194.0, 129.0)
);

vec3 color_axes(vec3 rgb) {
	return vec3(dot(rgb, vec3(0.299, 0.587, 0.114)), rgb.r - rgb.b, rgb.g - (rgb.r + rgb.b) * 0.5);
}

vec3 select_ink(vec3 rgb) {
	vec3 goal = color_axes(rgb * 255.0);
	float best_distance = 1e9;
	vec3 best = INKS[0];
	for (int i = 0; i < 39; i++) {
		vec3 delta = goal - color_axes(INKS[i]);
		float distance = dot(delta * delta, vec3(2.1, 0.37, 0.50));
		if (distance < best_distance) {
			best_distance = distance;
			best = INKS[i];
		}
	}
	return best / 255.0;
}

void fragment() {
	ivec2 extent = textureSize(TEXTURE, 0);
	ivec2 cell = clamp(ivec2(UV * vec2(extent)), ivec2(0), extent - ivec2(1));
	vec4 sample_color = texelFetch(TEXTURE, cell, 0);
	if (sample_color.a < 0.5) {
		COLOR = vec4(0.0);
	} else {
		// Ink the edge on the shadow side, inside the silhouette.
		ivec2 east = min(cell + ivec2(1, 0), extent - ivec2(1));
		ivec2 south = min(cell + ivec2(0, 1), extent - ivec2(1));
		float shade = (1.0 - step(0.5, texelFetch(TEXTURE, east, 0).a)) * 0.09;
		shade += (1.0 - step(0.5, texelFetch(TEXTURE, south, 0).a)) * 0.14;
		float value = color_axes(sample_color.rgb).x;
		vec3 ink_input = (sample_color.rgb + vec3((value - 0.48) * 0.20)) * (1.0 - shade);
		COLOR = vec4(select_ink(ink_input), 1.0);
	}
}

