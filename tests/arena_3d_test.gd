extends SceneTree

const Demo = preload("res://scenes/art/arena_3d/demo.tscn")
const Stage = preload("res://scripts/art/arena_3d/stage.gd")
const Fx = preload("res://scripts/actors/combat_fx.gd")
const State = VeilEnemy.State
const Result = SenuPlayer.AttackResult
var arena: Node
var player: SenuPlayer
var enemy: VeilEnemy
var checks := 0
var failures := 0
var outcomes: Array[int] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	root.mode = Window.MODE_MINIMIZED
	arena = Demo.instantiate()
	root.add_child(arena)
	player = arena.player
	enemy = arena.lancer
	player.attack_resolved.connect(func(_attacker: Node, result: int) -> void: outcomes.append(result))
	await process_frame
	RenderingServer.force_draw(false)
	Fx.hitstop_enabled = false
	_projection_and_cover()
	await _test_enemy_attacks()
	await _test_defenses()
	await _test_player()
	await _test_cover()
	print("ARENA_3D_CHECKS %d/%d" % [checks - failures, checks])
	arena.queue_free()
	await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	quit(0 if failures == 0 else 1)

func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(why)

func _wait(frames: int) -> void:
	for i in range(frames):
		await physics_frame

func _state_is(value: int, limit: int) -> bool:
	for i in range(limit):
		if enemy.state == value:
			return true
		await physics_frame
	return false

func _prepare() -> void:
	arena.reset_round()
	player.global_position = Vector2(278, 219)
	enemy.global_position = Vector2(309, 219)
	player.facing = Vector2.RIGHT
	player.invulnerability_timer = 0.0
	outcomes.clear()

func _projection_and_cover() -> void:
	for mark: Vector2 in [Vector2(38, 81), Vector2(320, 180), Vector2(571, 292)]:
		var projected: Vector2 = arena.stage.camera.unproject_position(Stage.ground(mark))
		_check(projected.distance_to(mark) < .02, "Camera matches the collision plane")
	_check(player.get_viewport() == enemy.get_viewport(), "Actors share the arena viewport")
	_check(arena.stage.is_ancestor_of(arena.player.presentation.model), "Senu is a mesh in the 3D stage")
	_check(arena.stage.is_ancestor_of(arena.lancer.view.model), "Lanceiro is a mesh in the same stage")
	_check(arena.lancer.view.skeleton.find_children("*", "BoneAttachment3D", false, false).size() >= 10,
		"Armor and spear are mounted to bones")

func _test_enemy_attacks() -> void:
	_prepare()
	_check(await _state_is(State.WINDUP, 5), "Enemy locks an attack on approach")
	_check(enemy.attack_pattern == 0 and arena.stage.warning.visible, "Narrow thrust is signaled")
	await _wait(22)
	_check(player.health == 100 and outcomes.is_empty(), "Windup does not damage")
	_check(await _state_is(State.STRIKE, 65), "Thrust entered contact")
	_check(player.health == 83 and outcomes == [Result.HIT], "Thrust hits exactly once for 17")
	_check(absf(arena.lancer.view.sample_time - arena.lancer.Moves.contact_time("light")) < .003,
		"Damage and contact pose share the same physics step")
	_check(await _state_is(State.WINDUP, 125), "Enemy prepares another attack after recovery")
	_check(enemy.attack_pattern == 1 and arena.stage.warning.visible, "Wide sweep is signaled")
	await _wait(42)
	_check(arena.lancer.view.sweep_turn < -.85, "Sweep loads the body away from its target")
	_check(await _state_is(State.STRIKE, 60), "Sweep enters contact")
	_check(player.health == 61 and outcomes == [Result.HIT, Result.HIT], "Sweep hits once for 22")
	await _wait(9)
	_check(arena.lancer.view.sweep_turn > .70, "Sweep follows through in the other direction")
	_check(await _state_is(State.RECOVER, 30), "Sweep ends in recovery")
	_check(not arena.stage.warning.visible and outcomes.size() == 2, "Recovery has no additional damage")

func _test_defenses() -> void:
	_prepare()
	_check(await _state_is(State.WINDUP, 5), "Thrust prepares for dodge")
	while enemy.state == State.WINDUP and enemy.state_timer > .105:
		await physics_frame
	_check(player.try_dodge(), "Normal Senu dodge is accepted")
	_check(await _state_is(State.STRIKE, 16), "Thrust reaches contact during the dodge")
	_check(player.health == 100 and outcomes == [Result.EVADED], "Dodge uses Senu's invulnerability")
	_prepare()
	_check(await _state_is(State.WINDUP, 5), "Thrust prepares for parry")
	while enemy.state == State.WINDUP and enemy.state_timer > .075:
		await physics_frame
	_check(player.try_parry(), "Normal Senu parry is accepted")
	_check(await _state_is(State.STAGGER, 16), "Parrying staggers the lanceiro")
	_check(player.health == 100 and outcomes == [Result.PERFECT_PARRY], "Perfect parry resolves once")
	_check(player.try_power(), "Parry permits Senu's riposte")
	await _wait(17)
	_check(enemy.health == 73, "Riposte hits the staggered enemy for 62")

func _test_player() -> void:
	_prepare()
	_check(player.equip_weapon(1), "Daggers are available in the arena")
	_check(player.try_attack(), "One J animation is accepted")
	await _wait(20)
	_check(enemy.health == 115, "Daggers land both authored cuts for 20 total")
	_prepare()
	_check(player.equip_weapon(2), "Chave-Lança is available in the arena")
	_check(player.try_attack(true), "Heavy Chave-Lança attack is accepted")
	await _wait(44)
	_check(enemy.health < 115 and enemy.state == State.STAGGER, "Heavy attack damages and staggers")
	enemy.receive_hit(999, player.position, true)
	await _wait(80)
	_check(is_instance_valid(enemy) and enemy.dead and enemy.collision_layer == 0, "Defeated enemy remains resettable and clears collision")
	_check(arena.lancer.view.clip == "death", "Defeat plays the full body fall")
	arena.reset_round()
	_check(not enemy.dead and enemy.health == 135 and player.health == 100, "Round reset restores both fighters")
	_check(player.position == arena.SPAWN and enemy.position == arena.ENEMY_SPAWN, "Round reset restores both positions")

func _test_cover() -> void:
	arena.reset_round()
	player.position = Vector2(446, 157)
	enemy.position = Vector2(499, 157)
	await physics_frame
	var ray := PhysicsRayQueryParameters2D.create(player.position, enemy.position, 1)
	_check(not player.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "Obelisk footprint blocks the combat ray")
	player.facing = Vector2.RIGHT
	_check(player.try_attack(), "Senu can swing near cover")
	await _wait(34)
	_check(enemy.health == enemy.max_health, "Senu cannot hit through the obelisk")
	arena.reset_round()
	enemy.set_physics_process(false)
	player.position = Vector2(116, 162)
	Input.action_press("move_right")
	await _wait(30)
	Input.action_release("move_right")
	_check(player.position.x > 117 and player.position.x < 137, "Senu runs into the crate footprint")
