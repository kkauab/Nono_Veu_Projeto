extends SceneTree

# Móveis e enfeites 3D+2D das casas (moveis_3d.gd): toda peça usada no catálogo tem arte na folha, cada célula tem
# desenho dentro da folha, os móveis mantêm as 4 vistas e os enfeites os dois lados, nada fica por cima de outra
# peça nas duas paredes que aparecem, e --objetos-antigos volta ao desenho anterior.
const Catalog = preload("res://scripts/world/house_catalog.gd")
const Moveis3D = preload("res://scripts/world/moveis_3d.gd")
const InteriorArt = preload("res://scripts/world/interior_art.gd")
const RoomView = preload("res://scripts/world/room_view.gd")
const CELL := Vector2i(128, 144)
## Peças que não são objetos da folha: gente, o braseiro do porto, o carvão no chão e os riscos na parede.
const FORA := ["merit", "nakht", "adiam", "tarek", "huy", "paser", "iuny", "nebet", "wenamun", "brazier", "coal"]
const FORA_PAREDE := ["note", "tally_r"]
## Folga (tiles) aceita entre duas peças vizinhas.
const SOBRA := .06

var checks := 0
var failures: Array[String] = []
var image: Image
var sprites: Dictionary


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var antigos := "--objetos-antigos" in OS.get_cmdline_user_args()
	sprites = JSON.parse_string(FileAccess.get_file_as_string(Moveis3D.MANIFEST))["sprites"]
	image = (load(Moveis3D.TEXTURE) as Texture2D).get_image()
	for name in sprites:
		var cells: Array = sprites[name].get("sides", {}).values()
		for view in sprites[name].get("views", []):
			cells.append_array(view)
		if sprites[name].has("views"):
			_check(sprites[name]["views"].size() == 4 and sprites[name]["columns"].size() == 4, "%s tem as quatro vistas" % name)
		_check(cells.all(func(i): return _painted(int(i)).size.x > 0), "%s tem desenho em todas as células" % name)
	for id in Catalog.HOUSES:
		var house: Dictionary = Catalog.HOUSES[id]
		for piece in house.get("furniture", []):
			var kind := str(piece[0])
			if kind in FORA:
				continue
			for name in (["shelf_a", "shelf_b"] if kind == "shelf" else [kind]):
				_check(Moveis3D.has(name) == not antigos, "%s: %s com a arte certa" % [id, name])
		var spans := {}
		for piece in house.get("wall_decor", []):
			var name := str(piece[0])
			var wall := RoomView.wall_name(str(piece[1]))
			if name in FORA_PAREDE:
				continue
			_check(Moveis3D.has_wall(name) == not antigos, "%s: %s com a arte certa" % [id, name])
			_check(InteriorArt.has(name), "%s: %s mantém a arte de reserva" % [id, name])
			if not wall in ["x0", "y0"]:
				continue
			var side := "left" if wall == "x0" else "right"
			var used := _painted(int(sprites[name]["sides"][side]))
			var a := (used.position.x - 64) / 32.0
			var b := (used.end.x - 64) / 32.0
			var along := float(piece[2])
			var span := Vector2(along + a, along + b) if side == "right" else Vector2(along - b, along - a)
			for other in spans.get(wall, []):
				_check(span.x >= other[0].y - SOBRA or span.y <= other[0].x + SOBRA, "%s: %s não cobre %s" % [id, name, other[1]])
			var origin := Vector2(house["origin"])
			var size := Vector2(house["size"])
			var from := (origin.y if wall == "x0" else origin.x) - .5
			var to := from + (size.y if wall == "x0" else size.x)
			_check(span.x >= from - SOBRA and span.y <= to + SOBRA, "%s: %s cabe na parede" % [id, name])
			spans[wall] = spans.get(wall, []) + [[span, name]]
	print("MOVEIS CASAS CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)


func _painted(index: int) -> Rect2i:
	var at := Vector2i(index % 8, index / 8) * CELL
	if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(Rect2i(at, CELL)):
		return Rect2i()
	return image.get_region(Rect2i(at, CELL)).get_used_rect()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("FAIL " + label)
