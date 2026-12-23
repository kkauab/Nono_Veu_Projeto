extends SceneTree
## Instala as peças 3D com textura (qa/objetos_3d/pecas_v3, saída de tools/blender/objetos_3d/pecas_tex.py)
## em assets/world/objetos_3d_v1/ com um manifesto no formato dos monumentos (textura, tela, pivô,
## tamanho, pegada). Não apaga nada: só escreve os arquivos listados aqui.
## Uso: godot --headless --path . --script res://tools/objetos_3d/instalar_objetos.gd
##
## Navios: o pivô do jogo é o meio do casco com a quilha 6 px acima dele (como o "boat" do atlas v7),
## não o canto da frente da base dos monumentos. O meio do casco sai da pegada medida no Blender.

const SOURCE := "res://qa/objetos_3d/pecas_v3/"
const TARGET := "res://assets/world/objetos_3d_v1/"
const HEADINGS := ["ne", "n", "nw", "w", "sw", "s", "se", "e"]
var SHIPS: Array = []
## Altura da quilha acima do pivô, igual ao navio do atlas v7.
const KEEL_ABOVE_PIVOT := 6


func _init() -> void:
	for sail in ["aberta", "enrolada"]:
		for heading in HEADINGS:
			SHIPS.append("navio_%s_%s_cheio" % [heading, sail])
	SHIPS.append("navio_encalhado")
	# Barcos pequenos sem mastro das bacias fechadas (Cais dos Esquecidos, Ponte dos Barqueiros).
	for kind in ["canoa", "canoa2", "pesca", "balsa"]:
		for heading in ["ne", "nw", "se", "sw"]:
			SHIPS.append("barco_%s_%s" % [kind, heading])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	var manifest := {"versao": 1, "origem": "tools/blender/objetos_3d/pecas_tex.py (textura_v3)", "props": {}}
	var path := ProjectSettings.globalize_path(TARGET + "manifest.json")
	if FileAccess.file_exists(path):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if old is Dictionary:
			manifest["props"] = old.get("props", {})
	# Com nomes depois de "--", só esses (os outros ficam como estão no manifesto).
	var only := OS.get_cmdline_user_args()
	for name in SHIPS:
		if not only.is_empty() and not name in only:
			continue
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE + name + ".json"))
		var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE + name + ".png"))
		var pivot := Vector2(meta["pivot"][0], meta["pivot"][1])
		var centre := Vector2.ZERO
		var points: Array = meta["foundations"][0]
		for p in points:
			centre += Vector2(p[0], p[1])
		centre /= points.size()
		var game_pivot := (pivot + centre).round() + Vector2(0, KEEL_ABOVE_PIVOT)
		var used := image.get_used_rect()
		image.save_png(ProjectSettings.globalize_path(TARGET + name + ".png"))
		manifest["props"][name] = {"texture": name + ".png", "canvas": [image.get_width(), image.get_height()],
			"pivot": [int(game_pivot.x), int(game_pivot.y)], "content_size": [used.size.x, used.size.y], "foundations": [],
			"mastro_topo": _mast_top(image, game_pivot),
			# Polígonos no chão a partir do pivô do jogo: a linha d'água do casco e a pegada inteira
			# (vergas, remo, pontas), para a vaga paralela ao cais (objetos_3d.gd) e o teste do cais.
			"linha_dagua": _relative(meta["foundations"][0], pivot - game_pivot),
			"chao": _relative(meta.get("chao_inteiro", meta["foundations"][0]), pivot - game_pivot)}
		var hull := _hull_layer(name, image)
		if hull != "":
			manifest["props"][name]["casco"] = hull
		print("INSTALADO ", name, " pivo ", game_pivot, " usado ", used, " casco ", hull)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest, " "))
	file.close()
	quit()


## Camada só do casco, recortada da arte inteira (mesmas cores, mesma tela e pivô) pela máscara do render
## sem mastro, vela e cordas (pecas_tex.py `casco_so`). Desenhada opaca por cima quando o navio fica
## translúcido com alguém atrás: só o aparelho some.
func _hull_layer(name: String, full: Image) -> String:
	var source := "navio_encalhado_casco" if name == "navio_encalhado" else name.replace("_aberta_", "_casco_").replace("_enrolada_", "_casco_")
	if not FileAccess.file_exists(SOURCE + source + ".png"):
		return ""
	var mask := Image.load_from_file(ProjectSettings.globalize_path(SOURCE + source + ".png"))
	if mask.get_size() != full.get_size():
		return ""
	var layer := Image.create(full.get_width(), full.get_height(), false, Image.FORMAT_RGBA8)
	for y in full.get_height():
		for x in full.get_width():
			if mask.get_pixel(x, y).a > .5:
				layer.set_pixel(x, y, full.get_pixel(x, y))
	var file := name + "_casco.png"
	layer.save_png(ProjectSettings.globalize_path(TARGET + file))
	return file


func _relative(points: Array, offset: Vector2) -> Array:
	var out := []
	for p in points:
		out.append([snappedf(p[0] + offset.x, .1), snappedf(p[1] + offset.y, .1)])
	return out


## Ponto mais alto da arte, relativo ao pivô (para quem pousa no mastro, como as gaivotas).
func _mast_top(image: Image, pivot: Vector2) -> Array:
	var used := image.get_used_rect()
	for x in range(used.position.x, used.end.x):
		if image.get_pixel(x, used.position.y).a > .5:
			return [x - int(pivot.x), used.position.y - int(pivot.y)]
	return [0, used.position.y - int(pivot.y)]
