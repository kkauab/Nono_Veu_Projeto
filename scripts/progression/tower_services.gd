extends RefCounted
## Serviços da torre (fase 2, 15/12/2026): Forja, Banho de Maria e nomes das torres.
## Regras puras sobre o dicionário do save (DemoSaveStore.data). Quem chama (port_demo.gd)
## só oferece estes serviços com Senu meditando numa torre; aqui não há estado de cena.
##
## Campos do save, todos opcionais (saves antigos recebem o padrão ao carregar):
##   forge   {weapon_id: nível 0..4}  têmpera da Forja por arma
##   respecs int                      quantos Banhos de Maria já foram tomados
##   towers  [id]                     torres em que Senu já meditou (viagem, tower_travel.gd)
##   shade   null ou {x, y, room, fragments, coins}   a sombra de Senu (death_shade.gd)

const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const SkillCatalog = preload("res://scripts/progression/skill_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")

const FORGE_MAX := 4
## Óbolos para subir ao nível 1, 2, 3 e 4.
const FORGE_COSTS := [60, 120, 200, 300]
## Cada nível soma 10% do dano base da arma (arredondado).
const FORGE_STEP := .10
const BATH_BASE := 50
const BATH_MAX := 300
const MAX_RESPECS := 9999

## Nome de cada torre (id do checkpoint), mostrado no menu.
const TOWER_NAMES := {
	"hub": "Torre da Primeira Palavra", "s1": "Torre do Cais", "market_rest": "Torre do Mercado",
	"caravan_rest": "Torre das Caravanas", "cistern_rest": "Torre da Cisterna", "isle_rest": "Torre do Bennu",
	"well_rest": "Torre do Poço", "lament_rest": "Torre do Lamento",
	"oracle_rest": "Torre do Observatório", "vida_rest": "Torre dos Escribas",
}

static func tower_name(id: String) -> String:
	return str(TOWER_NAMES.get(id, "Torre"))

## Saves antigos e novos: forge {}, respecs 0, shade null. Números lidos ficam como o JSON os
## entrega (como os demais campos); quem os usa converte com int().
static func normalize(data: Dictionary) -> void:
	if not data.get("forge") is Dictionary: data["forge"] = {}
	if not (data.get("respecs") is int or data.get("respecs") is float): data["respecs"] = 0
	# Saves de antes da viagem só sabem a última torre: as outras voltam a contar quando Senu meditar nelas.
	if not data.get("towers") is Array: remember_tower(data, str(data.get("checkpoint", "")))
	if not data.has("shade") or not (typeof(data["shade"]) == TYPE_NIL or data["shade"] is Dictionary): data["shade"] = null

## Senu meditou nesta torre: ela passa a ser um destino da viagem.
static func remember_tower(data: Dictionary, id: String) -> void:
	if not data.get("towers") is Array: data["towers"] = []
	if TOWER_NAMES.has(id) and id not in data["towers"]: data["towers"].append(id)

static func valid_towers(value: Variant, known: Array) -> bool:
	if not value is Array or value.size() > known.size(): return false
	for id in value:
		if not id is String or id not in known or value.count(id) > 1: return false
	return true

# ---------------------------------------------------------------- forja

static func weapon(id: String) -> Resource:
	for definition in WeaponCatalog.DEFINITIONS:
		if definition.id == id: return definition
	return null

static func forge_level(data: Dictionary, weapon_id: String) -> int:
	var forge: Variant = data.get("forge", {})
	return clampi(int(forge.get(weapon_id, 0)), 0, FORGE_MAX) if forge is Dictionary else 0

## Óbolos para o próximo nível; -1 quando a arma já está em +4.
static func forge_cost(data: Dictionary, weapon_id: String) -> int:
	var level := forge_level(data, weapon_id)
	return -1 if level >= FORGE_MAX else int(FORGE_COSTS[level])

## Dano somado pela têmpera: 10% do dano base por nível, arredondado.
static func forge_bonus(data: Dictionary, weapon_id: String) -> int:
	var definition := weapon(weapon_id)
	if definition == null: return 0
	return roundi(float(definition.damage) * FORGE_STEP * forge_level(data, weapon_id))

## Motivo da recusa, ou "" se a têmpera pode ser feita. Recusar nunca debita.
static func forge_blocker(data: Dictionary, weapon_id: String) -> String:
	if weapon(weapon_id) == null: return "Arma desconhecida"
	if not WeaponCatalog.owns(data, weapon_id): return "Arma ainda não encontrada"
	var cost := forge_cost(data, weapon_id)
	if cost < 0: return "Têmpera máxima (+%d)" % FORGE_MAX
	if Economy.coins(data) < cost: return "Faltam %d óbolos" % (cost - Economy.coins(data))
	return ""

static func forge(data: Dictionary, weapon_id: String) -> bool:
	if forge_blocker(data, weapon_id) != "": return false
	if not Economy.spend_coins(data, forge_cost(data, weapon_id)): return false
	if not data.get("forge") is Dictionary: data["forge"] = {}
	data["forge"][weapon_id] = forge_level(data, weapon_id) + 1
	return true

# ---------------------------------------------------------------- Banho de Maria

## Soma dos custos das emanações aprendidas: o que o Banho devolve.
static func spent_nous(data: Dictionary) -> int:
	var total := 0
	for id in data.get("skills", []):
		if SkillCatalog.NODES.has(id): total += int(SkillCatalog.NODES[id]["cost"])
	return total

## 50 óbolos × (banhos anteriores + 1), no máximo 300.
static func bath_cost(data: Dictionary) -> int:
	return mini(BATH_MAX, BATH_BASE * (maxi(0, int(data.get("respecs", 0))) + 1))

static func bath_blocker(data: Dictionary) -> String:
	if data.get("skills", []).is_empty(): return "Nenhuma emanação para dissolver"
	var cost := bath_cost(data)
	if Economy.coins(data) < cost: return "Faltam %d óbolos" % (cost - Economy.coins(data))
	return ""

## Devolve os Nous gastos e limpa a árvore. Retorna os Nous devolvidos, ou -1.
static func bath(data: Dictionary) -> int:
	if bath_blocker(data) != "": return -1
	var refund := spent_nous(data)
	if not Economy.spend_coins(data, bath_cost(data)): return -1
	data["fragments"] = mini(9999, int(data.get("fragments", 0)) + refund)
	data["skills"] = []
	data["respecs"] = mini(MAX_RESPECS, int(data.get("respecs", 0)) + 1)
	return refund

# ---------------------------------------------------------------- validação dos campos

static func _whole(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high

static func valid_forge(value: Variant) -> bool:
	if not value is Dictionary or value.size() > WeaponCatalog.IDS.size(): return false
	for id in value:
		if not id is String or id not in WeaponCatalog.IDS or not _whole(value[id], 0, FORGE_MAX): return false
	return true

static func valid_respecs(value: Variant) -> bool:
	return _whole(value, 0, MAX_RESPECS)

static func valid_shade(value: Variant) -> bool:
	if typeof(value) == TYPE_NIL: return true
	if not value is Dictionary: return false
	for key in ["x", "y"]:
		if not (value.get(key) is float or value.get(key) is int) or not is_finite(float(value[key])) or absf(float(value[key])) > 1000000.0: return false
	if not _whole(value.get("fragments"), 0, 9999) or not _whole(value.get("coins"), 0, Economy.MAX_COINS): return false
	if value.has("room") and not value["room"] is String: return false
	return true
