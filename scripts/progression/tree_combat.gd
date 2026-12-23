extends RefCounted
## Fase 5, entrega 2 (16/12/2026): os efeitos da árvore de 73 nós no combate e nos glifos.
## Regras puras chamadas por ganchos pequenos em player.gd e port_demo.gd. Os 13 nós antigos
## continuam com os valores de antes; tudo aqui é neutro sem as emanações novas.

const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const GlyphStatus = preload("res://scripts/actors/glyph_status.gd")

const SCALE_BY_GLYPH := {"sekhmet": "fire_scale", "hapi": "water_scale", "thoth": "mind_scale", "apep": "shadow_scale"}
const LAST_BREATH_SHARE := .3
const ECHO_GUARD_TIME := 3.0
const ECHO_GUARD_COOLDOWN := 10.0
const MERCURY_ECHO_DELAY := .3
const MERCURY_ECHO_SHARE := .5
const SHADOW_MARK_SCALE := 1.15
const SHADOW_MARK_TIME := 6.0
const FIRE_SPREAD_RADIUS := 30.0
const NOUS_KILLS := 20

## Dano do glifo com o multiplicador da árvore para o tipo (fogo, água, mente, sombra).
static func glyph_scaled(amount: int, glyph: String, tree: Dictionary) -> int:
	if amount <= 0 or not SCALE_BY_GLYPH.has(glyph): return amount
	var scale := float(tree.get(SCALE_BY_GLYPH[glyph], 1.0))
	return amount if is_equal_approx(scale, 1.0) else maxi(1, roundi(amount * scale))

## Thoth: o desequilíbrio chega no acerto que a árvore diz (3 sem a Pena de Thoth).
static func mind_stagger(glyph: String, body: Node, tree: Dictionary) -> bool:
	if glyph != "thoth" or body == null: return false
	var needed := maxi(1, int(tree.get("mind_stagger_hits", Inscriptions.MIND_HITS)))
	var hits := int(body.get_meta("glyph_mind_hits", 0)) + 1
	body.set_meta("glyph_mind_hits", 0 if hits >= needed else hits)
	return hits >= needed

## Marca da sombra (Eclipse): +15% de todo dano enquanto a marca dura.
static func marked_scaled(amount: int, body: Node) -> int:
	if amount <= 0 or body == null: return amount
	var until := float(body.get_meta("shadow_mark_until", -1.0))
	if until < Time.get_ticks_msec() / 1000.0: return amount
	return maxi(1, roundi(amount * SHADOW_MARK_SCALE))

## Guarda rompida: golpe pesado desequilibra até chefes com a resistência ativa.
static func before_hit(body: Node, heavy: bool, tree: Dictionary) -> void:
	if heavy and bool(tree.get("guard_break", false)) and body.get("_stagger_resistance_timer") != null:
		body.set("_stagger_resistance_timer", 0.0)

## Depois do acerto e dos efeitos do glifo: o que a árvore acrescenta.
static func after_hit(player: Node, body: Node, glyph: String, dealt: int, stagger: bool, heavy: bool, finisher: bool, tree: Dictionary) -> void:
	if body == null or not is_instance_valid(body): return
	var alive := not bool(body.get("dead"))
	var status: Node = body.get_node_or_null(GlyphStatus.NODE_NAME)
	match glyph:
		"sekhmet":
			if alive and status != null:
				# Fúria de Sekhmet: tiques a mais. Chama no combo: o golpe final queima em dobro.
				status.burn_left += int(float(tree.get("burn_duration_bonus", 0.0)) / GlyphStatus.BURN_STEP)
				if finisher and bool(tree.get("fire_combo", false)):
					status.burn_damage *= 2
			if heavy and bool(tree.get("fire_heavy", false)):
				_spread_fire(body, maxi(1, roundi(dealt * Inscriptions.BURN_SHARE)))
		"hapi":
			if alive and status != null and status.slow_left > 0.0:
				status.slow_left *= float(tree.get("slow_duration_scale", 1.0))
		"apep":
			if bool(tree.get("shadow_mark", false)):
				body.set_meta("shadow_mark_until", Time.get_ticks_msec() / 1000.0 + SHADOW_MARK_TIME)
	if alive and stagger and float(tree.get("mind_stagger_time", 0.0)) > 0.0 and glyph == "thoth" and body.get("state_timer") != null:
		body.set("state_timer", float(body.get("state_timer")) + float(tree["mind_stagger_time"]))
	var steal := float(tree.get("lifesteal", 0.0))
	if steal > 0.0 and dealt > 0:
		heal(player, maxi(1, roundi(dealt * steal)))

## Golpe incendiário: a queimadura passa aos vizinhos do alvo.
static func _spread_fire(body: Node, damage: int) -> void:
	if not body is Node2D or not body.is_inside_tree(): return
	for other in body.get_tree().get_nodes_in_group("enemies"):
		if other == body or not other is Node2D or bool(other.get("dead")): continue
		if (other as Node2D).global_position.distance_to((body as Node2D).global_position) <= FIRE_SPREAD_RADIUS:
			GlyphStatus.of(other).burn(damage)

static func heal(player: Node, amount: int) -> void:
	var before := int(player.get("health"))
	player.set("health", mini(int(player.get("max_health")), before + amount))
	if int(player.get("health")) != before: player.emit_signal("stats_changed")

## Coroa do Nono Véu: em vez de cair, a vida volta a 30% (uma vez até a próxima torre).
static func last_breath_health(tree: Dictionary, max_health: int, used: bool) -> int:
	if used or not bool(tree.get("last_breath", false)): return 0
	return maxi(1, roundi(max_health * LAST_BREATH_SHARE))

## Selo de Mercúrio pela árvore: dano, alvos e recarga.
static func mercury_damage(tree: Dictionary) -> int:
	return int(tree.get("mercury_damage", 32)) + int(tree.get("mercury_damage_bonus", 0))

static func mercury_cooldown(tree: Dictionary) -> float:
	return float(tree.get("mercury_cooldown", 8.0)) * float(tree.get("mercury_cooldown_scale", 1.0))

static func mercury_charges(tree: Dictionary) -> int:
	return maxi(1, int(tree.get("mercury_charges", 1)))

## Visão do véu: a cada 20 inimigos vencidos na jornada, Nous a mais.
static func nous_for_kill(tree: Dictionary, kills: int) -> int:
	var bonus := int(tree.get("nous_drop_bonus", 0))
	return bonus if bonus > 0 and kills > 0 and kills % NOUS_KILLS == 0 else 0
