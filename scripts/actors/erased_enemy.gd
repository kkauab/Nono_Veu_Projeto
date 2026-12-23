extends VeilEnemy
## Apagado (fase 5, entrega 3): sombra de alguém cujo nome foi raspado do Arquivo. Imune
## enquanto não ouve um nome; o Ren de Senu (tecla G, names_gallery.gd) quebra o escudo.
## Vive só na Galeria dos Nomes Apagados, uma sala aberta fora da grade do Porto: persegue
## em linha reta em vez de usar a navegação dos tiles do Porto.

const SHIELD := Color("8a7fb8")
const IMMUNE_NOTE_GAP := 1.2

var shielded := true
var _note_clock := 0.0
var _broken_flash := 0.0

func _ready() -> void:
	super._ready()
	max_health = 110
	health = max_health
	add_to_group("erased_enemies")
	# Uma sombra violeta: o mesmo corpo dos guardiões, sem as cores de quem tem nome.
	modulate = Color(.62, .56, .78)

func _physics_process(delta: float) -> void:
	_note_clock = maxf(0.0, _note_clock - delta)
	_broken_flash = maxf(0.0, _broken_flash - delta)
	super._physics_process(delta)
	if shielded or _broken_flash > 0.0:
		queue_redraw()

func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	if shielded and not dead:
		if _note_clock <= 0.0 and is_instance_valid(target) and target.has_signal("combat_feedback"):
			_note_clock = IMMUNE_NOTE_GAP
			target.emit_signal("combat_feedback", "SEM NOME · IMUNE", SHIELD)
		return
	super.receive_hit(amount, from_position, stagger)

## O Ren alcançou este Apagado: o escudo some até a próxima torre.
func hear_name() -> bool:
	if not shielded or dead:
		return false
	shielded = false
	_broken_flash = .45
	queue_redraw()
	return true

func reset_enemy() -> void:
	super.reset_enemy()
	shielded = true

func _route_direction() -> Vector2:
	return _metric(target.global_position - global_position).normalized() if is_instance_valid(target) else Vector2.ZERO

func _draw() -> void:
	super._draw()
	if dead:
		return
	if shielded:
		var pulse := .5 + .25 * sin(Time.get_ticks_msec() / 260.0)
		draw_set_transform(Vector2(0, -2), 0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 15.0, 0, TAU, 28, Color(SHIELD, pulse), 1.0)
		draw_set_transform(Vector2.ZERO)
		draw_arc(Vector2(0, -22), 17.0, PI * 1.1, PI * 1.9, 16, Color(SHIELD, pulse * .7), 1.0)
	elif _broken_flash > 0.0:
		draw_arc(Vector2(0, -16), 18.0 + (1.0 - _broken_flash / .45) * 10.0, 0, TAU, 28, Color("f2d58f", _broken_flash * 2.0), 1.0)
