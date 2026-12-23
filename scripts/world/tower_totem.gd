extends RefCounted
## Totem da torre 3D+2D (fase 2, 15/12/2026): desenho do kind "shrine" de interactable.gd.
##
## Arte de tools/blender/monumentos_3d2d/totem.py (assets/world/totem_3d2d_v1/): obelisco de arenito
## (totem.png) e veios (totem_veios.png: alfa = veio, R = altura, G = tronco), pivô no centro da base.
## Os veios dourados pulsam num shader, contidos: a luz desce do ankh até o ponto da mão. Com Senu
## tocando (menu da torre aberto) a pedra aquece e partículas douradas sobem pelo braço.
## Sem a arte instalada, interactable.gd volta ao desenho anterior.

const DIR := "res://assets/world/totem_3d2d_v1/"
const TEXTURED := "res://assets/world/bairros_3d_v1/totem_v3.png"
## Kauã escolheu o texturizado em 22/12 (mesmo desenho, 89 px, mesmos veios); --objetos-antigos volta ao arenito liso
## (comparação em qa/objetos_3d/totem_comparacao_r1.png).
const USE_TEXTURED := true
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const VEIN := Color("f0cf7c")
const CORE := Color("fff1c4")
const VEIN_SHADER := """shader_type canvas_item;
uniform float glow = .7;
uniform float speed = .45;
uniform vec4 vein : source_color = vec4(.941, .812, .486, 1.);
uniform vec4 core : source_color = vec4(1., .945, .769, 1.);
void fragment() {
	vec4 m = texture(TEXTURE, UV);
	float band = fract(m.r * 1.35 + TIME * speed);
	float pulse = smoothstep(.72, .97, band);
	bool bright = pulse > .5 || (m.g > .9 && pulse > .15);
	COLOR = vec4(bright ? core.rgb : vein.rgb, m.a * clamp(glow * (.62 + .38 * pulse), 0., 1.));
}
"""

static var _loaded := false
static var _base: Texture2D
static var _veins: Texture2D
static var _meta: Dictionary = {}
static var _shader: Shader

static func _load() -> void:
	if _loaded: return
	_loaded = true
	if not FileAccess.file_exists(DIR + "totem.json"): return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "totem.json"))
	if not meta is Dictionary: return
	_base = _texture(DIR + "totem.png")
	# Objetos 3D (bairros_3d.gd): a mesma pedra com a textura nova (mesmo desenho, pivô e veios);
	# volta ao arenito liso com --objetos-antigos.
	if USE_TEXTURED and Arte3D2D.on("objetos") and FileAccess.file_exists(TEXTURED):
		var textured := _texture(TEXTURED)
		if textured != null: _base = textured
	_veins = _texture(DIR + "totem_veios.png")
	if _base != null: _meta = meta
	_shader = Shader.new()
	_shader.code = VEIN_SHADER

static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path): return load(path) as Texture2D
	if FileAccess.file_exists(path): return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
	return null

static func available() -> bool:
	_load()
	return _base != null and not _meta.is_empty()

## Polígono de colisão medido no Blender (px relativos ao pivô no centro da base).
static func footprint() -> PackedVector2Array:
	if not available(): return PackedVector2Array()
	var points := PackedVector2Array()
	for polygon in _meta.get("foundations", []):
		for point in polygon: points.append(Vector2(point[0], point[1]))
	points = Geometry2D.convex_hull(points)
	if points.size() > 3: points.remove_at(points.size() - 1)
	return points

## Altura da mão de Senu na pedra (px acima do chão).
static func hand_height() -> float:
	return float(_meta.get("hand_height_px", 26.0)) if available() else 26.0

## Filhos do totem: veios com o shader do pulso e as partículas do toque (por cima de Senu).
static func attach(item: Node2D) -> void:
	if not available() or item.get_node_or_null("Veios") != null: return
	var veins := _VeinLayer.new()
	veins.name = "Veios"
	var material := ShaderMaterial.new()
	material.shader = _shader
	veins.material = material
	veins.texture = _veins
	veins.offset = -Vector2(_meta["pivot"][0], _meta["pivot"][1])
	item.add_child(veins)
	var energy := _Energy.new()
	energy.name = "EnergiaDoToque"
	energy.z_index = 1
	energy.item = item
	item.add_child(energy)

## Pedra e brilho do chão. Devolve false sem a arte (interactable desenha o pilar antigo).
static func draw(item: CanvasItem, time: float, touching: bool) -> bool:
	if not available(): return false
	var pulse := .5 + .5 * sin(time * (3.2 if touching else 1.6))
	# Só com a mão na pedra o chão aquece, de leve (nada de anéis).
	if touching:
		item.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, .5))
		for ring in range(3):
			item.draw_circle(Vector2.ZERO, 34.0 - ring * 8.0, Color(VEIN, (.035 + .015 * pulse) * (.5 + ring * .25)))
		item.draw_set_transform(Vector2.ZERO)
	var pivot := Vector2(_meta["pivot"][0], _meta["pivot"][1])
	item.draw_texture(_base, -pivot)
	var veins := item.get_node_or_null("Veios") as Sprite2D
	if veins != null:
		var mat := veins.material as ShaderMaterial
		mat.set_shader_parameter("glow", 1.0 if touching else .7)
		mat.set_shader_parameter("speed", .6 if touching else .35)
	return true

## Onde Senu fica para pôr a mão na pedra, logo fora da base, do lado de onde a câmera vê o
## braço esquerdo que toca: sudeste ou leste (o mais próximo de onde ele veio). Os demais
## lados (8 vistas, pela ordem de proximidade) ficam de reserva para quando aqueles estão
## ocupados. Cada um: {"at": posição global, "facing": direção no espaço do jogo, "hand": toque}.
static func stand_points(item: Node2D, from: Vector2) -> Array:
	var offset := from - item.global_position
	var metric := Vector2(offset.x, offset.y / SenuPlayer.ISO_Y)
	if metric.length_squared() < 1.0: metric = Vector2(1, 1)
	var approach := metric.angle()
	var shown := [PI / 4.0, 0.0]
	shown.sort_custom(func(a, b): return absf(angle_difference(approach, a)) < absf(angle_difference(approach, b)))
	var rest := []
	for step in range(8):
		var angle := step * PI / 4.0 - PI
		if not shown.any(func(s): return is_equal_approx(angle_difference(s, angle), 0.0)): rest.append(angle)
	rest.sort_custom(func(a, b): return absf(angle_difference(approach, a)) < absf(angle_difference(approach, b)))
	var result := []
	for angle in shown + rest: result.append(_spot(item, angle))
	return result

static func stand_point(item: Node2D, from: Vector2) -> Dictionary:
	return stand_points(item, from)[0]

static func _spot(item: Node2D, angle: float) -> Dictionary:
	var unit := Vector2.RIGHT.rotated(angle)
	var screen := Vector2(unit.x, unit.y * SenuPlayer.ISO_Y)
	var base := footprint()
	var grown: PackedVector2Array = Geometry2D.offset_polygon(base, 7.0)[0] if not base.is_empty() else PackedVector2Array()
	var reach := 26.0
	if not grown.is_empty():
		reach = 8.0
		while reach < 90.0 and Geometry2D.is_point_in_polygon(screen * reach, grown): reach += 1.0
	var at := item.global_position + screen * reach
	var hand := item.global_position + screen * (reach * .42) + Vector2(0, -hand_height())
	return {"at": at, "facing": -unit, "hand": hand}

## Camada dos veios (pulso no shader).
class _VeinLayer extends Sprite2D:
	func _ready() -> void:
		centered = false
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Partículas douradas que sobem da mão de Senu pelo braço enquanto ele toca a pedra.
class _Energy extends Node2D:
	var item: Node2D
	var motes: Array = []
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _process(delta: float) -> void:
		var touching := item != null and bool(item.get("touching"))
		var player := _player()
		if touching and player != null and randf() < delta * 26.0:
			var spot: Dictionary = (load("res://scripts/world/tower_totem.gd") as Script).call("stand_point", item, player.global_position)
			var hand: Vector2 = to_local(spot["hand"])
			var shoulder: Vector2 = to_local(player.global_position + Vector2(0, -31))
			motes.append({"a": hand + Vector2(randf_range(-2, 2), randf_range(-2, 2)), "b": shoulder + Vector2(randf_range(-3, 3), randf_range(-4, 2)), "t": 0.0, "life": randf_range(.55, .95), "rise": randf_range(6, 16)})
		for mote in motes: mote["t"] += delta
		motes = motes.filter(func(m): return m["t"] < m["life"])
		if touching or not motes.is_empty(): queue_redraw()
	func _player() -> Node2D:
		var senu: Variant = item.get_meta("toucher") if item != null and item.has_meta("toucher") else null
		return senu as Node2D if is_instance_valid(senu) else null
	func _draw() -> void:
		for mote in motes:
			var k: float = clampf(mote["t"] / mote["life"], 0.0, 1.0)
			var p: Vector2 = (mote["a"] as Vector2).lerp(mote["b"], minf(1.0, k * 1.4)) + Vector2(0, -mote["rise"] * maxf(0.0, k - .6))
			var color := Color("fff1c4") if k < .35 else Color("e2c693")
			color.a = 1.0 - maxf(0.0, k - .7) / .3
			draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if k < .5 else 1.0)), color)
