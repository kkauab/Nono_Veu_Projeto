extends "res://scripts/actors/ink_sign.gd"
## O sinal com que o Arquivista apaga um espelho: voa 1,4 s até ele. No caminho Senu pode apará-lo, e
## ele volta e revela quem o lançou; se não, o espelho se cobre.

const FLIGHT := 1.4
const SHROUD_DAMAGE := 18
var mirror: Node2D
var _from := Vector2.INF


func _ready() -> void:
	super._ready()
	shape = 1


func _physics_process(delta: float) -> void:
	if returned or _fading >= 0.0:
		super._physics_process(delta)
		return
	if _from == Vector2.INF:
		_from = global_position
	_time += delta
	queue_redraw()
	_passed = maxf(0.0, _passed - delta)
	var before := global_position
	_trail.append(before)
	if _trail.size() > 7:
		_trail.pop_front()
	global_position = _from.lerp(mirror.global_position, minf(1.0, _time / FLIGHT))
	if is_instance_valid(target) and not target.dead and _passed <= 0.0 and _near(before, global_position) < TOUCH + 3.0:
		match target.receive_attack(SHROUD_DAMAGE, before, self, true):
			SenuPlayer.AttackResult.HIT:
				fade()
				return
			SenuPlayer.AttackResult.EVADED:
				_passed = INF
	if not returned and _time >= FLIGHT:
		if is_instance_valid(writer) and is_instance_valid(writer.encounter):
			writer.encounter.cover(mirror)
		fade()


## A volta atravessa o Salão sem esbarrar nas colunas: é a palavra dele, e ela sabe o caminho.
func on_parried(precise: bool) -> void:
	super.on_parried(precise)
	ghostly = true
