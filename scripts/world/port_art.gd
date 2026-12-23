extends RefCounted
## Pixelorama v7: cada pixel de cenário corresponde a um pixel do mundo.

static var _materials: Texture2D
static var _entries: Dictionary = {}
static var _loaded := false
static var _water_material: ShaderMaterial
static var _ground_lines: Dictionary = {}
static var _art_bottoms: Dictionary = {}
static var _footprints: Dictionary = {}
const CELL := 192
const COLUMNS := 4
const THEMES := ["stone", "sand", "wood", "mosaic", "garden", "crypt", "aqueduct", "arena"]

static func _ensure() -> void:
	if _loaded: return
	var path := "res://assets/world/port_pixel_v7_manifest.json"
	if not ResourceLoader.exists("res://assets/world/port_pixel_v7.png") or not FileAccess.file_exists(path): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary: return
	_materials = load("res://assets/world/port_pixel_v7.png") as Texture2D
	_entries = data.get("props", {})
	_loaded = _materials != null

static func draw_tile(canvas: CanvasItem, center: Vector2, theme: String, tile: Vector2i) -> bool:
	_ensure()
	if _materials == null: return false
	var theme_index := maxi(0, THEMES.find(theme))
	var variant := posmod(tile.x * 73 + tile.y * 193, 4)
	var index := theme_index * 4 + variant
	var region := Rect2(Vector2(index % COLUMNS, index / COLUMNS) * CELL + Vector2(64, 80), Vector2(64, 32))
	canvas.draw_texture_rect_region(_materials, Rect2(center + Vector2(-32, -16), Vector2(64, 32)), region)
	return true

static func _entry(kind: String) -> Dictionary:
	_ensure()
	return _entries.get(_art_name(kind), {})

static func _art_name(kind: String) -> String:
	return str({"pillar": "obelisk", "statue": "obelisk", "torch": "brazier", "crate": "cargo", "warehouse": "warehouse", "arch": "arch", "stall": "stall", "palm": "palm", "wall": "wall", "boat": "boat", "stairs": "stairs", "temple": "temple", "lighthouse": "lighthouse", "grand_temple": "temple", "grand_warehouse": "warehouse", "grand_arch": "arch", "grand_obelisk": "obelisk"}.get(kind, ""))

static func prop_extent(kind: String) -> Vector2:
	var big := _big_entry(kind)
	if not big.is_empty(): return Vector2(big["content_size"])
	var entry := _entry(kind)
	if entry.is_empty(): return Vector2.ZERO
	var size: Array = entry["content_size"]
	return Vector2(float(size[0]), float(size[1]))

static func draw_prop(canvas: CanvasItem, kind: String, _variant: int = 0) -> bool:
	# Bairros 3D (bairros_3d.gd): a peça desta posição tem desenho próprio.
	var bairro := Bairros3D.art_for(canvas)
	if not bairro.is_empty():
		Bairros3D.draw(canvas, bairro)
		return true
	# Objetos 3D com textura (objetos_3d.gd): o navio de cenário 2x, com água própria.
	if kind == "boat" and Objetos3D.draw_boat(canvas):
		return true
	var big := _big_entry(kind)
	if not big.is_empty():
		canvas.draw_texture(big["texture"], -Vector2(big["pivot"]))
		return true
	var entry := _entry(kind)
	if entry.is_empty() or _materials == null: return false
	var index := int(entry["frame"])
	var region := Rect2((index % COLUMNS) * CELL, (index / COLUMNS) * CELL, CELL, CELL)
	canvas.draw_texture_rect_region(_materials, Rect2(-96, -176, CELL, CELL), region)
	if kind == "torch":
		var clock := float(canvas.get("_time"))
		var fire := Vector2(0, -float(entry["content_size"][1]) + 12)
		var flicker := roundf(sin(clock * 11.7) * 2)
		canvas.draw_rect(Rect2(fire + Vector2(-3, -7 + flicker), Vector2(6, 9 - flicker)), Color("e69d4a"))
		canvas.draw_rect(Rect2(fire + Vector2(-1, -5), Vector2(3, 7)), Color("f5cc76"))
	return true

## A run of columns of a prop frame, at the same pivot as draw_prop. `from` and
## `to` count from the center of the cell.
static func draw_prop_columns(canvas: CanvasItem, kind: String, from: int, to: int) -> bool:
	var bairro := Bairros3D.art_for(canvas)
	if not bairro.is_empty():
		Bairros3D.draw_columns(canvas, bairro, from, to)
		return true
	var big := _big_entry(kind)
	if not big.is_empty():
		var pivot: Vector2i = big["pivot"]
		var canvas_size: Vector2i = big["canvas"]
		canvas.draw_texture_rect_region(big["texture"], Rect2(from, -pivot.y, to - from, canvas_size.y), Rect2(from + pivot.x, 0, to - from, canvas_size.y))
		return true
	var entry := _entry(kind)
	if entry.is_empty() or _materials == null: return false
	var index := int(entry["frame"])
	var cell := Vector2((index % COLUMNS) * CELL, (index / COLUMNS) * CELL)
	canvas.draw_texture_rect_region(_materials, Rect2(from, -176, to - from, CELL), Rect2(cell + Vector2(from + 96, 0), Vector2(to - from, CELL)))
	return true

## Where each column of a prop frame meets the floor nearest the camera, indexed
## from the left edge of the cell (NAN where the column is empty). Overhangs such
## as lintels, awnings and banners take the line between the columns that do
## touch the floor, so an actor under an arch keeps its place.
static func ground_line(kind: String) -> PackedFloat32Array:
	return _measured(kind, _ground_lines)

## Lowest painted pixel of each column of a prop frame, same indexing.
static func art_bottom(kind: String) -> PackedFloat32Array:
	return _measured(kind, _art_bottoms)

## Ground-plane silhouette of a prop frame, in the same space as draw_prop. The
## pivot is the front corner of the base, so the base lies behind it. Built from
## the floor-touching columns around the lowest pixel (a palm's trunk, not its
## leaves) and closed by the hidden back corner: left + right - front.
static func footprint(kind: String) -> PackedVector2Array:
	var bottom := art_bottom(kind)
	if bottom.is_empty(): return PackedVector2Array()
	var frame: Variant = _cache_key(kind)
	var px := pivot_x(kind)
	# Packed arrays are shared: callers scale their own copy, never the cached one.
	if _footprints.has(frame): return _footprints[frame].duplicate()
	var lowest := -1
	for x in range(bottom.size()):
		if _touches_floor(bottom, x, px) and (lowest < 0 or bottom[x] > bottom[lowest]): lowest = x
	var first := lowest
	var last := lowest
	while first > 0 and _touches_floor(bottom, first - 1, px): first -= 1
	while last < bottom.size() - 1 and _touches_floor(bottom, last + 1, px): last += 1
	var contour := PackedVector2Array()
	var front := Vector2(0, -INF)
	for x in range(first, last + 1):
		# Bottom edge of the lowest pixel of each column.
		var point := Vector2(x - px + .5, bottom[x] + 1)
		contour.append(point)
		if point.y > front.y: front = point
	contour.append(contour[0] + contour[contour.size() - 1] - front)
	var hull := Geometry2D.convex_hull(contour)
	hull.remove_at(hull.size() - 1)
	_footprints[frame] = hull
	return hull.duplicate()

static func _touches_floor(bottom: PackedFloat32Array, x: int, px: int = 96) -> bool:
	# Isometric bases rise half a pixel per pixel away from the pivot.
	return not is_nan(bottom[x]) and bottom[x] >= -absf(x - px) * .5 - 18

static func _measured(kind: String, table: Dictionary) -> PackedFloat32Array:
	var big := _big_entry(kind)
	if not big.is_empty():
		var key := "big:" + kind
		if not _art_bottoms.has(key):
			var image: Image = big["texture"].get_image()
			if image.is_compressed(): image.decompress()
			var pivot: Vector2i = big["pivot"]
			_art_bottoms[key] = _measure_bottom(image, Vector2i.ZERO, image.get_width(), pivot.y)
			_ground_lines[key] = _clamp_to_foundations(_ground_from(_art_bottoms[key], pivot.x), big_foundations(kind), pivot.x)
		return table.get(key, PackedFloat32Array())
	_ensure()
	var entry := _entry(kind)
	if entry.is_empty() or _materials == null: return PackedFloat32Array()
	if not _ground_lines.has(int(entry["frame"])):
		var image := _materials.get_image()
		if image.is_compressed(): image.decompress()
		for name in _entries:
			var frame := int(_entries[name]["frame"])
			_art_bottoms[frame] = _measure_bottom(image, Vector2i((frame % COLUMNS) * CELL, (frame / COLUMNS) * CELL))
			_ground_lines[frame] = _ground_from(_art_bottoms[frame])
	return table.get(int(entry["frame"]), PackedFloat32Array())

static func _measure_bottom(image: Image, cell: Vector2i, width: int = CELL, pivot_y: int = 176) -> PackedFloat32Array:
	var bottom := PackedFloat32Array()
	bottom.resize(width)
	var height := CELL if width == CELL else image.get_height()
	for x in range(width):
		bottom[x] = NAN
		for y in range(height - 1, -1, -1):
			if image.get_pixel(cell.x + x, cell.y + y).a > .5:
				bottom[x] = y - pivot_y
				break
	return bottom

static func _ground_from(bottom: PackedFloat32Array, px: int = 96) -> PackedFloat32Array:
	var grounded: Array[int] = []
	for x in range(bottom.size()):
		if _touches_floor(bottom, x, px): grounded.append(x)
	var line := bottom.duplicate()
	for x in range(bottom.size()):
		if is_nan(bottom[x]) or grounded.has(x): continue
		var left := -1
		var right := -1
		for column in grounded:
			if column < x: left = column
			elif right < 0: right = column
		if left >= 0 and right >= 0:
			line[x] = lerpf(bottom[left], bottom[right], float(x - left) / (right - left))
		elif left >= 0 or right >= 0:
			line[x] = bottom[maxi(left, right)]
	return line

## A arte 3D+2D desenha areia e entulho à frente da base sólida; a profundidade
## de cada coluna segue a frente da colisão medida no Blender, para que Senu,
## encostado na base, fique na frente da fachada e não a faça sumir.
static func _clamp_to_foundations(line: PackedFloat32Array, polygons: Array[PackedVector2Array], px: int) -> PackedFloat32Array:
	if polygons.is_empty(): return line
	var front := PackedFloat32Array()
	front.resize(line.size())
	front.fill(NAN)
	for x in range(line.size()):
		var at := x - px + .5
		for polygon in polygons:
			for index in polygon.size():
				var a := polygon[index]
				var b := polygon[(index + 1) % polygon.size()]
				if (a.x <= at and b.x >= at) or (b.x <= at and a.x >= at):
					var y := a.y if is_equal_approx(a.x, b.x) else lerpf(a.y, b.y, (at - a.x) / (b.x - a.x))
					if is_nan(front[x]) or y > front[x]: front[x] = y
	var first := -1
	var last := -1
	for x in range(front.size()):
		if not is_nan(front[x]):
			if first < 0: first = x
			last = x
	if first < 0: return line
	var result := line.duplicate()
	for x in range(result.size()):
		if is_nan(result[x]): continue
		# A menor frente numa janela da largura de Senu: encostado na lateral de uma
		# base redonda, ele não fica atrás das colunas vizinhas, que descem mais.
		var limit := INF
		for near in range(x - 7, x + 8):
			var value := front[clampi(near, first, last)]
			if not is_nan(value): limit = minf(limit, value)
		if is_inf(limit): continue
		result[x] = minf(result[x], limit)
	return result

## O material da água, compartilhado; sea_depth.gd liga nele o mapa de profundidade.
static func water_material() -> ShaderMaterial:
	if _water_material == null:
		_water_material = ShaderMaterial.new()
		_water_material.shader = load("res://assets/shaders/harbor_pixel_water.gdshader") as Shader
	return _water_material

static func draw_water(canvas: CanvasItem, rect: Rect2, _clock: float) -> bool:
	_ensure()
	if _materials == null: return false
	canvas.material = water_material()
	canvas.draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), _materials)
	return true


# Monumentos 3D+2D (fase 1 da ampliação do Porto, 13/12/2026). Cada monumento
# grande tem textura própria, maior que a célula de 192 px, com pivô no canto da
# frente da base. Só vale com a chave Arte3D2D "monumentos" e o manifesto
# instalado; sem ele, tudo segue o atlas v7.
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
## Testes podem apontar para outro manifesto (e chamar reset_monuments).
static var big_manifest := "res://assets/world/monumentos_3d2d_v1/manifest.json"
static var _big: Dictionary = {}
static var _big_loaded := false

static func _big_entry(kind: String) -> Dictionary:
	if not _big_loaded:
		_big_loaded = true
		if Arte3D2D.on("monumentos") and FileAccess.file_exists(big_manifest):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(big_manifest))
			if data is Dictionary:
				for name in data.get("props", {}):
					var item: Dictionary = data["props"][name]
					var path := big_manifest.get_base_dir() + "/" + str(item["texture"])
					var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
					if texture == null and FileAccess.file_exists(path):
						texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
					if texture == null: continue
					_big[name] = {"texture": texture, "pivot": Vector2i(item["pivot"][0], item["pivot"][1]),
						"canvas": Vector2i(item["canvas"][0], item["canvas"][1]),
						"content_size": Vector2(item["content_size"][0], item["content_size"][1]),
						"foundations": item.get("foundations", [])}
	if kind == "boat":
		var ship := Objetos3D.boat_entry()
		if not ship.is_empty(): return ship
	# Colunas e estátuas pequenas ("pillar", "statue") continuam do atlas v7: o
	# obelisco grande é um tipo próprio, posto à mão onde a praça pede um marco.
	if kind in ["pillar", "statue"]: return {}
	return _big.get(_art_name(kind), _big.get(kind, {}))

## Há arte 3D+2D instalada para este tipo (as peças "kit_*" só existem assim).
static func has_big(kind: String) -> bool:
	return not _big_entry(kind).is_empty()

static var BASE_WEDGE := PackedVector2Array([Vector2(0, -2), Vector2(4000, -2002), Vector2(-4000, -2002)])

## Polígonos de colisão no chão medidos no Blender (px relativos ao pivô); vazio sem monumento.
static func big_foundations(kind: String) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for polygon in _big_entry(kind).get("foundations", []):
		var points := PackedVector2Array()
		for point in polygon: points.append(Vector2(point[0], point[1]))
		# Pontos quase colineares do Blender: refaz a envoltória para a colisão convexa.
		points = Geometry2D.convex_hull(points)
		if points.size() <= 3: continue
		points.remove_at(points.size() - 1)
		# A base fica atrás do pivô (o canto da frente): degraus e rebocos do Blender
		# que passam dele virariam uma parede invisível diante da fachada.
		for clipped in Geometry2D.intersect_polygons(points, BASE_WEDGE):
			if clipped.size() >= 3: result.append(clipped)
	return result

## Coluna do pivô dentro da arte do tipo (96 no atlas v7).
static func pivot_x(kind: String) -> int:
	var big := _big_entry(kind)
	return 96 if big.is_empty() else int(big["pivot"].x)

static func _cache_key(kind: String) -> Variant:
	return "big:" + kind if not _big_entry(kind).is_empty() else int(_entry(kind)["frame"])

## Para testes: esquece os monumentos carregados.
static func reset_monuments() -> void:
	_big_loaded = false
	_big.clear()
	for table in [_art_bottoms, _ground_lines, _footprints]:
		for key in table.keys():
			if key is String: table.erase(key)
