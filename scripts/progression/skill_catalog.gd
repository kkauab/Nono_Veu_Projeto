extends RefCounted
## Dados da Árvore das Emanações. IDs e os três primeiros nós continuam
## compatíveis com as jornadas anteriores. Efeitos são reconstruídos do zero
## a partir dos IDs comprados, sem empilhar bônus ao carregar ou trocar armas.

## Os 13 nós de antes (IDs, custos e requisitos intactos: saves antigos seguem válidos) e os 60
## da fase 5 (16/12/2026), na ordem em que os efeitos são aplicados.
const LEGACY_ORDER := [
	"vontade", "materia", "intelecto",
	"ritmo_lamina", "passo_etereo", "selo_mercurio",
	"lamina_ascendente", "pele_alabastro", "olho_escriba",
	"contra_ataque_agil", "reflexo_palavra", "esquiva_eterea",
	"convergencia_nous"
]
static var ORDER: Array = _build_order()
static var NODES: Dictionary = _build_nodes()

## ui_position usa a área do grafo normalizada de 0 a 1; a interface decide
## a escala. Nenhum nó opcional é requisito para a rota principal do mundo.
## kind: "sefira" (2 Nous), "caminho" (1), "folha" (1) ou "segredo" (folha velada até o Ren).
const LEGACY := {
	"vontade": {
		"name": "Mão firme", "branch": "Vontade", "branch_id": "vontade",
		"cost": 1, "requires": [], "effect": "damage_bonus",
		"description": "+4 de dano em todos os golpes.",
		"effects": {"damage_bonus": 4}, "ui_position": Vector2(.1, .8), "kind": "folha"
	},
	"materia": {
		"name": "Fôlego da pedra", "branch": "Matéria", "branch_id": "materia",
		"cost": 1, "requires": [], "effect": "health_bonus",
		"description": "+20 de vida máxima.",
		"effects": {"health_bonus": 20}, "ui_position": Vector2(.38, .97), "kind": "folha"
	},
	"intelecto": {
		"name": "Memória do éter", "branch": "Intelecto", "branch_id": "intelecto",
		"cost": 2, "requires": [], "effect": "power_cooldown",
		"description": "Poder da arma recarrega 20% mais rápido.",
		"effects": {"power_cooldown_scale": .8}, "ui_position": Vector2(.9, .8), "kind": "folha"
	},
	"ritmo_lamina": {
		"name": "Ritmo da lâmina", "branch": "Vontade", "branch_id": "vontade",
		"cost": 2, "requires": ["vontade"], "effect": "combo_rhythm",
		"description": "O terceiro golpe leve do combo causa +8 de dano. A janela entre golpes passa a 1,15 s.",
		"effects": {"combo_finisher_bonus": 8, "combo_window": 1.15}, "ui_position": Vector2(.03, .88), "kind": "folha"
	},
	"passo_etereo": {
		"name": "Passo Etéreo", "branch": "Matéria", "branch_id": "materia",
		"cost": 2, "requires": ["materia"], "effect": "dodge_training",
		"description": "A esquiva recarrega 20% mais rápido e protege por mais 0,06 s.",
		"effects": {"dodge_cooldown_scale": .8, "dodge_iframe_bonus": .06}, "ui_position": Vector2(.28, .99), "kind": "folha"
	},
	"selo_mercurio": {
		"name": "Selo de Mercúrio", "branch": "Intelecto", "branch_id": "intelecto",
		"cost": 3, "requires": ["intelecto"], "effect": "mercury_projectile",
		"description": "[C] Dispara um selo alquímico de 32 de dano. Recarga: 8 s.",
		"effects": {"mercury_unlocked": true, "mercury_damage": 32, "mercury_cooldown": 8.0}, "ui_position": Vector2(.97, .88), "kind": "folha"
	},
	"lamina_ascendente": {
		"name": "Lâmina Ascendente", "branch": "Vontade", "branch_id": "vontade",
		"cost": 3, "requires": ["ritmo_lamina"], "effect": "ascending_slash",
		"description": "[F] O golpe pesado do Khopesh torna-se ascendente: +20 de dano e +14 de alcance.",
		"effects": {"ascending_damage_bonus": 20, "ascending_range_bonus": 14}, "ui_position": Vector2(.03, .99), "kind": "folha"
	},
	"pele_alabastro": {
		"name": "Pele de alabastro", "branch": "Matéria", "branch_id": "materia",
		"cost": 3, "requires": ["passo_etereo"], "effect": "damage_reduction",
		"description": "Reduz em 15% o dano recebido.",
		"effects": {"damage_reduction": .15}, "ui_position": Vector2(.19, .99), "kind": "folha"
	},
	"olho_escriba": {
		"name": "Olho do escriba", "branch": "Intelecto", "branch_id": "intelecto",
		"cost": 2, "requires": ["selo_mercurio"], "effect": "optional_perception",
		"description": "Destaca coletas e pistas opcionais próximas enquanto você explora.",
		"effects": {"reveal_optional": true}, "ui_position": Vector2(.97, .99), "kind": "folha"
	},
	"contra_ataque_agil": {
		"name": "Contra-ataque ágil", "branch": "Vontade + Matéria", "branch_id": "hibrido",
		"cost": 2, "requires": ["ritmo_lamina", "passo_etereo"], "effect": "agile_counter",
		"description": "Aparar recarrega a esquiva e fortalece o próximo ataque leve em +12 de dano.",
		"effects": {"agile_counter": true, "riposte_bonus": 12}, "ui_position": Vector2(.33, .805), "kind": "caminho", "branches": ["vontade", "materia"]
	},
	"reflexo_palavra": {
		"name": "Reflexo da Palavra", "branch": "Vontade + Intelecto", "branch_id": "hibrido",
		"cost": 2, "requires": ["ritmo_lamina", "selo_mercurio"], "effect": "word_reflection",
		"description": "Aparar devolve uma palavra de 24 de dano ao agressor.",
		"effects": {"reflect_damage": 24}, "ui_position": Vector2(.5, .683), "kind": "caminho", "branches": ["vontade", "intelecto"]
	},
	"esquiva_eterea": {
		"name": "Esquiva etérea", "branch": "Matéria + Intelecto", "branch_id": "hibrido",
		"cost": 2, "requires": ["passo_etereo", "selo_mercurio"], "effect": "phase_dodge",
		"description": "Durante a esquiva, Senu atravessa inimigos. Paredes e portões continuam sólidos.",
		"effects": {"phase_dodge": true}, "ui_position": Vector2(.67, .805), "kind": "caminho", "branches": ["materia", "intelecto"]
	},
	"convergencia_nous": {
		"name": "Convergência do Nous", "branch": "Convergência", "branch_id": "convergencia",
		"cost": 3, "requires": ["contra_ataque_agil", "reflexo_palavra", "esquiva_eterea"], "effect": "nous_convergence",
		"description": "[C] O Selo de Mercúrio atravessa até 3 inimigos e recarrega em 6 s.",
		"effects": {"mercury_pierce": 3, "mercury_cooldown": 6.0}, "ui_position": Vector2(.5, .617), "kind": "caminho", "branches": ["materia"]
	}
}

# ---------------------------------------------------------------- fase 5: a árvore de 73 nós
# Estrutura inspirada na Árvore da Vida (dez centros, vinte e dois caminhos), com nomes próprios do
# jogo (GDD 7: inspiração visual, não correspondência literal). Pilar esquerdo = Vontade, do meio =
# Matéria, direito = Intelecto. Plano aprovado por Kauã em 16/12/2026 (tmp/fase5_arvore/PLANO_FASE5.md).

## [id, nome, ramo, posição, efeitos, descrição]
const SEFIROT := [
	["coroa_nono_veu", "Coroa do Nono Véu", "materia", Vector2(.5, .03), {"damage_percent": .1, "last_breath": true}, "Topo da árvore: +10% de dano de todos os tipos. Uma vez por torre, a vida volta a 30% em vez de cair."],
	["selo_hermes", "Selo de Hermes", "intelecto", Vector2(.84, .15), {"mercury_charges": 2}, "O Selo de Mercúrio guarda duas cargas."],
	["balanca_maat", "Balança de Maat", "vontade", Vector2(.16, .15), {"parry_precise_bonus": .05, "riposte_bonus": 15}, "O aparo preciso dura +0,05 s e a riposta causa +15 de dano."],
	["pena_thoth", "Pena de Thoth", "intelecto", Vector2(.84, .39), {"mind_stagger_hits": 2}, "Com o glifo da mente, o desequilíbrio chega no 2º acerto, não no 3º."],
	["furia_sekhmet", "Fúria de Sekhmet", "vontade", Vector2(.16, .39), {"burn_duration_bonus": 2.0, "fire_scale": 1.2}, "Com o glifo do fogo, a queimadura dura +2 s e o fogo causa +20% de dano."],
	["coracao_ra", "Coração de Rá", "materia", Vector2(.5, .5), {"balance_heart": true}, "Centro da árvore: com 3 emanações em cada pilar, +5% de dano e +10 de vida."],
	["cheia_hapi", "Cheia de Hapi", "intelecto", Vector2(.84, .66), {"slow_duration_scale": 1.5, "water_scale": 1.1}, "Com o glifo da água, a lentidão dura 50% mais e a água causa +10% de dano."],
	["braco_montu", "Braço de Montu", "vontade", Vector2(.16, .66), {"damage_bonus": 6}, "+6 de dano em todos os golpes."],
	["lua_khonsu", "Lua de Khonsu", "materia", Vector2(.5, .78), {"dodge_echo_guard": true}, "Rolar deixa um eco que absorve um golpe. Recarga: 10 s."],
	["pedra_limiar", "Pedra do Limiar", "materia", Vector2(.5, .95), {"health_bonus": 20}, "+20 de vida máxima."],
]

## Entradas: as três sefirot da base pedem a raiz antiga do seu pilar.
const ENTRY := {"braco_montu": ["vontade"], "pedra_limiar": ["materia"], "cheia_hapi": ["intelecto"]}

## [id, ponta A, ponta B, nome, efeitos, descrição, t]. t: ponto do caminho entre A e B no desenho.
## Quatro caminhos são os nós híbridos de antes (mantêm requisitos e custos).
const PATHS := [
	["raio_hermes", "coroa_nono_veu", "selo_hermes", "Raio de Hermes", {"power_cooldown_scale": .95}, "Poder da arma recarrega 5% mais rápido.", .5],
	["raio_maat", "coroa_nono_veu", "balanca_maat", "Raio de Maat", {"riposte_bonus": 6}, "A riposta causa +6 de dano.", .5],
	["pilar_do_meio", "coroa_nono_veu", "coracao_ra", "Pilar do Meio", {"health_bonus": 10, "damage_bonus": 1}, "+10 de vida e +1 de dano.", .62],
	["ponte_das_maes", "selo_hermes", "balanca_maat", "Ponte das Mães", {"reflect_damage": 8}, "Aparar devolve +8 de dano ao agressor.", .5],
	["raio_do_sol", "selo_hermes", "coracao_ra", "Raio do Sol", {"power_cooldown_scale": .95}, "Poder da arma recarrega 5% mais rápido.", .5],
	["escada_da_pena", "selo_hermes", "pena_thoth", "Escada da Pena", {"mercury_damage_bonus": 6}, "O Selo de Mercúrio causa +6 de dano.", .5],
	["juizo_do_coracao", "balanca_maat", "coracao_ra", "Juízo do Coração", {"damage_bonus": 2}, "+2 de dano em todos os golpes.", .5],
	["rigor", "balanca_maat", "furia_sekhmet", "Rigor", {"combo_finisher_bonus": 4}, "O golpe final do combo causa +4 de dano.", .5],
	["balanca_das_chamas", "pena_thoth", "furia_sekhmet", "Balança das Chamas", {"fire_scale": 1.05, "mind_scale": 1.05}, "Fogo e mente causam +5% de dano.", .5],
	["misericordia", "pena_thoth", "coracao_ra", "Misericórdia", {"health_bonus": 10}, "+10 de vida máxima.", .5],
	["fluxo_da_pena", "pena_thoth", "cheia_hapi", "Fluxo da Pena", {"slow_duration_scale": 1.2}, "Com o glifo da água, a lentidão dura 20% mais.", .5],
	["fogo_do_coracao", "furia_sekhmet", "coracao_ra", "Fogo do Coração", {"damage_bonus": 2}, "+2 de dano em todos os golpes.", .5],
	["tempera", "furia_sekhmet", "braco_montu", "Têmpera", {"combo_finisher_bonus": 4}, "O golpe final do combo causa +4 de dano.", .5],
	["mare_solar", "coracao_ra", "cheia_hapi", "Maré Solar", {"dodge_cooldown_scale": .95}, "A esquiva recarrega 5% mais rápido.", .5],
	["convergencia_nous", "coracao_ra", "lua_khonsu", "", {}, "", .42],
	["braco_do_sol", "coracao_ra", "braco_montu", "Braço do Sol", {"damage_bonus": 2}, "+2 de dano em todos os golpes.", .5],
	["reflexo_palavra", "cheia_hapi", "braco_montu", "", {}, "", .5],
	["lua_cheia", "cheia_hapi", "lua_khonsu", "Lua Cheia", {"dodge_iframe_bonus": .02}, "A esquiva protege por mais 0,02 s.", .5],
	["esquiva_eterea", "cheia_hapi", "pedra_limiar", "", {}, "", .5],
	["passo_do_guerreiro", "braco_montu", "lua_khonsu", "Passo do Guerreiro", {"dodge_cooldown_scale": .95}, "A esquiva recarrega 5% mais rápido.", .5],
	["contra_ataque_agil", "braco_montu", "pedra_limiar", "", {}, "", .5],
	["raiz_da_lua", "lua_khonsu", "pedra_limiar", "Raiz da Lua", {"health_bonus": 10}, "+10 de vida máxima.", .5],
]

## [id, sefirá, nome, efeitos, descrição, posição]
const LEAVES := [
	["punho_de_bronze", "braco_montu", "Punho de bronze", {"damage_bonus": 3}, "+3 de dano em todos os golpes.", Vector2(.04, .6)],
	["jarro_extra", "pedra_limiar", "Jarro a mais", {"balm_capacity_bonus": 1}, "Leva um jarro de bálsamo a mais (com o Empório de Merit).", Vector2(.62, .99)],
	["orvalho", "cheia_hapi", "Orvalho", {"power_cooldown_scale": .9}, "Poder da arma recarrega 10% mais rápido.", Vector2(.96, .6)],
	["nome_da_coroa", "coroa_nono_veu", "Nome da Coroa", {"damage_percent": .05}, "+5% de dano de todos os tipos.", Vector2(.36, .02)],
	["folego_eterno", "coroa_nono_veu", "Fôlego eterno", {"health_bonus": 20}, "+20 de vida máxima.", Vector2(.64, .02)],
	["visao_do_veu", "coroa_nono_veu", "Visão do véu", {"nous_drop_bonus": 1}, "A cada 20 inimigos vencidos, +1 Fragmento de Nous.", Vector2(.42, .075)],
	["mercurio_veloz", "selo_hermes", "Mercúrio veloz", {"mercury_cooldown_scale": .85}, "O Selo de Mercúrio recarrega 15% mais rápido.", Vector2(.95, .05)],
	["selo_pesado", "selo_hermes", "Selo pesado", {"mercury_damage_bonus": 12}, "O Selo de Mercúrio causa +12 de dano.", Vector2(.99, .14)],
	["prata_viva", "selo_hermes", "Prata viva", {"power_cooldown_scale": .9}, "Poder da arma recarrega 10% mais rápido.", Vector2(.99, .24)],
	["eco_do_selo", "selo_hermes", "Eco do selo", {"mercury_echo": true}, "O Selo de Mercúrio deixa um eco que explode logo depois.", Vector2(.92, .28)],
	["pena_na_balanca", "balanca_maat", "Pena na balança", {"parry_precise_bonus": .03}, "O aparo preciso dura +0,03 s.", Vector2(.05, .05)],
	["juizo", "balanca_maat", "Juízo", {"riposte_bonus": 8}, "A riposta causa +8 de dano.", Vector2(.01, .14)],
	["verdade", "balanca_maat", "Verdade", {"reflect_damage": 10}, "Aparar devolve +10 de dano ao agressor.", Vector2(.01, .24)],
	["ordem", "balanca_maat", "Ordem", {"damage_reduction": .05}, "Reduz em 5% o dano recebido.", Vector2(.08, .28)],
	["palavra_de_thoth", "pena_thoth", "Palavra de Thoth", {"mind_scale": 1.15}, "Com o glifo da mente, +15% de dano.", Vector2(.97, .34)],
	["ibis", "pena_thoth", "Íbis", {"power_cooldown_scale": .95}, "Poder da arma recarrega 5% mais rápido.", Vector2(.99, .43)],
	["tinta_de_lapis", "pena_thoth", "Tinta de lápis", {"mind_stagger_time": .4}, "O desequilíbrio da mente dura +0,4 s.", Vector2(.95, .51)],
	["calma_de_thoth", "pena_thoth", "Calma de Thoth", {"damage_reduction": .05}, "Reduz em 5% o dano recebido.", Vector2(.9, .535)],
	["chama_no_combo", "furia_sekhmet", "Chama no combo", {"fire_combo": true}, "Com o glifo do fogo, o golpe final do combo queima em dobro.", Vector2(.03, .34)],
	["golpe_incendiario", "furia_sekhmet", "Golpe incendiário", {"fire_heavy": true}, "Com o glifo do fogo, o golpe pesado passa a queimadura aos vizinhos.", Vector2(.01, .43)],
	["brasa", "furia_sekhmet", "Brasa", {"fire_scale": 1.1}, "Com o glifo do fogo, +10% de dano.", Vector2(.05, .51)],
	["leoa", "furia_sekhmet", "Leoa", {"damage_bonus": 3}, "+3 de dano em todos os golpes.", Vector2(.1, .535)],
	["equilibrio", "coracao_ra", "Equilíbrio", {"health_bonus": 10}, "+10 de vida máxima.", Vector2(.42, .57)],
	["luz_de_ra", "coracao_ra", "Luz de Rá", {"damage_percent": .03}, "+3% de dano de todos os tipos.", Vector2(.58, .57)],
	["passo_lunar", "lua_khonsu", "Passo lunar", {"dodge_cooldown_scale": .9}, "A esquiva recarrega 10% mais rápido.", Vector2(.38, .85)],
	["sombra_da_lua", "lua_khonsu", "Sombra da lua", {"dodge_iframe_bonus": .03}, "A esquiva protege por mais 0,03 s.", Vector2(.62, .85)],
	["prata_da_lua", "lua_khonsu", "Prata da lua", {"damage_reduction": .03}, "Reduz em 3% o dano recebido.", Vector2(.6, .73)],
]

## Folhas veladas de Apep: aparecem só depois do Ren (habilidade de alma). [id, requisitos, nome, efeitos, descrição, posição]
const SECRETS := [
	["boca_de_apep", ["balanca_maat", "selo_hermes"], "Boca de Apep", {"shadow_scale": 1.15}, "Com o glifo da sombra, +15% de dano.", Vector2(.5, .235)],
	["serpente_da_noite", ["boca_de_apep"], "Serpente da noite", {"lifesteal": .04}, "Cada golpe devolve 4% do dano em vida.", Vector2(.42, .25)],
	["guarda_rompida", ["boca_de_apep"], "Guarda rompida", {"guard_break": true}, "Golpes pesados desequilibram até os chefes.", Vector2(.58, .25)],
	["nome_devorado", ["serpente_da_noite"], "Nome devorado", {"shadow_scale": 1.1}, "Com o glifo da sombra, +10% de dano.", Vector2(.36, .275)],
	["eclipse", ["guarda_rompida"], "Eclipse", {"shadow_mark": true}, "Inimigos marcados pela sombra recebem +15% de todos os danos.", Vector2(.64, .275)],
]

## Efeitos que somam (ou multiplicam, se terminam em _scale) entre vários nós; os demais substituem.
const ADDITIVE := ["damage_bonus", "health_bonus", "combo_finisher_bonus", "ascending_damage_bonus", "ascending_range_bonus",
	"dodge_iframe_bonus", "damage_reduction", "riposte_bonus", "reflect_damage", "damage_percent", "parry_precise_bonus",
	"burn_duration_bonus", "mercury_damage_bonus", "balm_capacity_bonus", "nous_drop_bonus", "mind_stagger_time", "lifesteal"]
const DAMAGE_REDUCTION_CAP := .4

static func _build_order() -> Array:
	var order: Array = LEGACY_ORDER.duplicate()
	for row in SEFIROT: order.append(row[0])
	for row in PATHS:
		if row[0] not in order: order.append(row[0])
	for row in LEAVES: order.append(row[0])
	for row in SECRETS: order.append(row[0])
	return order

static func _build_nodes() -> Dictionary:
	var nodes: Dictionary = LEGACY.duplicate(true)
	var sefira_at := {}
	var touching := {}
	for row in SEFIROT:
		sefira_at[row[0]] = row[3]
		touching[row[0]] = []
	for row in PATHS:
		touching[row[1]].append(row[0])
		touching[row[2]].append(row[0])
	var branch_names := {"vontade": "Vontade", "materia": "Matéria", "intelecto": "Intelecto"}
	for row in SEFIROT:
		var id: String = row[0]
		var entry: Array = ENTRY.get(id, [])
		nodes[id] = {"name": row[1], "branch": "Sefirá · " + branch_names[row[2]], "branch_id": row[2], "kind": "sefira",
			"cost": 2, "requires": entry, "requires_any": [] if not entry.is_empty() else touching[id],
			"effects": row[4], "description": row[5], "ui_position": row[3], "branches": [row[2]]}
	for row in PATHS:
		var id: String = row[0]
		var a: Vector2 = sefira_at[row[1]]
		var b: Vector2 = sefira_at[row[2]]
		var ends: Array = [nodes[row[1]]["branch_id"], nodes[row[2]]["branch_id"]]
		var branches: Array = [ends[0]] if ends[0] == ends[1] else ends
		if nodes.has(id):
			# Nó híbrido de antes: requisitos e custo intactos, só ganha as pontas no desenho.
			nodes[id]["ends"] = [row[1], row[2]]
			continue
		var label := " + ".join(branches.map(func(x): return branch_names[x]))
		nodes[id] = {"name": row[3], "branch": "Caminho · " + label, "branch_id": branches[0] if branches.size() == 1 else "hibrido",
			"kind": "caminho", "cost": 1, "requires": [], "requires_any": [row[1], row[2]], "effects": row[4],
			"description": row[5], "ui_position": a.lerp(b, row[6]), "branches": branches, "ends": [row[1], row[2]]}
	for row in LEAVES:
		var owner: Dictionary = nodes[row[1]]
		nodes[row[0]] = {"name": row[2], "branch": "Folha · " + str(owner["name"]), "branch_id": owner["branch_id"], "kind": "folha",
			"cost": 1, "requires": [row[1]], "effects": row[3], "description": row[4], "ui_position": row[5], "branches": owner["branches"]}
	for row in SECRETS:
		var all: Array = row[1]
		var any: Array = []
		if all.size() > 1:
			any = all
			all = []
		nodes[row[0]] = {"name": row[2], "branch": "Velado · Apep", "branch_id": "segredo", "kind": "segredo", "soul": "ren",
			"cost": 1, "requires": all, "requires_any": any, "effects": row[3], "description": row[4], "ui_position": row[5], "branches": ["segredo"]}
	return nodes

## Todos os nós ligados a este (requisitos de qualquer tipo e as pontas dos caminhos), para o desenho.
static func links(id: String) -> Array:
	var node: Dictionary = NODES[id]
	var result: Array = node.get("requires", []) + node.get("requires_any", [])
	for end in node.get("ends", []):
		if end not in result: result.append(end)
	return result

## Velado: um nó de Apep antes do Ren.
static func veiled(data: Dictionary, id: String) -> bool:
	var soul: String = str(NODES[id].get("soul", ""))
	if soul == "": return false
	var souls: Variant = data.get("souls", [])
	return not (souls is Array and soul in souls)

static func total_cost() -> int:
	var total := 0
	for id in ORDER: total += int(NODES[id]["cost"])
	return total

static func has(owned: Array, id: String) -> bool:
	return NODES.has(id) and id in owned

static func requires_met(owned: Array, id: String) -> bool:
	if not NODES.has(id):
		return false
	for prerequisite in NODES[id]["requires"]:
		if prerequisite not in owned:
			return false
	# Sefirot e caminhos novos: basta um dos nós vizinhos.
	var any: Array = NODES[id].get("requires_any", [])
	if not any.is_empty() and not any.any(func(other): return other in owned):
		return false
	return true

## O mesmo motivo alimenta a compra e a interface. Recusar nunca debita saldo.
static func blocker(data: Dictionary, id: String) -> String:
	if not NODES.has(id):
		return "Habilidade desconhecida"
	var owned: Array = data.get("skills", [])
	if id in owned:
		return "Já aprendida"
	var missing: Array[String] = []
	for prerequisite in NODES[id]["requires"]:
		if prerequisite not in owned:
			missing.append(str(NODES[prerequisite]["name"]))
	if not missing.is_empty():
		return "Precisa de: " + ", ".join(missing)
	var any: Array = NODES[id].get("requires_any", [])
	if not any.is_empty() and not any.any(func(other): return other in owned):
		return "Precisa de um destes: " + ", ".join(any.map(func(other): return str(NODES[other]["name"])))
	if veiled(data, id):
		return "Velado: fale o nome (Ren)"
	var shortfall: int = int(NODES[id]["cost"]) - int(data.get("fragments", 0))
	if shortfall > 0:
		return "Faltam %d Fragmentos de Nous" % shortfall
	return ""

static func valid_owned(owned: Variant) -> bool:
	if not owned is Array or owned.size() > ORDER.size():
		return false
	var seen := {}
	for id in owned:
		if not id is String or not NODES.has(id) or seen.has(id):
			return false
		seen[id] = true
	for id in owned:
		if not requires_met(owned, id):
			return false
	return true

## A ordem explícita garante que Convergência substitua a recarga básica.
static func effects(owned: Array) -> Dictionary:
	var result := {
		"damage_bonus": 0, "health_bonus": 0, "power_cooldown_scale": 1.0,
		"combo_finisher_bonus": 0, "combo_window": 0.0,
		"ascending_damage_bonus": 0, "ascending_range_bonus": 0,
		"dodge_cooldown_scale": 1.0, "dodge_iframe_bonus": 0.0,
		"damage_reduction": 0.0, "mercury_unlocked": false,
		"mercury_damage": 32, "mercury_cooldown": 8.0, "mercury_pierce": 1,
		"reveal_optional": false, "agile_counter": false, "riposte_bonus": 0,
		"reflect_damage": 0, "phase_dodge": false,
		# Fase 5 (16/12/2026): neutros por padrão.
		"damage_percent": 0.0, "last_breath": false, "mercury_charges": 1, "mercury_damage_bonus": 0,
		"mercury_cooldown_scale": 1.0, "mercury_echo": false, "parry_precise_bonus": 0.0,
		"mind_stagger_hits": 3, "mind_stagger_time": 0.0, "burn_duration_bonus": 0.0, "slow_duration_scale": 1.0,
		"fire_scale": 1.0, "water_scale": 1.0, "mind_scale": 1.0, "shadow_scale": 1.0,
		"fire_combo": false, "fire_heavy": false, "balance_heart": false, "dodge_echo_guard": false,
		"balm_capacity_bonus": 0, "nous_drop_bonus": 0, "lifesteal": 0.0, "guard_break": false, "shadow_mark": false
	}
	for id in ORDER:
		if id not in owned: continue
		var node_effects: Dictionary = NODES[id]["effects"]
		for key in node_effects:
			var value: Variant = node_effects[key]
			if key in ADDITIVE: result[key] += value
			elif str(key).ends_with("_scale") and id not in LEGACY_ORDER: result[key] *= value
			else: result[key] = value
	result["damage_reduction"] = minf(float(result["damage_reduction"]), DAMAGE_REDUCTION_CAP)
	# Coração de Rá: com 3 emanações em cada pilar, +5% de dano e +10 de vida.
	if result["balance_heart"] and _pillar_counts(owned).values().all(func(count): return count >= 3):
		result["damage_percent"] += .05
		result["health_bonus"] += 10
	return result

static func _pillar_counts(owned: Array) -> Dictionary:
	var counts := {"vontade": 0, "materia": 0, "intelecto": 0}
	for id in owned:
		if not NODES.has(id): continue
		for branch in NODES[id].get("branches", [NODES[id]["branch_id"]]):
			if counts.has(branch): counts[branch] += 1
	return counts
