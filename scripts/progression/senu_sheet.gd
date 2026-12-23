extends RefCounted
## Ficha de status de Senu (página "Senu" do caderno de pausa, 15/12/2026).
##
## Devolve as linhas por seção a partir dos dados reais do jogo (player + save); a página só as
## desenha. Próximas fases acrescentam entradas aqui sem refazer a página. Regra de descoberta:
## uma linha só existe quando há dado no jogo — nada de "—" nem de linha vazia.
##
## Formato: [{"id": "corpo", "title": "CORPO", "rows": [[rótulo, valor, detalhe], ...]}, ...]

const Economy = preload("res://scripts/economy/economy.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Skills = preload("res://scripts/progression/skill_catalog.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")
const Families = preload("res://scripts/progression/weapon_families.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")

const BRANCHES := {"vontade": "Vontade", "materia": "Matéria", "intelecto": "Intelecto"}
## Campos previstos para fases futuras: aparecem quando a arma (ou o save) trouxer o dado.
## Família (fase 3), inscrição e tipo de dano (fase 4) já têm dados próprios: ver weapon(),
## weapon_families.gd e weapon_inscriptions.gd.
const FUTURE_WEAPON_FIELDS := []
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")

static func sections(player: Node, data: Dictionary) -> Array:
	var result := [body(player, data), weapon(player, data), build(data)]
	return result.filter(func(section): return not section["rows"].is_empty())

static func _num(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".").replace(".", ",")

static func _parts(pairs: Array) -> String:
	var shown: Array[String] = []
	for pair in pairs:
		if int(pair[1]) != 0: shown.append("%s %+d" % [pair[0], int(pair[1])])
	return " · ".join(shown)

static func body(player: Node, data: Dictionary) -> Dictionary:
	var rows := []
	var level := Economy.level(data)
	var progress := Economy.level_progress(Economy.xp(data))
	rows.append(["Nível", str(level), "máximo" if level >= Economy.MAX_LEVEL else "XP %d / %d" % [progress.x, progress.y]])
	var effects := Skills.effects(data.get("skills", []))
	var origin := _parts([["nível", Economy.health_bonus(level)], ["árvore", int(effects["health_bonus"])], ["amuleto", Shop.health_bonus(data)]])
	rows.append(["Vida máxima", str(player.max_health), "base 100" + (" · " + origin if origin != "" else "")])
	var reduction := float(effects["damage_reduction"])
	if reduction > 0.0: rows.append(["Proteção", "%d%%" % roundi(reduction * 100.0), "Pele de alabastro"])
	rows.append(["Esquiva", "%s s" % _num(player.dodge_cooldown), "protege %s s" % _num(player.dodge_invulnerability)])
	var capacity := Shop.capacity(data, "balsamo")
	if capacity > 0: rows.append(["Bálsamos", "%d / %d" % [Shop.charges(data, "balsamo"), capacity], "cura %d" % Shop.balm_heal(data)])
	for extra in data.get("souls", []) if data.get("souls") is Array else []:
		rows.append(["Alma", Souls.title(str(extra)), ""])
	if data.get("resistances") is Dictionary:
		for kind in data["resistances"]: rows.append(["Resistência", "%s %s" % [kind, str(data["resistances"][kind])], ""])
	return {"id": "corpo", "title": "CORPO", "rows": rows}

static func weapon_title(player: Node, data: Dictionary) -> String:
	var definition = player.equipped_weapon()
	var level := Tower.forge_level(data, definition.id)
	return Families.display_name(data, definition) + (" +%d" % level if level > 0 else "")

static func weapon(player: Node, data: Dictionary) -> Dictionary:
	var definition = player.equipped_weapon()
	var rows := []
	rows.append(["Arma", weapon_title(player, data), ""])
	rows.append(["Dano por golpe", str(definition.damage + player.damage_bonus), "a cada %s s · alcance %d" % [_num(definition.attack_interval), roundi(definition.range_px)]])
	rows.append(["Poder", definition.power_name, "recarga %s s" % _num(definition.power_cooldown * float(player.power_cooldown_scale))])
	var effects := Skills.effects(data.get("skills", []))
	var bonus := _parts([["forja", Tower.forge_bonus(data, definition.id)], ["nível", Economy.damage_bonus(Economy.level(data))],
		["árvore", int(effects["damage_bonus"])], ["têmperas", Shop.damage_bonus(data, definition.id)], ["estágio", Families.damage_bonus(data, definition.id)]])
	if bonus != "": rows.append(["Bônus de dano", "+%d" % (player.damage_bonus), bonus])
	# Fase 3: família da arma, estágio, domínio e o que o estágio já trouxe.
	var family := Families.family_name(definition.id)
	if family != "":
		var index := Families.stage(data, definition.id)
		rows.append(["Família", family, "estágio %s de %d" % [Families.roman(index), Families.stage_count(definition.id)]])
		var bar := Families.progress(data, definition.id)
		if bar.y > 0:
			rows.append(["Domínio", "%d / %d" % [bar.x, bar.y], "pleno · eleve na Forja de uma torre" if bar.x >= bar.y else "acertos com esta arma"])
		# Uma linha só, com o ganho mais recente do estágio (o poder no III, a técnica no II).
		var stage := Families.stage_def(definition.id, index)
		var gain := str(stage.get("power", stage.get("technique", "")))
		if gain != "": rows.append(["Estágio " + Families.roman(index), gain, ""])
	# Fase 4: o glifo gravado dá o tipo de dano (uma linha só: a ficha tem altura fixa).
	var glyph := Inscriptions.inscription(data, definition.id)
	rows.append(["Inscrição", Inscriptions.glyph_name(glyph) if glyph != "" else "nenhuma", Inscriptions.matchup(glyph) if glyph != "" else "dano comum · grave um glifo na torre"])
	for field in FUTURE_WEAPON_FIELDS:
		var value: Variant = definition.get(field[0])
		if value != null and str(value) != "": rows.append([field[1], str(value), ""])
	return {"id": "arma", "title": "ARMA NA MÃO", "rows": rows}

## Nous gastos por ramo principal (híbridos e Convergência dividem entre os ramos que unem).
static func spent_by_branch(data: Dictionary) -> Dictionary:
	var spent := {"vontade": 0.0, "materia": 0.0, "intelecto": 0.0}
	var hybrids := {"contra_ataque_agil": ["vontade", "materia"], "reflexo_palavra": ["vontade", "intelecto"], "esquiva_eterea": ["materia", "intelecto"]}
	for id in data.get("skills", []):
		if not Skills.NODES.has(id): continue
		var cost := float(Skills.NODES[id]["cost"])
		var branch := str(Skills.NODES[id]["branch_id"])
		var shares: Array = [branch] if spent.has(branch) else hybrids.get(id, spent.keys())
		# Fase 5: caminhos dividem entre os pilares que unem.
		var listed: Array = Skills.NODES[id].get("branches", []).filter(func(b): return spent.has(b))
		if not spent.has(branch) and not listed.is_empty(): shares = listed
		for share in shares: spent[share] += cost / shares.size()
	return spent

## Ramos com mais Nous gastos (vários, se empatados); vazio sem emanações.
static func dominant_branches(data: Dictionary) -> Array:
	var spent := spent_by_branch(data)
	var top := 0.0
	for branch in ["vontade", "materia", "intelecto"]: top = maxf(top, spent[branch])
	var best := []
	if top <= .001: return best
	for branch in ["vontade", "materia", "intelecto"]:
		if spent[branch] >= top - .001: best.append(branch)
	return best

static func dominant_branch(data: Dictionary) -> String:
	var best := dominant_branches(data)
	return best[0] if best.size() == 1 else ""

static func build(data: Dictionary) -> Dictionary:
	var rows := []
	var dominant := dominant_branches(data)
	if not dominant.is_empty():
		var spent := spent_by_branch(data)
		var names := dominant.map(func(b): return BRANCHES[b])
		var detail := []
		for branch in ["vontade", "materia", "intelecto"]:
			if spent[branch] > .001: detail.append("%s %s" % [BRANCHES[branch], _num(spent[branch])])
		rows.append(["Caminho", " · ".join(names), "Nous por ramo: " + " · ".join(detail)])
	rows.append(["Nous", "%d gastos" % Tower.spent_nous(data), "%d livres" % int(data.get("fragments", 0))])
	return {"id": "build", "title": "BUILD", "rows": rows}

# ---------------------------------------------------------------- prévia da árvore (tela das Emanações)

const ATTRIBUTE_EXTRAS := [
	["combo_finisher_bonus", "Golpe final do combo"], ["combo_window", "Janela do combo"],
	["ascending_damage_bonus", "Lâmina ascendente"], ["ascending_range_bonus", "Alcance ascendente"],
	["mercury_unlocked", "Selo de Mercúrio"], ["reveal_optional", "Olho do escriba"],
	["agile_counter", "Contra-ataque ágil"], ["riposte_bonus", "Bônus da riposta"],
	["reflect_damage", "Reflexo da palavra"], ["phase_dodge", "Esquiva etérea"],
	# Fase 5 (16/12/2026).
	["damage_percent", "Dano da árvore"], ["parry_precise_bonus", "Aparo preciso"],
	["burn_duration_bonus", "Queimadura"], ["fire_combo", "Chama no combo"], ["fire_heavy", "Golpe incendiário"],
	["slow_duration_scale", "Lentidão da água"], ["mind_stagger_hits", "Desequilíbrio (acertos)"],
	["mind_stagger_time", "Desequilíbrio (tempo)"], ["mercury_charges", "Cargas do selo"],
	["mercury_damage_bonus", "Dano do selo"], ["mercury_cooldown_scale", "Recarga do selo"], ["mercury_echo", "Eco do selo"],
	["dodge_echo_guard", "Eco da lua"], ["balance_heart", "Coração de Rá"], ["last_breath", "Último fôlego"],
	["balm_capacity_bonus", "Jarros a mais"], ["nous_drop_bonus", "Nous de inimigos"],
	["lifesteal", "Roubo de vida"], ["guard_break", "Guarda rompida"], ["shadow_mark", "Marca da sombra"],
]
## Tipos de dano das inscrições (fase 4) e o multiplicador que a árvore dá a cada um.
const DAMAGE_TYPES := [["fire_scale", "Fogo de Sekhmet"], ["water_scale", "Água de Hapi"], ["mind_scale", "Mente de Thoth"], ["shadow_scale", "Sombra de Apep"]]

## Atributos de Senu com um conjunto de emanações, pelas mesmas contas de port_demo._apply_upgrades
## e _apply_shop_dodge (sem tocar no jogador): [[rótulo, texto, valor comparável], ...].
static func attributes(game: Node, skills: Array) -> Array:
	var data: Dictionary = game.store.data
	var player: Node = game.player
	var effects := Skills.effects(skills)
	var level := Economy.level(data)
	var definition = player.equipped_weapon()
	var equipped := str(data.get("equipped", definition.id))
	var health := 100 + int(effects["health_bonus"]) + Economy.health_bonus(level) + Shop.health_bonus(data)
	var bonus := int(effects["damage_bonus"]) + Economy.damage_bonus(level) + Shop.damage_bonus(data, equipped) + Tower.forge_bonus(data, equipped) + Families.damage_bonus(data, equipped)
	bonus += roundi(float(definition.damage) * float(effects["damage_percent"]))
	# Bases da esquiva antes das lojas/árvore (port_demo guarda na primeira aplicação).
	var stored_cooldown: Variant = game.get("_base_dodge_cooldown")
	var stored_guard: Variant = game.get("_base_dodge_invulnerability")
	var base_cooldown := float(stored_cooldown) if stored_cooldown != null and float(stored_cooldown) >= 0.0 else float(player.dodge_cooldown)
	var base_guard := float(stored_guard) if stored_guard != null and float(stored_guard) >= 0.0 else float(player.dodge_invulnerability)
	var dodge := base_cooldown * Shop.dodge_scale(data) * float(effects["dodge_cooldown_scale"])
	var guard := base_guard + float(effects["dodge_iframe_bonus"])
	var power := float(definition.power_cooldown) * float(effects["power_cooldown_scale"])
	var rows := [
		["Vida máxima", str(health), health],
		["Dano por golpe", str(definition.damage + bonus), definition.damage + bonus],
		["Proteção", "%d%%" % roundi(float(effects["damage_reduction"]) * 100.0), roundi(float(effects["damage_reduction"]) * 100.0)],
		["Recarga da esquiva", "%s s" % _num(dodge), snappedf(dodge, .01)],
		["Proteção na esquiva", "%s s" % _num(guard), snappedf(guard, .01)],
		["Recarga do poder", "%s s" % _num(power), snappedf(power, .01)],
	]
	var capacity := Shop.capacity(data, "balsamo")
	rows.append(["Bálsamos", "%d / %d" % [Shop.charges(data, "balsamo"), capacity] if capacity > 0 else "nenhum", capacity])
	for kind in DAMAGE_TYPES:
		var scale := float(effects[kind[0]])
		var hidden: bool = kind[0] == "shadow_scale" and not (data.get("souls") is Array and "ren" in data["souls"])
		rows.append([kind[1], "velado" if hidden else "×" + _num(scale), snappedf(scale, .01)])
	var defaults := Skills.effects([])
	for extra in ATTRIBUTE_EXTRAS:
		var value: Variant = effects[extra[0]]
		rows.append([extra[1], _effect_text(extra[0], value), value, value != defaults[extra[0]]])
	return rows

static func _effect_text(key: String, value: Variant) -> String:
	if value is bool: return "sim" if value else "não"
	if key == "combo_window": return "%s s" % _num(float(value)) if float(value) > 0.0 else "padrão"
	if key == "damage_percent" or key == "lifesteal": return "+%d%%" % roundi(float(value) * 100.0)
	if key.ends_with("_scale"): return "×" + _num(float(value))
	if key in ["parry_precise_bonus", "burn_duration_bonus", "mind_stagger_time"]: return "+%s s" % _num(float(value))
	if key in ["mind_stagger_hits", "mercury_charges"]: return str(int(value))
	if value is float: return _num(value)
	return "+%d" % int(value)

## Antes ▸ depois de aprender `id`: só as linhas que existem (extras só quando ativos em algum lado).
static func preview(game: Node, id: String) -> Array:
	var owned: Array = game.store.data.get("skills", [])
	var after_skills := owned.duplicate()
	if id not in after_skills: after_skills.append(id)
	var before := attributes(game, owned)
	var after := attributes(game, after_skills)
	var result := []
	for index in range(before.size()):
		var a: Array = before[index]
		var b: Array = after[index]
		if a.size() > 3 and not a[3] and not b[3]: continue
		result.append({"label": a[0], "before": a[1], "after": b[1], "changed": a[2] != b[2]})
	return result
