extends SceneTree

# Armazéns de distrito que passaram a abrir (Gustavo, 15/12/2026): Depósito das Cargas e
# Casa de Pesagem (Mercado das Cinzas), Sacristia das Oferendas (Santuário da Primeira
# Palavra), Salgadeira da Estrada e Armazém do Cobre. Portas livres dos santuários e das
# estelas, falas dos moradores em sequência e no balão (também com a sala girada),
# bilhetes com legenda própria, baús pagos uma vez e moradores na arte 3D+2D.
# Precisa do mundo real: rode com -- --qa.
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Catalog = preload("res://scripts/world/house_catalog.gd")
const Houses = preload("res://scripts/world/houses.gd")
const Interior = preload("res://scripts/world/house_interior.gd")
const InteriorArt = preload("res://scripts/world/interior_art.gd")
const Economy = preload("res://scripts/economy/economy.gd")
## id: [armazém, distrito, morador, fala, bilhete ("" sem), baú ("" sem), óbolos do baú]
const HOUSES := {
	"deposito_cargas": [Vector2(20, -3.5), "market", "huy", "fala_huy", "nota_deposito", "bau_deposito", 25],
	"casa_pesagem": [Vector2(25, -3.5), "market", "paser", "fala_paser", "nota_pesagem", "", 0],
	"sacristia_santuario": [Vector2(-3, -3.9), "hub", "iuny", "fala_iuny", "nota_sacristia", "", 0],
	"salgadeira_estrada": [Vector2(60, 12.3), "salt_road", "nebet", "fala_nebet", "", "bau_salgadeira", 20],
	"armazem_cobre": [Vector2(48, 32.3), "copper_dock", "wenamun", "fala_wenamun", "nota_cobre", "", 0]
}
const NEW_FLOOR := ["amphora_rack", "crate_stack", "sealed_jars", "rope_coils", "grain_sacks", "great_balance", "weights_table", "scribe_desk",
	"offering_table", "naos", "naos_back", "lamp_stand", "salting_vat", "fish_rack", "salt_heap", "fish_baskets", "anchor_stones", "oars_rack", "copper_vessels"]
const NEW_WALL := ["seal_tags_l", "manifest_board_r", "thoth_relief_l", "weighing_scene_r", "tariff_tablet_l", "cubit_rods_r",
	"ptah_relief_r", "vestment_pegs_l", "dried_fish_l", "salt_tools_r", "ship_relief_r", "net_hooks_l"]
## Interações fixas que ficavam coladas às portas e foram afastadas: [marcador, distrito].
const MOVED := [["market_rest", "market"], ["memory_market", "market"], ["hub", "hub"], ["hub_shrine", "hub"]]

var checks := 0
var failures: Array[String] = []
var world: Node2D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(150.0).timeout.connect(_on_timeout)
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE warehouse houses test needs the real world; append -- --qa")
		quit(1)
		return
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	var session_dir := "user://qa/warehouses_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	world.store.path = session_dir + "/world.json"
	_test_catalog()
	await _test_doors()
	for id in HOUSES:
		await _test_inside(id)
	print("WAREHOUSE HOUSES RESULT checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _test_catalog() -> void:
	for name in NEW_FLOOR:
		_check(InteriorArt.has(name) and InteriorArt.placement(name) == "floor" and InteriorArt.footprint(name).size() == 4, "%s is a floor piece with a ground base" % name)
	for name in NEW_WALL:
		_check(InteriorArt.has(name) and InteriorArt.placement(name).begins_with("wall_"), "%s is a wall piece" % name)
	_check(InteriorArt.footprint("naos_back") == InteriorArt.footprint("naos"), "the back of the naos keeps its base")
	for id in HOUSES:
		var house: Dictionary = Catalog.HOUSES[id]
		var spec: Array = HOUSES[id]
		_check(house["district"] == spec[1] and Layout.room_at(Layout.iso(house["door"])) == spec[1], "%s opens in its district" % id)
		_check(Vector2(house["door"]).distance_to(spec[0]) < 1.0, "%s: the door is the doorway of its warehouse" % id)
		_check(Catalog.keeper_kind(house) == spec[2] and house["furniture"].any(func(piece): return piece[0] == spec[2]), "%s: %s lives in the room" % [id, spec[2]])
		_check(InteriorArt.has(spec[2]) and InteriorArt.turns(spec[2]), "%s is drawn in 3D+2D and turns with the room" % spec[2])
		_check(house.get("talk", []).size() >= 3, "%s: the keeper has several lines" % id)
	# O que foi afastado continua no distrito, fora do alcance de todas as portas.
	for moved in MOVED:
		var at := Layout.iso(Layout.MARKERS[moved[0]])
		var far := true
		for id in Catalog.HOUSES:
			if at.distance_to(Layout.iso(Catalog.HOUSES[id]["door"])) < 43.0 or at.distance_to(Layout.iso(Catalog.HOUSES[id]["outside"])) < 43.0:
				far = false
		_check(Layout.room_at(at) == moved[1] and far, "%s stays in its district, out of reach of every door" % moved[0])
	# Quem descansa no Mercado volta no santuário novo; no Santuário da Primeira Palavra,
	# no ponto de partida (hub_spawn), que não mudou.
	_check(world.checkpoints["market_rest"] == Layout.MARKERS["market_rest"], "the Market rest revives Senu at its new spot")
	_check(world.checkpoints["hub"] == Vector2(-1, -1) and Layout.MARKERS["hub_spawn"] == Vector2(-1, -1), "the first sanctuary still revives Senu at the start")


## Mesma regra do port_demo (a mais próxima até 43 px), sem os moradores que andam:
## eles passam pela porta de vez em quando, como qualquer um.
func _test_doors() -> void:
	await physics_frame
	for id in HOUSES:
		var house: Dictionary = Catalog.HOUSES[id]
		# Da soleira e do meio do caminho, a porta; de onde Senu sai, nada (nem a porta,
		# para ele não entrar de novo sem querer).
		for spot in [house["door"], Vector2(house["door"]).lerp(house["outside"], .5), house["outside"]]:
			var at := Layout.iso(spot)
			var nearest: PortInteractable = null
			var distance := 43.0
			for item in get_nodes_in_group("interactables"):
				if not item.active or item.kind in ["townsfolk", "vendor"]:
					continue
				if at.distance_to(item.position) < distance:
					distance = at.distance_to(item.position)
					nearest = item
			if spot == house["outside"]:
				_check(nearest == null, "%s: where Senu comes out, nothing else answers the key" % id)
			else:
				_check(nearest != null and nearest.item_id == "porta_" + id, "%s: from %s the nearest interaction is the door" % [id, spot])


func _test_inside(id: String) -> void:
	var house: Dictionary = Catalog.HOUSES[id]
	var spec: Array = HOUSES[id]
	var keeper_kind: String = spec[2]
	var player: SenuPlayer = world.player
	player.position = Layout.iso(house["outside"])
	await physics_frame
	_check(world.activate(_fixture("porta_" + id)), "%s: the door opens" % id)
	await create_timer(.7).timeout
	await physics_frame
	_check(world.inside_house == id and player.controls_enabled, "%s: Senu is inside" % id)
	var talker := _fixture(spec[3]) as Houses.HouseFixture
	_check(talker != null and talker.label == "Falar com " + str(house["keeper"]), "%s: the keeper invites a talk" % id)
	_check(talker != null and is_instance_valid(talker.keeper) and talker.keeper.kind == keeper_kind, "%s: the talk follows the keeper when the room turns" % id)
	var lines: Array = house["talk"]
	var ordered := true
	for index in range(lines.size() + 1):
		world.hud.show_overlay("")
		await process_frame
		player.position = talker.position + Vector2(0, 8)
		if not world.activate(talker) or world.hud.overlay != "dialog" or world.hud.dialog_title != house["keeper_title"] or world.hud.dialog_body != lines[index % lines.size()]:
			ordered = false
	_check(ordered, "%s: each talk shows the next line, then starts over" % id)
	world.hud.show_overlay("")
	await process_frame
	# Com a sala girada, a fala segue o morador e abre o balão preso a ele.
	var turner: Node = world.get_node("HouseView")
	_check(turner.turn_now(1), "%s: the room turns" % id)
	await physics_frame
	player.position = talker.position + Vector2(0, 8)
	var apart: float = Layout.unproject(talker.position).distance_to(Layout.unproject(talker.keeper.position))
	var keeper_tile: Vector2 = house["furniture"].filter(func(piece): return piece[0] == keeper_kind)[0][1]
	_check(absf(apart - talker.base_tile.distance_to(keeper_tile)) < .15, "%s: after the turn the talk is still by the keeper" % id)
	_check(world.activate(talker), "%s: the keeper still talks with the room turned" % id)
	await process_frame
	var bubble: Node = world.hud.get_node_or_null("NpcSpeechBubble")
	_check(bubble != null and bubble.npc_id == spec[3], "%s: the line appears in a speech bubble tied to the keeper" % id)
	world.hud.show_overlay("")
	await process_frame
	turner.reset()
	await physics_frame
	if spec[4] != "":
		var note := _fixture(spec[4])
		var text: Array = Catalog.NOTES[spec[4]]
		_check(note != null and note.label == text[2], "%s: the note has its own caption" % id)
		player.position = note.position + Vector2(10, 10)
		_check(world.activate(note) and world.hud.dialog_title == text[0], "%s: the note opens its own text" % id)
		world.hud.show_overlay("")
		await process_frame
	if spec[5] != "":
		var chest := _fixture(spec[5])
		player.position = chest.position + Vector2(-16, 8)
		var coins := Economy.coins(world.store.data)
		_check(Catalog.CHEST_REWARDS.get(spec[5], 0) == spec[6] and world.activate(chest) and Economy.coins(world.store.data) == coins + int(spec[6]), "%s: the chest pays %d coins" % [id, spec[6]])
		_check(not world.activate(chest) and not FileAccess.file_exists(world.store.path), "%s: the chest pays once and nothing is saved inside the house" % id)
	player.position = Layout.iso(house["spawn"])
	_check(world.activate(_fixture("saida_" + id)), "%s: Senu steps out" % id)
	await create_timer(.7).timeout
	await physics_frame
	_check(world.inside_house == "" and world.current_room == spec[1] and player.position.distance_to(Layout.iso(house["outside"])) < 2.0, "%s: back in front of the door, in its district" % id)


func _fixture(id: String) -> PortInteractable:
	for item in get_nodes_in_group("interactables"):
		if item.item_id == id: return item
	return null


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)


func _on_timeout() -> void:
	push_error("Warehouse houses test timed out before completion")
	quit(1)
