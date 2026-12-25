extends SceneTree

# Vista das casas (room_view.gd, house_view.gd). O giro saiu do jogo em 24/12/2026:
# nenhuma tecla gira a sala, mas a conta das quatro vistas continua valendo. Primeiro a conta
# pura da vista; depois, no mundo real (-- --qa), cada casa girada nos quatro lados:
# móveis dentro do piso, colisão igual à base desenhada, Senu no mesmo lugar da
# sala, câmera no centro, paredes segurando Senu, giro animado travando os
# controles e a sala voltando ao lado 0 ao sair.
# Com --capture-views (Godot com janela) salva qa/construcoes/giro_<casa>_k<n>.png
# e dois quadros no meio do giro da Forja.
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Catalog = preload("res://scripts/world/house_catalog.gd")
const Interior = preload("res://scripts/world/house_interior.gd")
const RoomView = preload("res://scripts/world/room_view.gd")
const InteriorArt = preload("res://scripts/world/interior_art.gd")

var checks := 0
var failures: Array[String] = []
var world: Node2D
var capture := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# O teste visita todas as casas: o limite cresce com elas (eram 4; hoje são 9).
	create_timer(120.0 + 60.0 * Catalog.HOUSES.size()).timeout.connect(_on_timeout)
	capture = "--capture-views" in OS.get_cmdline_user_args()
	_test_math()
	_test_bindings()
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE room view world checks need the real world; append -- --qa")
		quit(1)
		return
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	var session_dir := "user://qa/room_view_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	world.store.path = session_dir + "/world.json"
	_check(not InputMap.has_action("rotate_view_left") and not InputMap.has_action("rotate_view_right"), "no key turns the room")
	var turner: Node = world.get_node("HouseView")
	_check(not turner.turn_now(1), "the room does not turn outside a house")
	for id in Catalog.HOUSES:
		await _test_house(id)
	await _test_keys_do_nothing("forja_nakht")
	await _test_animated_turn("forja_nakht")
	print("ROOM VIEW RESULT checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _test_math() -> void:
	for id in Catalog.HOUSES:
		var house: Dictionary = Catalog.HOUSES[id]
		var tiles := Catalog.tiles_of(house)
		var full := RoomView.new(house, TAU)
		var back_count := {}
		var lattice := true
		var round_trip := true
		var rect_ok := true
		var walls_ok := true
		for k in range(4):
			var view := RoomView.new(house, k * PI * .5)
			var origin := Vector2(view.view_origin())
			var size := Vector2(view.view_size())
			var backs := 0
			for wall in RoomView.WALLS:
				if view.is_back(wall):
					backs += 1
					back_count[wall] = int(back_count.get(wall, 0)) + 1
					if not view.side(wall) in ["left", "right"]:
						walls_ok = false
			if backs != 2:
				walls_ok = false
			for tile in tiles:
				var turned := view.view_tile(Vector2(tile))
				if turned.distance_to(turned.round()) > .0001:
					lattice = false
				if not Rect2(origin - Vector2(.01, .01), size - Vector2.ONE + Vector2(.02, .02)).has_point(turned):
					rect_ok = false
				if view.unproject(view.project(Vector2(tile))).distance_to(Vector2(tile)) > .001:
					round_trip = false
		_check(lattice, "%s: every floor tile lands on a whole tile in all four views" % id)
		_check(rect_ok, "%s: the turned room fills its turned rectangle" % id)
		_check(round_trip, "%s: projecting and unprojecting a tile gives it back" % id)
		_check(walls_ok and back_count.size() == 4 and back_count.values().all(func(n): return n == 2), "%s: two back walls per view, and each of the four walls shows in two views" % id)
		var same := true
		for tile in tiles:
			if full.view_tile(Vector2(tile)).distance_to(Vector2(tile)) > .0001:
				same = false
		_check(same, "%s: four quarter turns bring the room back" % id)
		var spin := RoomView.new(house, .4)
		var rest: RoomView = spin.rest()
		var affine := true
		for tile in tiles:
			if (spin.floor_transform() * rest.project(Vector2(tile))).distance_to(spin.project(Vector2(tile))) > .01:
				affine = false
		_check(affine and RoomView.new(house, PI).floor_transform().is_equal_approx(Transform2D.IDENTITY), "%s: the spinning floor matches the projection and rests untouched" % id)
		var door := Interior.door_wall(house)
		_check(door == "y1", "%s: the exit sits on the y1 wall" % id)


func _test_bindings() -> void:
	for back in ["shelf_a_back", "shelf_b_back", "furnace_back", "rack_back", "counter_back", "easel_back"]:
		var front: String = back.trim_suffix("_back")
		_check(InteriorArt.has(back) and InteriorArt.footprint(back) == InteriorArt.footprint(front), "%s keeps the base of %s" % [back, front])
	for piece in ["khopesh_pair_r", "bow_quiver_l", "blades_board_r", "perfume_niche_r", "recipe_scrolls_l", "route_hide_r", "amulet_strings_l"]:
		_check(InteriorArt.has(piece) and InteriorArt.placement(piece).begins_with("wall_"), "%s is a wall piece" % piece)
	for id in Catalog.HOUSES:
		var house: Dictionary = Catalog.HOUSES[id]
		var dressed := {}
		for piece in house.get("wall_decor", []):
			dressed[RoomView.wall_name(str(piece[1]))] = true
		_check(dressed.size() == 4, "%s: all four walls carry detail" % id)


func _test_house(id: String) -> void:
	var house: Dictionary = Catalog.HOUSES[id]
	var player: SenuPlayer = world.player
	var turner: Node = world.get_node("HouseView")
	player.position = Layout.iso(house["outside"])
	await physics_frame
	_check(world.activate(_fixture("porta_" + id)), "%s: Senu enters" % id)
	await create_timer(.7).timeout
	await physics_frame
	var furniture := _furniture(id)
	var start := {}
	for piece in furniture:
		start[piece] = piece.position
	# A soleira de dentro: livre de móveis em todos os lados (no meio da sala do
	# Empório, por exemplo, fica o balcão, e a física empurraria Senu para fora dele).
	var spot := Vector2(house["spawn"]) + Vector2(0, -.6)
	player.position = Layout.iso(spot)
	player.facing = Vector2.RIGHT
	var camera: Camera2D = player.get_node("IsometricCamera")
	var room: Node2D = _interior(id)
	for k in [1, 2, 3, 0]:
		_check(turner.turn_now(1), "%s: turns to side %d" % [id, k])
		var view := RoomView.new(house, k * PI * .5)
		_check(turner.side() == k and room.view.k == k, "%s: room and turner agree on side %d" % [id, k])
		var placed := true
		var inside := true
		var contact := true
		for piece in furniture:
			if piece.position.distance_to(view.project(piece.base_tile).round()) > .01:
				placed = false
			var base: PackedVector2Array = piece.ground_footprint()
			if piece._shape.polygon != base:
				contact = false
			for point in base:
				var tile := view.unproject(piece.position + point)
				var floor_rect := Rect2(Vector2(house["origin"]) - Vector2(.6, .6), Vector2(house["size"]) + Vector2(.2, .2))
				if not floor_rect.has_point(tile):
					inside = false
					print("ROOM_VIEW_OUTSIDE house=%s k=%d piece=%s tile=%s" % [id, k, piece.kind, tile])
		_check(placed, "%s side %d: furniture stands on its turned tiles" % [id, k])
		_check(inside, "%s side %d: every furniture foot stays on the floor" % [id, k])
		_check(contact, "%s side %d: collision follows the mirrored base" % [id, k])
		var fixtures_ok := true
		for item in get_nodes_in_group("interactables"):
			if "base_tile" in item and item.house_id == id and not item.leads_inside:
				if item.position.distance_to(view.project(item.base_tile).round()) > .01:
					fixtures_ok = false
		_check(fixtures_ok, "%s side %d: chest, note, keeper and exit follow the room" % [id, k])
		if view.unproject(player.position).distance_to(spot) >= .02:
			print("ROOM_VIEW_SENU house=%s k=%d tile=%s spot=%s" % [id, k, view.unproject(player.position), spot])
		_check(view.unproject(player.position).distance_to(spot) < .02, "%s side %d: Senu keeps his place in the room" % [id, k])
		_check(camera.global_position.distance_to(view.camera_point()) < 1, "%s side %d: the camera rests on the room center" % [id, k])
		var mirrored_ok := true
		for piece in furniture:
			if piece.mirrored != (k % 2 == 1 and not InteriorArt.turns(piece.kind)):
				mirrored_ok = false
			if piece.kind in piece.FRONT_Y and piece.back != (k in [1, 2]):
				mirrored_ok = false
		_check(mirrored_ok, "%s side %d: odd sides mirror the art, hidden fronts show the back" % [id, k])
		if id == "emporio_merit" and k == 2:
			await _test_see_through(id, view, furniture)
			player.position = view.project(spot)
		if capture:
			await _capture("giro_%s_k%d" % [id, k])
		if k == 1:
			await _test_walls(id, view)
			player.position = view.project(spot)
	var back_home := true
	for piece in furniture:
		if piece.position.distance_to(start[piece]) > .01:
			back_home = false
	_check(back_home, "%s: four turns put every piece back" % id)
	# Sair com a sala girada: ela volta ao lado 0 e a próxima entrada começa nele.
	turner.turn_now(-1)
	player.position = _fixture("saida_" + id).position
	_check(world.activate(_fixture("saida_" + id)), "%s: Senu leaves from a turned room" % id)
	await create_timer(.7).timeout
	await physics_frame
	_check(turner.side() == 0 and room.view.k == 0, "%s: leaving resets the room to side 0" % id)
	var reset := true
	for piece in furniture:
		if piece.position.distance_to(start[piece]) > .01 or piece.mirrored or piece.back:
			reset = false
	_check(reset, "%s: furniture is back on side 0 after leaving" % id)
	_check(world.inside_house == "" and not camera.top_level, "%s: the camera follows Senu again outside" % id)


func _test_walls(id: String, view: RoomView) -> void:
	var house: Dictionary = Catalog.HOUSES[id]
	var player: SenuPlayer = world.player
	var rect := Rect2(Vector2(house["origin"]) - Vector2(.6, .6), Vector2(house["size"]) + Vector2(.2, .2))
	var center := view.project(Vector2(house["spawn"]) + Vector2(0, -.6))
	var held := true
	for action in ["move_up", "move_down", "move_left", "move_right"]:
		player.position = center
		Input.action_press(action)
		Input.action_press("sprint")
		for frame in range(110):
			await physics_frame
		Input.action_release(action)
		Input.action_release("sprint")
		if not rect.has_point(view.unproject(player.position)):
			held = false
			print("ROOM_VIEW_WALL_LEAK house=%s action=%s tile=%s" % [id, action, view.unproject(player.position)])
	_check(held, "%s side 1: the turned walls hold Senu in all four directions" % id)


## Com a sala de costas, Senu entre as estantes e o balcão fica atrás delas:
## a estante do meio clareia; na vista inicial nenhuma peça esconde esse ponto.
func _test_see_through(id: String, view: RoomView, furniture: Array) -> void:
	var player: SenuPlayer = world.player
	var shelf: Node2D = null
	for piece in furniture:
		if piece.kind == "shelf" and piece.base_tile.distance_to(Vector2(193.0, -10.3)) < .3:
			shelf = piece
	var behind := Vector2(193.0, -9.55)
	_check(shelf != null and shelf.hides(view.project(behind)) and not shelf.hides(Layout.iso(behind) + Vector2(0, 400)), "%s side 2: the middle shelf knows it hides Senu behind it" % id)
	player.position = view.project(behind)
	for frame in range(30):
		await process_frame
	_check(shelf.modulate.a < .6, "%s side 2: the shelf turns see-through while Senu is behind it" % id)
	player.position = view.project(Vector2(Catalog.HOUSES[id]["spawn"]))
	for frame in range(30):
		await process_frame
	_check(shelf.modulate.a > .95, "%s side 2: the shelf turns solid again when Senu leaves" % id)


## Z e X, as teclas do giro antigo, não mexem mais na sala.
func _test_keys_do_nothing(id: String) -> void:
	var player: SenuPlayer = world.player
	var turner: Node = world.get_node("HouseView")
	player.position = Layout.iso(Catalog.HOUSES[id]["outside"])
	await physics_frame
	world.activate(_fixture("porta_" + id))
	await create_timer(.7).timeout
	await physics_frame
	for keycode in [KEY_Z, KEY_X]:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			event.keycode = keycode
			event.pressed = pressed
			Input.parse_input_event(event)
			await process_frame
			await process_frame
		_check(turner.side() == 0 and not turner.turning() and player.controls_enabled, "%s: %s leaves the room still" % [id, OS.get_keycode_string(keycode)])
	player.position = Layout.iso(Catalog.HOUSES[id]["exit"])
	world.activate(_fixture("saida_" + id))
	await create_timer(.7).timeout


func _test_animated_turn(id: String) -> void:
	var house: Dictionary = Catalog.HOUSES[id]
	var player: SenuPlayer = world.player
	var turner: Node = world.get_node("HouseView")
	player.position = Layout.iso(house["outside"])
	await physics_frame
	world.activate(_fixture("porta_" + id))
	await create_timer(.7).timeout
	await physics_frame
	_check(turner.turn(1), "%s: an animated turn starts" % id)
	await process_frame
	_check(turner.turning() and world.house_busy and not player.controls_enabled, "%s: Senu waits and the door stays shut while the room turns" % id)
	_check(not world.activate(_fixture("saida_" + id)), "%s: the exit ignores presses mid-turn" % id)
	_check(turner.turn(1), "%s: a second press during the turn is queued" % id)
	if capture:
		await create_timer(.12).timeout
		await _capture("giro_%s_meio_a" % id)
		await create_timer(.1).timeout
		await _capture("giro_%s_meio_b" % id)
	await create_timer(1.2).timeout
	await process_frame
	_check(not turner.turning() and turner.side() == 2, "%s: the queued turn finishes on side 2" % id)
	_check(player.controls_enabled and not world.house_busy, "%s: controls return when the room rests" % id)
	turner.reset()
	player.position = Layout.iso(house["exit"])
	world.activate(_fixture("saida_" + id))
	await create_timer(.7).timeout


func _furniture(id: String) -> Array:
	var result := []
	for node in get_nodes_in_group("house_furniture"):
		if node.house_id == id:
			result.append(node)
	return result


func _interior(id: String) -> Node2D:
	for room in get_nodes_in_group("house_interiors"):
		if room.house_id == id:
			return room
	return null


func _fixture(id: String) -> PortInteractable:
	for item in get_nodes_in_group("interactables"):
		if item.item_id == id: return item
	return null


func _capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/construcoes"))
	root.get_texture().get_image().save_png("res://qa/construcoes/%s.png" % name)
	print("CAPTURE_SAVED ", name)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)


func _on_timeout() -> void:
	push_error("Room view test timed out before completion")
	quit(1)
