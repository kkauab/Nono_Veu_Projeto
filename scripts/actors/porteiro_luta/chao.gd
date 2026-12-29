extends Node2D
## Marcas da luta no piso e rastro da lança. Só desenho: o dano fica em porteiro_luta.gd.
## O corpo avisa primeiro; marca no chão só onde o golpe pega área.
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const Flipbook := preload("res://scripts/art/senu_3d2d_v1/flipbook.gd")
const FX_DIR := "res://assets/sprites/porteiro_3d2d_v1/efeitos/"
const GOLD := Color("c7a263")
const LIGHT := Color("ffe7a3")
const TRAIL := .19  # quanto dura o rastro da lança, em segundos
static var _meta: Dictionary = {}
var freeze := 0.0
var marks: Array[Dictionary] = []
var trail: Array[Dictionary] = []
var names: Array[Dictionary] = []
var waves: Array[Dictionary] = []
var chain: Array = []  # corrente esticada: [mão, ponta] no mundo
var _front: Node2D
var _chained := false


func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(FX_DIR + "efeitos.json"))
	_front = Node2D.new()
	_front.name = "Rastro"
	_front.z_as_relative = false
	_front.z_index = 1
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_front.draw.connect(_draw_trail)
	add_child(_front)


func clear() -> void:
	marks.clear()
	trail.clear()
	names.clear()
	waves.clear()
	for child in get_children():
		if child is Flipbook:
			child.queue_free()
	queue_redraw()
	_front.queue_redraw()


## Aviso de área: cresce até `seconds` e some logo depois. `ghost` = golpe do eco (azulado).
func warn(shape: Dictionary, at: Vector2, aim: Vector2, seconds: float, ghost := false, key := "") -> void:
	if shape.is_empty():
		return
	marks.append({"shape": shape, "at": at, "aim": aim, "t": 0.0, "end": maxf(.05, seconds), "ghost": ghost, "key": key})


func move_mark(key: String, at: Vector2, aim: Vector2) -> void:
	for mark in marks:
		if mark["key"] == key:
			mark["at"] = at
			mark["aim"] = aim


## Onda do sino e do Último Nome: o anel desenhado é exatamente o que fere.
func wave(shape: Dictionary, at: Vector2) -> void:
	waves.append({"shape": shape, "at": at, "t": 0.0})


func add_blade(tip: Vector2, base: Vector2, stroke: int, ghost := false) -> void:
	trail.append({"tip": tip, "base": base, "life": TRAIL, "stroke": stroke, "ghost": ghost})


func book(kind: String, at: Vector2, row := 0, above := false) -> void:
	var info: Dictionary = _meta[kind]
	var fb := Flipbook.new()
	fb.setup(load(FX_DIR + str(info["arquivo"])), Vector2i(info["celula"][0], info["celula"][1]), Vector2i(info["pivo"][0], info["pivo"][1]), row, info["ticks"], self)
	fb.position = at.round()
	add_child(fb)
	if above:
		fb.z_as_relative = false
		fb.z_index = 2


func add_name(at: Vector2) -> Dictionary:
	var entry := {"at": at, "t": 0.0, "blast": -1.0}
	names.append(entry)
	return entry


func _process(delta: float) -> void:
	var busy := not marks.is_empty() or not trail.is_empty() or not names.is_empty() or not waves.is_empty() or not chain.is_empty() or _chained
	_chained = not chain.is_empty()
	if not busy or freeze > 0.0:
		return
	for mark in marks:
		mark["t"] += delta
	marks = marks.filter(func(mark: Dictionary) -> bool: return float(mark["t"]) < float(mark["end"]) + .12)
	for piece in trail:
		piece["life"] -= delta
	trail = trail.filter(func(piece: Dictionary) -> bool: return float(piece["life"]) > 0.0)
	for ring in waves:
		ring["t"] += delta
	waves = waves.filter(func(ring: Dictionary) -> bool: return float(ring["t"]) < float(ring["shape"]["wave_seconds"]))
	for entry in names:
		entry["t"] += delta
	names = names.filter(func(entry: Dictionary) -> bool: return float(entry["blast"]) < 0.0 or float(entry["t"]) < float(entry["blast"]) + .1)
	queue_redraw()
	_front.queue_redraw()


func _outline(shape: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	match str(shape["kind"]):
		"disc":
			var centre := Data.metric(Data.vector(shape.get("offset", [0, 0])))
			for i in 33:
				points.append(centre + Vector2.from_angle(TAU * i / 32.0) * float(shape["radius"]))
		"ring":
			for i in 49:
				points.append(Vector2.from_angle(TAU * i / 48.0) * float(shape["reach"]))
		"line":
			var w := float(shape["width"])
			var r := float(shape["reach"])
			points = PackedVector2Array([Vector2(8, -w), Vector2(r - 8, -w), Vector2(r, 0), Vector2(r - 8, w), Vector2(8, w), Vector2(8, -w)])
		"arc":
			var half := deg_to_rad(float(shape["degrees"]) * .5)
			points.append(Vector2.ZERO)
			for i in 25:
				points.append(Vector2.from_angle(lerpf(-half, half, i / 24.0)) * float(shape["reach"]))
			points.append(Vector2.ZERO)
	return points


func _placed(points: PackedVector2Array, at: Vector2, aim: Vector2, scale_by := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(at + Data.ground((p * scale_by).rotated(aim.angle())))
	return out


func _draw() -> void:
	for mark in marks:
		var k := clampf(float(mark["t"]) / float(mark["end"]), 0, 1)
		var done: bool = float(mark["t"]) >= float(mark["end"])
		var colour := Color("9fc4c0") if mark["ghost"] else GOLD
		var points := _outline(mark["shape"])
		var ring := str(mark["shape"]["kind"]) == "ring"
		if not ring:
			var fill := _placed(points, mark["at"], mark["aim"])
			fill.remove_at(fill.size() - 1)
			draw_colored_polygon(fill, Color(LIGHT if done else colour, .34 if done else .10 + .14 * k))
		draw_polyline(_placed(points, mark["at"], mark["aim"]), Color(colour, .3 if ring else .5 + .5 * k), 1.0, false)
		if str(mark["shape"]["kind"]) == "disc" and not done:
			var centre := Data.orient(Data.vector(mark["shape"].get("offset", [0, 0])), mark["aim"])
			var inner := PackedVector2Array()
			for i in 25:
				inner.append(mark["at"] + centre + Data.ground(Vector2.from_angle(TAU * i / 24.0) * float(mark["shape"]["radius"]) * (1.0 - k)))
			draw_polyline(inner, Color(colour, .7), 1.0, false)
	for ring in waves:
		var k := float(ring["t"]) / float(ring["shape"]["wave_seconds"])
		var half := float(ring["shape"]["width"]) * .5
		for edge: float in [half, half - 3, 0.0, -half]:
			var points := PackedVector2Array()
			for i in 49:
				points.append(ring["at"] + Data.ground(Vector2.from_angle(TAU * i / 48.0) * maxf(0, float(ring["shape"]["reach"]) * k + edge)))
			draw_polyline(points, Color(LIGHT if edge > 0 else GOLD, (.95 if edge > 0 else .5) * (1.0 - k * .45)), 2.0 if edge == half else 1.0, false)
	for entry in names:
		_draw_name(entry)


## Nome gasto no piso: acende devagar e clareia antes de estourar.
func _draw_name(entry: Dictionary) -> void:
	var at: Vector2 = entry["at"]
	var left := float(entry["blast"]) - float(entry["t"]) if float(entry["blast"]) >= 0.0 else 9.0
	var heat := clampf(1.0 - left / .5, 0, 1)
	var colour := GOLD.lerp(LIGHT, heat)
	colour.a = clampf(float(entry["t"]) / .25, 0, 1) * (.55 + .45 * heat)
	var points := PackedVector2Array()
	for i in 25:
		points.append(at + Data.ground(Vector2.from_angle(TAU * i / 24.0) * 21.0))
	if heat > 0:
		draw_colored_polygon(points.slice(0, 24), Color(colour, .22 * heat))
	draw_polyline(points, colour, 1.0, false)
	for row in 2:
		for mark in 4:
			var p := (at + Vector2(mark * 4 - 8 - row * 2, row * 4 - 3)).round()
			draw_line(p, p + Vector2(2, -2 if (mark + row) % 2 else 2), colour, 1.0)


## Corrente de elos em pixels inteiros, com barriga (`sag`) no meio.
func links(canvas: CanvasItem, a: Vector2, b: Vector2, alpha := 1.0, sag := 0.0) -> void:
	var count := maxi(1, roundi(a.distance_to(b) / 5.0))
	var last := a.round()
	for i in range(1, count + 1):
		var k := float(i) / count
		var p := (a.lerp(b, k) + Vector2(0, sin(k * PI) * sag)).round()
		canvas.draw_line(last, p, Color("2b211a", alpha), 3.0)
		last = p
	for i in count + 1:
		var k := float(i) / count
		var p := (a.lerp(b, k) + Vector2(0, sin(k * PI) * sag)).round()
		if i % 2 == 0:
			canvas.draw_rect(Rect2(p - Vector2(3, 2), Vector2(6, 5)), Color("2b211a", alpha))
			canvas.draw_rect(Rect2(p - Vector2(2, 1), Vector2(4, 1)), Color("ffdc84", alpha))
			canvas.draw_rect(Rect2(p + Vector2(-2, 1), Vector2(4, 1)), Color("a87a35", alpha))
		else:
			canvas.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 2)), Color("d9a548", alpha))


func _draw_trail() -> void:
	if chain.size() == 2:
		links(_front, chain[0], chain[1])
	for i in range(1, trail.size()):
		var a := trail[i - 1]
		var b := trail[i]
		if a["stroke"] != b["stroke"]:
			continue
		var k := clampf(float(b["life"]) / TRAIL, 0, 1)
		var colour := Color("a9d6cf") if b["ghost"] else (LIGHT if k > .6 else Color("e0ac4a"))
		var middle_a: Vector2 = (a["base"] as Vector2).lerp(a["tip"], .1 + .6 * (1 - k))
		var middle_b: Vector2 = (b["base"] as Vector2).lerp(b["tip"], .1 + .6 * (1 - k))
		for tri in [PackedVector2Array([middle_a, a["tip"], b["tip"]]), PackedVector2Array([middle_a, b["tip"], middle_b])]:
			if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > .5:
				_front.draw_colored_polygon(tri, Color(colour, .85 * k))
