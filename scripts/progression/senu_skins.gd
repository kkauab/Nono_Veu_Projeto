extends RefCounted
## Skins (vestes) do Senu, aprovadas por Kauã em 01/01/2027. Só aparência: dano, tempos e colisão não mudam.
## A arte sai de tools/blender/senu_3d2d_v1/skins.py para assets/sprites/senu_3d2d_v1/skins/<id>/.
##
## Liberada não vai para o save: é lida do que ele já guarda (chefes vencidos, lugares visitados, marcas da
## noite), então uma jornada antiga recebe na hora o que já conquistou. Só a escolhida é gravada ("skin",
## opcional), na próxima torre, como o resto da jornada.

const View = preload("res://scripts/actors/senu_3d2d_view.gd")
const Remo = preload("res://scripts/world/senu_remo_view.gd")
const FACES := "res://assets/ui/vestes/%s.png"
const BASE := "base"
const ISLES := {"isle": "Ilha do Bennu", "ibis": "Ilha do Íbis", "wreck": "Recife do Navio"}
const NIGHT := {"vulto": "noite_vulto", "chacal": "noite_chacal"}
## "needs": {"defeated": id} | {"visited": [salas]} | {"flags": [marcas]}; vazio = desde o começo.
const SKINS := [
	{"id": "base", "name": "Discípulo", "place": "Porto", "needs": {}, "how": "Já vem com Senu",
		"text": "A roupa de sempre, com a capa verde-azulada."},
	{"id": "eco", "name": "Eco das Irmãs", "place": "Catacumbas do Eco", "needs": {"defeated": "irmas_do_eco"}, "how": "Vença as Irmãs do Eco",
		"text": "Capuz violeta e capa dividida em ouro velho e roxo, as cores das duas irmãs."},
	{"id": "escriba", "name": "Linho do Escriba", "place": "Casa da Vida", "needs": {"defeated": "vida_arquivista"}, "how": "Vença o Arquivista",
		"text": "Túnica de linho, estola azul, pena na cabeça e uma capa coberta de linhas escritas."},
	{"id": "porteiro", "name": "Bronze do Porteiro", "place": "Guarita do Retorno", "needs": {"defeated": "porteiro"}, "how": "Vença o Porteiro Sem Nome",
		"text": "Toucado vinho e ouro, peitoral e ombreiras de bronze, capa vinho."},
	{"id": "mare", "name": "Pano da Maré", "place": "Ilhas", "needs": {"visited": ["isle", "ibis", "wreck"]}, "how": "Visite todas as ilhas",
		"text": "Turbante branco e azul, lenço coral, capa listrada e uma concha no ombro."},
	{"id": "chacal", "name": "Noite do Chacal", "place": "Porto à noite", "needs": {"flags": ["noite_vulto", "noite_chacal"]}, "how": "Vença um Vulto e um Chacal de Cinza",
		"text": "Máscara de chacal com olhos dourados e capa preta com estrelas."},
]


static func definition(id: String) -> Dictionary:
	for skin in SKINS:
		if skin["id"] == id: return skin
	return SKINS[0]


static func unlocked(id: String, data: Dictionary) -> bool:
	var needs: Dictionary = definition(id)["needs"]
	if needs.has("defeated"):
		return needs["defeated"] in data.get("defeated", [])
	if needs.has("visited"):
		return needs["visited"].all(func(room): return room in data.get("visited", []))
	if needs.has("flags"):
		return needs["flags"].all(func(flag): return bool(data.get("flags", {}).get(flag, false)))
	return true


static func available(data: Dictionary) -> Array:
	return SKINS.map(func(skin): return skin["id"]).filter(func(id): return unlocked(id, data))


## O que falta, para a página das vestes: "Faltam: Ilha do Íbis, Recife do Navio".
static func how(id: String, data: Dictionary) -> String:
	var skin := definition(id)
	var needs: Dictionary = skin["needs"]
	var missing := PackedStringArray()
	if needs.has("visited"):
		for room in needs["visited"]:
			if room not in data.get("visited", []): missing.append(ISLES[room])
		if missing.size() in [1, 2]: return "Falta visitar: " + ", ".join(missing)
	if needs.has("flags"):
		var flags: Dictionary = data.get("flags", {})
		if flags.get("noite_vulto", false) and not flags.get("noite_chacal", false): return "Falta vencer um Chacal de Cinza"
		if flags.get("noite_chacal", false) and not flags.get("noite_vulto", false): return "Falta vencer um Vulto Sem Rosto"
	return str(skin["how"])


## A veste em uso. Uma escolha que a jornada ainda não liberou vale como a roupa de sempre.
static func worn(data: Dictionary) -> String:
	var id := str(data.get("skin", BASE))
	return id if definition(id)["id"] == id and unlocked(id, data) else BASE


static func wear(id: String, data: Dictionary) -> bool:
	if definition(id)["id"] != id or not unlocked(id, data):
		return false
	data["skin"] = id
	apply(data)
	return true


## Passa a veste da jornada para quem desenha Senu (em terra, no mar e no barco).
static func apply(data: Dictionary) -> void:
	View.wear(worn(data))
	Remo.wear(worn(data))


## Criatura da noite vencida: fica marcada a primeira de cada tipo.
static func night_defeated(archetype: String, data: Dictionary) -> void:
	if NIGHT.has(archetype): data["flags"][NIGHT[archetype]] = true


static func valid(value: Variant) -> bool:
	return value is String and value.length() <= 32


## Quadro da página Vestes: pintura com o lugar da veste ou, enquanto bloqueada, só o traço.
static func card(id: String, open: bool) -> Texture2D:
	return face(id + ("_pintura" if open else "_traco"))


static func face(id: String) -> Texture2D:
	var path := FACES % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
