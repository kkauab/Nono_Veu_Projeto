extends Node2D

## Ala dos Nomes, estelas, Sala do Registro e Nicho da Casa da Vida (docs/CASA_DA_VIDA.md, seção 3).
## As regras puras estão em life_house_puzzle_rules.gd e a arte em life_house_pieces.gd; a luz, os
## sons e a volta ao começo são os de life_house_puzzles.gd. O que fica resolvido vai para `flags`
## (vida_nomes, vida_khaemu, vida_estela_1 a 5) e `collected` (vida_placa_nomes, vida_registro,
## vida_nicho_diario, vida_nicho_obolos). Uma plaquinha na mão ou uma peça fora do lugar não é salva.

const Plan = preload("res://scripts/world/life_house_layout.gd")
const Rules = preload("res://scripts/world/life_house_puzzle_rules.gd")
const Pieces = preload("res://scripts/world/life_house_pieces.gd")
const Puzzles = preload("res://scripts/world/life_house_puzzles.gd")
const Kit = Pieces.Kit
const Layout = preload("res://scripts/world/port_layout.gd")
const Houses = preload("res://scripts/world/houses.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const REED := preload("res://assets/audio/ambient/vida_calamo.wav")

const CALLED := {"neferu": "Neferu", "senbi": "Senbi", "iahmes": "Iahmes", "taheret": "Taheret", "khaemu": "Khaemu"}
const THINGS := [
	"Uma pá de madeira, gasta onde duas mãos a apertavam. A corda ainda cheira a rio.",
	"Um martelo de cabo curto e lascas de cobre. Alguém as juntou para fundir de novo.",
	"Uma fôrma de barro, escura de tanto fogo. No fundo, grãos que ninguém moeu.",
]
const WRONG_NAME := "A placa não reconhece este morto. Alguém parou de escrever."
const EMPTY_SOCKET := "Um encaixe vazio, da largura de uma plaquinha. Falta o nome deste morto."
const WRONG_LIGHT := "%s ouve, mas não é o nome que falta. Nada se perde, tente outro caminho."
const RIGHT_LIGHT := "Khaemu, escriba das marés. A tinta volta a correr."
const SCROLL_SHUT := ["O registro", "Um rolo grande, fechado. A tinta do selo secou no meio de um nome."]
## O título é o da Anotação IX: não diz qual dos dois registros é o verdadeiro, que é a dúvida de Senu.
const SCROLL_OPEN := ["O outro registro", "O nome de Senu está inteiro, em tinta antiga. Ao lado, uma marca de correção, sem assinatura."]
const PAGE := ["Página do diário de Iri", "“O escriba me mostrou a sala de baixo. Disse que um nome guardado por uma só pessoa já está meio perdido. Perguntei como se guarda melhor. Ele riu e me deu água para a tinta.”"]
const PAPER := Color("ead9b4")
const GOLD := Color("e2c693")

## Quem alcança o E, como em port_demo.gd.
const REACH := 43.0
## Quanto o olhar de Senu pesa na escolha entre peças vizinhas, em pixels.
const LOOK := 18.0
## Passo entre as plaquinhas na mesa, em tiles.
const STEP := .40
## Altura da plaquinha com Senu.
const IN_HAND := 46.0
const PAGE_HEIGHT := 17.0
const SLIDE := 2.6
## O cálamo que risca e para no meio, quando o nome está errado.
const REED_CUT := .55
## O que está na frente do destino de uma estante.
const GHOST := .38
## A oferenda das Catacumbas, que também pede um poder de alma, vale o mesmo.
const NICHE_COINS := 40
const NICHE_CHEST := Vector2(23, 21.6)
const NICHE_PAGE := Vector2(21, 17.1)
## A estela da pista, no fundo do Registro (Plan.PROPS), e onde se lê.
const CLUE := Vector2(26.4, 0)
## Quem disputa o E com uma estela do pátio perde: um morador pode parar em cima do lugar de leitura.
const STELA_FIRST := 43.0

var game: Node
var puzzles: Node2D
var hero: Node2D
## Índice em Rules.NAMES da plaquinha com Senu, ou -1.
var held := -1
## Por sarcófago, se o nome certo já está no encaixe.
var fitted := [false, false, false]
var named := false
var plaques: Array = []
var plaque_items: Array = []
var sockets: Array = []
var table_item: Puzzles.Item
## A folha do Registro: os seis valores de Rules.REGISTRY["start"].
var state: Array = []
var turning := [0.0, 0.0, 0.0]
## Estante → {to, at} enquanto desliza.
var slides := {}
var light := {"path": [], "lit": 0.0, "rays": [], "end": "", "name": ""}
var glass: Array = []
var glass_items: Array = []
var shelves: Array = []
var shelf_items: Array = []
var marks := {}
var solved := false
## O nome que a luz acende agora e o último de que se falou.
var lit_name := ""
var spoken := ""
var panel_item: Puzzles.Item
var scroll: Node2D
var scroll_item: Puzzles.Item
var page: Node2D
var page_item: Puzzles.Item
var chest: Node2D
var chest_item: Puzzles.Item
var _touched := false
## O painel foi tocado e ainda há peça a voltar ao começo.
var _homing := false
var _sheet: Node2D
var _clue: Clue
var _greeted := false
var _answer := -1.0
## As peças que respondem ao E agora; entre vizinhas, só uma fica ativa.
var _open: Array = []
var _reed: AudioStreamPlayer2D
var _reed_left := 0.0
var _clock := 0.0
var _wait := 0.0
## Onde está o convite da tecla E: {part, at, frame}.
var _prompt := {}


## A estela da pista: duas lâmpadas a ladeiam, uma marca maior mostra onde se lê e, depois do
## primeiro nome errado, a pedra clareia devagar até alguém a ler. Branco: dourado é aviso de golpe.
class Clue extends Node2D:
	const BREATH := 2.6
	const GREET := 2.2
	var stone: Node2D
	var spot: Node2D
	## Senu ainda não a leu desde que o mundo abriu.
	var unread := true
	## Um nome errado já respondeu: a pedra chama.
	var calling := false
	var greet := 0.0
	var glow := 0.0
	var _pool := Node2D.new()
	var _clock := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pool.z_index = -14
		_pool.draw.connect(func():
			for layer in [[1.15, .10], [.80, .12], [.45, .14]]:
				_pool.draw_colored_polygon(Kit.box(Vector2(1.0, .7) * layer[0]), Color(Pieces.SUN, layer[1] * glow)))
		add_child(_pool)

	func run(delta: float) -> void:
		_clock = fmod(_clock + delta, BREATH) if calling else 0.0
		greet = maxf(0.0, greet - delta)
		var goal := maxf(.65 - .35 * cos(_clock / BREATH * TAU) if calling else 0.0, sin(greet / GREET * PI))
		var next := move_toward(glow, goal, delta * 1.6)
		if next != glow:
			glow = next
			_pool.queue_redraw()
			if is_instance_valid(stone):
				stone.self_modulate = Color(1 + .42 * glow, 1 + .41 * glow, 1 + .38 * glow)
		if unread:
			queue_redraw()

	func _draw() -> void:
		if not unread or not is_instance_valid(spot):
			return
		var at := Vector2(0, -22 + roundf(sin(spot.time * 1.8)))
		for layer in [[5.0, Color(Pieces.SHADE, .8)], [4.0, Color("dcc28c")], [2.0, Color(Pieces.SUN)]]:
			var wide: float = layer[0]
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -wide), at + Vector2(wide, 0), at + Vector2(0, wide), at + Vector2(-wide, 0)]), layer[1])


static func build(world: Node) -> void:
	var node: Node2D = load("res://scripts/world/life_house_names.gd").new()
	node.game = world
	node.puzzles = Puzzles.of(world)
	node.name = "LifeHouseNames"
	world.set_meta("life_house_names", node)
	world.world_stage.add_child(node)


static func of(world: Node) -> Node:
	return world.get_meta("life_house_names") if world.has_meta("life_house_names") else null


func _ready() -> void:
	puzzles.restarted.connect(restart)
	for index in range(Plan.STELAE.size()):
		var stela: Array = Plan.STELAE[index]
		var item := _item("estela", "Ler a estela", stela[1] - Vector2(Plan.ORIGIN), index)
		item.item_id = stela[0]
		item.priority = STELA_FIRST
	_build_names()
	_build_registry()
	_build_niche()
	_reed = AudioStreamPlayer2D.new()
	_reed.stream = REED
	_reed.bus = "SFX"
	_reed.volume_db = -5.0
	_reed.max_distance = 900.0
	add_child(_reed)


func _piece(picture: String, tile: Vector2, half := Vector2.ZERO) -> Node2D:
	var piece := Pieces.Piece.new()
	piece.picture = picture
	piece.half = half
	piece.solid = half != Vector2.ZERO
	piece.position = Kit.at_tile(tile)
	game.actors.add_child(piece)
	return piece


func _item(part: String, label: String, tile: Vector2, which := 0) -> Puzzles.Item:
	var item := Puzzles.Item.new()
	item.part = part
	item.which = which
	item.owner_node = self
	item.item_id = "vida_%s_%d" % [part, which]
	item.label = label
	item.position = Kit.at_tile(tile)
	game.actors.add_child(item)
	return item


func _build_names() -> void:
	_piece("mesa_nomes", Rules.TABLE, Vector2(1.0, .36))
	for index in range(Rules.NAMES.size()):
		plaques.append(_piece("nome_" + Rules.NAMES[index], _seat(index)))
		plaque_items.append(_item("nome", "Pegar a plaquinha de " + CALLED[Rules.NAMES[index]], _seat(index), index))
		plaque_items[-1].halo = false
	table_item = _item("mesa", "Devolver a plaquinha", Rules.TABLE)
	table_item.halo = false
	var floor_art := Pieces.Floor.new()
	floor_art.name = "ChaoDosNomes"
	add_child(floor_art)
	for index in range(Rules.COFFINS.size()):
		var coffin: Dictionary = Rules.COFFINS[index]
		_piece("encaixe_nome", coffin["socket"], Vector2(.2, .2))
		floor_art.marks.append([coffin["things"], coffin["at"]])
		sockets.append(_item("encaixe", "Examinar o encaixe", coffin["socket"], index))
		_item("pertences", "Olhar os pertences", coffin["at"], index)
	_place_names(false)


func _build_registry() -> void:
	state = Rules.REGISTRY["start"].duplicate()
	_sheet = Pieces.Floor.new()
	_sheet.name = "ChaoDoRegistro"
	add_child(_sheet)
	_sheet.marks.append(["fresta_leste", Vector2(Rules.REGISTRY["slit"])])
	for index in range(3):
		var tile := Vector2(Rules.REGISTRY["mirrors"][index])
		glass.append(_piece("espelho_a", tile, Vector2(.24, .24)))
		glass_items.append(_item("espelho", "Girar o espelho", tile, index))
	for index in range(3):
		var data: Dictionary = Rules.REGISTRY["shelves"][index]
		for end in range(2):
			_sheet.marks.append(["trilho_%s_%s" % [data["axis"], ["ini", "fim"][end]], Vector2(Rules.registry_cell(index, data["rail"][end]))])
		var shelf := Pieces.Shelf.new()
		shelf.name = "EstanteDoRegistro_%d" % index
		shelf.axis = data["axis"]
		shelf.size = 1
		shelf.picture = "estante_1"
		game.actors.add_child(shelf)
		shelves.append(shelf)
		shelf_items.append(_item("estante", "Empurrar a estante", Vector2(Rules.registry_cell(index, state[3 + index])), index))
		shelf_items[-1].halo = false
	for who in Rules.REGISTRY["marks"]:
		marks[who] = _piece("marco_" + who, Vector2(Rules.REGISTRY["marks"][who]), Vector2(.30, .30))
	_piece("painel_volta", Vector2(Rules.PANEL), Vector2(.34, .34))
	panel_item = _item("painel", "Devolver a sala ao começo", Vector2(Rules.PANEL))
	scroll = _piece("registro_fechado", Rules.SCROLL, Vector2(.44, .44))
	scroll_item = _item("rolo", "Examinar o registro", Rules.SCROLL)
	scroll_item.item_id = "vida_registro"
	_clue = Clue.new()
	_clue.name = "PistaDoRegistro"
	for item in get_tree().get_nodes_in_group("interactables"):
		if item.item_id == "vida_ler_registro":
			_clue.spot = item
	for prop in game.actors.get_children():
		if prop.has_meta("life_house") and prop.get_meta("life_house") == CLUE:
			_clue.stone = prop
	_clue.position = _clue.spot.position + Vector2(0, 1)
	game.actors.add_child(_clue)
	_place_registry(false)


func _build_niche() -> void:
	page = _piece("pagina_iri", NICHE_PAGE)
	page.position += Vector2(0, 3)
	page.raise(PAGE_HEIGHT)
	page_item = _item("pagina", "Ler a folha dobrada", NICHE_PAGE + Vector2(0, .6))
	page_item.item_id = "vida_nicho_diario"
	chest = _piece("cofre_nicho", NICHE_CHEST, Vector2(.28, .28))
	chest_item = _item("cofre", "Abrir a caixinha", NICHE_CHEST)
	chest_item.item_id = "vida_nicho_obolos"


# ---------------------------------------------------------------- estado

func _flag(id: String) -> bool:
	return bool(game.store.data["flags"].get(id, false))


func _taken(id: String) -> bool:
	return id in game.store.data["collected"]


## Chamado por LifeHouse.sync_doors: o que o save dá por resolvido aparece resolvido.
func sync() -> void:
	var done := _flag("vida_nomes") or _taken("vida_placa_nomes")
	if done != named:
		_place_names(done)
	done = _flag("vida_khaemu") or _taken("vida_registro")
	if done != solved:
		_place_registry(done)
	page.visible = Plan.door_open("nicho", game.store.data) and not _taken("vida_nicho_diario")
	chest.show_art("cofre_nicho_aberto" if _taken("vida_nicho_obolos") else "cofre_nicho")
	_free_shade()
	_refresh()


## Senu morreu ou saiu da Casa: volta ao começo o que ficou pela metade, e o que já se resolveu
## termina de se abrir.
func restart() -> void:
	_place_names(named)
	_place_registry(solved)
	_free_shade()
	_refresh()


## Que peças respondem ao E, e com que convite.
func _refresh() -> void:
	_open = [scroll_item]
	table_item.active = false
	for items in [plaque_items, sockets, glass_items, shelf_items, [panel_item, page_item, chest_item]]:
		for item in items:
			item.active = false
	if not named:
		if held < 0:
			_open.append_array(plaque_items.filter(func(item): return _on_table(item.which)))
		else:
			_open.append(table_item)
		for index in range(sockets.size()):
			if not fitted[index]:
				sockets[index].label = "Examinar o encaixe" if held < 0 else "Encaixar a plaquinha de " + CALLED[Rules.NAMES[held]]
				_open.append(sockets[index])
	if not solved:
		_open.append_array(glass_items + shelf_items)
		if not _homing and (state != Rules.REGISTRY["start"] or not _still()):
			_open.append(panel_item)
	scroll_item.label = "Ler o registro" if solved else "Examinar o registro"
	if Plan.door_open("nicho", game.store.data):
		if not _taken("vida_nicho_diario"): _open.append(page_item)
		if not _taken("vida_nicho_obolos"): _open.append(chest_item)
	_aim()


## Entre as peças ao alcance só responde uma: a mais próxima, com peso para a que Senu olha. Na
## mesa vale sempre a plaquinha mais próxima do corpo dele, olhe para onde olhar.
func _aim() -> void:
	var best: Node2D = null
	var least := INF
	var here: Vector2 = hero.position if is_instance_valid(hero) else Vector2.INF
	var ahead := -1
	if here != Vector2.INF and held < 0:
		for index in range(plaques.size()):
			var aside := absf(puzzles.local_tile(here).x - _seat(index).x)
			if _on_table(index) and aside < least:
				least = aside
				ahead = index
		least = INF
	for item in _open:
		if item.part == "nome" and item.which != ahead:
			item.active = false
			continue
		var gap: Vector2 = item.position - here
		var far := gap.length()
		item.active = far >= REACH
		if far < REACH:
			far -= LOOK * hero.facing.normalized().dot(gap.normalized())
			if far < least:
				least = far
				best = item
	if best != null:
		best.active = true


func use(item: Puzzles.Item) -> bool:
	if _homing and item.part in ["espelho", "estante"]:
		_homing = false
		_refresh()
	match item.part:
		"estela": return _read_stela(item.which)
		"nome": return _pick(item.which)
		"mesa": return _give_back()
		"encaixe": return _fit(item.which)
		"pertences":
			game.hud.show_dialog("Pertences", THINGS[item.which])
			return true
		"espelho": return _turn(item.which)
		"estante": return _push(item.which)
		"painel": return _start_over()
		"rolo": return _read_scroll()
		"pagina": return _read_page()
		"cofre": return _open_chest()
	return false


# ---------------------------------------------------------------- estelas

func _read_stela(index: int) -> bool:
	var stela: Array = Plan.STELAE[index]
	if not _flag(stela[0]):
		game.store.data["flags"][stela[0]] = true
		# A folha das estelas ganhou uma linha: volta a aparecer como nova no caderno.
		game.store.data["flags"].erase("nota_estelas")
		game._save()
	game.hud.show_dialog(stela[2], stela[3])
	return true


# ---------------------------------------------------------------- nomes

## O lugar da plaquinha na mesa, em tiles.
func _seat(index: int) -> Vector2:
	return Rules.TABLE + Vector2((index - 2) * STEP, 0)


func _in_socket(index: int) -> int:
	for coffin in range(fitted.size()):
		if fitted[coffin] and Rules.COFFINS[coffin]["name"] == Rules.NAMES[index]:
			return coffin
	return -1


func _on_table(index: int) -> bool:
	return index != held and _in_socket(index) < 0


func _place_names(done: bool) -> void:
	held = -1
	named = done
	fitted = [done, done, done]
	puzzles.stands["vida_placa_nomes"].bars = 0.0 if done else 1.0
	puzzles.stands["vida_placa_nomes"].queue_redraw()
	puzzles.refresh()
	_show_plaques()


func _show_plaques() -> void:
	for index in range(plaques.size()):
		var coffin := _in_socket(index)
		if index == held:
			_carry()
		elif coffin >= 0:
			_rest(index, Rules.COFFINS[coffin]["socket"], Kit.art("encaixe_nome")["seats"][0])
		else:
			_rest(index, Rules.TABLE, Kit.art("mesa_nomes")["seats"][index])


## Pousa a plaquinha no lugar `seat` (em pixels) da peça que está em `tile`. Ela se ordena um
## pixel à frente da peça de baixo (menos que isso o jogo arredonda).
func _rest(index: int, tile: Vector2, seat: Vector2, up := 0.0) -> void:
	plaques[index].position = (Kit.at_tile(tile) + Vector2(seat.x, 0)).round() + Vector2(0, 1)
	plaques[index].raise(up + 1.0 - seat.y)


## Vai com Senu, por cima da cabeça, sempre à frente dele.
func _carry() -> void:
	plaques[held].position = hero.position.round() + Vector2(0, 1)
	plaques[held].raise(IN_HAND + roundf(sin(_clock * 2.4)))


func _pick(index: int) -> bool:
	if named or held >= 0 or not _on_table(index):
		return false
	held = index
	puzzles.play_sound("placa", hero.position, -12.0, 1.35)
	_show_plaques()
	_refresh()
	return true


func _give_back() -> bool:
	if held < 0:
		return false
	held = -1
	puzzles.play_sound("batente", hero.position, -14.0, 1.6)
	_show_plaques()
	_refresh()
	return true


func _fit(coffin: int) -> bool:
	if named or fitted[coffin]:
		return false
	if held < 0:
		game.hud.toast(EMPTY_SOCKET, PAPER, 4.0)
		return true
	var which: String = Rules.NAMES[held]
	held = -1
	if Rules.COFFINS[coffin]["name"] != which:
		on_wrong_name(which, coffin)
		_show_plaques()
		_refresh()
		return true
	fitted[coffin] = true
	puzzles.play_sound("placa", sockets[coffin].position, -5.0)
	_glow(sockets[coffin].position)
	_show_plaques()
	if fitted.all(func(one): return one):
		named = true
		game.store.data["flags"]["vida_nomes"] = true
		game._save()
		var stand: Vector2 = puzzles.stands["vida_placa_nomes"].position
		puzzles.play_sound("olho", stand, -5.0)
		puzzles.show_both(sockets[coffin].position, stand)
	_refresh()
	return true


## O nome não é deste morto: um cálamo risca, para no meio, e o Escriba se levanta junto à mesa.
func on_wrong_name(_which: String, coffin: int) -> void:
	puzzles.play_sound("batente", sockets[coffin].position, -8.0, .8)
	_reed.position = Kit.at_tile(Rules.TABLE)
	_reed.play()
	_reed_left = REED_CUT
	game.hud.toast(WRONG_NAME, PAPER, 4.5)
	load("res://scripts/world/life_house.gd").wake_scribe(game, Plan.at(Rules.TABLE))


## Uma claridade branca que sobe do encaixe e se apaga.
func _glow(at: Vector2) -> void:
	var glow := Node2D.new()
	glow.position = at + Vector2(0, 2)
	glow.draw.connect(func():
		for layer in [[34.0, .10], [22.0, .18], [11.0, .30]]:
			var wide: float = layer[0]
			glow.draw_colored_polygon(PackedVector2Array([Vector2(-wide, 0), Vector2(0, -wide * .5), Vector2(wide, 0), Vector2(0, wide * .5)]), Color(Pieces.SUN, layer[1]))
			glow.draw_colored_polygon(PackedVector2Array([Vector2(-wide * .4, 0), Vector2(wide * .4, 0), Vector2(wide * .2, -46), Vector2(-wide * .2, -46)]), Color(Pieces.SUN, layer[1] * .7)))
	game.actors.add_child(glow)
	var tween := glow.create_tween()
	tween.tween_property(glow, "modulate:a", 0.0, 1.3).set_ease(Tween.EASE_IN)
	tween.tween_callback(glow.queue_free)


# ---------------------------------------------------------------- registro

func _place_registry(done: bool) -> void:
	solved = done
	state = Rules.REGISTRY["solution" if done else "start"].duplicate()
	turning = [0.0, 0.0, 0.0]
	slides.clear()
	for shelf in range(3):
		_settle(shelf, state[3 + shelf])
	_touched = false
	_homing = false
	spoken = ""
	_answer = -1.0
	_clue.calling = false
	scroll.show_art("registro_aberto" if done else "registro_fechado")
	_show_mirrors()
	_retrace()
	light["lit"] = float(light["path"].size())
	puzzles.grow_rays(light)
	_show_marks(light["name"])


func _show_mirrors() -> void:
	for index in range(3):
		glass[index].show_art(Puzzles.mirror_art(state[index], turning[index]))


func _show_marks(which: String) -> void:
	lit_name = which
	for id in marks:
		marks[id].show_art("marco_" + id + ("_aceso" if id == which else ""))


func _settle(shelf: int, at: float) -> void:
	shelves[shelf].settle(at, Rules.REGISTRY["shelves"][shelf]["line"])
	shelf_items[shelf].position = shelves[shelf].position


func _retrace() -> void:
	var seen := state.duplicate()
	for index in range(3):
		if turning[index] > 0.0:
			seen[index] = "giro"
	var sliding := slides.keys().map(func(shelf): return Rules.registry_cell(shelf, slides[shelf]["to"]))
	var found := Rules.registry_trace(seen, sliding)
	puzzles.lay_light(light, found)
	light["name"] = found["name"]
	if light["lit"] < light["path"].size():
		_show_marks("")


## Nada gira nem desliza na sala.
func _still() -> bool:
	return slides.is_empty() and turning == [0.0, 0.0, 0.0]


func _turn(index: int) -> bool:
	if solved or turning[index] > 0.0:
		return false
	turning[index] = Puzzles.TURN
	_touched = true
	puzzles.play_sound("espelho", glass[index].position, -8.0)
	_show_mirrors()
	_retrace()
	return true


func _push(shelf: int) -> bool:
	if solved or slides.has(shelf):
		return false
	var from: int = state[3 + shelf]
	var to := Rules.registry_other(shelf, from)
	if _in_way(shelf, from, to):
		puzzles.play_sound("batente", shelves[shelf].position, -13.0, 1.25)
		return false
	_touched = true
	slides[shelf] = {"to": to, "at": float(from)}
	puzzles.play_sound("estante", shelves[shelf].position, -9.0)
	_retrace()
	_refresh()
	return true


## Alguém está no chão que a estante vai tomar.
func _in_way(shelf: int, at: float, to: float) -> bool:
	return not puzzles.in_way(Rules.REGISTRY["shelves"][shelf], at, to).is_empty()


func _slide(shelf: int, delta: float) -> void:
	var slide: Dictionary = slides[shelf]
	if _in_way(shelf, slide["at"], slide["to"]):
		# Alguém entrou na frente: ela volta, se houver por onde; senão, espera.
		var back := Rules.registry_other(shelf, slide["to"])
		if not _in_way(shelf, slide["at"], back):
			slide["to"] = back
			_retrace()
		return
	slide["at"] = move_toward(slide["at"], slide["to"], SLIDE * delta)
	_settle(shelf, slide["at"])
	if slide["at"] == float(slide["to"]):
		state[3 + shelf] = slide["to"]
		slides.erase(shelf)
		puzzles.play_sound("batente", shelves[shelf].position, -4.0)
		_free_shade()
		_retrace()
		_refresh()


## O painel: espelhos e estantes voltam juntos ao começo. O que está a meio caminho termina antes, e
## uma estante com alguém no trilho espera; se Senu toca noutra peça, o pedido se desfaz.
func _start_over() -> bool:
	if solved or _homing or (state == Rules.REGISTRY["start"] and _still()):
		return false
	puzzles.play_sound("batente", Kit.at_tile(Vector2(Rules.PANEL)), -8.0, 1.5)
	_homing = true
	_go_home()
	_refresh()
	return true


func _go_home() -> void:
	var start: Array = Rules.REGISTRY["start"]
	for index in range(3):
		if state[index] != start[index] and turning[index] == 0.0:
			_turn(index)
		var at: int = state[3 + index]
		if at != start[3 + index] and not slides.has(index) and not _in_way(index, at, start[3 + index]):
			_push(index)
	if state == start and _still():
		_homing = false
		# De volta ao começo ninguém tocou em nada: o nome que a luz acende não responde de novo.
		_touched = false
		spoken = ""
		_refresh()


func _run_registry(delta: float) -> void:
	for index in range(3):
		if turning[index] > 0.0:
			turning[index] = maxf(0.0, turning[index] - delta)
			if turning[index] == 0.0:
				state[index] = "b" if state[index] == "a" else "a"
				_retrace()
				_refresh()
			_show_mirrors()
	for shelf in slides.keys():
		_slide(shelf, delta)
	if _homing:
		_go_home()
	var goal := {}
	for shelf in range(3):
		var near: bool = shelf_items[shelf].active and shelf_items[shelf].highlighted
		shelves[shelf].modulate = Color(Color(1.22, 1.18, 1.12) if near else Color.WHITE, shelves[shelf].modulate.a)
		if near and not solved and not slides.has(shelf):
			var from: int = state[3 + shelf]
			var to := Rules.registry_other(shelf, from)
			if not _in_way(shelf, from, to):
				var data: Dictionary = Rules.REGISTRY["shelves"][shelf]
				goal = {"axis": data["axis"], "line": data["line"], "size": 1, "from": from, "to": to, "shelf": shelf}
	_sheet.point_to(goal)
	_see_through(goal, delta)
	for shelf in range(3):
		var rail: Array = Rules.REGISTRY["shelves"][shelf]["rail"]
		var free := 2 if not solved and not slides.has(shelf) and shelves[shelf].modulate.a > .9 else 0
		shelves[shelf].show_ways({-1: free if state[3 + shelf] == rail[1] else 0, 1: free if state[3 + shelf] == rail[0] else 0})
	if light["lit"] < light["path"].size():
		light["lit"] = minf(light["path"].size(), light["lit"] + Puzzles.LIGHT_SPEED * delta)
		puzzles.grow_rays(light)
	if light["lit"] >= light["path"].size() and lit_name != light["name"]:
		_show_marks(light["name"])
	if _touched and not solved and lit_name != "" and lit_name != spoken and slides.is_empty() and not _homing:
		_answer_name()
	if _answer >= 0.0:
		_answer -= delta
		if _answer < 0.0:
			scroll.show_art("registro_aberto")
			Houses.sound(game, "chest_open", scroll.global_position)


## O chão para onde a estante escolhida vai, em pixels do mundo; sem ela, um retângulo vazio.
func _goal_rect(goal: Dictionary) -> Rect2:
	if goal.is_empty():
		return Rect2()
	var spot := Vector2(goal["to"], goal["line"]) if goal["axis"] == "h" else Vector2(goal["line"], goal["to"])
	return Rect2(Kit.at_tile(spot) - Vector2(24, 11), Vector2(48, 22))


## Com as três estantes juntas, uma tapa o trilho da outra: o que está na frente do lugar para onde a
## escolhida vai fica transparente, e o trilho e o destino aparecem.
func _see_through(goal: Dictionary, delta: float) -> void:
	var area := _goal_rect(goal)
	for piece in shelves + glass:
		if not area.has_area() and piece.modulate.a == 1.0:
			continue
		var box := art_rect(piece) if piece in glass else _shelf_rect(piece)
		var covers: bool = area.has_area() and piece != shelves[goal["shelf"]] and piece.position.y > area.get_center().y + 1.0 and box.intersects(area)
		piece.modulate.a = move_toward(piece.modulate.a, GHOST if covers else 1.0, delta * 5.0)


## A luz chegou a um nome: ele responde. Só um deles faltava.
func _answer_name() -> void:
	spoken = lit_name
	if lit_name != "khaemu":
		game.hud.toast(WRONG_LIGHT % CALLED[lit_name], PAPER, 4.5)
		_clue.calling = true
		return
	solved = true
	_clue.calling = false
	_answer = Puzzles.ANSWER
	game.store.data["flags"]["vida_khaemu"] = true
	game._save()
	puzzles.play_sound("olho", marks["khaemu"].position, -4.0)
	puzzles.show_both(marks["khaemu"].position, scroll.position)
	game.hud.toast(RIGHT_LIGHT, GOLD, 5.0)
	_refresh()


## Senu leu a estela da pista (life_house.gd): ela para de chamar até o próximo nome errado.
func clue_read() -> void:
	_clue.unread = false
	_clue.calling = false
	_clue.queue_redraw()


## Na primeira entrada a câmera se inclina até a estela e a pedra clareia uma vez: ela fica no
## fundo da sala, fora da tela de quem chega. Senu continua livre.
func _greet() -> void:
	if _clue.greet > 0.0 or _greeted or solved or not _clue.unread or Plan.room_at(Layout.unproject(hero.position)) != "vida_registro" \
			or puzzles.local_tile(hero.position).x < 20.0:
		return
	_greeted = true
	_clue.greet = Clue.GREET
	puzzles.show_both(_clue.position, hero.position)


func _read_scroll() -> bool:
	if not solved:
		game.hud.show_dialog(SCROLL_SHUT[0], SCROLL_SHUT[1])
		return true
	if game.store.collect("vida_registro", 0):
		puzzles.house().sync_doors(game)
		game._save()
	game.hud.show_dialog(SCROLL_OPEN[0], SCROLL_OPEN[1])
	return true


# ---------------------------------------------------------------- nicho

func _read_page() -> bool:
	if not game.store.collect("vida_nicho_diario", 0):
		return false
	sync()
	game._save()
	game.hud.show_dialog(PAGE[0], PAGE[1])
	return true


func _open_chest() -> bool:
	if not game.store.collect("vida_nicho_obolos", 0):
		return false
	Houses.sound(game, "chest_open", chest.global_position)
	game.collect_loot("coin", NICHE_COINS)
	sync()
	game._save()
	game.hud.toast("Caixinha aberta · +%d %s" % [NICHE_COINS, Economy.CURRENCY], GOLD, 4.0)
	return true


# ---------------------------------------------------------------- sombra da morte

## A sombra da morte ficou debaixo de uma peça?
func _free_shade() -> void:
	var taken := Rules.registry_taken(state)
	for spot in [Vector2i(8, 22), Vector2i(9, 22), Rules.PLATE_NAMES, Vector2i(Rules.SCROLL.round()), Vector2i(NICHE_CHEST.round())]:
		taken[spot] = true
	puzzles.free_shade(taken, Plan.tiles().keys().map(func(tile): return tile - Plan.ORIGIN))


# ---------------------------------------------------------------- convite da tecla E

## O desenho de uma estante do Registro, em pixels do mundo.
func _shelf_rect(shelf: Node2D) -> Rect2:
	return Rect2(shelf.position + Vector2(-29, -43), Vector2(59, 57))


## O desenho de uma peça parada, em pixels do mundo.
static func art_rect(piece: Node2D) -> Rect2:
	var source := Kit.art(piece.picture)
	return Rect2(piece.position - source["pivot"] - Vector2(0, piece.lift), source["texture"].get_size())


## O que o convite não pode tapar: plaquinhas, encaixes, espelhos, marcos, a seta de cada estante, o
## destino da que foi escolhida e Senu.
func uncovered(part: String) -> Array:
	var out := [Rect2(hero.position + Vector2(-13, -48), Vector2(26, 50))]
	if part in ["nome", "mesa", "encaixe", "pertences"]:
		out.append_array(plaques.map(art_rect))
		var frame := Kit.art("encaixe_nome")
		out.append_array(sockets.map(func(item): return Rect2(item.position - frame["pivot"], frame["texture"].get_size())))
	else:
		out.append_array((glass + marks.values()).map(art_rect))
		out.append_array(shelves.map(func(shelf): return Rect2(shelf.position + Vector2(-17, -39), Vector2(34, 22))))
		if not _sheet.aim.is_empty():
			out.append(_goal_rect(_sheet.aim))
	return out


## O lugar de sempre, se ali nada se perde; senão o mais perto que esteja livre. Ele não sai dali
## enquanto puder: ao longo da mesa muda o nome, não o lugar.
func prompt_place(item: Puzzles.Item, usual: Rect2, limits: Rect2) -> Variant:
	if item.part in ["estela", "pagina", "cofre"]:
		return null
	var hard := uncovered(item.part)
	var fits := func(box: Rect2) -> bool: return limits.encloses(box) and not hard.any(func(one): return one.intersects(box))
	var now := Engine.get_process_frames()
	if _prompt.get("part", "") == item.part and now - _prompt["frame"] < 12 and fits.call(Rect2(_prompt["at"], usual.size)):
		_prompt["frame"] = now
		return _prompt["at"]
	var soft: Array = shelves.map(_shelf_rect) if item.part in ["espelho", "estante", "painel", "rolo"] else [Rect2(puzzles.stands["vida_placa_nomes"].position + Vector2(-26, -56), Vector2(52, 70))]
	var best := Vector2.INF
	var least := INF
	for row in range(-14, 15):
		for column in range(-16, 17):
			var box := Rect2(usual.position + Vector2(column * 10, row * 7), usual.size)
			var near := (item.position + Vector2(0, -16)).clamp(box.position, box.end)
			var cost := near.distance_to(item.position + Vector2(0, -16)) + box.position.distance_to(usual.position) * .35
			if cost >= least:
				continue
			cost += 12.0 * soft.filter(func(one): return one.intersects(box)).size()
			if cost < least and fits.call(box):
				least = cost
				best = box.position
	if best == Vector2.INF:
		return null
	_prompt = {"part": item.part, "at": best, "frame": now}
	return best


# ---------------------------------------------------------------- quadro a quadro

func _physics_process(delta: float) -> void:
	hero = puzzles.hero
	if not is_instance_valid(hero) or not puzzles.inside:
		return
	_clock += delta
	if _reed_left > 0.0:
		_reed_left -= delta
		if _reed_left <= 0.0:
			_reed.stop()
	if held >= 0 and Plan.room_at(Layout.unproject(hero.position)) not in ["", "vida_nomes"]:
		_give_back()
		game.hud.toast("A plaquinha voltou à mesa.", PAPER, 3.0)
	if held >= 0:
		_carry()
		table_item.position = Kit.at_tile(Vector2(clampf(puzzles.local_tile(hero.position).x, _seat(0).x, _seat(4).x), Rules.TABLE.y))
	for index in range(plaques.size()):
		var near: bool = plaque_items[index].active and plaque_items[index].highlighted
		plaques[index].modulate = Color(1.3, 1.25, 1.15) if near else Color.WHITE
		if _on_table(index):
			_rest(index, Rules.TABLE, Kit.art("mesa_nomes")["seats"][index], 3.0 if near else 0.0)
	var stand: Node2D = puzzles.stands["vida_placa_nomes"]
	if named and stand.bars > 0.0:
		if stand.bars == 1.0:
			Houses.sound(game, "door_open", stand.global_position)
		stand.bars = maxf(0.0, stand.bars - delta / Puzzles.CAGE_TIME)
		stand.queue_redraw()
		puzzles.refresh()
	_run_registry(delta)
	_greet()
	_clue.run(delta)
	_aim()
	# A porta do Salão espera alguém do outro lado: quando ele aparece, ela se abre sozinha.
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0
		if puzzles.house().present(game) != Plan.present:
			puzzles.house().sync_doors(game)
