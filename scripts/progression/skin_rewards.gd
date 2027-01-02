extends Node
## Avisa quando a jornada libera uma veste nova. Espera a luta e os outros avisos passarem.
const Skins = preload("res://scripts/progression/senu_skins.gd")
const LOOK_EVERY := .5
const WAIT := 7.0

var game: Node
var known: Array = []
var _queue: Array = []
var _look := 0.0
var _wait := 0.0


static func build(world: Node) -> void:
	var rewards: Node = load("res://scripts/progression/skin_rewards.gd").new()
	rewards.name = "SkinRewards"
	rewards.game = world
	world.add_child(rewards)
	rewards.restart()


## Jornada carregada ou recomeçada: o que já estava livre não é novidade.
func restart() -> void:
	known = Skins.available(game.store.data)
	_queue.clear()
	Skins.apply(game.store.data)


func _process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	_look -= delta
	if _look > 0.0: return
	_look = LOOK_EVERY
	for id in Skins.available(game.store.data):
		if id in known: continue
		known.append(id)
		_queue.append(id)
		_wait = maxf(_wait, WAIT)
	if _queue.is_empty() or _wait > 0.0 or game.hud == null: return
	var id: String = _queue.pop_front()
	_wait = WAIT
	game.hud.toast("+ Nova veste: %s · Vista na página Vestes do caderno" % Skins.definition(id)["name"], Color("f0cf8c"), 6)
