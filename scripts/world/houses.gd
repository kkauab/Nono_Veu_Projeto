extends RefCounted

## Entrar e sair das casas. Chamado pelo port_demo: `build` ao montar o mundo e
## `activate` para as portas, baús e bilhetes de dentro. O estado fica no próprio
## port_demo (`inside_house`, `house_busy`), que é recriado a cada cena.

const Catalog = preload("res://scripts/world/house_catalog.gd")
const Interior = preload("res://scripts/world/house_interior.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const InteriorArt = preload("res://scripts/world/interior_art.gd")
const Moveis3D = preload("res://scripts/world/moveis_3d.gd")
const Quests = preload("res://scripts/world/port_quests.gd")
const HouseView = preload("res://scripts/world/house_view.gd")
const KNOCK = preload("res://assets/audio/sfx/door_knock.wav")
const FADE := .22
const KINDS := ["door", "house_chest", "house_note", "shopkeeper", "questgiver", "talker"]
const CAMERA_OFFSET := Vector2(0, -20)


## Porta, baú ou bilhete de uma casa. Desenho próprio; o resto é PortInteractable.
class HouseFixture extends PortInteractable:
	var house_id := ""
	var leads_inside := false
	## Trancada à noite (night_trade.gd); quem bate ouve a resposta de dentro.
	var shut := false
	var marker_offset := Vector2.ZERO
	## Lojista (móvel) sobre quem o "!" aparece; segue a sala girada.
	var keeper: Node2D
	## Posição física com a sala no lado 0 (só os objetos de dentro).
	var base_tile := Vector2.ZERO
	## Baú espelhado nos lados ímpares da sala girada.
	var mirrored := false
	## Próxima fala de quem só conversa ("talker"); não é salva.
	var line := 0

	func _draw() -> void:
		var gold := Color("dcc28c")
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, gold, 1)
			draw_set_transform(Vector2.ZERO)
		match kind:
			"shopkeeper", "questgiver", "talker":
				if puzzle_value in [1, 2]:
					var offset := keeper.position - position if is_instance_valid(keeper) else marker_offset
					var at := offset + Vector2(0, -49 + roundf(sin(time * 2.0)))
					draw_rect(Rect2(at - Vector2(3, 6), Vector2(6, 15)), Color("14252c"))
					draw_rect(Rect2(at - Vector2(1, 4), Vector2(2, 7)), gold)
					draw_rect(Rect2(at + Vector2(-1, 5), Vector2(2, 2)), Color("8fc6b1") if puzzle_value == 2 else gold)
			"door":
				# Uma soleira de pedra gasta; brilha quando Senu está perto.
				draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(0, 6), Vector2(12, 0), Vector2(0, -6)]), Color(.55, .5, .38, .55))
				if highlighted and not shut:
					draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(0, 4), Vector2(8, 0), Vector2(0, -4)]), Color(.96, .85, .58, .35 + sin(time * 4.0) * .1))
			"house_chest":
				if mirrored:
					draw_set_transform(Vector2.ZERO, 0, Vector2(-1, 1))
				for polygon in Geometry2D.offset_polygon(InteriorArt.footprint("chest_closed"), 2.0):
					draw_colored_polygon(polygon, Color(.01, .025, .03, .24))
				if Moveis3D.draw(self, "chest_open" if opened else "chest_closed", 0.0, 1 if mirrored else 0):
					return
				if InteriorArt.draw(self, "chest_open" if opened else "chest_closed"):
					draw_set_transform(Vector2.ZERO)
					return
				draw_colored_polygon(PackedVector2Array([Vector2(-13, -2), Vector2(0, 5), Vector2(14, -2), Vector2(14, -13), Vector2(0, -6), Vector2(-13, -13)]), Color("5d4630"))
				draw_colored_polygon(PackedVector2Array([Vector2(0, 5), Vector2(14, -2), Vector2(14, -13), Vector2(0, -6)]), Color("4b3826"))
				draw_line(Vector2(-13, -8), Vector2(0, -1), Color("a68a55"), 1)
				draw_line(Vector2(0, -1), Vector2(14, -8), Color("8a7046"), 1)
				if opened:
					draw_colored_polygon(PackedVector2Array([Vector2(-13, -13), Vector2(-12, -25), Vector2(1, -19), Vector2(0, -6)]), Color("6d553a"))
					draw_colored_polygon(PackedVector2Array([Vector2(-11, -12), Vector2(0, -7), Vector2(12, -12), Vector2(1, -16)]), Color("231a12"))
				else:
					draw_colored_polygon(PackedVector2Array([Vector2(-13, -13), Vector2(0, -20), Vector2(14, -13), Vector2(0, -6)]), Color("6d553a"))
					draw_rect(Rect2(-2, -9, 4, 4), Color("c9a25a"))
			"house_note":
				# O papel fica pregado na parede (peça "note" do catálogo, interior_decor.gd):
				# assim ele gira com a sala; aqui só a marca de interação.
				pass


static func build(game) -> void:
	game.inside_house = ""
	game.house_busy = false
	var turner := HouseView.new()
	turner.name = "HouseView"
	turner.game = game
	game.add_child(turner)
	for id in Catalog.HOUSES:
		var house: Dictionary = Catalog.HOUSES[id]
		var room := Interior.new()
		room.house_id = id
		room.house = house
		game.world_stage.add_child(room)
		for piece in house["furniture"]:
			var furniture := Interior.Furniture.new()
			furniture.kind = piece[0]
			furniture.position = Layout.iso(piece[1])
			furniture.fit_to_floor(house)
			furniture.remember_base()
			furniture.house_id = id
			game.actors.add_child(furniture)
		var district := _district_label(house["district"])
		_fixture(game, id, "porta_" + id, "door", house["door"], "Entrar · " + str(house["name"])).leads_inside = true
		var exit_door := _fixture(game, id, "saida_" + id, "door", house["exit"], "Sair para " + district)
		exit_door.base_tile = house["exit"]
		var keeper_kind := Catalog.keeper_kind(house)
		for fixture in house["fixtures"]:
			var talk := "Falar com " + str(house.get("keeper", ""))
			var note: Array = Catalog.NOTES.get(fixture[1], [])
			var caption: String = {"house_chest": "Abrir o baú", "house_note": str(note[2]) if note.size() > 2 else "Ler o bilhete",
				"shopkeeper": talk, "questgiver": "Falar com Tarek", "talker": talk}[fixture[0]]
			var item := _fixture(game, id, fixture[1], fixture[0], fixture[2], caption)
			item.base_tile = fixture[2]
			if fixture[0] in ["shopkeeper", "questgiver", "talker"]:
				for piece in house["furniture"]:
					if piece[0] == keeper_kind:
						item.marker_offset = Layout.iso(piece[1]) - item.position
				for node in game.actors.get_children():
					if node is Interior.Furniture and node.house_id == id and node.kind == keeper_kind:
						item.keeper = node
			if fixture[0] == "house_chest" and fixture[1] in game.store.data["collected"]:
				item.opened = true
				item.active = false

static func activate(game, item: PortInteractable) -> bool:
	if not item is HouseFixture:
		return false
	match item.kind:
		"door":
			return _knock(game, item) if item.leads_inside and item.shut else _travel(game, item)
		"house_chest":
			return _open_chest(game, item)
		"house_note":
			var note: Array = Catalog.NOTES.get(item.item_id, ["", ""])
			game.hud.show_dialog(note[0], note[1])
			return true
		"shopkeeper":
			var house: Dictionary = Catalog.HOUSES[item.house_id]
			game.hud.show_shop(str(house["name"]), str(house["shop"]), str(house["greeting"]))
			return true
		"questgiver":
			return Quests.talk(game, "tarek")
		"talker":
			return _talk(game, item)
	return false

## Quem só conversa: uma fala por vez, em ordem, voltando ao começo, no balão que
## aponta para o morador (npc_speech_bubble.gd segue `keeper`, também na sala girada).
static func _talk(game, item: HouseFixture) -> bool:
	var house: Dictionary = Catalog.HOUSES[item.house_id]
	var lines: Array = house.get("talk", [])
	if lines.is_empty():
		return false
	game.hud.show_conversation(str(house.get("keeper_title", house.get("keeper", ""))), str(lines[item.line % lines.size()]), item.item_id)
	item.line += 1
	return true

static func inside(game) -> bool:
	return str(game.inside_house) != ""

## Onde o mapa marca Senu: dentro de uma casa, na porta de fora.
static func map_position(game) -> Vector2:
	if inside(game):
		return Layout.iso(Catalog.HOUSES[game.inside_house]["door"])
	return game.player.position

static func _travel(game, item: HouseFixture) -> bool:
	if game.house_busy or game.respawning:
		return false
	game.house_busy = true
	game.player.controls_enabled = false
	game.player.velocity = Vector2.ZERO
	sound(game.player, "door_open", item.global_position)
	var fade := _fade(game)
	var tween: Tween = game.create_tween()
	tween.tween_property(fade, "color:a", 1.0, FADE)
	var id := item.house_id
	var entering := item.leads_inside
	tween.tween_callback(func(): _arrive(game, id, entering))
	tween.tween_property(fade, "color:a", 0.0, FADE)
	tween.tween_callback(func(): _finish_travel(game))
	return true

## Porta trancada à noite: três batidas e a voz de quem está dentro.
static func _knock(game, item: HouseFixture) -> bool:
	var pool := Sfx.pool_for(game.player)
	if pool != null:
		pool.play_stream(KNOCK, item.global_position, -4.0)
	var answer: Dictionary = game.day_night.knock(item.house_id)
	game.hud.show_conversation(answer["title"], answer["text"], item.item_id)
	return true

static func _arrive(game, id: String, entering: bool) -> void:
	var house: Dictionary = Catalog.HOUSES[id]
	var player: SenuPlayer = game.player
	var camera: Camera2D = player.get_node("IsometricCamera")
	player.velocity = Vector2.ZERO
	# Só a posição muda: reset_at curaria Senu a cada porta.
	player.position = Layout.iso(house["spawn"] if entering else house["outside"])
	# A sala sempre abre e fecha parada no lado de quem entra pela porta.
	var turner: Node = game.get_node_or_null("HouseView")
	if turner != null:
		turner.reset()
	if entering:
		game.inside_house = id
		# O setor continua sendo o distrito da porta: a casa não entra em "visited".
		game.current_room = house["district"]
		# A sala cabe inteira na tela; a câmera fica parada no centro dela.
		camera.top_level = true
		camera.global_position = Interior.camera_point(house)
	else:
		game.inside_house = ""
		game.current_room = Layout.room_at(player.position)
		camera.top_level = false
		camera.position = CAMERA_OFFSET
	camera.reset_smoothing()

static func _finish_travel(game) -> void:
	game.house_busy = false
	if not game.opening_active:
		game.player.controls_enabled = true

static func _open_chest(game, item: HouseFixture) -> bool:
	if not game.store.collect(item.item_id, 0):
		return false
	var reward: int = Catalog.CHEST_REWARDS.get(item.item_id, 0)
	item.opened = true
	item.active = false
	sound(game.player, "chest_open", item.global_position)
	game.collect_loot("coin", reward)
	game.call("_save")
	game.hud.toast("Baú aberto · +%d %s" % [reward, Economy.CURRENCY], Color("e2c693"), 4)
	return true

static func _fixture(game, house_id: String, id: String, kind: String, tile: Vector2, label: String) -> HouseFixture:
	var item := HouseFixture.new()
	item.house_id = house_id
	item.item_id = id
	item.kind = kind
	item.label = label
	item.position = Layout.iso(tile)
	game.actors.add_child(item)
	return item

static func _fade(game) -> ColorRect:
	var layer: Node = game.hud.get_parent()
	var fade := layer.get_node_or_null("HouseFade") as ColorRect
	if fade == null:
		fade = ColorRect.new()
		fade.name = "HouseFade"
		fade.color = Color(.01, .02, .025, 0)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(fade)
	return fade

static func _district_label(room_id: String) -> String:
	for room in Layout.ROOMS:
		if room["id"] == room_id:
			return str(room["name"])
	return "o Porto"

static func sound(context: Node, bank: String, at: Vector2) -> void:
	if Sfx.has_bank(bank):
		Sfx.play(context, bank, at)
