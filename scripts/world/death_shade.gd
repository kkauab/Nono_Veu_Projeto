extends Node2D
## Sombra de Senu (Sheut), fase 2 da torre (15/12/2026).
##
## Ao morrer, os Nous e os óbolos não gastos ficam numa sombra no último chão firme onde Senu
## pisou (dentro de casa: a porta; no mar: o píer de onde o barco saiu). Tocar na sombra devolve
## tudo; morrer de novo antes disso apaga a sombra antiga. XP e nível não caem.
##
## Gravação: é a única exceção à regra das torres. A morte e a coleta mudam no disco SÓ
## fragments, coins e shade, calculados a partir do registro gravado (DemoSaveStore.rewrite_shade_fields).
## A sessão faz o mesmo cálculo com os valores dela.

const Layout = preload("res://scripts/world/port_layout.gd")
const Houses = preload("res://scripts/world/houses.gd")
const Swim = preload("res://scripts/world/sea_swim.gd")
const Sea = preload("res://scripts/world/sea.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const SenuView = preload("res://scripts/actors/senu_3d2d_view.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")

## Distância (px do chão, eixo Y sem achatamento) para recolher a sombra.
const TOUCH_RADIUS := 15.0
const DISSOLVE_SECONDS := .7
const SHADER := "shader_type canvas_item;\nuniform vec4 tone : source_color = vec4(.36, .62, .9, .62);\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV) * COLOR;\n\tfloat l = dot(c.rgb, vec3(.3, .59, .11));\n\tvec3 dark = vec3(.05, .09, .16);\n\tCOLOR = vec4(mix(dark, tone.rgb, clamp(l * 1.5, 0., 1.)), c.a * tone.a);\n}\n"

var fragments := 0
var coins := 0
var room := ""
var collected := false
var _time := 0.0
var _dissolve := 0.0
var _motes: Array = []
var _target: Node2D
var _figure: Node2D
static var _shader: Shader

# ---------------------------------------------------------------- regras (estáticas)

## Lugar da sombra para uma morte agora: {x, y, room}.
static func place_for(game) -> Dictionary:
	var at: Vector2 = game.player.global_position
	if Houses.inside(game):
		at = Houses.map_position(game)
	elif game.at_sea or game.sea_busy:
		at = Layout.iso(Sea.DOCKS[game.boat_dock]["land"])
	elif game.has_meta("shade_last_ground"):
		at = game.get_meta("shade_last_ground")
	return {"x": snappedf(at.x, .01), "y": snappedf(at.y, .01), "room": str(game.current_room)}

## A sombra nova (ou null, se não há nada a deixar) para um registro {fragments, coins}.
static func shade_from(record: Dictionary, place: Dictionary) -> Variant:
	var nous := int(record.get("fragments", 0))
	var money := int(record.get("coins", 0))
	if nous <= 0 and money <= 0:
		return null
	return {"x": float(place["x"]), "y": float(place["y"]), "room": str(place.get("room", "")), "fragments": nous, "coins": money}

## Morte: a sombra antiga se perde e os valores atuais vão para a nova.
static func apply_death(record: Dictionary, place: Dictionary) -> void:
	record["shade"] = shade_from(record, place)
	record["fragments"] = 0
	record["coins"] = 0

## Coleta: devolve o que a sombra guardava e a apaga.
static func apply_recover(record: Dictionary) -> void:
	var shade: Variant = record.get("shade")
	if shade is Dictionary:
		record["fragments"] = mini(9999, int(record.get("fragments", 0)) + int(shade.get("fragments", 0)))
		record["coins"] = mini(Economy.MAX_COINS, int(record.get("coins", 0)) + int(shade.get("coins", 0)))
	record["shade"] = null

## Último chão firme: chamado a cada quadro de física pelo port_demo.
static func track(game) -> void:
	var player: SenuPlayer = game.player
	if player == null or player.dead or game.respawning:
		return
	if not (game.at_sea or game.sea_busy or Swim.active(game) or Houses.inside(game) or game.house_busy):
		game.set_meta("shade_last_ground", player.global_position)
	var shade := node(game)
	if shade == null or shade.collected or not player.controls_enabled:
		return
	var offset: Vector2 = shade.global_position - player.global_position
	if Vector2(offset.x, offset.y / SenuPlayer.ISO_Y).length() <= TOUCH_RADIUS:
		recover(game)

static func node(game) -> Node2D:
	if not game.has_meta("shade_node"):
		return null
	var shade: Variant = game.get_meta("shade_node")
	return shade as Node2D if is_instance_valid(shade) else null

## Na entrada do mundo: a sombra gravada volta ao chão.
static func build(game) -> void:
	var shade: Variant = game.store.data.get("shade")
	if shade is Dictionary:
		_spawn(game, shade)

static func _spawn(game, shade: Dictionary) -> Node2D:
	var old := node(game)
	if old != null:
		old.queue_free()
	var view: Node2D = load("res://scripts/world/death_shade.gd").new()
	view.name = "SombraDeSenu"
	view.fragments = int(shade.get("fragments", 0))
	view.coins = int(shade.get("coins", 0))
	view.room = str(shade.get("room", ""))
	view.position = Vector2(float(shade["x"]), float(shade["y"]))
	game.actors.add_child(view)
	game.set_meta("shade_node", view)
	return view

## Morte de Senu: chamada pelo port_demo antes de voltar à torre.
static func on_death(game) -> void:
	var place := place_for(game)
	var old := node(game)
	if old != null:
		old.queue_free()
		game.remove_meta("shade_node")
	apply_death(game.store.data, place)
	_write_disk(game, func(fields: Dictionary) -> void: apply_death(fields, place))
	if game.store.data["shade"] is Dictionary:
		_spawn(game, game.store.data["shade"])
	if game.hud != null and game.hud.has_method("loot_gained"):
		game.hud.set("_counters_time", 3.0)

## Senu tocou a sombra.
static func recover(game) -> bool:
	var shade := node(game)
	var data: Dictionary = game.store.data
	if shade == null or shade.collected or not data.get("shade") is Dictionary:
		return false
	var nous := int(data["shade"].get("fragments", 0))
	var money := int(data["shade"].get("coins", 0))
	apply_recover(data)
	_write_disk(game, func(fields: Dictionary) -> void: apply_recover(fields))
	shade.dissolve_into(game.player)
	game.remove_meta("shade_node")
	if game.hud != null:
		game.hud.toast("A sombra retorna · +%d Nous · +%d óbolos" % [nous, money], Color("a9d2ee"), 3.2)
		game.hud.set("_counters_time", 3.0)
	return true

## Só o registro gravado muda: e só se a jornada da sessão é a que está no disco
## (uma jornada nova ainda sem torre não mexe no arquivo da anterior).
static func _write_disk(game, change: Callable) -> void:
	if not (game.store.loaded_existing or bool(game.get("tower_anchored_this_session"))):
		return
	var record: Dictionary = game.store.rewrite_shade_fields(change)
	if record.is_empty():
		if game.store.last_error != "" and game.hud != null:
			game.hud.toast(game.store.last_error, Color("e4aaa0"), 5)
		return
	var anchored: Dictionary = game._last_anchored_data
	for key in game.store.SHADE_FIELDS:
		anchored[key] = record[key] if not record[key] is Dictionary else record[key].duplicate(true)

# ---------------------------------------------------------------- desenho

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("death_shade")
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_time = fposmod(position.x * .01, 3.0)
	if Arte3D2D.on("senu") and SenuView.available():
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		_figure = _Figure.new()
		_figure.name = "Figura"
		_figure.material = mat
		_figure.show_behind_parent = true
		add_child(_figure)

func dissolve_into(target: Node2D) -> void:
	collected = true
	_target = target
	_dissolve = 0.0
	if Sfx.has_bank("pickup_coin"):
		Sfx.play(self, "pickup_coin", global_position, -4.0, .7)
	for index in range(18):
		_motes.append({"p": Vector2(randf_range(-6, 6), randf_range(-36, -4)), "v": Vector2(randf_range(-18, 18), randf_range(-40, -10)), "life": randf_range(.35, .7), "age": 0.0, "gold": index % 3 == 0})

func _process(delta: float) -> void:
	_time += delta
	if collected:
		_dissolve += delta
		if _dissolve >= DISSOLVE_SECONDS:
			queue_free()
			return
	elif randf() < delta * 9.0:
		_motes.append({"p": Vector2(randf_range(-7, 7), randf_range(-10, 0)), "v": Vector2(randf_range(-3, 3), randf_range(-16, -9)), "life": randf_range(.9, 1.6), "age": 0.0, "gold": false})
	for mote in _motes:
		mote["age"] += delta
		if collected and is_instance_valid(_target):
			var goal: Vector2 = to_local(_target.global_position) + Vector2(0, -18)
			mote["v"] = (mote["v"] as Vector2).lerp((goal - mote["p"]) * 6.0, minf(1.0, delta * 7.0))
		mote["p"] += mote["v"] * delta
	_motes = _motes.filter(func(m): return m["age"] < m["life"])
	queue_redraw()

func _draw() -> void:
	var fade := 1.0 - clampf(_dissolve / DISSOLVE_SECONDS, 0.0, 1.0)
	var pulse := .5 + .5 * sin(_time * 2.6)
	# Brilho frio no chão (achatado como o losango isométrico).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, .5))
	for ring in range(3):
		draw_circle(Vector2.ZERO, 15.0 - ring * 4.0, Color(.36, .7, .95, (.05 + .04 * pulse) * fade))
	draw_arc(Vector2.ZERO, 13.0 + pulse * 2.0, 0, TAU, 28, Color(.55, .85, 1.0, .35 * fade), 1.0)
	draw_set_transform(Vector2.ZERO)
	# Silhueta translúcida de Senu: o próprio sprite 3D+2D passado pelo tom da sombra (filho "Figura").
	if _figure != null:
		(_figure.material as ShaderMaterial).set_shader_parameter("tone", Color(.40, .66, .95, (.5 + .12 * pulse) * fade))
		_figure.set("clock", _time)
		_figure.queue_redraw()
	else:
		var tone := Color(.32, .55, .85, .5 * fade)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(-6, -22), Vector2(-3, -30), Vector2(3, -30), Vector2(6, -22), Vector2(5, 0)]), tone)
		draw_circle(Vector2(0, -34), 4.0, tone)
	for mote in _motes:
		var life: float = clampf(1.0 - mote["age"] / mote["life"], 0.0, 1.0)
		var color := Color("e8cd91") if mote["gold"] else (Color("cdf8ff") if life > .6 else Color("5cd6f0"))
		color.a = life * (1.0 if collected else .8)
		var p: Vector2 = (mote["p"] as Vector2).floor()
		draw_rect(Rect2(p, Vector2.ONE * (2.0 if life > .5 else 1.0)), color)

## Desenha a figura num filho, para o shader da sombra valer só para o sprite.
class _Figure extends Node2D:
	var clock := 0.0
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var view = load("res://scripts/actors/senu_3d2d_view.gd")
		var fade := 1.0
		var parent := get_parent()
		if parent != null and bool(parent.get("collected")):
			fade = 1.0 - clampf(float(parent.get("_dissolve")) / .7, 0.0, 1.0)
		var bob := roundf(sin(clock * 1.7) * 1.0)
		view.draw_clip(self, "espada", "repouso", fposmod(clock, 2.0), 2, Vector2(0, -2 + bob), Color(1, 1, 1, fade))
