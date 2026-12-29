extends RefCounted
## Últimas peças do modelo antigo trocadas pelas 3D (28/12/2026, aprovadas por Kauã no canvas "Objetos que faltam trocar"):
## braseiros, arcos, templetes, casa do sal, escada, muros em ruína, cabeços do cais, lugar das Adagas, Ilha do Bennu e
## objetos de missão. A arte está em assets/world/bairros_3d_v1/rest_* (tools/blender/objetos_3d/restantes.py).
##
## Só tabelas: quem desenha é bairros_3d.gd (peças de cena), interactable.gd (adagas e missões), isle.gd (ilhas) e
## house_interior.gd (braseiro das casas). IDs, posições e missões não mudam. Volta com `-- --objetos-antigos`.
const Layout = preload("res://scripts/world/port_layout.gd")

## Braseiro por sala; as que não estão aqui ficam com o de ruína.
const BRASEIRO := {"p1": "cais", "bridge": "cais", "lower_dock": "cais", "copper_dock": "cais", "wreck": "cais",
	"hub": "pedra", "p4": "pedra", "b1": "pedra"}
const ARCO_RUINA := ["p3", "bridge", "oracle"]
## Peças com fogo: três quadros (nome, nome_f1, nome_f2).
const FOGO := ["rest_braseiro_pedra", "rest_braseiro_cais", "rest_braseiro_ruina", "rest_braseiro_casa", "rest_bennu_braseiro"]
## Peças das ilhas (folha isle_v1) com versão 3D.
const ILHA := {"rock_a": "rest_rocha_a", "rock_b": "rest_rocha_b", "net": "rest_rede", "brazier_on": "rest_bennu_braseiro",
	"brazier_off": "rest_bennu_braseiro_apagado", "altar_closed": "rest_bennu_altar", "altar_open": "rest_bennu_altar_aberto"}
const MISSAO := {"quest_mirra": "rest_missao_mirra", "quest_tenaz": "rest_missao_tenaz", "quest_escala": "rest_missao_escala"}


static func room_at(tile: Vector2) -> String:
	for room in Layout.ROOMS:
		if Rect2(room["rect"]).grow(.3).has_point(tile):
			return room["id"]
	return ""


## Nome da peça nova para uma peça de cena que nenhum bairro trocou, ou "".
static func pick(kind: String, tile: Vector2) -> String:
	var room := room_at(tile)
	match kind:
		"torch":
			return "rest_braseiro_" + str(BRASEIRO.get(room, "ruina"))
		"arch":
			return "rest_arco_ruina" if room in ARCO_RUINA else "rest_arco_inteiro"
		"temple":
			return "rest_templete_claustro" if room == "cloister" else "rest_templete_ibis"
		"warehouse":
			return "rest_casa_sal" if room == "salt_road" else ""
		"stairs":
			return "rest_escada_sinos"
		"bollard":
			return "rest_cabeco"
		"wall":
			# Os muros à vista; os trechos cobertos pelo Porto Natural continuam escondidos.
			if room in ["cloister", "ibis"]:
				return "rest_muro_claustro" if room == "cloister" else "rest_muro_ibis"
			return "rest_muro_claustro" if posmod(int(tile.x), 2) == 0 else "rest_muro_ibis"
		"rubble":
			return "arq_entulho" if int(absf(tile.x)) % 2 == 1 else "arq_entulho_b"
		"kit_esfinge":
			return "sinos_esfinge" if tile.x < 35.0 else "sinos_esfinge_b"
	return ""


static func ilha(piece: String, at: Vector2) -> String:
	if piece == "column_broken":
		var tile := Layout.unproject(at)
		return "rest_coluna_a" if int(tile.x + tile.y) % 2 == 0 else "rest_coluna_b"
	return str(ILHA.get(piece, ""))


## Centro da base: o cenário das ilhas fica centrado no nó, como a folha antiga. Braseiros e altar do Bennu, onde Senu
## para na frente, têm o pivô na quina da frente, como o resto do porto.
static func centro(art: Dictionary) -> Vector2:
	if str(art["name"]).begins_with("rest_bennu"):
		return Vector2.ZERO
	var feet: Array = art.get("foundations", [])
	if feet.is_empty():
		return Vector2(0, -10)
	var box := Rect2(feet[0][0], Vector2.ZERO)
	for polygon in feet:
		for point in polygon:
			box = box.expand(point)
	return box.get_center().round()


## Base sólida da peça da ilha, no espaço do nó.
static func base(art: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	var feet: Array = art.get("foundations", [])
	if not feet.is_empty():
		for point in feet[0]:
			points.append(point - centro(art))
	return points
