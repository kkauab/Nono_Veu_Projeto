extends SceneTree
## Mede contraste e cor de sprites: faixa de luminosidade (p5..p95), número de cores, média de
## saturação e a fração de pixels escuros (sombras). Uso:
## godot --headless --path . --script res://tools/objetos_3d/medir_tons.gd -- arquivo.png[@x,y,w,h] ...


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		var path := arg.get_slice("@", 0)
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		img.convert(Image.FORMAT_RGBA8)
		if "@" in arg:
			var r := arg.get_slice("@", 1).split(",")
			img = img.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
		var lum: Array[float] = []
		var colors := {}
		var sat := 0.0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < .5:
					continue
				lum.append(.299 * c.r + .587 * c.g + .114 * c.b)
				colors[c.to_html(false)] = true
				sat += c.s
		var edges := 0
		for y in img.get_height() - 1:
			for x in img.get_width() - 1:
				var c := img.get_pixel(x, y)
				if c.a < .5:
					continue
				for o in [Vector2i(1, 0), Vector2i(0, 1)]:
					var d := img.get_pixel(x + o.x, y + o.y)
					if d.a >= .5 and absf(c.get_luminance() - d.get_luminance()) > .12:
						edges += 1
		lum.sort()
		var n := lum.size()
		if n == 0:
			continue
		var dark := lum.filter(func(v): return v < .2).size()
		print("TONS %s px=%d cores=%d lum p5=%.2f p50=%.2f p95=%.2f faixa=%.2f escuros=%.0f%% bordas/100px=%.1f" % [arg.get_file(), n, colors.size(), lum[n * 5 / 100], lum[n / 2], lum[n * 95 / 100], lum[n * 95 / 100] - lum[n * 5 / 100], 100.0 * dark / n, 100.0 * edges / n])
	quit()
