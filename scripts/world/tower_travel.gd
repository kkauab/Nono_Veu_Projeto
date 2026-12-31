extends RefCounted
## Viagem entre torres (Kauã, 28/12/2026; docs/SALVAR_NAS_TORRES.md).
##
## Só parte de uma torre, com Senu meditando, e só leva a torres em que ele já meditou
## (`towers` no save): não pula portão, enigma nem chefe. Chegar é meditar na outra torre: a mesma
## transação grava, cura e renova os inimigos; se a gravação falha, Senu não sai do lugar.
##
## Na partida Senu se desfaz em luz para dentro da pedra (death_shade.gd); entre uma torre e outra
## toca a travessia em teatro de sombras (ui/tower_travel_scene.gd), que esconde o mapa enquanto
## tudo muda de lugar; na chegada ele já está com a mão na outra pedra (tocar_totem).

const Layout = preload("res://scripts/world/port_layout.gd")
const Sea = preload("res://scripts/world/sea.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const CryptEnemy = preload("res://scripts/actors/crypt_enemy.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Scene = preload("res://scripts/ui/tower_travel_scene.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")

## Ordem da lista: do santuário para fora, como no mapa.
const ORDER := ["hub", "market_rest", "caravan_rest", "oracle_rest", "cistern_rest", "s1", "isle_rest", "vida_rest", "well_rest", "lament_rest"]
const LEAVE := .45
const HOLD := .4

## Torres para onde se pode ir agora: já meditadas, menos a atual.
static func destinations(game) -> Array:
	var here: String = str(game.tower_item.item_id) if is_instance_valid(game.tower_item) else ""
	var known: Array = game.store.data.get("towers", [])
	return ORDER.filter(func(id): return id != here and id in known and game.checkpoints.has(id))

## Lugar da torre, para a descrição do menu.
static func place_name(id: String) -> String:
	if id == LifeHouse.Plan.REST: return LifeHouse.Plan.NAME + ", " + str(LifeHouse.Plan.room("vida_colunas")["name"])
	for room in Catacombs.Plan.ROOMS:
		if Catacombs.Plan.MARKERS.has(id) and room["rect"].has_point(Vector2i(Catacombs.Plan.MARKERS[id])):
			return "Catacumbas do Eco, " + str(room["name"])
	var room := room_of(id)
	for entry in Layout.ROOMS:
		if entry["id"] == room: return str(entry["name"])
	return ""

## Distrito da torre no mapa do Porto; as das Catacumbas ficam no limiar, a da Casa da Vida no Arquivo.
static func room_of(id: String) -> String:
	if id == LifeHouse.Plan.REST: return "archive"
	if Catacombs.Plan.MARKERS.has(id): return "a02"
	return Layout.room_at(Layout.iso(tile_of(id)))

static func tile_of(id: String) -> Vector2:
	if id == LifeHouse.Plan.REST: return LifeHouse.Plan.TEMPLE["door"]
	if Catacombs.Plan.MARKERS.has(id): return Catacombs.Plan.THRESHOLD["descend"]
	return Layout.IsleLayout.MARKERS[id] if Layout.IsleLayout.MARKERS.has(id) else Layout.MARKERS[id]

static func travel(game, id: String) -> bool:
	if not is_instance_valid(game.tower_item) or game.house_busy or game.respawning or id not in destinations(game):
		return false
	var target := _tower(game, id)
	if target == null:
		return false
	game.house_busy = true
	var player: SenuPlayer = game.player
	# A figura de luz sai de Senu e entra na pedra, como a sombra recolhida.
	var spirit: Node2D = DeathShade.new()
	spirit.process_mode = Node.PROCESS_MODE_ALWAYS
	spirit.position = player.position
	game.actors.add_child(spirit)
	spirit.dissolve_into(game.tower_item)
	# O menu mantém o mundo pausado até o pano fechar: nada acerta Senu na partida.
	var leaving: Tween = game.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	leaving.tween_property(player, "modulate:a", 0.0, LEAVE)
	var layer := CanvasLayer.new()
	layer.name = "TowerTravelLayer"
	layer.layer = 60
	game.add_child(layer)
	var scene := Scene.new()
	scene.name = "TowerTravelScene"
	scene.title = Tower.tower_name(id)
	scene.subtitle = place_name(id)
	layer.add_child(scene)
	scene.covered.connect(func(): _arrive(game, target))
	scene.finished.connect(func():
		layer.queue_free()
		_finish(game))
	var from: String = game.tower_item.item_id
	scene.begin(from, id, Layout.iso(tile_of(id)).x < Layout.iso(tile_of(from)).x, game.world_container)
	return true

static func _tower(game, id: String) -> PortInteractable:
	for item in game.get_tree().get_nodes_in_group("interactables"):
		if item is PortInteractable and item.kind == "shrine" and item.item_id == id and item.get_parent() == game.actors:
			return item
	return null

## Com o mapa escondido: Senu larga a pedra de origem e medita na de destino.
static func _arrive(game, target: PortInteractable) -> void:
	var player: SenuPlayer = game.player
	game.hud.show_overlay("")
	game._tower_closed_until = 0
	var origin := player.global_position
	var facing := player.facing
	player.controls_enabled = false
	player.global_position = Layout.iso(game.checkpoints[target.item_id])
	game.tower_travelling = true
	var anchored: bool = game._rest_at_shrine(target)
	game.tower_travelling = false
	if not anchored:
		player.global_position = origin
		player.facing = facing
		return
	var arriving: Tween = game.create_tween()
	arriving.tween_property(player, "modulate:a", 1.0, LEAVE)
	game._touch_totem_gesture()
	# Os inimigos já voltaram: ninguém fere Senu enquanto ele não se levanta.
	player.invulnerability_timer = maxf(player.invulnerability_timer, Scene.FADE_OUT + HOLD + .8)
	game.current_room = "a02" if Catacombs.inside(game) else "archive" if LifeHouse.inside(game) else Layout.room_at(player.position)
	if Catacombs.inside(game):
		CryptEnemy._ensure_grid(game.actors)
	# O barco espera no píer do lado da torre, como ao renascer.
	Sea.respawn(game)
	(player.get_node("IsometricCamera") as Camera2D).reset_smoothing()

static func _finish(game) -> void:
	await game.get_tree().create_timer(HOLD).timeout
	if not is_instance_valid(game) or not game.is_inside_tree(): return
	game.house_busy = false
	game.player.modulate.a = 1.0
	if is_instance_valid(game.tower_item) and game.hud.overlay == "":
		game.tower_overlay_closed()
	if not game.opening_active and not game.player.dead:
		game.player.controls_enabled = true
