extends SceneTree
## Senu 3D+2D na campanha (scripts/actors/senu_3d2d_view.gd): clipes por arma, contato do clipe = dano do jogo,
## buffer de comando, esquiva que cancela a recuperação, hitstop local e a chave --senu-antigo.
## Uso: godot --headless --path . -s res://tests/senu_3d2d_campanha_test.gd -- --qa

const View := preload("res://scripts/actors/senu_3d2d_view.gd")
const Arte3D2D := preload("res://scripts/core/arte_3d2d.gd")
const CombatFxScript := preload("res://scripts/actors/combat_fx.gd")
const STEP := 1.0 / 60.0

var failures: Array[String] = []
var checks := 0
var fallbacks: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	for action: String in ["move_left", "move_right", "move_up", "move_down", "attack", "heavy_attack", "dodge", "parry", "switch_weapon", "weapon_power", "interact"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	Arte3D2D.set_on("senu", true)
	_check_atlases()
	var world := Node2D.new()
	root.add_child(world)
	var player := SenuPlayer.new()
	world.add_child(player)
	player.set_physics_process(false)
	for i in player.weapon_unlocked.size():
		player.weapon_unlocked[i] = true
	var enemy := VeilEnemy.new()
	enemy.target = player
	enemy.position = Vector2(26, 0)
	world.add_child(enemy)
	enemy.set_physics_process(false)
	await physics_frame
	player.invulnerability_timer = 0.0
	player.facing = Vector2.RIGHT

	for index in player.weapons.size():
		var category: String = player.weapons[index].category
		player.reset_at(Vector2.ZERO)
		player.invulnerability_timer = 0.0
		check(player.equip_weapon(index), "Equipa %s" % category)
		await _contact_matches(player, enemy, category, false)
		await _contact_matches(player, enemy, category, true)
		_states_have_clips(player, category)

	await _buffer_and_cancel(player, enemy)
	await _local_hitstop(player, enemy)

	# Chave desligada: player.gd volta ao sprite antigo (o adaptador não é usado).
	Arte3D2D.set_on("senu", false)
	check(not CombatFxScript.local_hitstop(), "--senu-antigo volta ao hitstop global")
	player.reset_at(Vector2.ZERO)
	check(not player.try_attack() or player._buffered.is_empty(), "--senu-antigo não guarda comandos")
	Arte3D2D.set_on("senu", true)

	print("SENU 3D2D CAMPANHA FALLBACKS: ", fallbacks)
	print("SENU 3D2D CAMPANHA CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(1 if not failures.is_empty() else 0)


func _check_atlases() -> void:
	var needed := {
		"senu_3d2d_v1_comum": ["andar", "aparo", "dano", "morte", "pegar", "interagir", "meditar"],
		"senu_3d2d_v1_adagas": ["repouso", "andar", "corrida", "golpe_1", "golpe_2", "pesado", "poder", "esquiva", "aparo", "dano", "morte", "pegar", "interagir", "meditar"],
		"senu_3d2d_v1_lanca_comum": ["andar", "aparo", "dano", "morte", "pegar", "interagir", "meditar"],
		"senu_3d2d_v1_mar": ["nado", "boiar", "mergulho", "embarcar", "desembarcar"],
	}
	for name: String in needed:
		var sheet = View.sheet(name)
		check(sheet != null, "Atlas %s existe" % name)
		if sheet == null:
			continue
		for clip: String in needed[name]:
			check(sheet.has_clip(clip), "%s tem %s" % [name, clip])
			if not sheet.has_clip(clip):
				continue
			for d in 8:
				var cel: Array = sheet.cel(clip, d, 0)
				check((cel[0] as Rect2).size.x > 4 and (cel[0] as Rect2).size.y > 4, "%s %s direção %d desenhada" % [name, clip, d])
		if name == "senu_3d2d_v1_adagas":
			check(sheet.event_time("golpe_1", "contato_2") > sheet.event_time("golpe_1", "contato"), "Adagas: dois cortes no clipe leve")


## Avança o jogo quadro a quadro e confere que, no quadro em que o dano acontece, o adaptador mostra o contato.
func _contact_matches(player: SenuPlayer, enemy: VeilEnemy, category: String, heavy: bool) -> void:
	player.attack_timer = 0.0
	player._combo_timer = 0.0
	enemy.health = enemy.max_health
	enemy.dead = false
	var view := View.new()
	view.sample(player)
	check(player.try_attack(heavy), "%s %s aceito" % [category, "pesado" if heavy else "leve"])
	var info: Dictionary = view.sample(player)
	var expected := "pesado" if heavy else "golpe_1"
	check(info["clip"] == expected, "%s: golpe começa no clipe %s (veio %s)" % [category, expected, info["clip"]])
	var sheet = View.sheet(info["sheet"]) if not str(info["sheet"]).is_empty() else null
	if sheet == null:
		fallbacks.append("%s %s" % [category, expected])
		return
	var contact: float = sheet.event_time(expected, "contato")
	var health := enemy.health
	var at_damage := -1.0
	for i in 120:
		player._physics_process(STEP)
		player.freeze = 0.0
		var sample: Dictionary = view.sample(player)
		if enemy.health < health and at_damage < 0.0:
			at_damage = sample["time"]
		if player.attack_timer <= 0.0:
			break
	check(at_damage >= 0.0, "%s %s: o golpe acerta" % [category, expected])
	check(absf(at_damage - contact) <= STEP * 1.6, "%s %s: dano no quadro de contato do clipe (%.3f x %.3f)" % [category, expected, at_damage, contact])


func _states_have_clips(player: SenuPlayer, category: String) -> void:
	var view := View.new()
	var states := {
		"repouso": func(): pass,
		"andar": func(): player._visual_speed = 30.0; player.is_sprinting = false,
		"corrida": func(): player._visual_speed = 90.0; player.is_sprinting = true,
		"esquiva": func(): player._dodge_timer = .2; player._shadow_finish = false,
		"aparo": func(): player.parry_timer = .1,
		"dano": func(): player._hurt_visual = .1,
		"morte": func(): player.dead = true,
		"pegar": func(): player.play_gesture("pegar", .6),
		"meditar": func(): player.play_gesture("meditar", 1.6),
	}
	for clip: String in states:
		player.reset_at(Vector2.ZERO)
		player.invulnerability_timer = 0.0
		player._visual_speed = 0.0
		player.gesture = ""
		states[clip].call()
		var info: Dictionary = view.sample(player)
		check(info["clip"] == clip, "%s: estado %s vira o clipe %s (veio %s)" % [category, clip, clip, info["clip"]])
		if str(info["sheet"]).is_empty():
			fallbacks.append("%s %s" % [category, clip])
	player.reset_at(Vector2.ZERO)


func _buffer_and_cancel(player: SenuPlayer, enemy: VeilEnemy) -> void:
	player.reset_at(Vector2.ZERO)
	player.invulnerability_timer = 0.0
	player.equip_weapon(0)
	enemy.health = enemy.max_health
	check(player.try_attack(), "Primeiro golpe")
	# Aperta de novo a 100 ms do fim: fica guardado e sai sozinho.
	while player.attack_timer > .10:
		player._physics_process(STEP)
	player._buffer_if_refused("attack", player.try_attack(), false)
	check(player._buffered == "attack", "Golpe apertado cedo fica no buffer")
	var started := false
	for i in 12:
		var before := player.attack_timer
		player._physics_process(STEP)
		if player.attack_timer > before:
			started = true
			break
	check(started, "Golpe do buffer sai assim que Senu pode agir")
	player.reset_at(Vector2.ZERO)
	check(player.try_attack(), "Golpe para testar o buffer vencido")
	while player.attack_timer > .30:
		player._physics_process(STEP)
	player.attack_timer = .30
	player._hit_delay = .2
	player._buffer_if_refused("parry", player.try_parry(), false)
	for i in 30:
		player._physics_process(STEP)
	check(player.parry_timer <= 0.0 and player._buffered.is_empty(), "Comando guardado vence depois de ~140 ms")

	# Esquiva: não cancela antes do contato; cancela a recuperação depois dele.
	player.reset_at(Vector2.ZERO)
	player.invulnerability_timer = 0.0
	player.dodge_cooldown_remaining = 0.0
	check(player.try_attack(true), "Golpe pesado")
	check(not player.try_dodge(), "Esquiva não corta o golpe antes do contato")
	while player._hit_delay >= 0.0:
		player._physics_process(STEP)
	check(player.attack_timer > .1, "Ainda em recuperação depois do contato")
	player.dodge_cooldown_remaining = 0.0
	check(player.try_dodge(), "Esquiva cancela a recuperação depois do contato")
	check(player.attack_timer <= 0.0 and player._dodge_timer > 0.0, "Recuperação cancelada pela esquiva")


func _local_hitstop(player: SenuPlayer, enemy: VeilEnemy) -> void:
	player.reset_at(Vector2.ZERO)
	player.equip_weapon(0)
	player.facing = Vector2.RIGHT
	enemy.health = enemy.max_health
	enemy.dead = false
	var other := VeilEnemy.new()
	other.target = player
	other.position = Vector2(-160, 0)
	player.get_parent().add_child(other)
	other.set_physics_process(false)
	await physics_frame
	var scale := Engine.time_scale
	check(player.try_attack(), "Golpe para o hitstop")
	player._apply_attack()
	check(player.freeze > 0.0 and enemy.freeze > 0.0, "Hitstop para Senu e o alvo")
	check(other.freeze <= 0.0 and is_equal_approx(Engine.time_scale, scale), "Hitstop não para o resto do mundo")
	var timer := player.attack_timer
	player._physics_process(STEP)
	check(is_equal_approx(player.attack_timer, timer), "Senu congelado não avança o golpe")
	CombatFxScript.end_hitstop()
	other.queue_free()
