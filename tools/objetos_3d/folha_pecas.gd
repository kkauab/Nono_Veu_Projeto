extends SceneTree
## Folha de conferência das peças renderizadas (qa/objetos_3d/pecas/*.png), recortadas e ampliadas.
## Uso: godot --headless --path . --script res://tools/objetos_3d/folha_pecas.gd -- --escala=3 --saida=qa/objetos_3d/pecas_folha.png

var DIR := "res://qa/objetos_3d/pecas/"


func _init() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			args[arg.substr(2).get_slice("=", 0)] = arg.get_slice("=", 1)
	var scale := int(args.get("escala", "3"))
	DIR = "res://" + args.get("pasta", "qa/objetos_3d/pecas") + "/"
	var only: PackedStringArray = str(args.get("pecas", "")).split(",", false)
	var crops: Array[Image] = []
	var names := DirAccess.get_files_at(DIR)
	names.sort()
	for file in names:
		if not file.ends_with(".png"):
			continue
		if not only.is_empty() and file.get_basename() not in only:
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(DIR + file))
		img.convert(Image.FORMAT_RGBA8)
		var used := img.get_used_rect().grow(2)
		crops.append(img.get_region(used))
	var width := 8
	var height := 8
	for c in crops:
		width += c.get_width() + 8
		height = maxi(height, c.get_height() + 16)
	var sheet := Image.create(width, height, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("3c5659"))
	var x := 8
	for c in crops:
		sheet.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(x, height - 8 - c.get_height()))
		x += c.get_width() + 8
	sheet.resize(width * scale, height * scale, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path("res://" + str(args.get("saida", "qa/objetos_3d/pecas_folha.png"))))
	print("FOLHA ", crops.size())
	quit()
