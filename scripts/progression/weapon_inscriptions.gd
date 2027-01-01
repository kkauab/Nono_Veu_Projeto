extends RefCounted
## Inscrições e tipos de dano (fase 4 do plano de expansão; Gustavo, 15/12/2026).
##
## Um glifo gravado na arma dá a ela um tipo de dano: fogo de Sekhmet, sombra de Apep, água de
## Hapi ou mente de Thoth. Uma inscrição por arma, gravada ou trocada só na Forja da torre (menu
## Inscrição), paga em óbolos. Cada tipo de inimigo é fraco a um tipo e resiste a outro, e cada
## tipo tem um efeito curto (ver GLYPHS). Sem inscrição, o dano é comum e igual contra todos.
##
## Onde se aprende: Nakht ensina Sekhmet e Hapi (itens glifo_* da página "Glifos" da forja dele);
## a estela do Arquivo dos Nomes Velados ensina Thoth (flag glyph_thoth); vencer o Porteiro Sem
## Nome solta a sombra de Apep (flag boss). Save: "inscriptions" {weapon_id: glifo}, opcional.

const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const GlyphStatus = preload("res://scripts/actors/glyph_status.gd")

const ORDER := ["sekhmet", "hapi", "thoth", "apep"]
const GLYPHS := {
	"sekhmet": {"name": "Fogo de Sekhmet", "short": "fogo", "color": "ff9a4a",
		"effect": "Queima: o alvo perde vida por 1,5 s.", "source": "Nakht ensina, na forja do Mercado."},
	"hapi": {"name": "Água de Hapi", "short": "água", "color": "5cd6f0",
		"effect": "Desacelera o alvo por 1,5 s.", "source": "Nakht ensina, na forja do Mercado."},
	"thoth": {"name": "Mente de Thoth", "short": "mente", "color": "8fe3b8",
		"effect": "A cada 3 acertos no mesmo alvo, ele perde o equilíbrio.", "source": "Uma estela no Arquivo dos Nomes Velados guarda este glifo."},
	"apep": {"name": "Sombra de Apep", "short": "sombra", "color": "a58cf0",
		"effect": "Cada acerto devolve a Senu um pouco de vida.", "source": "Dizem que o Porteiro Sem Nome guarda esta sombra."},
}
## Fraqueza e resistência por tipo de inimigo (arquétipo; "boss" para o Porteiro). Cada glifo é a
## fraqueza de um tipo e a resistência de outro.
const AFFINITY := {
	"keeper": {"weak": "sekhmet", "resist": "thoth"},
	"runner": {"weak": "hapi", "resist": "sekhmet"},
	"lancer": {"weak": "thoth", "resist": "apep"},
	"guard": {"weak": "apep", "resist": "hapi"},
	"boss": {"weak": "thoth", "resist": "sekhmet"},
	"escriba": {"weak": "hapi", "resist": "thoth"},
	"vigia": {"weak": "apep", "resist": "sekhmet"},
	"selos": {"weak": "sekhmet", "resist": "thoth"},
	"arquivista": {"weak": "sekhmet", "resist": "thoth"},
}
## As criaturas da noite só têm fraqueza: o Vulto teme o fogo, e a água apaga o Chacal.
const NIGHT_WEAK := {"vulto": "sekhmet", "chacal": "hapi"}
const NIGHT_FOES := {"vulto": "vultos", "chacal": "chacais de cinza"}
const FOES := {"keeper": "guardiões", "runner": "errantes", "lancer": "lanceiros", "guard": "guardas", "boss": "o Porteiro"}
## Os da Casa da Vida ficam numa frase à parte, só com a fraqueza; o Arquivista não se anuncia.
const HOUSE_FOES := {"escriba": "escribas", "vigia": "estátuas do vigia", "selos": "guardiões dos selos"}
const WEAK := 1.5
const RESIST := .65
const INSCRIBE_COST := 80
## Sekhmet: cada tique de queimadura tira esta fração do golpe (mínimo 1), três vezes.
const BURN_SHARE := .12
## Apep: vida devolvida por acerto, fração do dano causado (mínimo 1).
const DRAIN_SHARE := .06
## Thoth: acertos no mesmo alvo para ele perder o equilíbrio.
const MIND_HITS := 3

# ---------------------------------------------------------------- glifos

static func glyph_name(glyph: String) -> String:
	return str(GLYPHS.get(glyph, {}).get("name", ""))

static func color(glyph: String) -> Color:
	return Color(str(GLYPHS[glyph]["color"])) if GLYPHS.has(glyph) else Color(0, 0, 0, 0)

static func icon_file(glyph: String, size: int = 16) -> String:
	return "glifos/glifo_" + glyph + ("_32" if size >= 32 else "")

static func known(data: Dictionary, glyph: String) -> bool:
	var flags: Variant = data.get("flags", {})
	if not flags is Dictionary: flags = {}
	match glyph:
		"sekhmet": return Shop.owned(data, "glifo_sekhmet") > 0
		"hapi": return Shop.owned(data, "glifo_hapi") > 0
		"thoth": return bool(flags.get("glyph_thoth", false))
		"apep": return bool(flags.get("boss", false))
	return false

static func known_list(data: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for glyph in ORDER:
		if known(data, glyph): result.append(glyph)
	return result

## "fracos: guardiões · resistem: errantes" para um glifo.
static func matchup(glyph: String) -> String:
	var weak: Array[String] = []
	var strong: Array[String] = []
	for kind in FOES:
		if AFFINITY[kind]["weak"] == glyph: weak.append(FOES[kind])
		if AFFINITY[kind]["resist"] == glyph: strong.append(FOES[kind])
	return "fracos: %s · resistem: %s" % [", ".join(weak), ", ".join(strong)]

static func describe(glyph: String) -> String:
	if not GLYPHS.has(glyph): return "Sem glifo: dano comum, igual contra todos."
	var pairs := matchup(glyph)
	var text := "%s %s." % [GLYPHS[glyph]["effect"], pairs.left(1).to_upper() + pairs.substr(1)]
	for kind in NIGHT_WEAK:
		if NIGHT_WEAK[kind] == glyph: text += " À noite, %s também." % NIGHT_FOES[kind]
	for kind in HOUSE_FOES:
		if AFFINITY[kind]["weak"] == glyph: text += " Na Casa da Vida, %s." % HOUSE_FOES[kind]
	return text

# ---------------------------------------------------------------- armas

static func inscription(data: Dictionary, weapon_id: String) -> String:
	var table: Variant = data.get("inscriptions", {})
	var glyph: Variant = table.get(weapon_id, "") if table is Dictionary else ""
	return str(glyph) if GLYPHS.has(str(glyph)) else ""

## Todas as inscrições do save, para o Senu guardar (player.configure_weapons).
static func all(data: Dictionary) -> Dictionary:
	var result := {}
	for id in WeaponCatalog.IDS:
		var glyph := inscription(data, id)
		if glyph != "": result[id] = glyph
	return result

## Motivo da recusa, ou "" se dá para gravar o glifo na arma agora.
static func inscribe_blocker(data: Dictionary, weapon_id: String, glyph: String) -> String:
	if weapon_id not in WeaponCatalog.IDS: return "Arma desconhecida"
	if not WeaponCatalog.owns(data, weapon_id): return "Arma ainda não encontrada"
	if not GLYPHS.has(glyph): return "Glifo desconhecido"
	if not known(data, glyph): return "Glifo ainda não aprendido · " + str(GLYPHS[glyph]["source"])
	if inscription(data, weapon_id) == glyph: return "Este glifo já está gravado"
	if not Economy.can_afford(data, INSCRIBE_COST):
		return "Faltam %d %s" % [INSCRIBE_COST - Economy.coins(data), Economy.CURRENCY]
	return ""

static func inscribe(data: Dictionary, weapon_id: String, glyph: String) -> bool:
	if inscribe_blocker(data, weapon_id, glyph) != "": return false
	if not Economy.spend_coins(data, INSCRIBE_COST): return false
	if not data.get("inscriptions") is Dictionary: data["inscriptions"] = {}
	data["inscriptions"][weapon_id] = glyph
	return true

# ---------------------------------------------------------------- combate

static func foe_kind(body: Node) -> String:
	if body == null: return ""
	if bool(body.get("is_boss")): return "boss"
	return str(body.get("archetype")) if body.get("archetype") != null else ""

## 1,5 na fraqueza, 0,65 na resistência, 1 no resto.
static func multiplier(glyph: String, kind: String) -> float:
	if glyph != "" and NIGHT_WEAK.get(kind, "") == glyph: return WEAK
	var affinity: Dictionary = AFFINITY.get(kind, {})
	if glyph == "" or affinity.is_empty(): return 1.0
	if affinity["weak"] == glyph: return WEAK
	if affinity["resist"] == glyph: return RESIST
	return 1.0

static func scaled(amount: int, glyph: String, body: Node) -> int:
	if amount <= 0: return amount
	return maxi(1, roundi(amount * multiplier(glyph, foe_kind(body))))

## Thoth: conta os acertos no alvo e devolve true no terceiro (o alvo perde o equilíbrio).
static func mind_stagger(glyph: String, body: Node) -> bool:
	if glyph != "thoth" or body == null: return false
	var hits := int(body.get_meta("glyph_mind_hits", 0)) + 1
	body.set_meta("glyph_mind_hits", 0 if hits >= MIND_HITS else hits)
	return hits >= MIND_HITS

## Depois do acerto: queimadura, lentidão ou vida devolvida a Senu.
static func after_hit(player: Node, body: Node, glyph: String, dealt: int) -> void:
	if body == null or not is_instance_valid(body): return
	match glyph:
		"sekhmet":
			if not bool(body.get("dead")): GlyphStatus.of(body).burn(maxi(1, roundi(dealt * BURN_SHARE)))
		"hapi":
			if not bool(body.get("dead")): GlyphStatus.of(body).slow()
		"apep":
			var gain := maxi(1, roundi(dealt * DRAIN_SHARE))
			var before := int(player.get("health"))
			player.set("health", mini(int(player.get("max_health")), before + gain))
			if int(player.get("health")) != before: player.emit_signal("stats_changed")

# ---------------------------------------------------------------- save

static func normalize(data: Dictionary) -> void:
	if not data.get("inscriptions") is Dictionary: data["inscriptions"] = {}

static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() > WeaponCatalog.IDS.size(): return false
	for id in value:
		if not id is String or id not in WeaponCatalog.IDS or not value[id] is String or not GLYPHS.has(value[id]): return false
	return true
