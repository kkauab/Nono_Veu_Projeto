extends Node2D

## Enigmas da Ala da Luz e da Ala das Estantes (docs/CASA_DA_VIDA.md, seção 3): estado, feixe,
## empurrões e placas. As regras puras estão em life_house_puzzle_rules.gd; a arte, em
## life_house_pieces.gd. O que fica resolvido vai para `flags` (vida_luz_1, vida_luz_2,
## vida_estantes_1) e `collected` (as placas) e abre por LifeHouse.sync_doors; o resto não é salvo e volta ao começo
## quando Senu morre ou sai da Casa.

const Plan = preload("res://scripts/world/life_house_layout.gd")
const Rules = preload("res://scripts/world/life_house_puzzle_rules.gd")
const Pieces = preload("res://scripts/world/life_house_pieces.gd")
const Kit = Pieces.Kit
const Layout = preload("res://scripts/world/port_layout.gd")
const Houses = preload("res://scripts/world/houses.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const SOUNDS := {
	"espelho": preload("res://assets/audio/ambient/vida_espelho.wav"),
	"estante": preload("res://assets/audio/ambient/vida_estante.wav"),
	"batente": preload("res://assets/audio/ambient/vida_batente.wav"),
	"olho": preload("res://assets/audio/ambient/vida_olho.wav"),
	"placa": preload("res://assets/audio/ambient/vida_placa.wav"),
	"pano": preload("res://assets/audio/ambient/vida_pano.wav"),
}

const TURN := .26
## Tiles por segundo: a luz corre, mas ainda se vê por onde.
const LIGHT_SPEED := 34.0
## Do Olho aceso à porta aberta.
const ANSWER := .5
const CAGE_TIME := .6
const SLIDE_SPEED := 2.8
const SLIDE_PUSH := 7.0
const PATIENCE := .4
## O puxão no pano: ele vai com a mão, trava no cordão e volta.
const TUG := .6
const TUG_REACH := 9.0
const TUG_WORDS := "O cordão não cede à mão. Só um corte o solta."
## De quanto em quanto tempo as estantes conferem se já podem abrir o caminho.
const OPEN_WAIT := .25
## Folga até quem está no caminho, em tiles: o corpo de Senu tem .21.
const ROOM_HERO := .25
const ROOM_OTHER := .40
## Raio com que o golpe alcança o pano, como o de um inimigo comum.
const CLOTH_RADIUS := 11.0
const PLATES := {
	"vida_placa_luz": ["Placa da Luz", "Um sol talhado no cedro. Atrás, quatro palavras:\n\n“O que é visto.”"],
	"vida_placa_estantes": ["Placa das Estantes", "Um rolo talhado no cedro. Atrás, quatro palavras:\n\n“O que é guardado.”"],
	"vida_placa_nomes": ["Placa dos Nomes", "Um cartucho talhado no cedro. Atrás, quatro palavras:\n\n“O que é chamado.”"],
}


## O que Senu toca: espelho, estante, alavanca ou placa.
class Item extends PortInteractable:
	var part := ""
	var index := 0
	var which := 0
	var owner_node: Node
	## O anel no chão; sem ele, é a própria peça que se destaca.
	var halo := true

	func _ready() -> void:
		kind = "isle_altar"
		super._ready()

	func extra_activate(_game) -> bool:
		return owner_node.use(self)

	## Onde fica o convite da tecla E (interaction_prompt.gd), ou null para o lugar de sempre.
	func prompt_place(usual: Rect2, limits: Rect2) -> Variant:
		return owner_node.prompt_place(self, usual, limits) if owner_node.has_method("prompt_place") else null

	func _draw() -> void:
		if highlighted and halo:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, Color("dcc28c"), 1)
			draw_set_transform(Vector2.ZERO)


## Tudo o que ficou pela metade voltou ao começo (life_house_names.gd segue daqui).
signal restarted

var game: Node
var hero: Node2D
var floor_art: Node2D
## Um por enigma da luz: {sides, covered, turning, tug, pulls, glass, items, eye, path, lit, rays, end, solved, answer}.
var lights: Array = []
var shelves: Array = []
var shelf_items: Array = []
var state: Array = []
## A estante em movimento: {shelf, from, to, at, speed, wait, back}; vazio, nenhuma anda.
var move := {}
var stands := {}
var plates := {}
var lever: Node2D
var lever_item: Item
var _queue: Array = []
var _away := {}
var _beam: Node2D
var _drag: AudioStreamPlayer2D
var inside := false
var _restart := false
var _look := {}
var _pan := Vector2.ZERO
var _rattle := {}
var _clock := 0.0


static func build(world: Node) -> void:
	var node: Node2D = load("res://scripts/world/life_house_puzzles.gd").new()
	node.game = world
	node.name = "LifeHousePuzzles"
	world.set_meta("life_house_puzzles", node)
	world.world_stage.add_child(node)


static func of(world: Node) -> Node:
	return world.get_meta("life_house_puzzles") if world.has_meta("life_house_puzzles") else null


func _exit_tree() -> void:
	Kit.clear()


func _ready() -> void:
	# A conta de onde Senu não fica preso custa uns 20 ms: é feita aqui, com o mundo abrindo.
	Rules.safe_tiles(Rules.start_state())
	floor_art = Pieces.Floor.new()
	floor_art.name = "ChaoDosEnigmas"
	add_child(floor_art)
	_beam = Node2D.new()
	_beam.name = "Feixe"
	_beam.y_sort_enabled = true
	game.actors.add_child(_beam)
	for puzzle in range(Rules.LIGHTS.size()):
		_build_light(puzzle)
	state = Rules.start_state()
	for shelf in range(Rules.SHELVES.size()):
		_build_shelf(shelf)
	_build_plate("vida_placa_luz", Rules.PLATE_LIGHT, 1.0)
	_build_plate("vida_placa_estantes", Rules.PLATE_SHELF, 0.0)
	_build_plate("vida_placa_nomes", Rules.PLATE_NAMES, 1.0)
	lever = _piece("alavanca_b", Rules.LEVER, .28)
	lever_item = _item("alavanca", "Devolver as estantes ao lugar", Rules.LEVER)
	_drag = AudioStreamPlayer2D.new()
	_drag.stream = SOUNDS["estante"]
	_drag.bus = "SFX"
	_drag.volume_db = -9.0
	_drag.max_distance = 700.0
	add_child(_drag)


func _piece(picture: String, tile: Vector2i, radius: float, solid := true) -> Node2D:
	var piece := Pieces.Piece.new()
	piece.picture = picture
	piece.radius = radius
	piece.solid = solid
	piece.position = Kit.at_tile(Vector2(tile))
	game.actors.add_child(piece)
	return piece


func _item(part: String, label: String, tile: Vector2i, which := 0, index := 0) -> Item:
	var item := Item.new()
	item.part = part
	item.which = which
	item.index = index
	item.owner_node = self
	item.item_id = "vida_%s_%d_%d" % [part, which, index]
	item.label = label
	item.position = Kit.at_tile(Vector2(tile))
	game.actors.add_child(item)
	return item


func _build_light(puzzle: int) -> void:
	var data: Dictionary = Rules.LIGHTS[puzzle]
	var light := {"sides": [], "covered": [], "turning": [], "tug": [], "pulls": 0, "glass": [], "items": [], "path": [], "lit": 0.0, "rays": [], "end": "", "solved": false, "answer": -1.0}
	for index in range(data["mirrors"].size()):
		var spec: Array = data["mirrors"][index]
		light["sides"].append(spec[1])
		light["covered"].append(spec[2])
		light["turning"].append(0.0)
		light["tug"].append(0.0)
		light["glass"].append(_piece("espelho_a", spec[0], .24))
		light["items"].append(_item("espelho", "Girar o espelho", spec[0], puzzle, index))
	light["eye"] = _piece("olho_dorme", data["eye"], .36)
	lights.append(light)
	floor_art.marks.append(["fresta_leste" if data["way"] == Rules.EAST else "fresta_sul", data["slit"]])
	_show_mirrors(puzzle)
	_retrace(puzzle)
	light["lit"] = float(light["path"].size())
	grow_rays(light)


func _build_shelf(shelf: int) -> void:
	var data: Dictionary = Rules.SHELVES[shelf]
	var node := Pieces.Shelf.new()
	node.name = "Estante_%d" % shelf
	node.axis = data["axis"]
	node.size = data["size"]
	node.picture = "estante_%s%d" % [data["axis"], data["size"]]
	game.actors.add_child(node)
	node.settle(state[shelf], data["line"])
	shelves.append(node)
	shelf_items.append(_item("estante", "Empurrar a estante", Rules.cells(shelf, state[shelf])[0], shelf))
	shelf_items[-1].halo = false
	for step in range(data["rail"][0], data["rail"][1] + 1):
		var end := "_ini" if step == data["rail"][0] else ("_fim" if step == data["rail"][1] else "")
		floor_art.marks.append(["trilho_" + data["axis"] + end, Vector2i(step, data["line"]) if data["axis"] == "h" else Vector2i(data["line"], step)])


func _build_plate(id: String, tile: Vector2i, bars: float) -> void:
	var stand := Pieces.Stand.new()
	stand.bars = bars
	stand.plate = id.trim_prefix("vida_")
	stand.position = Kit.at_tile(Vector2(tile))
	game.actors.add_child(stand)
	stands[id] = stand
	var item := _item("placa", "Pegar a placa", tile)
	item.item_id = id
	plates[id] = item


# ---------------------------------------------------------------- estado

func _flag(id: String) -> bool:
	return bool(game.store.data["flags"].get(id, false))


func _taken(id: String) -> bool:
	return id in game.store.data["collected"]


## Chamado por LifeHouse.sync_doors: o que o save dá por resolvido aparece resolvido.
func sync() -> void:
	for puzzle in range(2):
		# Um save da entrega 2 só tem a placa; ela também vale por resolvida.
		var done := _flag("vida_luz_1") if puzzle == 0 else (_flag("vida_luz_2") or _taken("vida_placa_luz"))
		var light: Dictionary = lights[puzzle]
		if done and not light["solved"]:
			_place_light(puzzle, true)
		elif not done and light["solved"]:
			_place_light(puzzle, false)
	if move.is_empty():
		var done := _flag("vida_estantes_1")
		var spot: int = Rules.SHELVES[0]["solved" if done else "start"]
		if state[0] != spot:
			_place_shelf(0, spot)
	if _taken("vida_placa_estantes") and not inside:
		_stop_shelves()
		for shelf in Rules.SECOND:
			_place_shelf(shelf, Rules.SHELVES[shelf]["solved"])
	for id in plates:
		stands[id].plate = "" if _taken(id) else id.trim_prefix("vida_")
		stands[id].queue_redraw()
	# A porta das estantes fica atrás da primeira: enquanto não abre, o aviso é o de empurrar.
	if not _flag("vida_estantes_1"):
		game.get_meta("life_house_doors")["estantes"]["item"].active = false
	refresh()


## Volta ao começo o que ficou pela metade: Senu morreu ou saiu da Casa.
func restart() -> void:
	for puzzle in range(lights.size()):
		if not lights[puzzle]["solved"]:
			_place_light(puzzle, false)
	_stop_shelves()
	if not _flag("vida_estantes_1"):
		_place_shelf(0, Rules.SHELVES[0]["start"])
	# Com a placa na mão, o caminho que ainda se abria termina de se abrir.
	for shelf in Rules.SECOND:
		_place_shelf(shelf, Rules.SHELVES[shelf]["solved" if _taken("vida_placa_estantes") else "start"])
	refresh()
	restarted.emit()


func refresh() -> void:
	for light in lights:
		for item in light["items"]:
			item.active = not light["solved"]
	plates["vida_placa_luz"].active = not _taken("vida_placa_luz") and stands["vida_placa_luz"].bars <= 0.0
	plates["vida_placa_estantes"].active = not _taken("vida_placa_estantes")
	plates["vida_placa_nomes"].active = not _taken("vida_placa_nomes") and stands["vida_placa_nomes"].bars <= 0.0
	var home: bool = Rules.SECOND.all(func(shelf): return state[shelf] == Rules.SHELVES[shelf]["start"])
	lever_item.active = move.is_empty() and not home and not _taken("vida_placa_estantes")
	# Deitada e apagada enquanto não há o que devolver; ergue-se quando uma estante sai do lugar.
	lever.show_art("alavanca_a" if lever_item.active else "alavanca_b")
	lever.modulate = Color.WHITE if lever_item.active or not _queue.is_empty() else Color(.58, .56, .56)
	for shelf in range(shelves.size()):
		var ways := {-1: 0, 1: 0}
		if not _locked(shelf):
			var data: Dictionary = Rules.SHELVES[shelf]
			for way in ways:
				var end: bool = state[shelf] == data["rail"][0] if way < 0 else state[shelf] + data["size"] - 1 == data["rail"][1]
				ways[way] = 0 if end else (2 if Rules.slide(state, shelf, way) != state[shelf] else 1)
		shelves[shelf].show_ways(ways)


func use(item: Item) -> bool:
	match item.part:
		"espelho": return _touch_mirror(item.which, item.index)
		"estante": return _push(item.which)
		"alavanca": return _pull_lever()
		"placa": return _take(item.item_id)
	return false


func _take(id: String) -> bool:
	if not game.store.collect(id, 0):
		return false
	play_sound("placa", stands[id].position, -5.0)
	load("res://scripts/world/life_house.gd").sync_doors(game)
	game._save()
	game.hud.show_dialog(PLATES[id][0], PLATES[id][1])
	return true


# ---------------------------------------------------------------- luz

func _light_sides(puzzle: int) -> Array:
	var light: Dictionary = lights[puzzle]
	var out := []
	for index in range(light["sides"].size()):
		out.append("pano" if light["covered"][index] else ("giro" if light["turning"][index] > 0.0 else light["sides"][index]))
	return out


func _show_mirrors(puzzle: int) -> void:
	var light: Dictionary = lights[puzzle]
	for index in range(light["glass"].size()):
		light["glass"][index].show_art("pano" if light["covered"][index] else mirror_art(light["sides"][index], light["turning"][index]))
		light["items"][index].label = "Puxar o pano" if light["covered"][index] else "Girar o espelho"


## O desenho do espelho nesse lado, com `left` segundos de giro pela frente.
static func mirror_art(side: String, left: float) -> String:
	if left <= 0.0:
		return "espelho_" + side
	return "espelho_giro_1" if (left > TURN * .5) == (side == "a") else "espelho_giro_2"


func _touch_mirror(puzzle: int, index: int) -> bool:
	var light: Dictionary = lights[puzzle]
	if light["solved"] or light["turning"][index] > 0.0:
		return false
	if light["covered"][index]:
		# O cordão segura: o pano estica e volta. Só um golpe o corta, e à segunda vez Senu o diz.
		if light["tug"][index] <= 0.0:
			light["tug"][index] = TUG
			light["pulls"] += 1
			play_sound("pano", light["glass"][index].position, -3.0)
			if light["pulls"] >= 2:
				game.hud.toast(TUG_WORDS, Color("ead9b4"), 4.0)
		return true
	light["turning"][index] = TURN
	play_sound("espelho", light["glass"][index].position, -8.0)
	_show_mirrors(puzzle)
	_retrace(puzzle)
	return true


func _place_light(puzzle: int, done: bool) -> void:
	var data: Dictionary = Rules.LIGHTS[puzzle]
	var light: Dictionary = lights[puzzle]
	for index in range(data["mirrors"].size()):
		light["sides"][index] = data["solution"][index] if done else data["mirrors"][index][1]
		light["covered"][index] = data["mirrors"][index][2] and not done
		light["turning"][index] = 0.0
		light["tug"][index] = 0.0
		light["glass"][index].pull = 0.0
	light["pulls"] = 0
	light["solved"] = done
	light["answer"] = -1.0
	light["eye"].show_art("olho_aceso" if done else "olho_dorme")
	if puzzle == 1:
		stands["vida_placa_luz"].bars = 0.0 if done else 1.0
		stands["vida_placa_luz"].queue_redraw()
	_look = {}
	_show_cloths()
	_show_mirrors(puzzle)
	_retrace(puzzle)
	light["lit"] = float(light["path"].size())
	grow_rays(light)


func _show_cloths() -> void:
	floor_art.cloths = []
	for puzzle in range(lights.size()):
		var mirrors: Array = Rules.LIGHTS[puzzle]["mirrors"]
		for index in range(mirrors.size()):
			if mirrors[index][2] and not lights[puzzle]["covered"][index]:
				floor_art.cloths.append(mirrors[index][0])
	floor_art.queue_redraw()


## Refaz o caminho; o trecho que não mudou continua aceso e a luz corre dali em diante.
func _retrace(puzzle: int) -> void:
	var light: Dictionary = lights[puzzle]
	lay_light(light, Rules.trace(puzzle, _light_sides(puzzle)))
	light["eye"].show_art("olho_aceso" if light["solved"] else "olho_dorme")


func lay_light(light: Dictionary, found: Dictionary) -> void:
	var same := 0
	while same < mini(found["path"].size(), light["path"].size()) and found["path"][same] == light["path"][same]:
		same += 1
	light["path"] = found["path"]
	light["end"] = found["end"]
	light["lit"] = minf(light["lit"], same)
	while light["rays"].size() > same:
		for ray in light["rays"].pop_back():
			ray.queue_free()


func grow_rays(light: Dictionary) -> void:
	while light["rays"].size() < mini(int(light["lit"]), light["path"].size()):
		var step: Dictionary = light["path"][light["rays"].size()]
		var last: bool = light["rays"].size() == light["path"].size() - 1
		var made := [_ray(step["tile"], Vector2(step["from"]) * -.5, Vector2.ZERO)]
		if step["to"] != Vector2i.ZERO:
			made.append(_ray(step["tile"], Vector2.ZERO, Vector2(step["to"]) * .5))
			if step["to"] != step["from"]:
				made.append(_ray(step["tile"], Vector2.ZERO, Vector2.ZERO, 1))
		if last and light["end"] != "olho":
			made.append(_ray(step["tile"], Vector2(step["to"]) * .5, Vector2(step["to"]) * .5, 2))
		light["rays"].append(made)


## Um pedaço de luz entre dois pontos do tile, ordenado no meio dele.
func _ray(tile: Vector2i, a: Vector2, b: Vector2, spark := 0) -> Node2D:
	var ray := Pieces.Ray.new()
	var middle := (a + b) * .5
	ray.a = Kit.flat(a - middle)
	ray.b = Kit.flat(b - middle)
	ray.spark = spark
	ray.position = Kit.at_tile(Vector2(tile) + middle) + Vector2(0, 1 if spark > 0 else 0)
	_beam.add_child(ray)
	return ray


func _run_light(puzzle: int, delta: float) -> void:
	var light: Dictionary = lights[puzzle]
	for index in range(light["sides"].size()):
		if light["tug"][index] > 0.0:
			light["tug"][index] = maxf(0.0, light["tug"][index] - delta)
			light["glass"][index].pull = _tug_pull(light["tug"][index]) * (1.0 if hero.position.x > light["glass"][index].position.x else -1.0)
			light["glass"][index].queue_redraw()
		if light["turning"][index] > 0.0:
			light["turning"][index] = maxf(0.0, light["turning"][index] - delta)
			if light["turning"][index] == 0.0:
				light["sides"][index] = "b" if light["sides"][index] == "a" else "a"
				_retrace(puzzle)
			_show_mirrors(puzzle)
	if light["lit"] < light["path"].size():
		light["lit"] = minf(light["path"].size(), light["lit"] + LIGHT_SPEED * delta)
		grow_rays(light)
		if light["lit"] >= light["path"].size() and light["end"] == "olho" and not light["solved"]:
			_wake_eye(puzzle)
	if light["answer"] >= 0.0:
		light["answer"] -= delta
		if light["answer"] < 0.0 and puzzle == 0:
			house().sync_doors(game)
		elif light["answer"] < 0.0:
			Houses.sound(game, "door_open", stands["vida_placa_luz"].global_position)
	elif puzzle == 1 and light["solved"] and stands["vida_placa_luz"].bars > 0.0:
		stands["vida_placa_luz"].bars = maxf(0.0, stands["vida_placa_luz"].bars - delta / CAGE_TIME)
		stands["vida_placa_luz"].queue_redraw()
		refresh()


## Vai com a mão em dois quintos do tempo; solto, passa do lugar e assenta.
func _tug_pull(left: float) -> float:
	var part := 1.0 - left / TUG
	if part < .4:
		return TUG_REACH * sin(part / .4 * PI * .5)
	var back := (part - .4) / .6
	return TUG_REACH * cos(back * PI * 3.5) * (1.0 - back) * (1.0 - back)


## A luz chegou: o Olho abre, e meio segundo depois o que ele guarda se abre também.
func _wake_eye(puzzle: int) -> void:
	var light: Dictionary = lights[puzzle]
	light["solved"] = true
	light["answer"] = ANSWER
	light["eye"].show_art("olho_aceso")
	play_sound("olho", light["eye"].position, -4.0)
	var answer: Vector2 = stands["vida_placa_luz"].position
	game.store.data["flags"]["vida_luz_%d" % (puzzle + 1)] = true
	game._save()
	if puzzle == 0:
		answer = Kit.at_tile(Plan.door("luz")["front"])
	show_both(light["eye"].position, answer)
	refresh()


func house() -> GDScript:
	return load("res://scripts/world/life_house.gd")


## O que a arma faz de perto corta o cordão: golpe leve, forte e poder, de qualquer uma. Magia e
## o que voa não cortam. Senu avisa cada golpe (blow_swept); aqui se confere o mesmo alcance, arco
## e parede de um inimigo comum.
func _on_blow(origin: Vector2, reach: float, arc: float, direction: Vector2) -> void:
	if not inside:
		return
	for puzzle in range(lights.size()):
		var light: Dictionary = lights[puzzle]
		for index in range(light["covered"].size()):
			if light["covered"][index] and _blade_reaches(light["glass"][index], origin, reach, arc, direction):
				light["covered"][index] = false
				light["tug"][index] = 0.0
				light["glass"][index].pull = 0.0
				Houses.sound(game, "hit_light", light["glass"][index].global_position)
				_show_cloths()
				_show_mirrors(puzzle)
				_retrace(puzzle)


func _blade_reaches(piece: Node2D, origin: Vector2, reach: float, arc: float, direction: Vector2) -> bool:
	var offset: Vector2 = hero._metric(piece.global_position - origin)
	if offset.length() > reach + CLOTH_RADIUS or (arc < TAU and direction.dot(offset.normalized()) < cos(arc * .5)):
		return false
	var query := PhysicsRayQueryParameters2D.create(origin, piece.global_position, 1)
	query.exclude = [piece.get_node("Corpo").get_rid(), hero.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# ---------------------------------------------------------------- estantes

## Tile local, com fração.
func local_tile(spot: Vector2) -> Vector2:
	return Layout.unproject(spot) - Vector2(Plan.ORIGIN)


## [ao longo do trilho, de través a partir da linha da estante].
func _along(data: Dictionary, spot: Vector2) -> Vector2:
	return Vector2(spot.x, spot.y - data["line"]) if data["axis"] == "h" else Vector2(spot.y, spot.x - data["line"])


func _locked(shelf: int) -> bool:
	return _flag("vida_estantes_1") if shelf == 0 else _taken("vida_placa_estantes")


## Segue Senu pela face das estantes: diz de que lado ele empurra e mostra onde ela vai parar.
func _aim_shelves() -> void:
	var here := local_tile(hero.position)
	var faced := -1
	var best := -INF
	var shown := {}
	for shelf in range(shelves.size()):
		var item: Item = shelf_items[shelf]
		var data: Dictionary = Rules.SHELVES[shelf]
		var at := _along(data, here)
		# A que está ao alcance fica um pouco mais clara: com duas juntas, vê-se qual vai andar.
		shelves[shelf].modulate = Color(1.22, 1.18, 1.12) if item.active and item.highlighted else Color.WHITE
		var low: float = state[shelf] - .5
		var high: float = low + data["size"]
		item.active = move.is_empty() and _queue.is_empty() and not _locked(shelf) \
			and absf(at.y) > .5 and absf(at.y) < 1.45 and at.x > low - .25 and at.x < high + .25
		if not item.active:
			_away.erase(shelf)
			continue
		var half := at.x - (low + high) * .5
		if absf(half) > .12 or not _away.has(shelf):
			_away[shelf] = -1 if half > 0.0 else 1
		var face := Vector2(clampf(at.x, low + .1, high - .1), data["line"] + signf(at.y) * .62)
		item.position = Kit.at_tile(face if data["axis"] == "h" else Vector2(face.y, face.x))
		# Num canto entre duas, vale a que Senu olha.
		var look: float = hero.facing.normalized().dot((item.position - hero.position).normalized())
		if look > best:
			if faced >= 0: shelf_items[faced].active = false
			faced = shelf
			best = look
		else:
			item.active = false
			continue
		var to := Rules.push(state, shelf, _away[shelf])
		shown = {}
		if item.highlighted and _can_move(shelf, to):
			shown = {"axis": data["axis"], "line": data["line"], "size": data["size"], "from": state[shelf], "to": to}
	floor_art.point_to(shown)


func _push(shelf: int) -> bool:
	if not move.is_empty() or not _queue.is_empty() or _locked(shelf):
		return false
	var to := Rules.push(state, shelf, _away.get(shelf, 1))
	return _start(shelf, to)


## A seta e o empurrão perguntam a mesma coisa: o que a seta mostra, o E faz.
func _can_move(shelf: int, to: int) -> bool:
	return to != state[shelf] and in_way(Rules.SHELVES[shelf], state[shelf], to).is_empty() and not _would_trap(shelf, to)


func _start(shelf: int, to: int) -> bool:
	if not _can_move(shelf, to):
		_rattle = {"shelf": shelf, "time": .3}
		play_sound("batente", shelves[shelf].position, -13.0, 1.25)
		return false
	move = {"shelf": shelf, "from": state[shelf], "to": to, "at": float(state[shelf]), "speed": 0.0, "wait": 0.0}
	_drag.play()
	refresh()
	return true


## Quem não pode ser esmagado: [tile local, folga de través, folga à frente].
func people() -> Array:
	var out := [[local_tile(hero.position), .62, ROOM_HERO]]
	var sheut: Node = Sheut.of(game)
	if sheut != null:
		if is_instance_valid(sheut.shadow):
			out.append([local_tile(sheut.shadow.position), .62, ROOM_HERO])
		if sheut.state == Sheut.State.PROMISE:
			out.append([local_tile(sheut.start), .62, ROOM_HERO])
	var ibis: Node2D = game.actors.get_node_or_null("IbisDaCasa")
	if ibis != null:
		out.append([local_tile(ibis.position), .78, ROOM_OTHER])
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("dead") != true and Plan.has_point(Layout.unproject(enemy.position)):
			out.append([local_tile(enemy.position), .78, ROOM_OTHER])
	return out


## Quem está entre a frente da estante e `to`. `data` é a estante em Rules.SHELVES ou na folha do
## Registro (lá todas têm um tile).
func in_way(data: Dictionary, at: float, to: float) -> Array:
	var way := signf(to - at)
	var size: int = data.get("size", 1)
	var lead := at + (size - .5 if way > 0.0 else -.5)
	var goal := to + (size - .5 if way > 0.0 else -.5)
	return people().filter(func(one):
		var spot := _along(data, one[0])
		return absf(spot.y) < one[1] and (spot.x - lead) * way > -.3 and (spot.x - goal) * way < one[2])


## Com a estante parada ali, Senu ficaria do lado de onde não se volta.
## Com a placa pega elas só andam para abrir o caminho, e no fim nada fica fechado.
func _would_trap(shelf: int, to: int) -> bool:
	if shelf == 0 or _locked(shelf):
		return false
	var after := Rules.moved(state, shelf, to)
	var tile := Vector2i(local_tile(hero.position).round())
	return Rules.floor_tiles(after).has(tile) and not Rules.safe_tiles(after).has(tile)


func _slide_shelf(delta: float) -> void:
	var shelf: int = move["shelf"]
	var step := signf(move["to"] - move["at"])
	var ahead: float = clampf(move["at"] + step * maxf(.12, move["speed"] * delta * 2.0), minf(move["at"], move["to"]), maxf(move["at"], move["to"]))
	if not in_way(Rules.SHELVES[shelf], move["at"], ahead).is_empty():
		move["speed"] = 0.0
		move["wait"] += delta
		_drag.stream_paused = true
		if move["wait"] >= PATIENCE:
			_turn_back(shelf)
		return
	if _would_trap(shelf, move["to"]) and not _would_trap(shelf, move["from"]) and in_way(Rules.SHELVES[shelf], move["at"], move["from"]).is_empty():
		_turn_back(shelf)
		return
	move["wait"] = 0.0
	_drag.stream_paused = false
	move["speed"] = minf(SLIDE_SPEED, move["speed"] + SLIDE_PUSH * delta)
	move["at"] = move_toward(move["at"], move["to"], move["speed"] * delta)
	shelves[shelf].settle(move["at"], Rules.SHELVES[shelf]["line"])
	_drag.position = shelves[shelf].position
	if move["at"] == float(move["to"]):
		_stop_at(shelf, move["to"])


## Quem parou na frente não sai: a estante volta para onde estava, e a alavanca desiste do resto.
func _turn_back(shelf: int) -> void:
	_queue.clear()
	var from: int = move["from"]
	move["from"] = move["to"]
	move["to"] = from
	move["wait"] = 0.0
	move["speed"] = 0.0
	if move["at"] == float(from):
		_stop_at(shelf, from)


func _stop_at(shelf: int, at: int) -> void:
	var travelled: bool = at != state[shelf]
	state[shelf] = at
	move = {}
	_drag.stop()
	_drag.stream_paused = false
	shelves[shelf].settle(at, Rules.SHELVES[shelf]["line"])
	play_sound("batente", shelves[shelf].position, -4.0 if travelled else -12.0)
	_rattle = {"shelf": shelf, "time": .16}
	_free_shade()
	if shelf == 0 and at == Rules.SHELVES[0]["solved"] and not _flag("vida_estantes_1"):
		game.store.data["flags"]["vida_estantes_1"] = true
		game._save()
		house().sync_doors(game)
	refresh()


func _stop_shelves() -> void:
	move = {}
	_queue.clear()
	_drag.stop()
	_drag.stream_paused = false


func _place_shelf(shelf: int, at: int) -> void:
	state[shelf] = at
	shelves[shelf].settle(at, Rules.SHELVES[shelf]["line"])
	shelves[shelf].rattle(0.0)
	_free_shade()


## A alavanca devolve as três do segundo enigma, uma por vez, com os mesmos cuidados do empurrão.
func _pull_lever() -> bool:
	if not lever_item.active or not move.is_empty() or not _queue.is_empty():
		return false
	_queue = Rules.way_to(state, Rules.start_state())
	play_sound("batente", lever.position, -8.0, 1.5)
	_next_in_queue()
	refresh()
	return true


func _next_in_queue() -> void:
	if _queue.is_empty() or not move.is_empty():
		return
	var next: Array = _queue.pop_front()
	if not _start(next[0], next[1]):
		_queue.clear()
	refresh()


## A sombra da morte ficou debaixo de uma estante?
func _free_shade() -> void:
	var covered := {}
	for shelf in range(state.size()):
		for cell in Rules.cells(shelf, state[shelf]):
			covered[cell] = true
	free_shade(covered, Rules.floor_tiles(state).keys())


## Se a sombra da morte está num dos tiles de `covered`, ela passa para o mais próximo de `ground`
## que esteja livre: só a figura muda de lugar, o registro não. Tudo em tiles locais.
func free_shade(covered: Dictionary, ground: Array) -> void:
	var shade: Node2D = DeathShade.node(game)
	if shade == null or not Plan.has_point(Layout.unproject(shade.position)):
		return
	var tile := Vector2i(local_tile(shade.position).round())
	if not covered.has(tile):
		return
	var free := ground.filter(func(spot): return not covered.has(spot))
	if free.is_empty():
		return
	shade.position = Kit.at_tile(Vector2(free.reduce(func(best, spot): return spot if spot.distance_squared_to(tile) < best.distance_squared_to(tile) else best)))


# ---------------------------------------------------------------- tela e som

func play_sound(id: String, at: Vector2, volume: float, pitch := 1.0) -> void:
	if not inside:
		return
	var voice := AudioStreamPlayer2D.new()
	voice.stream = SOUNDS[id]
	voice.bus = "SFX"
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.max_distance = 900.0
	voice.position = at
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.play()


## Olho e porta precisam caber na mesma tela; se um ficou de fora, a câmera se desloca até os dois
## e volta. Senu continua livre para andar.
func show_both(eye: Vector2, answer: Vector2) -> void:
	var center := hero.position + Vector2(0, -20)
	for spot in [eye, answer]:
		var offset: Vector2 = spot - center
		if absf(offset.x) > 250.0 or offset.y < -115.0 or offset.y > 130.0:
			_look = {"middle": (eye + answer) * .5 + Vector2(0, -10), "time": 0.0}
			return


func _run_look(delta: float) -> void:
	var goal := Vector2.ZERO
	if not _look.is_empty():
		_look["time"] += delta
		if _look["time"] > 1.7:
			_look = {}
		else:
			goal = _look["middle"] - hero.position - Vector2(0, -20)
	var next := _pan.lerp(goal, 1.0 - exp(-7.0 * delta))
	if goal == Vector2.ZERO and next.length() < .6:
		next = Vector2.ZERO
	var camera := hero.get_node("IsometricCamera") as Camera2D
	camera.offset += next.round() - _pan.round()
	_pan = next


func _physics_process(delta: float) -> void:
	if not is_instance_valid(hero):
		hero = game.player
		if hero == null:
			return
		hero.died.connect(func(): _restart = true)
		hero.blow_swept.connect(_on_blow)
	var now := Plan.has_point(Layout.unproject(hero.position))
	if _restart and not game.respawning and not hero.dead:
		_restart = false
		restart()
	elif inside and not now:
		restart()
	inside = now
	_beam.visible = now
	if _pan != Vector2.ZERO or not _look.is_empty():
		_run_look(delta)
	if not now:
		_look = {}
		return
	for puzzle in range(lights.size()):
		_run_light(puzzle, delta)
	if not move.is_empty():
		_slide_shelf(delta)
	elif not _queue.is_empty():
		_next_in_queue()
	elif _taken("vida_placa_estantes"):
		_open_way(delta)
	_aim_shelves()
	if not _rattle.is_empty():
		_rattle["time"] -= delta
		shelves[_rattle["shelf"]].rattle(roundf(sin(_rattle["time"] * 70.0) * 1.4) if _rattle["time"] > 0.0 else 0.0)
		if _rattle["time"] <= 0.0:
			_rattle = {}


## Pegou a placa com uma estante fora do lugar: elas abrem o caminho sozinhas. Com alguém na
## frente esperam caladas, e andam assim que ele sai.
func _open_way(delta: float) -> void:
	var goal := Rules.solved_state()
	if goal.slice(1) == state.slice(1):
		return
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = OPEN_WAIT
	var way := Rules.way_to(state, goal)
	if not way.is_empty() and _can_move(way[0][0], way[0][1]):
		_start(way[0][0], way[0][1])
