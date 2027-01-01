extends Node
## A luta do Salão do Arquivista: três espelhos que Senu descobre, a poça de luz de cada um, as falas
## (docs/CASA_DA_VIDA.md, seção 6) e o recomeço. Os golpes são de scripts/actors/archivist.gd.
## A porta não se tranca: quem sai do Salão por ESCAPE segundos desfaz a luta, com ele inteiro e os
## espelhos cobertos.

const Archivist = preload("res://scripts/actors/archivist.gd")
const InkSign = preload("res://scripts/actors/ink_sign.gd")
const Seal = preload("res://scripts/actors/ground_seal.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Pieces = preload("res://scripts/world/life_house_pieces.gd")
const SPOT := Vector2(44.5, 4.5)
const MIRRORS := [Vector2(38, 0), Vector2(48, 0), Vector2(43, 11)]
const POOLS := [Vector2(40, 3), Vector2(46, 3), Vector2(43, 8)]
const RADIUS := 2.5            ## tiles
const START := 9.0             ## tiles até ele notar Senu
const ESCAPE := 1.2
const WORDS := ["“Apaguei a mim primeiro. Assim ninguém perguntaria por esta sala.”", "“Uma página em branco não mente.”", "“Khaemu… sim. Era assim que me chamavam. Escreve o que eu não pude.”"]
const VOICE := Color("c9bde8")
const DARK_HINT := "No escuro o golpe passa por ele. Descubra um espelho."

var game: Node
var boss: Archivist
var lit := [false, false, false]
var items: Array = []
var _glass: Array = []
var _pools: Array = []
var _out := 0.0
var _hinted := false


class Mirror extends PortInteractable:
	var encounter: Node
	var index := 0

	func _ready() -> void:
		kind = "isle_altar"
		super._ready()

	func extra_activate(_game) -> bool:
		encounter.uncover(index)
		return true

	func _draw() -> void:
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, Color("dcc28c"), 1)
			draw_set_transform(Vector2.ZERO)


## A poça no chão e o feixe que vem do espelho; acende e apaga aos poucos.
class Pool extends Node2D:
	var from := Vector2.ZERO
	var glow := 0.0
	var goal := 0.0
	var _time := 0.0

	func _ready() -> void:
		z_index = -1
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func _process(delta: float) -> void:
		if glow == goal and glow == 0.0:
			return
		_time += delta
		glow = move_toward(glow, goal, delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		if glow <= 0.0:
			return
		for layer in [[1.0, .10], [.82, .09], [.58, .09]]:
			draw_colored_polygon(Pieces.Kit.flat_circle(2.5 * layer[0] * (.4 + .6 * glow)), Color(1.0, .88, .62, layer[1] * glow))
		var side := Vector2(0, 7)
		draw_colored_polygon(PackedVector2Array([from - side, -side * 2.2, side * 2.2, from + side]), Color(1.0, .92, .72, .16 * glow))
		for mote in 9:
			var age := fposmod(_time * .18 + mote * .11, 1.0)
			var at := Vector2(sin(mote * 2.3 + _time * .3) * 62.0, cos(mote * 1.7) * 26.0 - age * 34.0)
			draw_rect(Rect2(at.round(), Vector2(1, 1) if mote % 2 else Vector2(2, 2)), Color(1.0, .95, .8, .6 * glow * sin(PI * age)))


static func build(game_node) -> Node:
	var made: Node = load("res://scripts/world/archivist_encounter.gd").new()
	made.name = "LutaDoArquivista"
	made.game = game_node
	game_node.set_meta("archivist_encounter", made)
	game_node.add_child(made)
	return made


static func of(game_node) -> Node:
	return game_node.get_meta("archivist_encounter") if is_instance_valid(game_node) and game_node.has_meta("archivist_encounter") else null


## O chefe em luta, para a barra do HUD; null fora dela.
static func fighting(game_node) -> Node2D:
	var found := of(game_node)
	return found.boss if found != null and is_instance_valid(found.boss) and found.boss.fighting and not found.boss.dead else null


func _ready() -> void:
	for index in MIRRORS.size():
		var at := Layout.iso(Plan.at(MIRRORS[index]))
		var glass := Pieces.Piece.new()
		glass.picture = "pano"
		glass.radius = .24
		glass.solid = true
		glass.position = at
		game.actors.add_child(glass)
		_glass.append(glass)
		var pool := Pool.new()
		pool.position = Layout.iso(Plan.at(POOLS[index]))
		pool.from = at - pool.position + Vector2(0, -22)
		game.actors.add_child(pool)
		_pools.append(pool)
		var item := Mirror.new()
		item.encounter = self
		item.index = index
		item.item_id = "vida_espelho_salao_%d" % index
		item.label = "Descobrir o espelho"
		item.position = at + Vector2(0, 2)
		game.actors.add_child(item)
		items.append(item)
	if Archivist.ID in game.store.data["defeated"]:
		for index in MIRRORS.size():
			uncover(index, true)
		return
	boss = Archivist.new()
	boss.encounter = self
	boss.target = game.player
	boss.position = Layout.iso(Plan.at(SPOT))
	boss.defeated.connect(Callable(game, "_drop_loot").bind(boss))
	boss.defeated.connect(_on_defeated)
	boss.halved.connect(func(): _say(1))
	game.actors.add_child(boss)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or boss.dead or not is_instance_valid(game.player):
		return
	boss.target = game.player
	var tile := Layout.unproject(game.player.position)
	var inside := Rect2(Plan.room("vida_salao")["rect"]).grow(.5).has_point(tile - Vector2(Plan.ORIGIN))
	if not boss.fighting:
		if inside and not game.player.dead and game.player.controls_enabled and tile.distance_to(Plan.at(SPOT)) < START:
			boss.fighting = true
			boss.alert = true
			_out = 0.0
			_say(0)
		return
	_out = 0.0 if inside and not game.player.dead else _out + delta
	if _out > ESCAPE:
		reset()


## Tudo como antes da luta.
func reset() -> void:
	for group in [InkSign.GROUP, Seal.GROUP]:
		for one in get_tree().get_nodes_in_group(group):
			one.queue_free()
	if not is_instance_valid(boss) or boss.dead:
		return
	boss.reset_enemy()
	for index in MIRRORS.size():
		_set_lit(index, false)


func uncover(index: int, silent := false) -> void:
	if lit[index]:
		return
	_set_lit(index, true)
	if not silent:
		load("res://scripts/world/life_house_puzzles.gd").of(game).play_sound("pano", _glass[index].position, -3.0)


## O sinal do Arquivista chegou ao espelho.
func cover(glass: Node2D) -> void:
	var index := _glass.find(glass)
	if index >= 0 and lit[index]:
		_set_lit(index, false)
		load("res://scripts/world/life_house_puzzles.gd").of(game).play_sound("pano", glass.position, -6.0)


func _set_lit(index: int, value: bool) -> void:
	lit[index] = value
	_glass[index].show_art("espelho_a" if value else "pano")
	_pools[index].goal = 1.0 if value else 0.0
	items[index].active = not value
	items[index].queue_redraw()


## Há luz de espelho neste ponto do chão?
func lit_at(at: Vector2) -> bool:
	var tile := Layout.unproject(at) - Vector2(Plan.ORIGIN)
	for index in POOLS.size():
		if lit[index] and tile.distance_to(POOLS[index]) <= RADIUS:
			return true
	return false


## O espelho aceso mais perto dele; null no escuro.
func brightest(from: Vector2) -> Node2D:
	var best: Node2D = null
	for index in MIRRORS.size():
		if lit[index] and (best == null or _glass[index].global_position.distance_to(from) < best.global_position.distance_to(from)):
			best = _glass[index]
	return best


## Senu bateu nele no escuro: a regra é dita uma vez por sessão.
func missed() -> void:
	if not _hinted:
		_hinted = true
		game.hud.toast(DARK_HINT, VOICE, 4.5)


func _say(line: int) -> void:
	game.hud.toast(WORDS[line], VOICE, 5.5)


func _on_defeated(id: String, is_boss: bool) -> void:
	_say(2)
	for group in [InkSign.GROUP, Seal.GROUP]:
		for one in get_tree().get_nodes_in_group(group):
			one.queue_free()
	for index in MIRRORS.size():
		uncover(index, true)
	game._on_enemy_defeated(id, is_boss)
	load("res://scripts/world/life_house.gd").sync_doors(game)
