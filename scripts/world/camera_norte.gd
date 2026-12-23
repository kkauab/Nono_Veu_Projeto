extends Node
## Perto das três saídas do norte a câmera sobe até 120 px, aos poucos, para mostrar a estrada (docs/CONTINENTE_NORTE.md).
## Escolha do Kauã em 22/12/2026: "Sim, só perto das saídas". Em combate, diálogo, cena, puzzle ou no mar, ela volta à de sempre.
## Só soma a própria parte em camera.offset, em pixels inteiros, como o tremor de combat_fx.gd: os outros ajustes continuam valendo.
## Desligar: project.godot [nono_veu] arte_3d2d/camera_norte=false ou "-- --camera-fixa".
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const RISE := 120.0
## Saídas em tiles, já do lado de dentro do muro.
const EXITS := [Vector2(-1.5, -35.5), Vector2(27.6, -35.8), Vector2(-18.8, 10.0)]
## Distância até a saída, em px do chão (a tela achata o y pela metade): começa a subir em FAR e chega ao alto em NEAR.
const FAR := 385.0
const NEAR := 130.0
const SMOOTH := .60          # segundos para acompanhar o alvo, sem arranque nem parada seca
const ALERT := 520.0         # inimigo atento até aqui segura a câmera de sempre
const CALM := 1.2            # segundos de sossego antes de subir de novo
var game: Node
var lift := 0.0              # quanto subiu, contínuo
var _speed := 0.0
var _applied := 0.0          # pixels inteiros já somados na câmera
var _calm := 0.0
var _last := Vector2.INF


static func on() -> bool:
	return "--camera-fixa" not in OS.get_cmdline_user_args() and Arte3D2D.on("camera_norte")


func _ready() -> void:
	name = "CameraNorte"
	process_mode = Node.PROCESS_MODE_ALWAYS   # um diálogo pausa o mundo, e a câmera precisa voltar com ele aberto


func _exit_tree() -> void:
	_apply(0.0)


func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player): return
	if get_tree().paused and not _talking(): return   # caderno, mapa, menu: nada se mexe por trás
	delta = minf(delta, .05)
	_calm = 0.0 if busy() else _calm + delta
	var spot: Vector2 = game.player.global_position
	var goal := goal_at(spot) if _calm >= CALM else 0.0
	if _last == Vector2.INF or spot.distance_to(_last) > 200.0:   # renasceu, entrou ou saiu de uma casa: a tela já corta
		lift = goal
		_speed = 0.0
	_last = spot
	# Mola amortecida: acelera e freia aos poucos.
	var pull := 2.0 / SMOOTH
	var gap := lift - goal
	var push := (_speed + pull * gap) * delta
	var fade := exp(-pull * delta)
	_speed = (_speed - pull * push) * fade
	lift = goal + (gap + push) * fade
	if absf(lift - goal) < .3 and absf(_speed) < 1.0: lift = goal
	_apply(roundf(lift))


## Quanto a câmera deve subir com o Senu neste ponto, sem nada acontecendo em volta.
static func goal_at(point: Vector2) -> float:
	var best := INF
	for exit: Vector2 in EXITS:
		var away := point - PortLayout.iso(exit)
		best = minf(best, Vector2(away.x, away.y * 2.0).length())
	return RISE * smoothstep(FAR, NEAR, best)


## Alguma coisa pede a câmera de sempre?
func busy() -> bool:
	var player: Node2D = game.player
	if _talking() or game.opening_active or game.respawning or game.house_busy or game.inside_house != "" or game.at_sea or game.sea_busy or game.get_meta("swimming", false): return true
	if player.dead or not player.controls_enabled: return true
	var camera := player.get_node_or_null("IsometricCamera") as Camera2D
	if camera == null or camera.top_level or not camera.is_current(): return true
	# Os três sinos começaram a soar e o selo ainda não veio.
	if not game.store.data["puzzles"]["bells"].is_empty() and not game.store.data["flags"]["seal_bells"]: return true
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is VeilEnemy and not enemy.dead and enemy.state != VeilEnemy.State.WAIT and enemy.state != VeilEnemy.State.DEAD and enemy.global_position.distance_to(player.global_position) < ALERT: return true
	return false


func _talking() -> bool:
	return is_instance_valid(game.hud) and game.hud.overlay == "dialog"


func _apply(pixels: float) -> void:
	if pixels == _applied or game == null or not is_instance_valid(game.player): return
	var camera := game.player.get_node_or_null("IsometricCamera") as Camera2D
	if camera == null: return
	camera.offset.y -= pixels - _applied
	_applied = pixels
