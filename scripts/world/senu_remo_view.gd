extends RefCounted
## Senu 3D+2D remando (tools/blender/senu_3d2d_v1/remo_3d2d.py). Só apresentação do barco (sea_boat.gd):
## física, remada, respingos e colisão continuam iguais. Chaves: "senu" e "remo" de scripts/core/arte_3d2d.gd
## (`--senu-antigo` ou `--remo-antigo` voltam ao Senu desenhado no casco boat_v4).
##
## O atlas tem, por direção do barco (16, as mesmas do boat_v4), quatro camadas desenhadas nesta ordem:
## fundo do casco, "base" (Senu + remos), borda próxima do casco e "fora" (remo próximo por cima da borda).

const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const PATH := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1_remo"
## O mesmo atlas com outra veste (scripts/progression/senu_skins.gd).
const SKIN_PATH := "res://assets/sprites/senu_3d2d_v1/skins/%s/senu_3d2d_v1_remo"
## Giro da proa (rad/s) a partir do qual Senu rema de um lado só.
const TURN_MIN := .8

static var _data: Dictionary = {}
static var _atlas: Texture2D
static var _tried := false
static var _path := PATH


static func available() -> bool:
	if not (Arte3D2D.on("senu") and Arte3D2D.on("remo")):
		return false
	return _load()


static func wear(id: String) -> void:
	var path := SKIN_PATH % id
	if not ResourceLoader.exists(path + ".png") or not FileAccess.file_exists(path + ".json"): path = PATH
	if path == _path: return
	_path = path
	_tried = false
	_atlas = null


static func _load() -> bool:
	if _tried:
		return _atlas != null
	_tried = true
	if not ResourceLoader.exists(_path + ".png") or not FileAccess.file_exists(_path + ".json"):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path + ".json"))
	if not parsed is Dictionary:
		return false
	_data = parsed
	_atlas = load(_path + ".png") as Texture2D
	return _atlas != null


static func data() -> Dictionary:
	_load()
	return _data


static func frame_count(clip: String) -> int:
	return (data().get("clipes", {}).get(clip, {}).get("ticks", []) as Array).size()


## [clipe, quadro] pelo estado do barco. `turn` > 0: a proa gira para estibordo (rema o remo de bombordo).
static func pick(rowing: bool, stroke: float, turn: float, clock: float) -> Array:
	if not rowing:
		var ticks: Array = data().get("clipes", {}).get("parado", {}).get("ticks", [6])
		var total := 0.0
		for t in ticks:
			total += float(t)
		var at := fposmod(clock * 24.0, maxf(total, 1.0))
		for i in ticks.size():
			at -= float(ticks[i])
			if at < 0.0:
				return ["parado", i]
		return ["parado", 0]
	var clip := "remar"
	if turn > TURN_MIN:
		clip = "virar_estibordo"
	elif turn < -TURN_MIN:
		clip = "virar_bombordo"
	var count := maxi(1, frame_count(clip))
	return [clip, int(fposmod(stroke, 1.0) * count) % count]


static func _blit(canvas: CanvasItem, rect: Array, at: Vector2, atlas: Texture2D = null) -> void:
	if rect.size() < 6:
		return
	var region := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
	canvas.draw_texture_rect_region(atlas if atlas != null else _atlas, Rect2(at + Vector2(float(rect[4]), float(rect[5])), region.size), region)


## Desenha casco + Senu remando com o centro do barco em `at`. Devolve false sem o atlas ou sem a direção.
static func draw(canvas: CanvasItem, direction: int, clip: String, index: int, at: Vector2) -> bool:
	if not available():
		return false
	var key := str(posmod(direction, int(_data.get("direcoes", 16))))
	var info: Dictionary = _data.get("clipes", {}).get(clip, {})
	var bases: Array = info.get("direcoes", {}).get(key, [])
	if bases.is_empty():
		return false
	var i := clampi(index, 0, bases.size() - 1)
	var hull: Dictionary = _data.get("casco", {})
	# Casco com textura (objetos_3d.gd), num atlas próprio; o atlas do Senu remando não muda.
	var textured := Objetos3D.casco_senu()
	var hull_atlas := Objetos3D.casco_atlas() if not textured.is_empty() else _atlas
	if not textured.is_empty():
		hull = textured
	_blit(canvas, hull.get("fundo", {}).get(key, []), at, hull_atlas)
	_blit(canvas, bases[i], at)
	_blit(canvas, hull.get("borda", {}).get(key, []), at, hull_atlas)
	var fora: Array = info.get("fora", {}).get(key, [])
	if i < fora.size():
		_blit(canvas, fora[i], at)
	return true
