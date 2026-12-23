extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var img := Image.load_from_file(a[0])
	var r := Rect2i(int(a[1]), int(a[2]), int(a[3]), int(a[4]))
	var c := img.get_region(r)
	c.resize(r.size.x * int(a[6]) if a.size() > 6 else r.size.x, r.size.y * int(a[6]) if a.size() > 6 else r.size.y, Image.INTERPOLATE_NEAREST)
	c.save_png(a[5])
	quit()
