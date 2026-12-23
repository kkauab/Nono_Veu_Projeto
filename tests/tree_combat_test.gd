extends SceneTree
## Fase 5, entrega 2: os efeitos novos da árvore no combate e nos glifos, num mundo isolado.
## Sem cena principal nem save real (só dados em memória).

const Inputs = preload("res://scripts/core/input_bindings.gd")
const CombatFx = preload("res://scripts/actors/combat_fx.gd")
const TreeCombat = preload("res://scripts/progression/tree_combat.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const GlyphStatus = preload("res://scripts/actors/glyph_status.gd")

class TreeTarget extends StaticBody2D:
	var health: int = 400
	var max_health: int = 400
	var dead: bool = false
	var is_boss: bool = false
	var move_speed: float = 40.0
	var hits: Array[int] = []
	var staggers: Array[bool] = []
	func _ready() -> void:
		add_to_group("enemies")
		collision_layer = 4
		collision_mask = 0
		var shape := CircleShape2D.new()
		shape.radius = 7.0
		var collider := CollisionShape2D.new()
		collider.shape = shape
		add_child(collider)
	func receive_hit(amount: int, _from: Vector2, stagger: bool = false) -> void:
		hits.append(amount)
		staggers.append(stagger)
		health -= amount
		dead = health <= 0

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	Inputs.install()
	CombatFx.hitstop_enabled = false
	await _check_attacks_and_defense()
	await _check_seal()
	await _check_glyphs()
	_check_world_rules()
	CombatFx.hitstop_enabled = true
	CombatFx.end_hitstop()
	print("TREE COMBAT checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _world() -> Node2D:
	var world := Node2D.new()
	root.add_child(world)
	return world

func _player(world: Node2D) -> SenuPlayer:
	var player := SenuPlayer.new()
	world.add_child(player)
	player.set_physics_process(false)
	player._fx.set_physics_process(false)
	return player

func _target(world: Node2D, at: Vector2) -> TreeTarget:
	var target := TreeTarget.new()
	target.position = at
	world.add_child(target)
	return target

func _ready_attack(player: SenuPlayer) -> void:
	player.attack_timer = 0.0
	player._hit_delay = -1.0
	player._second_hit_delay = -1.0

func _fresh(player: SenuPlayer, skills: Array) -> void:
	player.reset_at(Vector2.ZERO)
	player.configure_skills(skills)
	player.heal_full()
	player.invulnerability_timer = 0.0

func _check_attacks_and_defense() -> void:
	var world := _world()
	var player := _player(world)
	var enemy := _target(world, Vector2(28, 0))
	await physics_frame
	_fresh(player, ["vontade", "braco_montu", "rigor", "tempera"])
	var combo: Array[int] = []
	for i in range(3):
		_ready_attack(player)
		player.try_attack()
		combo.append(player._attack_damage)
	check(combo == [22, 22, 35], "Rigor e Têmpera somam +8 ao golpe final do combo (%s)" % [combo])
	_fresh(player, ["ritmo_lamina", "rigor"])
	combo.clear()
	for i in range(3):
		_ready_attack(player)
		player.try_attack()
		combo.append(player._attack_damage)
	check(combo == [22, 22, 39], "Ritmo da lâmina (+8) e Rigor (+4) se somam (%s)" % [combo])
	# Riposta: Balança de Maat +15 depois do aparo.
	_fresh(player, ["balanca_maat"])
	player.facing = Vector2.RIGHT
	player.try_parry()
	player.receive_attack(20, enemy.position, enemy)
	_ready_attack(player)
	player.try_power()
	check(player._attack_damage == 77, "Balança de Maat: riposta perfeita 62 + 15 (%d)" % player._attack_damage)
	_fresh(player, ["contra_ataque_agil", "balanca_maat"])
	player.facing = Vector2.RIGHT
	player.try_parry()
	player.receive_attack(20, enemy.position, enemy)
	_ready_attack(player)
	player.try_power()
	check(player._attack_damage == 77, "Os +12 do Contra-ataque ágil não entram na riposta (%d)" % player._attack_damage)
	# Aparo preciso mais longo.
	_fresh(player, ["balanca_maat", "pena_na_balanca"])
	player.facing = Vector2.RIGHT
	player.try_parry()
	player.parry_timer = player.parry_window - .17
	check(player.receive_attack(20, enemy.position, enemy) == SenuPlayer.AttackResult.PERFECT_PARRY, "Balança + Pena: aparo aos 0,17 s ainda é preciso")
	_fresh(player, [])
	player.facing = Vector2.RIGHT
	player.try_parry()
	player.parry_timer = player.parry_window - .17
	check(player.receive_attack(20, enemy.position, enemy) == SenuPlayer.AttackResult.PARRIED, "Sem a árvore, aparo aos 0,17 s não é preciso")
	# Verdade: o aparo devolve dano ao agressor.
	_fresh(player, ["verdade"])
	enemy.hits.clear()
	player.facing = Vector2.RIGHT
	player.try_parry()
	player.receive_attack(20, enemy.position, enemy)
	check(10 in enemy.hits, "Verdade: aparar devolve 10 ao agressor (%s)" % [enemy.hits])
	# Proteção somada e limitada.
	_fresh(player, ["pele_alabastro", "ordem"])
	player.receive_hit(20, enemy.position)
	check(player.health == 84, "Pele (15%%) + Ordem (5%%): 20 de dano viram 16 (%d)" % (100 - player.health))
	# Coroa: último fôlego uma vez por torre.
	_fresh(player, ["coroa_nono_veu"])
	player.receive_hit(500, enemy.position)
	check(not player.dead and player.health == 30, "Coroa do Nono Véu: a vida volta a 30%% em vez de cair (%d)" % player.health)
	player.invulnerability_timer = 0.0
	player.receive_hit(500, enemy.position)
	check(player.dead, "O último fôlego vale uma vez só")
	player.dead = false
	player.heal_full()
	player.invulnerability_timer = 0.0
	player.receive_hit(500, enemy.position)
	check(not player.dead and player.health == 30, "Curar na torre devolve o último fôlego")
	player.dead = false
	# Lua de Khonsu: o eco da esquiva absorve um golpe, com recarga de 10 s.
	_fresh(player, ["lua_khonsu"])
	player.try_dodge()
	player.invulnerability_timer = 0.0
	check(player.receive_attack(30, enemy.position, enemy) == SenuPlayer.AttackResult.EVADED and player.health == 100, "Eco da lua absorve o golpe depois da esquiva")
	player.invulnerability_timer = 0.0
	player.dodge_cooldown_remaining = 0.0
	player._dodge_timer = 0.0
	player.try_dodge()
	player.invulnerability_timer = 0.0
	check(player.receive_attack(30, enemy.position, enemy) == SenuPlayer.AttackResult.HIT, "Na recarga de 10 s o eco não volta")
	world.queue_free()
	await process_frame

func _check_seal() -> void:
	var world := _world()
	var player := _player(world)
	await physics_frame
	_fresh(player, ["selo_mercurio", "selo_hermes", "selo_pesado"])
	check(player.seal_charges == 2, "Selo de Hermes: duas cargas")
	check(player.try_seal(), "Primeira carga")
	var shots := get_nodes_in_group("mercury_projectiles")
	check(not shots.is_empty() and int(shots.back().damage) == 44, "Selo pesado: 32 + 12 de dano")
	player.attack_timer = 0.0
	check(player.try_seal(), "Segunda carga sai antes da recarga")
	player.attack_timer = 0.0
	check(not player.try_seal(), "Sem cargas, o selo espera")
	player._tick_seal(8.1)
	check(player.seal_charges == 1 and player.seal_cooldown_remaining > 0.0, "A recarga devolve uma carga e segue para a outra")
	player._tick_seal(8.1)
	check(player.seal_charges == 2 and player.seal_cooldown_remaining == 0.0, "Com as duas cargas, a recarga para")
	_fresh(player, ["selo_mercurio", "mercurio_veloz"])
	player.try_seal()
	check(is_equal_approx(player.seal_cooldown_remaining, 8.0 * .85), "Mercúrio veloz: recarga 15% menor")
	_fresh(player, ["selo_mercurio"])
	player.try_seal()
	check(player.seal_charges == 0 and is_equal_approx(player.seal_cooldown_remaining, 8.0), "Sem a árvore nova o selo é como antes")
	for shot in get_nodes_in_group("mercury_projectiles"): shot.queue_free()
	await process_frame
	_fresh(player, ["selo_mercurio", "eco_do_selo"])
	player.try_seal()
	await create_timer(TreeCombat.MERCURY_ECHO_DELAY + .1).timeout
	var echoes := get_nodes_in_group("mercury_projectiles").filter(func(n): return not n.is_queued_for_deletion())
	check(echoes.size() == 2 and int(echoes.back().damage) == 16, "Eco do selo: um segundo selo com metade do dano (%d)" % echoes.size())
	world.queue_free()
	await process_frame

func _check_glyphs() -> void:
	var world := _world()
	var player := _player(world)
	var enemy := _target(world, Vector2(20, 0))
	var other := _target(world, Vector2(36, 0))
	await physics_frame
	var khopesh: String = player.equipped_weapon().id
	_fresh(player, ["furia_sekhmet"])
	player.weapon_glyph = {khopesh: "sekhmet"}
	player._damage_enemy(enemy, 20, false, player.global_position)
	check(enemy.hits.back() == 24, "Fúria de Sekhmet: fogo +20%% (%d)" % enemy.hits.back())
	var status: Node = enemy.get_node_or_null(GlyphStatus.NODE_NAME)
	check(status != null and status.burn_left == GlyphStatus.BURN_TICKS + 4, "Fúria de Sekhmet: queimadura 2 s mais longa")
	_fresh(player, ["golpe_incendiario"])
	player._tree_heavy = true
	player._damage_enemy(enemy, 20, true, player.global_position)
	player._tree_heavy = false
	var spread: Node = other.get_node_or_null(GlyphStatus.NODE_NAME)
	check(spread != null and spread.burn_left > 0, "Golpe incendiário passa a queimadura ao vizinho")
	enemy.get_node(GlyphStatus.NODE_NAME).free()
	other.get_node(GlyphStatus.NODE_NAME).free()
	_fresh(player, ["cheia_hapi"])
	player.weapon_glyph = {khopesh: "hapi"}
	player._damage_enemy(enemy, 20, false, player.global_position)
	status = enemy.get_node_or_null(GlyphStatus.NODE_NAME)
	check(status != null and is_equal_approx(status.slow_left, GlyphStatus.SLOW_TIME * 1.5) and enemy.hits.back() == 22, "Cheia de Hapi: lentidão 50% maior e água +10%")
	status.free()
	_fresh(player, ["pena_thoth"])
	player.weapon_glyph = {khopesh: "thoth"}
	enemy.set_meta("glyph_mind_hits", 0)
	enemy.staggers.clear()
	for i in range(2): player._damage_enemy(enemy, 10, false, player.global_position)
	check(enemy.staggers == [false, true], "Pena de Thoth: desequilíbrio no 2º acerto (%s)" % [enemy.staggers])
	_fresh(player, [])
	enemy.set_meta("glyph_mind_hits", 0)
	enemy.staggers.clear()
	for i in range(3): player._damage_enemy(enemy, 10, false, player.global_position)
	check(enemy.staggers == [false, false, true], "Sem a árvore, a mente segue no 3º acerto")
	_fresh(player, ["eclipse"])
	player.weapon_glyph = {khopesh: "apep"}
	player._damage_enemy(enemy, 20, false, player.global_position)
	player.weapon_glyph = {}
	player._damage_enemy(enemy, 20, false, player.global_position)
	check(enemy.hits.back() == 23, "Eclipse: a marca da sombra dá +15%% a qualquer golpe (%d)" % enemy.hits.back())
	_fresh(player, ["serpente_da_noite"])
	player.health = 50
	player._damage_enemy(other, 50, false, player.global_position)
	check(player.health == 52, "Serpente da noite: 4%% do dano volta em vida (%d)" % player.health)
	world.queue_free()
	await process_frame

func _check_world_rules() -> void:
	var data := SaveStore.fresh_data()
	data["purchases"] = {"jarro_balsamo": 1}
	check(Shop.capacity(data, "balsamo") == 1, "Um jarro comprado sem a árvore")
	data["skills"] = ["materia", "pedra_limiar", "jarro_extra"]
	check(Shop.capacity(data, "balsamo") == 2, "Jarro a mais soma um jarro")
	data["purchases"] = {}
	check(Shop.capacity(data, "balsamo") == 0, "Sem jarro comprado, a folha não dá jarro sozinha")
	check(Shop.valid_state({"jarro_balsamo": 1}, {"balsamo": 2}, ["materia", "pedra_limiar", "jarro_extra"]), "O save aceita a carga a mais com a folha")
	check(not Shop.valid_state({"jarro_balsamo": 1}, {"balsamo": 2}), "Sem a folha, duas cargas com um jarro são recusadas")
	var tree := {"nous_drop_bonus": 1}
	check(TreeCombat.nous_for_kill(tree, 20) == 1 and TreeCombat.nous_for_kill(tree, 19) == 0 and TreeCombat.nous_for_kill({}, 20) == 0, "Visão do véu: +1 Nous a cada 20 vencidos")
