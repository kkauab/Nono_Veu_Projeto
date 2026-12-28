extends RefCounted
## Esboço do Senu (22/12/2026): o Porto desenhado à mão, a tinta, como se Senu tivesse feito o
## mapa. A costa segue para além das bordas, com colinas, estradas e o braço do Nilo, para o
## porto parecer parte de um continente. Costa, mar, colinas, estradas, rio e o contorno de cada
## sala vêm prontos de assets/ui/caderno_v2/esboco_mapa.json (tools/caderno_v2/exportar_esboco.py),
## em unidades (u, v) do mapa: u = tx - ty e v = (tx + ty) × SQ, com tx, ty em tiles de
## port_layout.gd. Aqui entram só as salas que Senu conhece, os caminhos, o laço vermelho na sala
## atual e os nomes. As linhas são tinta lisa na resolução da janela (com antialias); os símbolos
## das salas são pixel art em escala inteira; o texto segue notebook_ink.gd (Ink.SMALL).
##
## Uso: crie um, ajuste known, hinted, current, center, scale e size, e chame draw(canvas, ui_scale)
## no _draw de um Control que corta o conteúdo (clip_contents), depois de Ink.begin. Tudo em D.

const Layout = preload("res://scripts/world/port_layout.gd")
const ChartArt = preload("res://scripts/ui/notebook_chart_art.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const DATA := "res://assets/ui/caderno_v2/esboco_mapa.json"
const INK := Color("33261a")
const INK2 := Color("5a4630")
const PENCIL := Color("9a8a70")
const RED := Color("9a3a26")
const BLUE := Color("4f7f94")
const BLUE_WASH := Color("8fb4bc")
const PAPER := Color("e2d2ac")
const HALO := Color("e4d4ae")
const NOTE := Color("64513a")
const WASH := {"mosaic": Color("c99868"), "wood": Color("b08a5a"), "sand": Color("d4b27a"), "stone": Color("a89a7c"),
	"crypt": Color("8f8590"), "garden": Color("8c9a5c"), "aqueduct": Color("7fa79c"), "arena": Color("b98a5a")}
const BOAT := ["...k...", "...kp..", "...kpp.", "kkkkkkk", ".kwwwk."]
const BOAT_INK := {"k": Color("33261a"), "p": Color("efe2c0"), "w": Color("a87a4a")}
## Rótulos longos que não cabem ao lado da sala na vista inteira.
const SHORT := {"aqueduct": "Aqueduto", "bridge": "Ponte", "echo_descent": "Descida"}

static var _data := {}
static var _icons := {}
static var _rooms := {}

## Ids visitados (desenho a tinta, com nome) e só sabidos pelo mapa das rotas (lápis e "?").
var known: Array = []
var hinted: Array = []
var current := ""
## Sala escolhida na lista da página: nome em plaqueta.
var selected := ""
## Meio da vista em (u, v), escala em D por unidade e tamanho da vista em D.
var center := Vector2(8, 30)
var scale := 6.4
var size := Vector2(572, 600)
## Senu em (u, v); Vector2.INF esconde o losango.
var hero := Vector2.INF
## Nomes do mundo em volta (mar, estradas, rio).
var world_names := true
## Áreas da vista cobertas por outra coisa (cartucho, botões), em D da vista: nenhum nome entra nelas.
var blocked: Array[Rect2] = []
## Depois de draw: os rótulos desenhados, [{id, text, rect}] em D da vista.
var labels: Array = []

static func data() -> Dictionary:
	if not _data.is_empty(): return _data
	var raw = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if typeof(raw) != TYPE_DICTIONARY: return {}
	var q := float(raw["Q"])
	var result := {"sq": float(raw["SQ"])}
	result["coast"] = _points(raw["coast"], q)
	result["river"] = _points(raw["river"]["wash"], q)
	result["banks"] = raw["river"]["banks"].map(func(line): return _points(line, q))
	result["harbor"] = raw["harbor"].map(func(shape): return _points(shape, q))
	result["roads"] = []
	for road in raw["roads"]:
		for line in road["lines"]: result["roads"].append(_points(line, q))
	result["hills"] = PackedFloat32Array(raw["hills"].map(func(value): return float(value) / q))
	result["waves"] = _points(raw["waves"], q)
	var rooms := {}
	for id in raw["rooms"]:
		var room: Dictionary = raw["rooms"][id]
		rooms[id] = {"shape": _points(room["shape"], q), "center": Vector2(float(room["center"][0]), float(room["center"][1]))}
	result["rooms"] = rooms
	result["links"] = []
	for link in raw["links"]:
		result["links"].append({"a": str(link["a"]), "b": str(link["b"]), "kind": str(link["kind"]),
			"from": Vector2(float(link["from"][0]), float(link["from"][1])), "to": Vector2(float(link["to"][0]), float(link["to"][1]))})
	result["names"] = []
	for entry in raw["names"]:
		result["names"].append({"text": str(entry["text"]), "at": Vector2(float(entry["at"][0]), float(entry["at"][1])), "kind": str(entry["kind"]), "spacing": float(entry["spacing"])})
	var b: Array = raw["bounds"]
	result["bounds"] = Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	_data = result
	return _data

static func _points(flat: Array, q: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(int(flat.size() / 2.0))
	for index in range(result.size()):
		result[index] = Vector2(float(flat[index * 2]), float(flat[index * 2 + 1])) / q
	return result

static func room(id: String) -> Dictionary:
	if _rooms.is_empty():
		for entry in Layout.ROOMS: _rooms[entry["id"]] = entry
	return _rooms.get(id, {})

## Tile do Porto → (u, v).
static func tile_to_map(tile: Vector2) -> Vector2:
	return Vector2(tile.x - tile.y, (tile.x + tile.y) * float(data().get("sq", .62)))

## Meio da sala em (u, v).
static func room_center(id: String) -> Vector2:
	var rooms: Dictionary = data().get("rooms", {})
	if rooms.has(id): return rooms[id]["center"]
	return Vector2(8, 30)

## Senu em (u, v): pela posição no mundo; dentro de uma casa, no meio da sala atual.
static func hero_on_map(game: Node) -> Vector2:
	var point: Vector2 = game.call("map_position") if game.has_method("map_position") else game.player.position
	var tile := Layout.unproject(point)
	if tile.x >= Layout.INTERIOR_X: return room_center(str(game.current_room))
	return tile_to_map(tile + Vector2(.5, .5))

func to_view(point: Vector2) -> Vector2:
	return size * .5 + (point - center) * scale

func to_map(view_point: Vector2) -> Vector2:
	return center + (view_point - size * .5) / scale

func _xform() -> Transform2D:
	return Transform2D(0.0, Vector2(scale, scale), 0.0, size * .5 - center * scale)

## Mantém a vista dentro do mundo desenhado.
func clamp_center() -> void:
	var bounds: Rect2 = data().get("bounds", Rect2(-150, -62, 320, 184))
	var half := size * .5 / scale
	center.x = clampf(center.x, bounds.position.x + half.x, bounds.end.x - half.x) if bounds.size.x > half.x * 2 else bounds.get_center().x
	center.y = clampf(center.y, bounds.position.y + half.y, bounds.end.y - half.y) if bounds.size.y > half.y * 2 else bounds.get_center().y

func draw(canvas: CanvasItem, ui_scale: float) -> void:
	var d := data()
	labels.clear()
	if d.is_empty(): return
	var xf := _xform()
	var cull := Rect2(Vector2.ZERO, size).grow(80)
	# Mar: um véu azul de um lado da costa e faixas mais fortes junto dela.
	var coast: PackedVector2Array = xf * (d["coast"] as PackedVector2Array)
	var sea := coast.duplicate()
	var bottom := size.y + 400.0
	for point in coast: bottom = maxf(bottom, point.y + 400.0)
	sea.append(Vector2(coast[coast.size() - 1].x, bottom))
	sea.append(Vector2(coast[0].x, bottom))
	canvas.draw_colored_polygon(sea, Color(BLUE_WASH, .13))
	for band in [[4.0, 8.0, .2], [10.0, 8.0, .11], [16.0, 8.0, .06]]:
		canvas.draw_polyline(_offset(coast, band[0]), Color(BLUE_WASH, band[2]), band[1], true)
	# Ilhas conhecidas: papel por cima do mar, com a mesma faixa azul por fora.
	var rooms: Dictionary = d["rooms"]
	for id in known + hinted:
		if not room(id).has("outline") or not rooms.has(id): continue
		var shape: PackedVector2Array = xf * (rooms[id]["shape"] as PackedVector2Array)
		var outward := 1.0 if _area(_offset(shape, 1.0, true)) > _area(shape) else -1.0
		for band in [[4.0, 8.0, .2], [10.0, 8.0, .11], [16.0, 8.0, .06]]:
			canvas.draw_polyline(_closed(_offset(shape, band[0] * outward, true)), Color(BLUE_WASH, band[2]), band[1], true)
		canvas.draw_colored_polygon(shape, PAPER)
	# Rio, porto e costa.
	canvas.draw_polyline(xf * (d["river"] as PackedVector2Array), Color(BLUE_WASH, .59), 1.5 * scale, true)
	for bank in d["banks"]: canvas.draw_polyline(xf * (bank as PackedVector2Array), BLUE, 1.2, true)
	for water in d["harbor"]:
		var shape: PackedVector2Array = xf * (water as PackedVector2Array)
		canvas.draw_colored_polygon(shape, Color(BLUE_WASH, .31))
		canvas.draw_polyline(_closed(shape), BLUE, 1.4, true)
	canvas.draw_polyline(coast, INK2, 1.7, true)
	for road in d["roads"]: canvas.draw_polyline(xf * (road as PackedVector2Array), INK2, 1.0, true)
	# Colinas: arco a tinta com três traços de sombra do lado direito.
	var hills: PackedFloat32Array = d["hills"]
	for index in range(0, hills.size(), 3):
		var at := to_view(Vector2(hills[index], hills[index + 1]))
		if cull.has_point(at): _hill(canvas, at, hills[index + 2] * scale)
	# Marcas de onda no mar aberto: tamanho fixo, como traços de pena.
	for wave in d["waves"]:
		var at := to_view(wave)
		if not cull.has_point(at): continue
		var points := PackedVector2Array()
		for step in range(15): points.append(at + Vector2(step, 2.2 * sin(step / 7.0 * TAU)))
		canvas.draw_polyline(points, BLUE, 1.3, true)
	# Salas visitadas: aguada da cor do chão.
	for id in known:
		if not rooms.has(id): continue
		var tone: Color = WASH.get(str(room(id).get("theme", "stone")), WASH["stone"])
		canvas.draw_colored_polygon(xf * (rooms[id]["shape"] as PackedVector2Array), Color(tone, .27))
	var boats := _links(canvas, d)
	# Contornos: tinta nas visitadas, lápis nas só sabidas.
	for id in rooms:
		if id in known: canvas.draw_polyline(_closed(xf * (rooms[id]["shape"] as PackedVector2Array)), INK, 2.0, true)
		elif id in hinted: canvas.draw_polyline(_closed(xf * (rooms[id]["shape"] as PackedVector2Array)), PENCIL, 1.3, true)
	if rooms.has(current): _loop(canvas, xf * (rooms[current]["shape"] as PackedVector2Array), to_view(rooms[current]["center"]))
	# Símbolos das salas e barcos.
	for id in known:
		if not rooms.has(id) or not ChartArt.SPRITES.has(id): continue
		var at := to_view(rooms[id]["center"])
		if cull.has_point(at): Ink.icon(canvas, ui_scale, _icon(id), at - Vector2(0, 8.5), 27)
	for at in boats:
		if cull.has_point(at): Ink.icon(canvas, ui_scale, _icon("_boat"), at - Vector2(0, 2.5), 21)
	_labels(canvas, ui_scale, d)
	# Senu: losango de lacre um pouco abaixo e à esquerda de onde está, para não cobrir o símbolo.
	if hero.is_finite():
		var at := _hero_mark()
		if Rect2(Vector2.ZERO, size).grow(-10).has_point(at):
			Ink.diamond(canvas, at, 9, Ink.SEAL)
			Ink.diamond(canvas, at, 5, Ink.SEAL_LIGHT)

## Meio do losango de Senu, em D da vista.
func _hero_mark() -> Vector2:
	return to_view(hero) + Vector2(-16, 12)

## Caminhos entre salas: um traço curvo à mão; travessias de barco em tracejado azul ondulado.
func _links(canvas: CanvasItem, d: Dictionary) -> Array:
	var boats := []
	for link in d["links"]:
		var a: String = link["a"]
		var b: String = link["b"]
		var drawn := (a in known and b in known) or (a in known and b in hinted) or (b in known and a in hinted)
		if not drawn: continue
		var known_link := a in known and b in known
		var start := to_view(link["from"])
		var end := to_view(link["to"])
		var length := maxf(.001, start.distance_to(end))
		var dir := (end - start) / length
		var side := Vector2(-dir.y, dir.x)
		if link["kind"] == "sea_route":
			var color := BLUE if known_link else PENCIL
			var dash := PackedVector2Array()
			for step in range(int(length) + 1):
				var point: Vector2 = start + dir * step + side * 2.5 * sin(step / 22.0 * TAU)
				if int(step / 26.0) % 4 == 3:
					if dash.size() > 1: canvas.draw_polyline(dash, color, 1.4, true)
					dash.clear()
				else:
					dash.append(point)
			if dash.size() > 1: canvas.draw_polyline(dash, color, 1.4, true)
			boats.append((start + end) * .5)
			continue
		var middle := (start + end) * .5 + side * length * .06
		var from := start - dir * 2.0
		var to := end + dir * 2.0
		var points := PackedVector2Array()
		for step in range(21):
			var t := step / 20.0
			points.append(from * (1 - t) * (1 - t) + middle * 2 * (1 - t) * t + to * t * t)
		canvas.draw_polyline(points, INK if known_link else PENCIL, 1.6 if known_link else 1.2, true)
		if link["kind"] == "shortcut":
			var mark := points[10]
			canvas.draw_line(mark + Vector2(-5, -5), mark + Vector2(5, 5), RED, 2.0, true)
			canvas.draw_line(mark + Vector2(-5, 5), mark + Vector2(5, -5), RED, 2.0, true)
	return boats

## O laço vermelho em volta da sala de Senu, numa volta e pouco, como feito de uma vez só.
func _loop(canvas: CanvasItem, shape: PackedVector2Array, middle: Vector2) -> void:
	var box := Rect2(shape[0], Vector2.ZERO)
	for point in shape: box = box.expand(point)
	var rx := box.size.x * .5 + 12.0
	var ry := box.size.y * .5 + 9.0
	var points := PackedVector2Array()
	for step in range(202):
		var t := step / 180.0 * TAU * 1.12 + .5
		var grow := 1.0 + .035 * t / 6.0
		points.append(middle + Vector2(cos(t) * rx * grow, sin(t) * ry * grow))
	canvas.draw_polyline(points, RED, 2.2, true)

func _hill(canvas: CanvasItem, at: Vector2, width: float) -> void:
	var height := width * .45
	var points := PackedVector2Array()
	for step in range(17):
		var t := step / 16.0
		points.append(Vector2(at.x - width * .5 + t * width, at.y - height * pow(sin(t * PI), .8)))
	canvas.draw_polyline(points, INK2, 1.5, true)
	for k in range(3):
		var t := .6 + k * .12
		var top := Vector2(at.x - width * .5 + t * width, at.y - height * pow(sin(t * PI), .8))
		canvas.draw_line(top + Vector2(1, 2), top + Vector2(-2 + width * .06, height * .55), INK2, 1.0, true)

## Nomes: a sala de Senu primeiro, depois as vizinhas, depois as outras; um nome só entra se
## couber inteiro na vista e não cobrir outro. Os nomes do mundo vêm por último.
func _labels(canvas: CanvasItem, ui_scale: float, d: Dictionary) -> void:
	var bounds := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	var boxes: Array[Rect2] = blocked.duplicate()
	# O losango é desenhado por cima dos nomes: nenhum nome entra nele.
	if hero.is_finite(): boxes.append(Rect2(_hero_mark() - Vector2(9, 9), Vector2(18, 18)))
	var used := {}
	for id in _label_order(d):
		var at := to_view(d["rooms"][id]["center"])
		if id in hinted and id not in known:
			var mark := Rect2(at - Vector2(5, 10), Vector2(10, 18))
			if not bounds.encloses(mark): continue
			_halo_text(canvas, ui_scale, "?", mark.position, NOTE, true)
			boxes.append(mark.grow(2))
			continue
		var text := str(room(id).get("label", id))
		if used.has(text): continue
		var options := [text]
		if SHORT.has(id): options.append(SHORT[id])
		var placed := false
		for option in options:
			var w := Ink.width(canvas, ui_scale, option)
			for offset in [Vector2(0, 10), Vector2(0, -46), Vector2(w * .5 + 22, -10), Vector2(-w * .5 - 22, -10)]:
				var box := Rect2(at + offset - Vector2(w * .5, 0), Vector2(w, 18))
				if not bounds.encloses(box) or _hits(box, boxes): continue
				boxes.append(box.grow_individual(4, 2, 4, 2))
				labels.append({"id": id, "text": option, "rect": box})
				used[text] = true
				placed = true
				if id == selected and id != current:
					Ink.frame(canvas, box.grow_individual(5, 3, 5, 3), RED, HALO)
					Ink.text(canvas, ui_scale, option, box.position, Ink.SMALL, Ink.SEAL, true)
				else:
					_halo_text(canvas, ui_scale, option, box.position, RED if id == current else INK, id == current)
				break
			if placed: break
	if not world_names: return
	for entry in d["names"]:
		var color := BLUE if entry["kind"] != "road" else NOTE
		var text: String = entry["text"]
		var spacing: float = entry["spacing"]
		var w := _spaced_width(canvas, ui_scale, text, spacing)
		var box := Rect2(to_view(entry["at"]) - Vector2(w * .5, 9), Vector2(w, 18))
		if not bounds.encloses(box) or _hits(box, boxes): continue
		boxes.append(box.grow(4))
		var x := box.position.x
		for character in text:
			_halo_text(canvas, ui_scale, character, Vector2(x, box.position.y), color)
			x += Ink.width(canvas, ui_scale, character) + spacing

func _label_order(d: Dictionary) -> Array:
	var neighbours := {}
	for link in d["links"]:
		if link["a"] == current: neighbours[link["b"]] = true
		if link["b"] == current: neighbours[link["a"]] = true
	var first := []
	var near := []
	var rest := []
	for entry in Layout.ROOMS:
		var id: String = entry["id"]
		if not d["rooms"].has(id) or (id not in known and id not in hinted): continue
		if id == current or id == selected: first.append(id)
		elif neighbours.has(id): near.append(id)
		else: rest.append(id)
	return first + near + rest

func _hits(box: Rect2, boxes: Array[Rect2]) -> bool:
	for other in boxes:
		if box.intersects(other): return true
	return false

func _halo_text(canvas: CanvasItem, ui_scale: float, text: String, at: Vector2, color: Color, heavy := false) -> void:
	for offset in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2), Vector2(2, 2), Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2)]:
		Ink.text(canvas, ui_scale, text, at + offset, Ink.SMALL, HALO, heavy)
	Ink.text(canvas, ui_scale, text, at, Ink.SMALL, color, heavy)

func _spaced_width(canvas: CanvasItem, ui_scale: float, text: String, spacing: float) -> float:
	var w := 0.0
	for character in text: w += Ink.width(canvas, ui_scale, character) + spacing
	return w - spacing

static func _icon(id: String) -> Texture2D:
	if _icons.has(id): return _icons[id]
	var rows: Array = BOAT if id == "_boat" else ChartArt.SPRITES[id]
	var palette: Dictionary = BOAT_INK if id == "_boat" else ChartArt.SPRITE_INK
	var image := Image.create(str(rows[0]).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] != ".": image.set_pixel(x, y, palette[row[x]])
	_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]

## Desloca a linha pela normal (-ty, tx): na costa, positivo vai para o mar.
static func _offset(points: PackedVector2Array, distance: float, closed := false) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := points.size()
	result.resize(count)
	for index in range(count):
		var before := points[(index - 1 + count) % count] if closed else points[maxi(0, index - 1)]
		var after := points[(index + 1) % count] if closed else points[mini(count - 1, index + 1)]
		var tangent := (after - before).normalized()
		result[index] = points[index] + Vector2(-tangent.y, tangent.x) * distance
	return result

static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	if result.size() > 0: result.append(result[0])
	return result

static func _area(points: PackedVector2Array) -> float:
	var total := 0.0
	for index in range(points.size()):
		var a := points[index]
		var b := points[(index + 1) % points.size()]
		total += a.x * b.y - b.x * a.y
	return absf(total) * .5
