extends SceneTree
## Remendos do chão onde a estrada dos viajantes cruza o muro baixo (docs/CONTINENTE_NORTE.md). O muro também está pintado no chão,
## então esconder a peça não abre a passagem. Uso: godot --headless --path . --script tools/blender/viajantes_norte/remendo.gd
## Saída: assets/sprites/viajantes_norte_v1/remendo_<estrada>.png e remendos.json (canto no mundo). As cores vêm da própria estrada.
const ORIGEM := "res://assets/world/continente_norte_v1/"
const DEST := "res://assets/sprites/viajantes_norte_v1/"
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LUGARES := {
	"caravanas": {"bloco": "chao_14_2.png", "canto": Vector2(3072, -512), "amostra": Rect2i(3136, -300, 15, 58), "raio": 27.0,
		"linha": [Vector2(3130, -298), Vector2(3098, -276), Vector2(3064, -258), Vector2(3051, -240), Vector2(3055, -216), Vector2(3053, -192)]},
	"deserto": {"bloco": "chao_5_2.png", "canto": Vector2(-1536, -512), "amostra": Rect2i(-1450, -246, 15, 10), "raio": 24.0,
		"linha": [Vector2(-1605, -240), Vector2(-1563, -222), Vector2(-1520, -220), Vector2(-1496, -210), Vector2(-1462, -192)]}}

func _initialize() -> void:
	var info := {}
	var ruido := FastNoiseLite.new(); ruido.seed = 9; ruido.frequency = .045
	for nome: String in LUGARES:
		var l: Dictionary = LUGARES[nome]
		var fonte := Image.load_from_file(ProjectSettings.globalize_path(ORIGEM + l["bloco"]))
		var cores := []
		var am: Rect2i = l["amostra"]
		for y in am.size.y: for x in am.size.x: cores.append(fonte.get_pixel(am.position.x + x - int(l["canto"].x), am.position.y + y - int(l["canto"].y)))
		cores.sort_custom(func(a, b) -> bool: return a.get_luminance() < b.get_luminance())
		var caixa := Rect2(l["linha"][0], Vector2.ZERO)
		for p in l["linha"]: caixa = caixa.expand(p)
		caixa = Rect2(caixa.position - Vector2(44, 26), caixa.size + Vector2(88, 52))
		var img := Image.create(int(caixa.size.x), int(caixa.size.y), false, Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var p := caixa.position + Vector2(x, y)
				var perto := INF
				for k in l["linha"].size() - 1:
					var a: Vector2 = l["linha"][k] * Vector2(1, 2); var b: Vector2 = l["linha"][k + 1] * Vector2(1, 2)
					perto = minf(perto, Geometry2D.get_closest_point_to_segment(p * Vector2(1, 2), a, b).distance_to(p * Vector2(1, 2)))
				var pontilha: float = (BAYER[posmod(int(p.x), 4) + posmod(int(p.y), 4) * 4] + .5) / 16.0
				var borda: float = l["raio"] + ruido.get_noise_2d(p.x * 2.0, p.y * 4.0) * 9.0
				if smoothstep(borda, borda - 11.0, perto) <= pontilha: continue
				var tom := .5 + ruido.get_noise_2d(p.x, p.y * 2.0) * .75 + (pontilha - .5) * .30 + (.16 if perto < borda * .45 else -.10)
				img.set_pixel(x, y, cores[clampi(int(tom * cores.size()), 0, cores.size() - 1)])
		img.save_png(ProjectSettings.globalize_path(DEST + "remendo_%s.png" % nome))
		info[nome] = [caixa.position.x, caixa.position.y]
	var f := FileAccess.open(DEST + "remendos.json", FileAccess.WRITE); f.store_string(JSON.stringify(info)); f.close()
	print("REMENDO ", info); quit()
