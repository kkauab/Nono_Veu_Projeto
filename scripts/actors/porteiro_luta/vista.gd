extends RefCounted
## Atlas da luta nova do Porteiro (porteiro_luta_v1). Só leitura: devolve quadro, eventos e a raiz (px que o corpo avança).
const DIR := "res://assets/sprites/porteiro_luta_v1/"
const MANIFEST := DIR + "porteiro_luta_v1.json"
static var _data: Dictionary = {}
static var _textures: Array = []


static func ready() -> bool:
	return not data().is_empty()


static func data() -> Dictionary:
	if not _data.is_empty():
		return _data
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not parsed is Dictionary:
		return {}
	var textures: Array = []
	for part in parsed["partes"]:
		var texture := load(DIR + str(part["arquivo"])) as Texture2D
		if texture == null:
			return {}
		textures.append(texture)
	_textures = textures
	_data = parsed
	return _data


static func clip(name: String) -> Dictionary:
	return data()["clipes"].get(name, {})


static func has(name: String) -> bool:
	return data()["clipes"].has(name)


static func duration(name: String) -> float:
	return float(clip(name)["duracao"])


static func event(name: String, key: String) -> float:
	return float(clip(name).get("eventos", {}).get(key, -1.0))


## Quanto o corpo já avançou na direção do golpe, em px, no instante `seconds`.
static func root_at(name: String, seconds: float) -> float:
	var curve: Array = clip(name).get("raiz", [])
	if curve.is_empty():
		return 0.0
	var at := clampf(seconds * 48.0, 0.0, curve.size() - 1.0)
	var low := int(at)
	return lerpf(float(curve[low]), float(curve[mini(low + 1, curve.size() - 1)]), at - low)


static func frame_at(name: String, seconds: float) -> int:
	var info := clip(name)
	var ticks: Array = info["ticks"]
	var total := roundi(float(info["duracao"]) * 24.0)
	var tick := int(floor(seconds * 24.0 + .01))
	tick = posmod(tick, total) if bool(info["loop"]) else clampi(tick, 0, total - 1)
	var acc := 0
	for i in ticks.size():
		acc += int(ticks[i])
		if tick < acc:
			return i
	return ticks.size() - 1


static func draw(canvas: CanvasItem, name: String, direction: int, frame: int, at := Vector2.ZERO, tint := Color.WHITE) -> void:
	var row: Array = clip(name)["direcoes"][str(direction)][frame]
	canvas.draw_texture_rect_region(_textures[int(row[6])], Rect2(at + Vector2(row[4], row[5]), Vector2(row[2], row[3])), Rect2(row[0], row[1], row[2], row[3]), tint)


## Ponta e base da lâmina (px relativos ao pé) mais perto do instante; [] fora dos cortes.
static func blade(name: String, direction: int, seconds: float) -> Array:
	var best: Array = []
	for sample: Array in clip(name).get("rastro", {}).get(str(direction), []):
		if float(sample[0]) / 24.0 <= seconds + .001:
			best = sample
	if best.is_empty() or seconds - float(best[0]) / 24.0 > .05:
		return []
	return [Vector2(best[1], best[2]), Vector2(best[3], best[4])]


## Ponta da lança em qualquer instante do golpe (onde o brilho da mira aparece).
static func tip(name: String, direction: int, seconds: float) -> Vector2:
	var row: Array = clip(name).get("ponta", {}).get(str(direction), [])
	if row.is_empty():
		return Vector2(0, -60)
	var at: Array = row[clampi(roundi(seconds * 24.0), 0, row.size() - 1)]
	return Vector2(at[0], at[1])


static func index_of(aim: Vector2) -> int:
	return posmod(roundi(aim.angle() / (PI / 4.0)), 8)
