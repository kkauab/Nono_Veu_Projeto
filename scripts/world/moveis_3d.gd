extends RefCounted
## Móveis 3D+2D dos interiores (tools/blender/objetos_3d/moveis.py, moveis_decor.py e moveis_parede.py): os 16 da
## interiors_v4 e os 36 de chão da interiors_decor_v1, cada um nas 4 vistas da sala girada, mais as peças de parede
## nos dois lados em que a parede aparece, numa folha própria (assets/world/moveis_3d_v1.png). A interiors_v4 e a interiors_decor_v1 ficam
## intactas: sem a folha, ou com -- --objetos-antigos, tudo volta ao desenho de hoje.
## As vistas giram a peça de verdade, então nada é espelhado; base, colisão e fatias de profundidade continuam as
## de house_interior.gd. Nas vistas de costas do balcão, das estantes, do forno, do armeiro e do cavalete vale a
## costa 3D desta folha (o móvel não muda de cara ao girar); a interiors_decor_v1 do Gustavo fica intacta e segue
## valendo para as outras peças e com -- --objetos-antigos.

const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const TEXTURE := "res://assets/world/moveis_3d_v1.png"
const MANIFEST := "res://assets/world/moveis_3d_v1_manifest.json"

static var _loaded := false
static var _texture: Texture2D
static var _sprites: Dictionary = {}
static var _cell := Vector2(128, 144)
static var _pivot := Vector2(64, 112)
static var _columns := 8


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if not ResourceLoader.exists(TEXTURE) or not FileAccess.file_exists(MANIFEST):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not data is Dictionary:
		return
	_texture = load(TEXTURE) as Texture2D
	_sprites = data.get("sprites", {})
	_cell = Vector2(data["canvas"][0], data["canvas"][1])
	_pivot = Vector2(data["pivot"][0], data["pivot"][1])
	_columns = int(data["columns"])


static func has(name: String) -> bool:
	if not Arte3D2D.on("objetos"):
		return false
	_ensure()
	return _texture != null and _sprites.has(name) and _sprites[name].has("views")


## Peça de parede com arte 3D+2D nos dois lados ("left" e "right").
static func has_wall(name: String) -> bool:
	if not Arte3D2D.on("objetos"):
		return false
	_ensure()
	return _texture != null and _sprites.has(name) and _sprites[name].has("sides")


## A peça de parede no pé da parede, no lado `side` ("left" ou "right") em que ela aparece, sem espelhar. O
## transform fica por conta de quem chama (room_view.gd, wall_transform).
static func draw_wall(canvas: CanvasItem, name: String, side: String) -> bool:
	if not has_wall(name):
		return false
	var index := int(_sprites[name]["sides"][side])
	var cell := Vector2(index % _columns, index / _columns) * _cell
	canvas.draw_texture_rect_region(_texture, Rect2(-_pivot, _cell), Rect2(cell, _cell))
	return true


## Colunas pintadas [esquerda, direita), contadas do pivô, da vista `view` (0..3). A vista já vem girada: quem
## chama não deve espelhar estes limites nos lados ímpares.
static func column_bounds(name: String, view: int) -> Vector2i:
	var columns: Array = _sprites[name]["columns"][posmod(view, 4)]
	return Vector2i(int(columns[0]), int(columns[1]))


static func _cell_origin(name: String, view: int, clock: float) -> Vector2:
	var sprite: Dictionary = _sprites[name]
	var frames: Array = sprite["views"][posmod(view, 4)]
	var sequence: Array = sprite.get("sequence", [0])
	var step := int(clock * float(sprite.get("fps", 1.0))) % sequence.size()
	var index := int(frames[mini(int(sequence[step]), frames.size() - 1)])
	return Vector2(index % _columns, index / _columns) * _cell


## A peça inteira no pivô, na vista `view` (0..3), sem espelhar.
static func draw(canvas: CanvasItem, name: String, clock: float, view: int) -> bool:
	if not has(name):
		return false
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect_region(_texture, Rect2(-_pivot, _cell), Rect2(_cell_origin(name, view, clock), _cell))
	return true


## Uma faixa de colunas [from, to) de tela, contadas do pivô, desenhada a partir de `origin` (a fatia).
static func draw_columns(canvas: CanvasItem, name: String, clock: float, view: int, from: int, to: int, origin: Vector2) -> bool:
	if not has(name):
		return false
	var left := clampi(from, -int(_pivot.x), int(_cell.x - _pivot.x))
	var right := clampi(to, -int(_pivot.x), int(_cell.x - _pivot.x))
	if right <= left:
		return true
	var cell := _cell_origin(name, view, clock)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect_region(_texture, Rect2(Vector2(left, -_pivot.y) - origin, Vector2(right - left, _cell.y)),
		Rect2(cell + Vector2(_pivot.x + left, 0), Vector2(right - left, _cell.y)))
	return true
