extends RefCounted
## Onde o chão natural desenha margem (areia, areia molhada, lama, rocha, degrau, pedra), além do que land_tiles diz.
## Dado exportado pelos próprios geradores (tools/blender/ilha_natural/margem.py), junto com a imagem: não desatualiza.
## Só leitura; não decide colisão nem onde se anda. Com a chave da arte desligada, a resposta é sempre "não".
## Uso: Margem.sobre_margem(tile) ou Margem.tipo(ponto em px do mundo). Documentado em docs/PORTO_NATURAL.md.
const IsleGround = preload("res://scripts/world/isle_ground.gd")
const PortoNatural = preload("res://scripts/world/porto_natural.gd")
const ContinenteNorte = preload("res://scripts/world/continente_norte.gd")
const NADA := 0
const AGUA_RASA := 1
const MARGEM := 2
static var _maps := {}


## O ponto, em tiles (pode ter fração), está sobre margem desenhada? Água rasa transparente não conta.
static func sobre_margem(tile: Vector2) -> bool:
	return tipo(PortLayout.iso(tile)) == MARGEM


## O que está desenhado no ponto, em px do mundo: NADA, AGUA_RASA ou MARGEM.
static func tipo(point: Vector2) -> int:
	var best := NADA
	for id in IsleGround.ISLES:
		if IsleGround.on(id): best = maxi(best, _read(IsleGround.ISLES[id]["dir"], point))
	if PortoNatural.on(): best = maxi(best, _read(PortoNatural.DIR, point))
	if ContinenteNorte.on(): best = maxi(best, _read(ContinenteNorte.DIR, point))
	return best


static func _read(dir: String, point: Vector2) -> int:
	if not _maps.has(dir): _maps[dir] = _load(dir + "margem.json")
	var map: Dictionary = _maps[dir]
	if map.is_empty(): return NADA
	var at := Vector2i(((point - map["origem"]) / map["celula"]).floor())
	if at.x < 0 or at.y < 0 or at.x >= map["largura"] or at.y >= map["altura"]: return NADA
	return map["dados"][at.y * map["largura"] + at.x]


static func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not read is Dictionary: return {}
	var wide := int(read["largura"])
	var high := int(read["altura"])
	var cells := Marshalls.base64_to_raw(read["dados"]).decompress(wide * high, FileAccess.COMPRESSION_DEFLATE)
	if cells.size() != wide * high: return {}
	return {"origem": Vector2(read["origem"][0], read["origem"][1]), "celula": Vector2(read["celula"][0], read["celula"][1]), "largura": wide, "altura": high, "dados": cells}
