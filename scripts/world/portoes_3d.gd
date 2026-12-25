extends RefCounted
## Portões do porto e a Guarita do Retorno em 3D+2D (tools/blender/objetos_3d/portoes.py), em
## assets/world/portoes_3d_v1/. Só desenho: colisão (o segmento de port_gate.gd), estados e IDs não mudam.
## Liga com a chave Arte3D2D "objetos"; `-- --objetos-antigos` volta ao desenho em código.
##
## Cada portão é uma imagem inteira com o centro da linha no pivô; cada fatia (PortGate.GateSlice) desenha
## só a sua faixa de colunas, e a profundidade continua resolvida fatia a fatia.

const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const DIR := "res://assets/world/portoes_3d_v1/"

static var _cache := {}


## {"texture", "pivot", "size"} da peça, ou {} se a arte estiver desligada ou faltar.
static func art(name: String) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var entry := {}
	_cache[name] = entry
	if not Arte3D2D.on("objetos"):
		return entry
	var png := DIR + name + ".png"
	var json := DIR + name + ".json"
	if not ResourceLoader.exists(png) or not FileAccess.file_exists(json):
		return entry
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(json))
	var texture := load(png) as Texture2D
	if not meta is Dictionary or texture == null or not (meta as Dictionary).has("pivot"):
		return entry
	entry["texture"] = texture
	entry["pivot"] = Vector2(meta["pivot"][0], meta["pivot"][1])
	var anchors := {}
	for key in (meta as Dictionary).get("ancoras", {}):
		anchors[key] = Vector2(meta["ancoras"][key][0], meta["ancoras"][key][1])
	entry["anchors"] = anchors
	entry["size"] = Vector2(texture.get_size())
	return entry


static func gate_art(gate_id: String, opened: bool) -> Dictionary:
	if gate_id == "":
		return {}
	return art("portao_%s_%s" % [gate_id, "aberto" if opened else "fechado"])


## Desenha a faixa da fatia `step`; false se não houver arte (quem chama desenha o de antes).
static func draw_slice(gate, slice: Node2D, step: int) -> bool:
	var entry := gate_art(gate.gate_id, gate.opened)
	if entry.is_empty():
		return false
	var pivot: Vector2 = entry["pivot"]
	var size: Vector2 = entry["size"]
	var bars: int = gate.bars
	var x_from: float = gate.end_a.lerp(gate.end_b, maxf(0.0, step - .5) / bars).x
	var x_to: float = gate.end_a.lerp(gate.end_b, minf(bars, step + .5) / bars).x
	var x0 := roundf(minf(x_from, x_to))
	var x1 := roundf(maxf(x_from, x_to))
	# As pontas da linha levam o resto da imagem para o lado de fora (o pilar passa da linha).
	if step == 0 or step == bars:
		var end_x: float = gate.end_a.x if step == 0 else gate.end_b.x
		var other_x: float = gate.end_b.x if step == 0 else gate.end_a.x
		if end_x <= other_x:
			x0 = -pivot.x
		else:
			x1 = size.x - pivot.x
	if step == 0 or step == bars:
		# Sombra de contato do pilar (centro gravado no .json, para fora da ponta da linha).
		var foot: Vector2 = (entry["anchors"] as Dictionary).get("pilar_a" if step == 0 else "pilar_b", Vector2.ZERO) - slice.position
		slice.draw_set_transform(foot + Vector2(1, 1), 0, Vector2(1, .5))
		slice.draw_circle(Vector2.ZERO, 9.0, Color(.015, .03, .035, .32))
		slice.draw_set_transform(Vector2.ZERO)
	if x1 <= x0:
		return true
	var target := Rect2(Vector2(x0, -pivot.y) - slice.position, Vector2(x1 - x0, size.y))
	slice.draw_texture_rect_region(entry["texture"], target, Rect2(x0 + pivot.x, 0, x1 - x0, size.y))
	return true


## Guarita do Retorno: a pedra, o lintel, a corrente e o sino; as chamas seguem no código, nos pontos que
## `guarita_flames` devolve (âncoras do .json, dentro dos nichos).
static func draw_guarita(canvas: CanvasItem) -> bool:
	var entry := art("guarita_retorno")
	if entry.is_empty():
		return false
	canvas.draw_texture(entry["texture"], -(entry["pivot"] as Vector2))
	return true


static func guarita_flames() -> Array:
	var anchors: Dictionary = art("guarita_retorno").get("anchors", {})
	var points := []
	for key in ["chama_a", "chama_b"]:
		if anchors.has(key):
			points.append(anchors[key])
	return points
