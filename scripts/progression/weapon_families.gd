extends RefCounted
## Famílias de armas (fase 3 do plano de expansão; Gustavo, 15/12/2026).
##
## Cada arma é uma família que evolui em três estágios (o "domínio da arma" do GDD 6.9):
## acertar inimigos com ela enche o domínio, sem gastar Nous; com o domínio pleno, a subida é
## feita na Forja da torre. O ID da arma nunca muda: saves, Forja (+1..+4) e têmperas seguem
## valendo. Cada estágio melhora a técnica (II) e o poder Q (III), soma um pouco de dano e troca
## nome, ícone e cor dos acertos. A Chave-Lança é uma família de um estágio só por enquanto.
##
## Campos do save (opcionais, VERSION 1): "mastery" {weapon_id: acertos somados} e
## "weapon_stage" {weapon_id: 0..2}. Só a torre grava, como todo o resto.

const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")

const ROMAN := ["I", "II", "III"]
## Valores de cada estágio são totais (não somas ao anterior). Chaves lidas pelo Senu:
## damage (no bônus de dano), precise_window e riposte_window (aparo do Khopesh),
## power_damage, riposte_damage e power_reach (Riposta hermética), shadow_length,
## shadow_damage, echo_damage e echo_reach (Passo de sombra das Adagas).
const FAMILIES := {
	"e01_khopesh_discipulo": {
		"family": "Khopesh", "icon": "khopesh",
		# Acertos para subir: do I ao II e do II ao III.
		"mastery": [60, 160],
		"stages": [
			{"name": "Khopesh do Discípulo", "icon": "discipulo"},
			{"name": "Khopesh de Bronze", "icon": "bronze", "accent": "7fb4e6", "damage": 3,
				"precise_window": .05, "riposte_window": 1.0,
				"technique": "Aparo preciso mais largo; a riposta perfeita espera 3,8 s."},
			{"name": "Khopesh Lendário", "icon": "lendaria", "accent": "a8fbff", "damage": 6,
				"precise_window": .05, "riposte_window": 1.0, "power_damage": 10, "riposte_damage": 18, "power_reach": 8.0,
				"technique": "Aparo preciso mais largo; a riposta perfeita espera 3,8 s.",
				"power": "Riposta hermética mais funda e mais longa."},
		],
	},
	"l01_adagas_reverso": {
		"family": "Adagas", "icon": "adagas",
		# As Adagas acertam duas vezes por golpe.
		"mastery": [100, 260],
		"stages": [
			{"name": "Adagas do Reverso", "icon": "discipulo"},
			{"name": "Adagas de Lápis", "icon": "lapis", "accent": "7fb4e6", "damage": 1,
				"shadow_length": .25, "echo_reach": 8.0,
				"technique": "Passo de sombra mais longo; o eco alcança mais longe."},
			{"name": "Adagas do Nono Véu", "icon": "nono_veu", "accent": "a8fbff", "damage": 2,
				"shadow_length": .25, "echo_reach": 8.0, "shadow_damage": 6, "echo_damage": 14,
				"technique": "Passo de sombra mais longo; o eco alcança mais longe.",
				"power": "O corte de entrada e o eco do Passo de sombra ferem mais."},
		],
	},
	"p01_chave_lanca_porteiro": {
		"family": "Chave-Lança", "icon": "chave_lanca", "mastery": [],
		"stages": [{"name": "Chave-Lança do Porteiro", "icon": ""}],
	},
}
## Chaves do inventário (inventory_book_page.gd) para o estágio I, que já existiam.
const BASE_ICON_KEYS := {"khopesh": "khopesh", "adagas": "daggers", "chave_lanca": "key_spear"}

# ---------------------------------------------------------------- estágios

static func family(id: String) -> Dictionary:
	return FAMILIES.get(id, {})

static func family_name(id: String) -> String:
	return str(family(id).get("family", ""))

static func stage_count(id: String) -> int:
	return maxi(1, family(id).get("stages", []).size())

static func stage(data: Dictionary, id: String) -> int:
	var stages: Variant = data.get("weapon_stage", {})
	var value: Variant = stages.get(id, 0) if stages is Dictionary else 0
	return clampi(int(value) if (value is int or value is float) else 0, 0, stage_count(id) - 1)

## Todos os estágios do save, para o Senu guardar (player.configure_weapons).
static func stages(data: Dictionary) -> Dictionary:
	var result := {}
	for id in WeaponCatalog.IDS: result[id] = stage(data, id)
	return result

static func stage_def(id: String, index: int) -> Dictionary:
	var list: Array = family(id).get("stages", [])
	return list[clampi(index, 0, list.size() - 1)] if not list.is_empty() else {}

## Valor de uma chave no estágio `index` da arma (0 se o estágio não a tem).
static func at(id: String, index: int, key: String) -> float:
	var value: Variant = stage_def(id, index).get(key, 0.0)
	return float(value) if (value is int or value is float) else 0.0

static func display_name(data: Dictionary, weapon: Resource) -> String:
	if weapon == null: return ""
	var name := str(stage_def(weapon.id, stage(data, weapon.id)).get("name", ""))
	return name if name != "" else str(weapon.display_name)

static func roman(index: int) -> String:
	return ROMAN[clampi(index, 0, ROMAN.size() - 1)]

## Chave do ícone no inventário: a do estágio I continua a mesma ("khopesh", "daggers").
static func icon_key(data: Dictionary, id: String) -> String:
	var base := str(family(id).get("icon", ""))
	var index := stage(data, id)
	if index == 0 or base == "": return str(BASE_ICON_KEYS.get(base, base))
	return "%s_%s" % [base, stage_def(id, index)["icon"]]

## Arquivo do ícone v1 (sem ".png") em `size` px: 32, 48 ou 64.
static func icon_file(data: Dictionary, id: String, size: int) -> String:
	return icon_file_at(id, stage(data, id), size)

static func icon_file_at(id: String, index: int, size: int) -> String:
	var base := str(family(id).get("icon", ""))
	if base == "": return ""
	var stage_icon := str(stage_def(id, index).get("icon", ""))
	var name := base + ("_" + stage_icon if stage_icon != "" else "")
	return "armas/" + name + ("" if size >= 64 else "_%d" % size)

## Cor dos acertos e do poder no estágio da arma (transparente no estágio I: cor padrão).
static func accent(id: String, index: int) -> Color:
	var hex := str(stage_def(id, index).get("accent", ""))
	return Color(hex) if hex != "" else Color(0, 0, 0, 0)

static func damage_bonus(data: Dictionary, id: String) -> int:
	return roundi(at(id, stage(data, id), "damage"))

# ---------------------------------------------------------------- domínio

static func mastery(data: Dictionary, id: String) -> int:
	var table: Variant = data.get("mastery", {})
	var value: Variant = table.get(id, 0) if table is Dictionary else 0
	return maxi(0, int(value) if (value is int or value is float) else 0)

## Acertos somados para chegar ao estágio `index` (0 para o I).
static func threshold(id: String, index: int) -> int:
	var steps: Array = family(id).get("mastery", [])
	var total := 0
	for step in range(mini(index, steps.size())): total += int(steps[step])
	return total

## Domínio dentro do estágio atual: Vector2i(acertos, necessários); (0, 0) no último estágio.
static func progress(data: Dictionary, id: String) -> Vector2i:
	var index := stage(data, id)
	if index >= stage_count(id) - 1: return Vector2i.ZERO
	var start := threshold(id, index)
	var need := threshold(id, index + 1) - start
	return Vector2i(clampi(mastery(data, id) - start, 0, need), need)

## Domínio pleno: pronto para subir na torre.
static func full(data: Dictionary, id: String) -> bool:
	var bar := progress(data, id)
	return bar.y > 0 and bar.x >= bar.y

## Soma acertos ao domínio (nunca passa do pleno do estágio atual). Devolve true quando
## o domínio acabou de ficar pleno.
static func add_mastery(data: Dictionary, id: String, amount: int = 1) -> bool:
	if amount <= 0 or progress(data, id).y <= 0 or full(data, id): return false
	if not data.get("mastery") is Dictionary: data["mastery"] = {}
	var cap := threshold(id, stage(data, id) + 1)
	data["mastery"][id] = mini(cap, mastery(data, id) + amount)
	return full(data, id)

## Motivo da recusa, ou "" se a arma pode subir de estágio agora.
static func ascend_blocker(data: Dictionary, id: String) -> String:
	if family(id).is_empty(): return "Arma desconhecida"
	if not WeaponCatalog.owns(data, id): return "Arma ainda não encontrada"
	if stage(data, id) >= stage_count(id) - 1: return "Estágio máximo"
	if not full(data, id):
		var bar := progress(data, id)
		return "Domínio %d / %d · acerte inimigos com esta arma" % [bar.x, bar.y]
	return ""

static func ascend(data: Dictionary, id: String) -> bool:
	if ascend_blocker(data, id) != "": return false
	if not data.get("weapon_stage") is Dictionary: data["weapon_stage"] = {}
	data["weapon_stage"][id] = stage(data, id) + 1
	return true

## Acerto de Senu num inimigo (sinal enemy_struck do player, ligado em port_demo).
static func on_strike(game: Node, id: String) -> void:
	if not add_mastery(game.store.data, id, 1): return
	var weapon: Resource = WeaponCatalog.DEFINITIONS[WeaponCatalog.IDS.find(id)] if id in WeaponCatalog.IDS else null
	var hud: Variant = game.get("hud")
	if weapon != null and hud != null and hud.has_method("toast"):
		hud.toast("Domínio pleno · %s pode subir ao estágio %s na Forja de uma torre" % [display_name(game.store.data, weapon), roman(stage(game.store.data, id) + 1)], Color("cfe7ee"), 4.0)

# ---------------------------------------------------------------- save

## Saves antigos e novos: mastery {}, weapon_stage {}.
static func normalize(data: Dictionary) -> void:
	if not data.get("mastery") is Dictionary: data["mastery"] = {}
	if not data.get("weapon_stage") is Dictionary: data["weapon_stage"] = {}

static func _whole(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high

static func valid_mastery(value: Variant) -> bool:
	if not value is Dictionary or value.size() > WeaponCatalog.IDS.size(): return false
	for id in value:
		if not id is String or id not in WeaponCatalog.IDS or not _whole(value[id], 0, threshold(id, stage_count(id) - 1)): return false
	return true

static func valid_stages(value: Variant) -> bool:
	if not value is Dictionary or value.size() > WeaponCatalog.IDS.size(): return false
	for id in value:
		if not id is String or id not in WeaponCatalog.IDS or not _whole(value[id], 0, stage_count(id) - 1): return false
	return true
