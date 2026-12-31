extends RefCounted
## Habilidades de alma (GDD: as partes da alma egípcia). Fase 5, entrega 3 (16/12/2026):
## a primeira é o Ren, o Nome, achada no Arquivo dos Nomes Velados (names_gallery.gd).
## No save, o campo opcional `souls` lista as almas recuperadas; saves sem ele abrem iguais
## (VERSION 1). Como o resto do progresso, só fica no disco quando Senu medita numa torre.

const SOULS := {
	"ren": {
		"name": "Ren",
		"title": "Ren · o Nome",
		"key": "G",
		"description": "Senu pronuncia o nome gravado num cartucho: paredes veladas se abrem e os Apagados perdem o escudo.",
	},
	# Fase 6, entrega 2: a sombra que guardava o que Senu perde ao morrer agora obedece (soul_sheut.gd).
	"sheut": {
		"name": "Sheut",
		"title": "Sheut · a Sombra",
		"key": "V",
		"description": "Senu solta a própria sombra: ela passa grades e água funda e aciona o mecanismo; o corpo tem 12 s para fazer o mesmo.",
	},
}

static func has(data: Dictionary, id: String) -> bool:
	var souls: Variant = data.get("souls", [])
	return souls is Array and id in souls

## Devolve true só na primeira vez.
static func grant(data: Dictionary, id: String) -> bool:
	if not SOULS.has(id) or has(data, id):
		return false
	if not data.get("souls") is Array:
		data["souls"] = []
	data["souls"].append(id)
	return true

static func title(id: String) -> String:
	return str(SOULS.get(id, {}).get("title", id))

## Validação do save: lista de almas conhecidas, sem repetir.
static func valid(value: Variant) -> bool:
	if not value is Array or value.size() > SOULS.size():
		return false
	var seen := {}
	for id in value:
		if not id is String or not SOULS.has(id) or seen.has(id):
			return false
		seen[id] = true
	return true
