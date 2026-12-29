extends Node

## A vida de cada morador ao longo do dia (docs/DIA_E_NOITE.md): trabalho, almoço, noite na rua
## até 0h e o caminho de casa para dormir. Os horários ficam em port_routine_catalog.gd; quem anda é
## townsfolk.gd. Perto de Senu todos vão a pé; longe dele, ou quando a hora salta (torre, save), cada
## um já aparece onde deveria estar. Nada é gravado. Volta: "-- --sem-rotina".

const Catalog = preload("res://scripts/world/port_routine_catalog.gd")
const LifeCatalog = preload("res://scripts/world/port_life_catalog.gd")
const Life = preload("res://scripts/world/port_life.gd")
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")
const Townsperson = preload("res://scripts/world/townsfolk.gd")
## Diferença de hora, entre duas olhadas, que já não é o relógio andando.
const JUMP := .2
const LOOK_EVERY := .25
## No fim da tarde o cais para de embarcar gente e só volta de manhã.
const DOCK_HOURS := [5.5, 21.5]

var game: Node
var clock: Node
var nav
var vendors: Dictionary = {}
## id -> {"person", "plan", "work": paradas do dia, "lines": falas do dia, "block": o que faz agora}
var folk: Dictionary = {}
var _routes: Dictionary = {}
## Todos andam a pé, mesmo longe de Senu (para o teste do dia inteiro).
var watch_all := false
var _look := 0.0
var _last := -1.0
var _dock: Node


static func on() -> bool:
	return "--sem-rotina" not in OS.get_cmdline_user_args()


static func build(world: Node, day_night: Node, paths, people: Dictionary, stalls: Dictionary, dock: Node) -> Node:
	if day_night == null or not on():
		return null
	var routine: Node = load("res://scripts/world/port_routine.gd").new()
	routine.name = "PortRoutine"
	routine.game = world
	routine.clock = day_night
	routine.nav = paths
	routine.vendors = stalls
	routine._dock = dock
	routine.process_mode = Node.PROCESS_MODE_ALWAYS
	for id in people:
		if Catalog.PEOPLE.has(id):
			routine.folk[id] = {"person": people[id], "plan": Catalog.PEOPLE[id], "work": people[id].stops, "lines": people[id].lines, "block": "work"}
	for id in Catalog.AFTER_WORK:
		routine.folk[id] = {"person": null, "plan": Catalog.AFTER_WORK[id], "work": [], "lines": [], "block": "shut"}
	day_night.add_child(routine)
	routine.refresh(true)
	return routine


## O que o morador faz a esta hora: "bed", "work", "lunch", "night"; e, para quem trabalha em
## bancada ou loja, "shut" (no expediente, fora da rua) e "post" (a caminho da bancada).
static func block_at(plan: Dictionary, hour: float) -> String:
	var after_work: bool = plan.has("look")
	if hour < float(plan["bed"]):
		return "night"
	if after_work and not plan.has("post"):
		return "night" if hour >= float(plan["eve"]) else "shut"
	if hour < float(plan["wake"]):
		return "bed"
	if hour >= float(plan["eve"]):
		return "night"
	if after_work:
		return "post" if hour < 6.0 else "shut"
	if plan.has("lunch") and hour >= float(plan["lunch"][0]) and hour < float(plan["lunch"][0]) + Catalog.LUNCH_TIME:
		return "lunch"
	return "work"


## Dono de loja na rua agora? Quem bate na porta ouve que não há ninguém.
func out_of(house_id: String) -> String:
	for id in folk:
		var entry: Dictionary = folk[id]
		if entry["plan"].has("look") and not entry["plan"].has("post") and entry["plan"]["home"] == house_id and entry["person"] != null and not entry["person"].indoors:
			return str(entry["plan"]["title"])
	return ""


func _process(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	refresh()


func refresh(at_once := false) -> void:
	var hour: float = clock.hour
	var gap := absf(hour - _last)
	var jumped := at_once or (_last >= 0.0 and minf(gap, 24.0 - gap) > JUMP)
	_last = hour
	if is_instance_valid(_dock):
		_dock.recolhido = hour < DOCK_HOURS[0] or hour >= DOCK_HOURS[1]
	if get_tree().paused and not jumped:
		return
	for id in folk:
		var entry: Dictionary = folk[id]
		var person: Node2D = entry["person"]
		var block := block_at(entry["plan"], hour)
		if block != entry["block"] and (jumped or _free_to_change(entry, block)):
			_begin(id, entry, block, jumped)
		elif person != null and person.travelling() and (jumped or _far(person)):
			person.arrive()


## Termina de largar a carga antes de mudar de vida, e o dono da loja espera Senu sair de dentro.
func _free_to_change(entry: Dictionary, _block: String) -> bool:
	var person: Node2D = entry["person"]
	if person == null:
		return not entry["plan"].has("home") or game.inside_house == "" or game.inside_house != str(entry["plan"]["home"])
	if _far(person) or not person.carrying:
		return true
	return not person.stops.any(func(stop): return stop["act"] == "drop")


func _far(person: Node2D) -> bool:
	if watch_all:
		return false
	return not is_instance_valid(game.player) or person.position.distance_to(game.player.position) > person.AWAKE_RANGE


func _begin(id: String, entry: Dictionary, block: String, at_once: bool) -> void:
	var plan: Dictionary = entry["plan"]
	var before: String = entry["block"]
	entry["block"] = block
	if block == "shut":
		_retire(entry, at_once)
		return
	var person: Node2D = entry["person"]
	if person == null:
		person = _call_out(id, plan)
		entry["person"] = person
	# A cena do cais devolve o estivador antes de ele mudar de rotina.
	if block != "work":
		Life.CaisVivo.conversa(person)
	person.set_meta("em_missao", block != "work")
	person.carrying = false
	person.lines = _lines(entry, block)
	person.talks = 0
	var stops := _stops(id, entry, block)
	at_once = at_once or _far(person)
	person.change_route(stops, PackedVector2Array() if at_once else nav.route(person.position, stops[0]["at"]))
	if at_once:
		person.arrive()
	elif before == "bed":
		person.get_up()


func _lines(entry: Dictionary, block: String) -> Array:
	var night: Array = entry["plan"]["lines"]
	match block:
		"night", "post":
			return night if not night.is_empty() else entry["lines"]
		"bed":
			var first := absi(hash(entry["plan"]["lines"])) % Catalog.GOING.size()
			return Catalog.GOING.slice(first) + Catalog.GOING.slice(0, first)
	return entry["lines"]


func _stops(id: String, entry: Dictionary, block: String) -> Array:
	if block == "work":
		return entry["work"]
	var key := id + "/" + block
	if _routes.has(key):
		return _routes[key]
	var plan: Dictionary = entry["plan"]
	var list := []
	match block:
		"bed":
			var outside: bool = plan["home"] is Vector2
			list = [[plan["home"] if outside else door(plan["home"]), "sleep", 0.0, "out" if outside else "in"]]
		"lunch":
			list = plan["lunch"][1]
		"night":
			list = plan["night"]
		"post":
			list = [[Vector2.ZERO, "stay", 0.0]]
	var stops := []
	for stop: Array in list:
		var at: Vector2 = _ground(PortLayout.iso(stop[0]))
		var vendor: Node2D = null
		if stop[1] == "buy" and vendors.has(stop[3]):
			vendor = vendors[stop[3]]
			at = vendor.position - Life.BESIDE_STALL + Life.AT_COUNTER
		elif block == "post":
			at = vendors[plan["post"]].position
		stops.append({"at": at, "act": stop[1], "time": float(stop[2]), "extra": stop[3] if stop.size() > 3 else null, "vendor": vendor})
	for index in range(stops.size()):
		stops[index]["path"] = nav.route(stops[index - 1]["at"], stops[index]["at"])
	_routes[key] = stops
	return stops


static func door(home: String) -> Vector2:
	return Catalog.HOMES[home] if Catalog.HOMES.has(home) else HouseCatalog.HOUSES[home]["outside"]


## O ponto pedido, ou o chão livre mais perto dele.
func _ground(point: Vector2) -> Vector2:
	return point if nav.clear(point) else nav.graph.get_point_position(nav.graph.get_closest_point(point))


## O vendedor larga a bancada, ou o dono sai pela porta da loja.
func _call_out(id: String, plan: Dictionary) -> Node2D:
	var person: Node2D = Life._person({"id": id, "look": plan["look"], "title": plan["title"], "lines": plan["lines"]}, "townsfolk")
	person.atlas = plan.get("atlas", "")
	person.speed = plan["speed"]
	person.label = "Falar · " + str(plan["title"])
	person.position = vendors[plan["post"]].position if plan.has("post") else _ground(PortLayout.iso(door(plan["home"])))
	game.actors.add_child(person)
	if not plan.has("post"):
		person.set_indoors(true, 0.0)
		person.set_indoors(false, .8)
	return person


## De volta ao expediente: quem está na bancada é o vendedor de sempre. O dono da loja entra em casa a pé.
func _retire(entry: Dictionary, at_once: bool) -> void:
	var person: Node2D = entry["person"]
	if person == null:
		return
	if at_once or _far(person) or entry["plan"].has("post"):
		entry["person"] = null
		person.dismiss(0.0 if at_once or _far(person) else 1.2)
		return
	person.lines = _lines(entry, "bed")
	person.talks = 0
	var at := _ground(PortLayout.iso(door(entry["plan"]["home"])))
	person.change_route([{"at": at, "act": "leave", "time": 0.0, "extra": null, "path": PackedVector2Array([at])}], nav.route(person.position, at))
	entry["person"] = null
