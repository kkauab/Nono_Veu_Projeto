extends RefCounted

## Enigmas da Casa da Vida (docs/CASA_DA_VIDA.md, seção 3): dados e regras puras, em coordenadas
## locais. As peças e a tela ficam em life_house_puzzles.gd (Luz e Estantes) e em
## life_house_names.gd (Nomes e Registro). Os testes usam estas mesmas regras nas buscas.

const Plan = preload("res://scripts/world/life_house_layout.gd")

const EAST := Vector2i.RIGHT
const SOUTH := Vector2i.DOWN

## Espelho em "a" é `/`, em "b" é `\`: [tile, posição inicial, coberto]. `eye` é onde a luz deve
## chegar. O coberto já começa certo: cortado o pano, a luz segue sozinha, e girar todos os espelhos
## sem olhar estraga o que estava pronto.
const LIGHTS := [
	{"slit": Vector2i(-4, -6), "way": EAST, "eye": Vector2i(-2, -8), "solution": ["a", "b"],
		"mirrors": [[Vector2i(6, -6), "b", false], [Vector2i(6, -8), "a", false]]},
	{"slit": Vector2i(-2, -20), "way": SOUTH, "eye": Vector2i(6, -12), "solution": ["b", "a", "a", "b"],
		"mirrors": [[Vector2i(-2, -13), "a", false], [Vector2i(2, -13), "b", false], [Vector2i(2, -17), "a", true], [Vector2i(6, -17), "a", false]]},
]

## Estante: eixo ("h" anda em x, "v" em y), a linha fixa, tamanho, trilho (primeiro e último tile),
## começo e solução. O lugar é sempre o primeiro tile dela no eixo.
const SHELVES := [
	{"axis": "h", "line": -9, "size": 3, "rail": [11, 16], "start": 14, "solved": 11},
	{"axis": "v", "line": 13, "size": 3, "rail": [-16, -12], "start": -16, "solved": -15},
	{"axis": "h", "line": -13, "size": 3, "rail": [12, 18], "start": 12, "solved": 14},
	{"axis": "v", "line": 13, "size": 2, "rail": [-13, -11], "start": -12, "solved": -12},
]
## As estantes do segundo enigma, que a alavanca devolve.
const SECOND := [1, 2, 3]
const LEVER := Vector2i(18, -7)
const PLATE_LIGHT := Vector2i(4, -12)
const PLATE_SHELF := Vector2i(17, -19)

## Ala dos Nomes: as plaquinhas na ordem em que ficam na mesa, que não é a dos sarcófagos nem a das
## estelas; em cada sarcófago, o nome que ele espera, o encaixe ao pé e os pertences.
const NAMES := ["taheret", "iahmes", "khaemu", "neferu", "senbi"]
const COFFINS := [
	{"name": "senbi", "socket": Vector2(4.5, 19.1), "things": "objeto_remador", "at": Vector2(6.1, 18.5)},
	{"name": "iahmes", "socket": Vector2(8.5, 19.1), "things": "objeto_ferreiro", "at": Vector2(10.1, 18.5)},
	{"name": "neferu", "socket": Vector2(13.5, 19.1), "things": "objeto_padeira", "at": Vector2(11.9, 18.5)},
]
const TABLE := Vector2(8.5, 22)
const PLATE_NAMES := Vector2i(12, 22)

## Sala do Registro: a folha pautada de 8 × 6 casas. O estado são seis valores: o lado dos espelhos
## A, B e C e o primeiro tile das estantes E1, E2 e E3.
const REGISTRY := {"slit": Vector2i(21, 3), "way": EAST, "start": ["a", "b", "b", 27, 25, 6], "solution": ["b", "b", "a", 27, 26, 5],
	"mirrors": [Vector2i(25, 3), Vector2i(25, 6), Vector2i(28, 6)],
	"shelves": [{"axis": "h", "line": 4, "rail": [27, 28]}, {"axis": "h", "line": 5, "rail": [25, 26]}, {"axis": "v", "line": 27, "rail": [5, 6]}],
	"marks": {"neferu": Vector2i(25, 2), "khaemu": Vector2i(28, 2), "senbi": Vector2i(22, 6), "iahmes": Vector2i(28, 7)}}
const PANEL := Vector2i(21, 8)
const SCROLL := Vector2(30.7, 2.2)

const STEPS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

static var _safe := {}
static var _floors := {}


# ---------------------------------------------------------------- luz

## O rumo depois do espelho (y cresce para o sul).
static func reflect(side: String, way: Vector2i) -> Vector2i:
	return Vector2i(-way.y, -way.x) if side == "a" else Vector2i(way.y, way.x)


## O caminho da luz, tile a tile: [{tile, from, to}], com `to` zero onde ela para, e em que parou.
## `sides` traz "a", "b", "pano" (coberto) ou "giro" (a meio da volta: a luz para nele).
static func trace(puzzle: int, sides: Array) -> Dictionary:
	var data: Dictionary = LIGHTS[puzzle]
	var glass := {}
	for index in range(sides.size()):
		glass[data["mirrors"][index][0]] = sides[index]
	return _follow(data, glass, {data["eye"]: "olho"})


## `stops` diz onde a luz para e com que nome.
static func _follow(data: Dictionary, glass: Dictionary, stops: Dictionary) -> Dictionary:
	var way: Vector2i = data["way"]
	var tile: Vector2i = data["slit"] + way
	var path := []
	while path.size() < 80:
		var side: String = glass.get(tile, "")
		if stops.has(tile) or side in ["pano", "giro"]:
			path.append({"tile": tile, "from": way, "to": Vector2i.ZERO})
			return {"path": path, "end": stops.get(tile, side)}
		var next := reflect(side, way) if side != "" else way
		path.append({"tile": tile, "from": way, "to": next})
		way = next
		tile += way
		if not Plan.tiles().has(tile + Plan.ORIGIN):
			break
	return {"path": path, "end": "parede"}


# ---------------------------------------------------------------- registro

static func registry_cell(shelf: int, at: int) -> Vector2i:
	var data: Dictionary = REGISTRY["shelves"][shelf]
	return Vector2i(at, data["line"]) if data["axis"] == "h" else Vector2i(data["line"], at)


## O outro lugar da estante no trilho de dois tiles.
static func registry_other(shelf: int, at: int) -> int:
	var rail: Array = REGISTRY["shelves"][shelf]["rail"]
	return rail[1] if at == rail[0] else rail[0]


## Como `trace`, para a folha do Registro; `name` é o nome que a luz acende, ou "". Um espelho pode
## vir em "giro" no estado; `sliding` são os tiles que uma estante toma a meio caminho.
static func registry_trace(state: Array, sliding: Array = []) -> Dictionary:
	var glass := {}
	for index in range(3):
		glass[REGISTRY["mirrors"][index]] = state[index]
	var stops := {}
	for shelf in range(3):
		stops[registry_cell(shelf, state[3 + shelf])] = "estante"
	for tile in sliding:
		stops[tile] = "estante"
	for name in REGISTRY["marks"]:
		stops[REGISTRY["marks"][name]] = "olho"
	var found := _follow(REGISTRY, glass, stops)
	found["name"] = str(REGISTRY["marks"].find_key(found["path"][-1]["tile"])) if found["end"] == "olho" else ""
	return found


## O que ocupa a sala neste estado: tile → true.
static func registry_taken(state: Array) -> Dictionary:
	var out := {PANEL: true}
	for tile in REGISTRY["mirrors"] + REGISTRY["marks"].values():
		out[tile] = true
	for shelf in range(3):
		out[registry_cell(shelf, state[3 + shelf])] = true
	return out


## Os 64 estados.
static func registry_states() -> Array:
	var out := [[]]
	for index in range(6):
		var next := []
		for value in (["a", "b"] if index < 3 else REGISTRY["shelves"][index - 3]["rail"]):
			for state in out:
				next.append(state + [value])
		out = next
	return out


# ---------------------------------------------------------------- estantes

static func cells(shelf: int, at: int) -> Array:
	var data: Dictionary = SHELVES[shelf]
	var out := []
	for index in range(data["size"]):
		out.append(Vector2i(at + index, data["line"]) if data["axis"] == "h" else Vector2i(data["line"], at + index))
	return out


## Até onde a estante desliza para esse lado (−1 ou 1): o fim do trilho ou outra estante.
static func slide(state: Array, shelf: int, way: int) -> int:
	var data: Dictionary = SHELVES[shelf]
	var taken := {}
	for other in range(SHELVES.size()):
		if other != shelf:
			for tile in cells(other, state[other]):
				taken[tile] = true
	var at: int = state[shelf]
	while true:
		var next := at + way
		if next < data["rail"][0] or next + data["size"] - 1 > data["rail"][1] or cells(shelf, next).any(func(tile): return taken.has(tile)):
			break
		at = next
	return at


## O destino de um empurrão: para longe da metade onde está quem empurra (`away`, −1 ou 1); se
## esse lado estiver travado, para o outro; sem saída, o próprio lugar.
static func push(state: Array, shelf: int, away: int) -> int:
	var to := slide(state, shelf, away)
	return to if to != state[shelf] else slide(state, shelf, -away)


static func moved(state: Array, shelf: int, at: int) -> Array:
	var next := state.duplicate()
	next[shelf] = at
	return next


static func start_state() -> Array:
	return SHELVES.map(func(shelf): return shelf["start"])


static func solved_state() -> Array:
	return SHELVES.map(func(shelf): return shelf["solved"])


## Os tiles da ala que se pisam com as estantes assim (a porta interna conta como aberta). Fica
## guardado por estado, porque a seta pergunta a cada quadro: quem recebe não altera.
static func floor_tiles(state: Array) -> Dictionary:
	var key := Vector4i(state[0], state[1], state[2], state[3])
	if _floors.has(key):
		return _floors[key]
	var out := {}
	for tile: Vector2i in Plan.tiles():
		if Plan.tiles()[tile] == "vida_estantes":
			out[tile - Plan.ORIGIN] = true
	for shelf in range(state.size()):
		for tile in cells(shelf, state[shelf]):
			out.erase(tile)
	out.erase(LEVER)
	_floors[key] = out
	return out


static func region(state: Array, from: Vector2i) -> Dictionary:
	var ground := floor_tiles(state)
	if not ground.has(from):
		return {}
	var seen := {from: true}
	var queue := [from]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		for step: Vector2i in STEPS:
			var next := tile + step
			if ground.has(next) and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


## Os empurrões possíveis para quem está nessa região: [{shelf, from (tile de quem empurra), at}].
static func pushes(state: Array, where: Dictionary) -> Array:
	var out := []
	for shelf in range(SHELVES.size()):
		var data: Dictionary = SHELVES[shelf]
		var body := cells(shelf, state[shelf])
		for index in range(body.size()):
			for side in [-1, 1]:
				var spot: Vector2i = body[index] + (Vector2i(0, side) if data["axis"] == "h" else Vector2i(side, 0))
				if not where.has(spot):
					continue
				var middle: float = index - (data["size"] - 1) * .5
				for away in ([1] if middle < 0 else ([-1] if middle > 0 else [1, -1])):
					var to := push(state, shelf, away)
					if to != state[shelf]:
						out.append({"shelf": shelf, "from": spot, "at": to})
	return out


## De onde se consegue voltar à entrada da ala com as estantes assim: tile → true. Quem fecha uma
## passagem confere aqui se alguém ficaria preso do outro lado.
static func safe_tiles(state: Array) -> Dictionary:
	if _safe.is_empty():
		_build_safe()
	return _safe.get(_key(state), {})


## A primeira estante não divide a ala: só as três do segundo enigma contam.
static func _key(state: Array) -> Vector3i:
	return Vector3i(state[1], state[2], state[3])


static func _build_safe() -> void:
	var nodes := []
	for one in range(-16, -13):
		for two in range(12, 17):
			for three in range(-13, -11):
				var state := [SHELVES[0]["solved"], one, two, three]
				var used := {}
				for shelf in SECOND:
					for tile in cells(shelf, state[shelf]):
						used[tile] = true
				if used.size() < 8:
					continue
				_safe[_key(state)] = {}
				var left := floor_tiles(state).duplicate()
				while not left.is_empty():
					var area := region(state, left.keys()[0])
					for tile in area:
						left.erase(tile)
					nodes.append({"state": state, "area": area, "ok": area.has(Vector2i(12, -5))})
	var changed := true
	while changed:
		changed = false
		for node in nodes:
			if node["ok"]:
				continue
			for move in pushes(node["state"], node["area"]):
				var after := moved(node["state"], move["shelf"], move["at"])
				if nodes.any(func(other): return other["ok"] and other["state"] == after and other["area"].has(move["from"])):
					node["ok"] = true
					changed = true
					break
	for node in nodes:
		if node["ok"]:
			_safe[_key(node["state"])].merge(node["area"])


## A ordem em que as três voltam sozinhas a `goal` (a alavanca): [[estante, lugar], …], uma de cada
## vez, sem que uma atravesse a outra.
static func way_to(state: Array, goal: Array) -> Array:
	var queue := [[state, []]]
	var seen := {_key(state): true}
	while not queue.is_empty():
		var now: Array = queue.pop_front()
		if _key(now[0]) == _key(goal):
			return now[1]
		for shelf in SECOND:
			for way in [-1, 1]:
				var end := slide(now[0], shelf, way)
				var at: int = now[0][shelf]
				while at != end:
					at += way
					var next := moved(now[0], shelf, at)
					if not seen.has(_key(next)):
						seen[_key(next)] = true
						queue.append([next, now[1] + [[shelf, at]]])
	return []
