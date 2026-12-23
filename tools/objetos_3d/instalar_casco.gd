extends SceneTree
## Junta as camadas do casco do barco do Senu com textura (qa/objetos_3d/casco_v3, de
## tools/blender/objetos_3d/casco.py --textura) num atlas próprio, no formato do "casco" de
## senu_3d2d_v1_remo.json: [x, y, largura, altura, dx, dy] a partir do centro do barco.
## O atlas do Senu remando não muda.
## Uso: godot --headless --path . --script res://tools/objetos_3d/instalar_casco.gd

const SOURCE := "res://qa/objetos_3d/casco_v3/"
const TARGET := "res://assets/world/objetos_3d_v1/"
const PIVOT := Vector2i(64, 64)
const WIDTH := 1024


func _init() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE + "casco.json"))
	var pivot := Vector2i(int(meta["pivot"][0]), int(meta["pivot"][1])) if meta.has("pivot") else PIVOT
	var pieces := []
	for layer in ["fundo", "borda"]:
		for d in 16:
			var path := ProjectSettings.globalize_path(SOURCE + "%s_%02d.png" % [layer, d])
			var image := Image.load_from_file(path)
			if image == null:
				push_error("falta " + path)
				quit(1)
				return
			pieces.append([layer, d, image, image.get_used_rect()])
	var atlas := Image.create(WIDTH, 512, false, Image.FORMAT_RGBA8)
	var at := Vector2i(1, 1)
	var row := 0
	var out := {"fundo": {}, "borda": {}}
	for piece in pieces:
		var rect: Rect2i = piece[3]
		if at.x + rect.size.x + 1 > WIDTH:
			at = Vector2i(1, at.y + row + 1)
			row = 0
		atlas.blit_rect(piece[2], rect, at)
		out[piece[0]][str(piece[1])] = [at.x, at.y, rect.size.x, rect.size.y, rect.position.x - pivot.x, rect.position.y - pivot.y]
		at.x += rect.size.x + 1
		row = maxi(row, rect.size.y)
	atlas.crop(WIDTH, at.y + row + 1)
	atlas.save_png(ProjectSettings.globalize_path(TARGET + "casco_senu.png"))
	var file := FileAccess.open(ProjectSettings.globalize_path(TARGET + "casco_senu.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"versao": 1, "origem": "tools/blender/objetos_3d/casco.py --textura", "casco": out}, " "))
	file.close()
	print("CASCO_SENU ", atlas.get_size(), " fundo2 ", out["fundo"]["2"])
	quit()
