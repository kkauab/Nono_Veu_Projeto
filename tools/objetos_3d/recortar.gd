extends SceneTree
## Recorta e amplia (nearest) várias regiões lado a lado numa imagem só, sobre fundo de chão.
## Uso: godot --headless --path . --script res://tools/objetos_3d/recortar.gd -- --escala=3 --saida=qa/x.png arq.png@x,y,w,h ...


func _init() -> void:
	var scale := 3
	var out := "qa/objetos_3d/recorte.png"
	var parts: Array[Image] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--escala="):
			scale = int(arg.get_slice("=", 1))
		elif arg.begins_with("--saida="):
			out = arg.get_slice("=", 1)
		else:
			var img := Image.load_from_file(ProjectSettings.globalize_path("res://" + arg.get_slice("@", 0)))
			img.convert(Image.FORMAT_RGBA8)
			if "@" in arg:
				var r := arg.get_slice("@", 1).split(",")
				img = img.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
			var used := img.get_used_rect()
			img = img.get_region(used.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
			parts.append(img)
	var w := 8
	var h := 0
	for p in parts:
		w += p.get_width() + 8
		h = maxi(h, p.get_height())
	var sheet := Image.create(w, h + 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("8c7a58"))
	var x := 8
	for p in parts:
		sheet.blend_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(x, 8 + h - p.get_height()))
		x += p.get_width() + 8
	sheet.resize(sheet.get_width() * scale, sheet.get_height() * scale, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path("res://" + out))
	print("RECORTE ", sheet.get_size())
	quit()
