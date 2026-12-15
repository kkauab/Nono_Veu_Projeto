extends SceneTree
func _initialize() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/senu_shared_v6_manifest.json"))
	var im := Image.load_from_file("res://assets/sprites/senu_shared_v6.png")
	var out := Image.create(800, 420, false, Image.FORMAT_RGBA8)
	out.fill(Color("17252b"))
	var bounds: Array = []
	for i in range(8):
		var r: Array = m.frame_regions[i]
		var fr := im.get_region(Rect2i(r[0], r[1], r[2], r[3]))
		bounds.append(str(fr.get_used_rect()))
		fr.resize(192, 192, Image.INTERPOLATE_NEAREST)
		out.blend_rect(fr, Rect2i(0, 0, 192, 192), Vector2i(i % 4 * 200, i / 4 * 210))
	out.save_png("res://qa/senu_hibrido_v2/current_body.png")
	print("BASELINE_BOUNDS ", bounds)
	quit()
