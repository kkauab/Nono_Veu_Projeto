extends RefCounted
## Mira do Senu com o mouse: onde está a marca, que inimigo está debaixo dela e a ajuda leve.
## player.gd pergunta a direção; aim_mark.gd desenha a marca. Direções no espaço do jogo (sem o achatamento isométrico).
const Prefs = preload("res://scripts/core/aim_prefs.gd")
const ISO_Y := .70
const MAX_CORRECTION := PI / 9.0
## Alcance da ajuda quando a marca não está em cima do inimigo.
const NEAR := 75.0
## Sem mexer o mouse por este tempo, J e K passam a mirar pelo passo.
const IDLE_SECONDS := 3.0

## O mouse manda na mira. Começa desligado: quem joga só no teclado nunca vê a marca.
var active := false
var _still := 0.0
## Para testes: ponto do mundo usado no lugar do mouse.
var forced := Vector2.INF


func tick(delta: float) -> void:
	_still += delta


func mouse_used() -> void:
	active = true
	_still = 0.0


## J e K são os golpes de quem joga só no teclado.
func keyboard_attack() -> void:
	if _still > IDLE_SECONDS: active = false


func point(actor: Node2D) -> Vector2:
	if forced != Vector2.INF: return forced
	var view := actor.get_viewport()
	var container := view.get_parent() as SubViewportContainer
	if container == null: return actor.get_global_mouse_position()
	# A posição vem da janela, e não do último evento: continua certa ao fechar um menu ou quando a câmera anda.
	var local := container.get_global_transform_with_canvas().affine_inverse() * container.get_viewport().get_mouse_position()
	return view.get_canvas_transform().affine_inverse() * (local / float(maxi(1, container.stretch_shrink)))


static func metric(offset: Vector2) -> Vector2:
	return Vector2(offset.x, offset.y / ISO_Y)


## Inimigo cujo corpo está debaixo do ponto (o jogador aponta para o peito, não para os pés).
static func enemy_at(actor: Node2D, at: Vector2) -> Node2D:
	var best: Node2D = null
	var best_distance := INF
	for enemy in _targets(actor):
		var big := bool(enemy.get("is_boss"))
		var offset := (at - (enemy.global_position + Vector2(0, -26 if big else -18))).abs()
		var distance := offset.x + offset.y
		if offset.x < (26.0 if big else 20.0) and offset.y < (42.0 if big else 32.0) and distance < best_distance:
			best = enemy
			best_distance = distance
	return best


static func assisted(actor: Node2D, at: Vector2, fallback: Vector2) -> Vector2:
	var aim := metric(at - actor.global_position)
	if aim.length_squared() <= 9.0: return fallback
	aim = aim.normalized()
	if not Prefs.assist: return aim
	var wanted := Vector2.ZERO
	var under := enemy_at(actor, at)
	if under != null:
		wanted = metric(under.global_position - actor.global_position)
	else:
		var closest := cos(MAX_CORRECTION)
		for enemy in _targets(actor):
			var offset := metric(enemy.global_position - actor.global_position)
			if offset.length() < NEAR and offset.normalized().dot(aim) > closest:
				closest = offset.normalized().dot(aim)
				wanted = offset
	if wanted.length_squared() < 1.0: return aim
	return aim.rotated(clampf(aim.angle_to(wanted), -MAX_CORRECTION, MAX_CORRECTION))


static func _targets(actor: Node2D) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for enemy in actor.get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and not bool(enemy.get("dead")) and (enemy as Node2D).is_visible_in_tree():
			result.append(enemy)
	return result
