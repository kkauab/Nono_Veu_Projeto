extends RefCounted

## Móveis e lojistas das casas, desenhados no Pixelorama (art/pixelorama/interiors_v4)
## e exportados por tools/pixelorama/export_interiors_v4.ps1. Mesmo contrato de
## port_art.gd: sem a folha exportada, `draw` devolve false e quem chama desenha a reserva.

const TEXTURE := "res://assets/world/interiors_v4.png"
const MANIFEST := "res://assets/world/interiors_v4_manifest.json"
## Peças de detalhe (Gustavo, 14/12/2026; tools/pixelorama/build_interiors_decor_v1.gd):
## mesma célula, pivô e colunas da folha v4. Peças de parede vêm inclinadas (_l/_r).
const DECOR_TEXTURE := "res://assets/world/interiors_decor_v1.png"
const DECOR_MANIFEST := "res://assets/world/interiors_decor_v1_manifest.json"

## The same native plan defines painting, collision, shadow and depth. No
## separate hand-estimated rectangle can drift away from the visible feet.
static func footprint(name: String) -> PackedVector2Array:
	_ensure()
	var result := PackedVector2Array()
	for point in _sprites.get(name, {}).get("ground_base", []):
		result.append(Vector2(point[0], point[1]))
	return result

static func column_bounds(name: String) -> Vector2i:
	_ensure()
	var bounds: Array = _sprites.get(name, {}).get("painted_columns", [-64, 64])
	return Vector2i(bounds[0], bounds[1])

const Art3D2D = preload("res://scripts/world/townsfolk_3d2d_art.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
## Lojistas com arte 3D+2D (moradores_3d2d_v1, mesma escala de ~44 px da folha antiga): repouso em laço
## e a pose de gesto do manifesto antigo vira a conversa. Aprovado por Kauã (13/12/2026); com a chave "moradores"
## desligada (`--moradores-antigos`/`--arte-antiga`) volta a folha antiga.
const INTERIORS_DEFAULT := true

static func _interiors_3d2d() -> bool:
	return Arte3D2D.on("moradores") and (INTERIORS_DEFAULT or "--interiores-3d2d" in OS.get_cmdline_user_args())
const NAMED_3D2D := ["hori", "sabu", "merit", "nakht", "adiam", "tarek"]

## Quem cuida das salas do Mercado das Cinzas (Gustavo, 15/12/2026): não tem folha
## antiga, então é sempre a arte 3D+2D de um morador do Porto. [aparência, direção
## no lado 0]; 3 olha para a porta da sala.
const KEEPERS := {"huy": ["estivador", 3], "paser": ["escriba", 3], "iuny": ["velho", 3], "nebet": ["peixeira", 3], "wenamun": ["marinheiro", 3]}
## A cada ciclo de 7 s, o morador conversa (gesticula) por 1,6 s.
const KEEPER_TALK_CYCLE := 7.0
const KEEPER_TALK_TIME := 1.6
const FORGE_CYCLE := 10.0
const FORGE_TIME := 6.25   ## cinco marteladas inteiras

static func _draw_keeper(canvas: CanvasItem, name: String, clock: float, turn: int) -> bool:
	var look: String = KEEPERS[name][0]
	var facing: int = KEEPERS[name][1]
	var talking := fposmod(clock, KEEPER_TALK_CYCLE) > KEEPER_TALK_CYCLE - KEEPER_TALK_TIME
	return Art3D2D.draw(canvas, look, "talk" if talking else "idle", clock, posmod(facing + 2 * turn, 8))

## `turn`: lado de repouso da sala girada (0..3); a direção da folha 3D+2D gira junto.
static func _draw_3d2d(canvas: CanvasItem, name: String, clock: float, turn: int = 0) -> bool:
	_ensure()
	# Nakht bate o bronze na bigorna à frente dele e, a cada ciclo, descansa como antes.
	if name == "nakht" and fposmod(clock, FORGE_CYCLE) < FORGE_TIME and Art3D2D.has_clip(name, "hammer"):
		return Art3D2D.draw(canvas, name, "hammer", clock, posmod(3 + 2 * turn, 8))
	var gesture := false
	if _sprites.has(name):
		var sprite: Dictionary = _sprites[name]
		var sequence: Array = sprite.get("sequence", [0])
		var step := int(clock * float(sprite.get("fps", 1.0))) % sequence.size()
		gesture = int(sequence[step]) == 3
	return Art3D2D.draw(canvas, name, "talk" if gesture else "idle", clock, posmod(1 + 2 * turn, 8))

## Lojistas 3D+2D têm 8 direções: com a sala girada, viram em vez de espelhar.
static func turns(name: String) -> bool:
	if KEEPERS.has(name):
		return Art3D2D.has(KEEPERS[name][0])
	return name in NAMED_3D2D and _interiors_3d2d() and Art3D2D.has(name)

static var _texture: Texture2D
static var _sprites: Dictionary = {}
## Folha de cada peça; as da v4 usam `_texture`.
static var _sheets: Dictionary = {}
static var _cell := Vector2(128, 144)
static var _pivot := Vector2(64, 112)
static var _columns := 8
static var _loaded := false

static func _ensure() -> void:
	if _loaded: return
	_loaded = true
	if ResourceLoader.exists(TEXTURE) and FileAccess.file_exists(MANIFEST):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if data is Dictionary:
			_texture = load(TEXTURE) as Texture2D
			_sprites = data.get("sprites", {}).duplicate()
			_cell = Vector2(data["canvas"][0], data["canvas"][1])
			_pivot = Vector2(data["pivot"][0], data["pivot"][1])
			_columns = int(data["columns"])
			for name in _sprites:
				_sheets[name] = _texture
	if ResourceLoader.exists(DECOR_TEXTURE) and FileAccess.file_exists(DECOR_MANIFEST):
		var decor: Variant = JSON.parse_string(FileAccess.get_file_as_string(DECOR_MANIFEST))
		var sheet := load(DECOR_TEXTURE) as Texture2D
		# Só entra se a grade for a mesma da v4: o recorte usa uma célula para todas.
		if decor is Dictionary and sheet != null and Vector2(decor["canvas"][0], decor["canvas"][1]) == _cell and Vector2(decor["pivot"][0], decor["pivot"][1]) == _pivot and int(decor["columns"]) == _columns:
			for name in decor.get("sprites", {}):
				if _sprites.has(name): continue
				_sprites[name] = decor["sprites"][name]
				_sheets[name] = sheet

static func has(name: String) -> bool:
	if KEEPERS.has(name):
		return Art3D2D.has(KEEPERS[name][0])
	_ensure()
	return _sheets.get(name) != null and _sprites.has(name)

## Onde a peça fica: "floor", "wall_left" ou "wall_right" (as da v4 são de chão).
static func placement(name: String) -> String:
	_ensure()
	return str(_sprites.get(name, {}).get("placement", "floor"))

## Desenha a peça com o pé no ponto (0, 0) do canvas; `clock` escolhe o quadro
## das peças animadas (lojistas, forno, carvão).
static func draw(canvas: CanvasItem, name: String, clock: float = 0.0, turn: int = 0) -> bool:
	if KEEPERS.has(name):
		return _draw_keeper(canvas, name, clock, turn)
	if name in NAMED_3D2D and _interiors_3d2d() and _draw_3d2d(canvas, name, clock, turn):
		return true
	if not has(name): return false
	var cell := _cell_origin(name, clock)
	canvas.draw_texture_rect_region(_sheets[name], Rect2(-_pivot, _cell), Rect2(cell, _cell))
	return true

## Só as colunas [from, to) da peça, contadas a partir do pé; `origin` é onde o
## canvas está em relação ao pé. Usado pelas fatias de profundidade dos móveis longos.
static func draw_columns(canvas: CanvasItem, name: String, clock: float, from: int, to: int, origin: Vector2) -> bool:
	if not has(name): return false
	var cell := _cell_origin(name, clock)
	var width := float(to - from)
	canvas.draw_texture_rect_region(_sheets[name], Rect2(Vector2(from, -_pivot.y) - origin, Vector2(width, _cell.y)), Rect2(cell + Vector2(_pivot.x + from, 0), Vector2(width, _cell.y)))
	return true

static func _cell_origin(name: String, clock: float) -> Vector2:
	var sprite: Dictionary = _sprites[name]
	var frames: Array = sprite["frames"]
	var sequence: Array = sprite.get("sequence", [0])
	var step := int(clock * float(sprite.get("fps", 1.0))) % sequence.size()
	var index := int(frames[int(sequence[step])])
	return Vector2(index % _columns, index / _columns) * _cell
