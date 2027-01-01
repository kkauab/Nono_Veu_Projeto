extends RefCounted

## Casa da Vida (dungeon opcional do Arquivo, 30/12/2026; docs/CASA_DA_VIDA.md): só dados.
## Salas, passagens, paredes internas, portas, peças e textos, em coordenadas locais; `at()` soma
## ORIGIN. Fica a leste das Catacumbas, na escala 1:1 dos interiores (port_layout.INTERIOR_X).
## Sem preload de outros módulos: o HUD, o som e o Sheut também leem daqui.

const ORIGIN := Vector2i(760, 0)
## Contorno em tiles do mundo (com folga), para `has_point`.
const BOUNDS := Rect2(725, -35, 110, 75)
const NAME := "Casa da Vida"
const REST := "vida_rest"

## A porta do templo no Arquivo dos Nomes Velados, em tiles do Porto, e onde Senu volta.
const TEMPLE := {"door": Vector2(5, -31.9), "outside": Vector2(5, -31.4)}

## tint multiplica a textura do chão; wall é o estilo pintado (life_house_paint.gd); sound é o
## perfil de ambient_profiles.gd.
const ROOMS := [
	{"id": "vida_entrada", "name": "Casa da Vida", "rect": Rect2i(-1, 4, 3, 3), "theme": "arena", "tint": Color(1.16, .95, .78), "wall": "entrada", "sound": "scribes"},
	{"id": "vida_colunas", "name": "Sala das Colunas", "rect": Rect2i(2, -1, 15, 13), "theme": "arena", "tint": Color(1.16, .95, .78), "wall": "colunas", "sound": "scribes"},
	{"id": "vida_luz", "name": "Ala da Luz", "rect": Rect2i(-3, -19, 11, 15), "theme": "arena", "tint": Color(1.14, 1.02, .92), "wall": "luz", "sound": "scribes"},
	{"id": "vida_estantes", "name": "Ala das Estantes", "rect": Rect2i(10, -19, 11, 15), "theme": "wood", "tint": Color(1, .96, .86), "wall": "estantes", "sound": "scribes"},
	{"id": "vida_nomes", "name": "Ala dos Nomes", "rect": Rect2i(3, 15, 13, 11), "theme": "crypt", "tint": Color(.92, .96, 1), "wall": "nomes", "sound": "names"},
	{"id": "vida_nicho", "name": "Nicho Selado", "rect": Rect2i(19, 17, 5, 6), "theme": "stone", "tint": Color(.86, .80, .98), "wall": "nicho", "sound": "names"},
	{"id": "vida_registro", "name": "Sala do Registro", "rect": Rect2i(20, 0, 12, 10), "theme": "arena", "tint": Color(1.14, .97, .86), "wall": "registro", "sound": "scribes"},
	{"id": "vida_salao", "name": "Salão do Arquivista", "rect": Rect2i(35, -2, 17, 15), "theme": "arena", "tint": Color(1.1, .82, .68), "wall": "salao", "sound": "names"},
	{"id": "vida_camara", "name": "Câmara", "rect": Rect2i(55, 1, 9, 9), "theme": "arena", "tint": Color(1.2, .92, .64), "wall": "camara", "sound": "scribes"},
]

## Passagens de 3 × 3 tiles; cada uma pertence à sala para onde leva.
const PASSAGES := [
	{"rect": Rect2i(3, -4, 3, 3), "room": "vida_luz"},
	{"rect": Rect2i(12, -4, 3, 3), "room": "vida_estantes"},
	{"rect": Rect2i(8, 12, 3, 3), "room": "vida_nomes"},
	{"rect": Rect2i(16, 19, 3, 3), "room": "vida_nicho"},
	{"rect": Rect2i(17, 4, 3, 3), "room": "vida_registro"},
	{"rect": Rect2i(32, 4, 3, 3), "room": "vida_salao"},
	{"rect": Rect2i(52, 4, 3, 3), "room": "vida_camara"},
]

## Paredes baixas dentro das alas: [fileira, x de início, x de fim, vãos].
const INNER_WALLS := {
	"vida_luz": [[-10, -3, 7, [2]]],
	"vida_estantes": [[-10, 10, 20, [15]], [-14, 10, 20, [13, 17]], [-17, 10, 20, [13]]],
}

## As portas, na ordem em que o caminho as encontra. `a` e `b` são as pontas do batente; `front`,
## onde Senu para diante dela; `beyond`, o que ela fecha; `needs`, a condição lida do save. Este é
## o caminho único: quem resolve um enigma grava a condição e chama LifeHouse.sync_doors(game).
const DOORS := [
	{"id": "luz", "a": Vector2(1.5, -9.5), "b": Vector2(2.5, -9.5), "front": Vector2(2, -9), "needs": {"flags": ["vida_luz_1"]},
		"beyond": [Rect2i(-3, -19, 11, 10)], "label": "Examinar a porta",
		"text": ["Porta do olho", "Um olho talhado na madeira, de pálpebra baixa. Não há tranca nem argola. Enquanto a luz não o procurar, ele dorme."]},
	{"id": "estantes", "a": Vector2(14.5, -9.5), "b": Vector2(15.5, -9.5), "front": Vector2(15, -9), "needs": {"flags": ["vida_estantes_1"]},
		"beyond": [Rect2i(10, -19, 11, 10)], "label": "Examinar a porta",
		"text": ["Porta das prateleiras", "Prateleiras talhadas na madeira, sem um rolo. A folha não cede enquanto as estantes da ala não estiverem no lugar."]},
	{"id": "nicho", "a": Vector2(15.5, 21.5), "b": Vector2(15.5, 18.5), "front": Vector2(15, 20), "needs": {"flags": ["vida_ren"]},
		"beyond": [Rect2i(16, 17, 8, 6)], "label": "Ler a parede raspada",
		"text": ["Parede raspada", "Um nome foi raspado deste reboco. Em volta, a tinta está intacta. Falta quem o diga."],
		"ren_text": ["Parede raspada", "Um nome foi raspado deste reboco. O que não se lê ainda pode ser dito em voz alta."]},
	{"id": "registro", "a": Vector2(19.5, 6.5), "b": Vector2(19.5, 3.5), "front": Vector2(19, 5), "beyond": [Rect2i(20, -2, 44, 15)],
		"needs": {"collected": ["vida_placa_luz", "vida_placa_estantes", "vida_placa_nomes"]}, "label": "Examinar a porta do Registro",
		"text": ["Porta do Registro", "Três encaixes no cedro: um sol, um rolo e um nome."]},
	{"id": "salao", "a": Vector2(34.5, 6.5), "b": Vector2(34.5, 3.5), "front": Vector2(34, 5), "beyond": [Rect2i(35, -2, 29, 15)],
		"needs": {"collected": ["vida_registro"], "world": ["vida_arquivista"]}, "label": "Examinar a porta do Salão",
		"text": ["Porta do Salão", "No lugar do nome do dono, só a madeira lisa. Sem o nome, ela não se abre."],
		"quiet_text": ["Porta do Salão", "O nome voltou à madeira, com a tinta ainda fresca: “Khaemu.” Senu o diz em voz alta. Do outro lado ninguém responde, e a porta continua fechada."]},
	{"id": "camara", "a": Vector2(54.5, 6.5), "b": Vector2(54.5, 3.5), "front": Vector2(54, 5), "beyond": [Rect2i(55, 1, 9, 9)],
		"needs": {"defeated": ["vida_arquivista"]}, "label": "Examinar a porta da Câmara",
		"text": ["Porta da Câmara", "Nenhum som do outro lado. Quem guarda o Salão guarda também esta porta."]},
]

const MARKERS := {
	"vida_rest": Vector2(9, 5), "vida_rest_spawn": Vector2(9, 6.1),
	"arrival": Vector2(.4, 5), "exit": Vector2(-1.1, 5),
}

## Pontos de leitura: um por ala, para dizer o que se fazia ali.
const READINGS := {
	"entrada": [Vector2(1, 3.9), "Ler a inscrição da entrada", "Casa da Vida", "“Aqui se copia o que não pode morrer.”"],
	"luz": [Vector2(1, -5), "Ler a parede da Ala da Luz", "Ala da Luz", "“Copie de manhã, quando a luz entra sem ser chamada. À noite a mão inventa.”"],
	"estantes": [Vector2(18.6, -9), "Ler a etiqueta das estantes", "Ala das Estantes", "“Remédios, marés, partos, eclipses. Devolva cada rolo ao lugar: quem o procura pode estar com pressa.”"],
	"nomes": [Vector2(6, 16), "Ler a parede dos nomes", "Ala dos Nomes", "Fileiras de nomes em ouro sobre azul. Alguns foram raspados com cuidado, um traço de cada vez.\n\nEmbaixo, em letra menor: “Aqui ficam só os nomes. As pedras do pátio dizem o que cada um fazia.”"],
	"registro": [Vector2(26.4, .9), "Ler a estela grande", "Sala do Registro", "Um nome foi raspado desta pedra. Dele ficou só uma linha:\n\n“Antes de escrever, ele media a água.”"],
	"nicho": [Vector2(21.2, 20.7), "Olhar o canto do escriba", "Nicho Selado", "Uma mesa, uma esteira, uma lâmpada. Alguém escrevia aqui, escondido dos outros escribas."],
}

## As cinco estelas: [flag, tile do mundo onde se lê, título, texto]. As quatro primeiras são pedras
## que já estavam no pátio do Arquivo; a última fica na Sala das Colunas. O caderno guarda o que foi
## lido (senu_notes.gd).
const STELAE := [
	["vida_estela_1", Vector2(.60, -32.3), "Estela de Neferu", "“Neferu, padeira. O cais acordava com o cheiro do seu forno.”"],
	["vida_estela_2", Vector2(2.40, -32.3), "Estela de Senbi", "“Senbi, remador. Levou todos à outra margem e voltou sozinho.”"],
	["vida_estela_3", Vector2(2.03, -24.5), "Estela de Iahmes", "“Iahmes, ferreiro. Nenhum barco seu perdeu um cravo.”"],
	["vida_estela_4", Vector2(.83, -23.8), "Estela de Taheret", "“Taheret, tecelã. Fez uma vela inteira, sem emenda.”"],
	["vida_estela_5", Vector2(769, -.2), "Estela raspada", "“…, das marés. Contou sete cheias antes de contar nomes.”"],
]

## As três placas do Registro, na ordem dos encaixes da porta: [id, forma, ala].
const PLATES := [["vida_placa_luz", "o sol", "da Luz"], ["vida_placa_estantes", "o rolo", "das Estantes"], ["vida_placa_nomes", "o nome", "dos Nomes"]]

## Janelas altas da Ala da Luz, no tile de parede: a luz do dia cai no chão diante delas.
const WINDOWS := [Vector2i(0, -19), Vector2i(4, -19), Vector2i(-3, -16), Vector2i(-3, -11), Vector2i(-3, -9)]

## Faixas pintadas no chão: [retângulo em tiles, largura, cor].
const BLUE := Color(.16, .33, .50, .62)
const GOLD := Color(.80, .62, .28, .62)
const RED := Color(.55, .22, .15, .55)
const BANDS := [
	[Rect2(2.1, -.9, 13.8, 11.8), .16, BLUE], [Rect2(2.4, -.6, 13.2, 11.2), .06, GOLD],
	[Rect2(7.1, 3.1, 3.8, 3.8), .14, BLUE], [Rect2(7.4, 3.4, 3.2, 3.2), .06, GOLD],
	[Rect2(-2.9, -18.9, 9.8, 7.8), .10, GOLD], [Rect2(-2.9, -8.9, 9.8, 3.8), .10, GOLD],
	[Rect2(3.1, 15.1, 11.8, 9.8), .14, GOLD],
	[Rect2(20.1, .1, 10.8, 8.8), .14, BLUE], [Rect2(21.5, 1.5, 8, 6), .08, RED],
	[Rect2(35.1, -1.9, 15.8, 13.8), .18, RED], [Rect2(35.45, -1.55, 15.1, 13.1), .06, GOLD],
	[Rect2(55.1, 1.1, 7.8, 7.8), .20, BLUE], [Rect2(55.5, 1.5, 7, 7), .08, GOLD], [Rect2(57.6, 2.6, 2.8, 2.8), .10, GOLD],
]
## Passadeiras: [retângulo, cor do pano, cor da beira].
const RUNNERS := [
	[Rect2(35.5, 4.1, 11.5, 1.8), Color(.47, .16, .12, .62), GOLD],
	[Rect2(-1.4, 4.1, 8.2, 1.8), Color(.14, .30, .46, .50), GOLD],
]
## A Sala do Registro é uma folha pautada: 8 × 6 casas.
const PAGE := Rect2(21.5, 1.5, 8, 6)

## Braseiros e lâmpadas: [tile, raio da poça de luz].
const LIGHTS := [
	[Vector2(2.4, 1.2), 92.0], [Vector2(15.8, -.6), 92.0], [Vector2(2.4, 11.3), 92.0], [Vector2(15.6, 11.3), 92.0],
	[Vector2(6.8, -18.7), 84.0], [Vector2(-2.6, -5.2), 84.0],
	[Vector2(19.9, -5.3), 84.0], [Vector2(10.3, -11.4), 74.0], [Vector2(20, -12), 74.0],
	[Vector2(3.4, 15.4), 92.0], [Vector2(14.7, 15.4), 92.0], [Vector2(3.3, 24.7), 84.0], [Vector2(14.7, 24.7), 84.0],
	[Vector2(20.4, 9), 84.0], [Vector2(31.2, .5), 92.0], [Vector2(31.2, 9), 84.0], [Vector2(25.3, -.3), 74.0], [Vector2(27.6, -.3), 74.0],
	[Vector2(35.5, -1.5), 100.0], [Vector2(51, -1.5), 100.0], [Vector2(35.5, 12), 100.0], [Vector2(51, 12), 100.0],
	[Vector2(55.5, 1.5), 92.0], [Vector2(63, 1.5), 92.0], [Vector2(55.5, 9), 92.0], [Vector2(63, 9), 92.0],
	[Vector2(23.1, 17.6), 74.0],
]

## Peças: [arte de bairros_3d ou coluna de life_house_paint.gd, tile, espelhada, sólida]. As peças
## dos enigmas (espelhos, estantes móveis, placas, alavanca) e o Cálamo entram nas entregas
## seguintes; os lugares delas estão em docs/CASA_DA_VIDA.md e ficam livres aqui.
const PROPS := [
	# Sala das Colunas: quatro colunas de papiro, escribas de pedra à entrada, bancadas ao fundo.
	["coluna_azul", Vector2(5, 2), false, true], ["coluna_azul", Vector2(13, 2), false, true],
	["coluna_azul", Vector2(5, 8), false, true], ["coluna_azul", Vector2(13, 8), false, true],
	["escr_escriba", Vector2(2.3, 3), false, true], ["escr_escriba_b", Vector2(2.3, 7.2), false, true],
	["escr_estela_b", Vector2(9, -1.1), false, true],
	["geral_estante_a", Vector2(7.2, -1.1), false, true], ["geral_estante_c", Vector2(10.9, -1.1), false, true],
	["escr_mesa", Vector2(3.6, 10.2), false, true], ["escr_mesa_b", Vector2(6.4, 10.2), false, true],
	["escr_mesa", Vector2(12.3, 10.2), false, true], ["escr_potes", Vector2(15.3, 9.3), false, true],
	["escr_potes", Vector2(2.4, 9), false, true], ["escr_esteira", Vector2(5, 10.9), false, false], ["escr_esteira_b", Vector2(13.8, 10.9), false, false],
	["sinos_braseiro_b", Vector2(2.4, 1.2), false, true], ["sinos_braseiro_b", Vector2(15.8, -.6), false, true],
	["sinos_braseiro_b", Vector2(2.4, 11.3), false, true], ["sinos_braseiro_b", Vector2(15.6, 11.3), false, true],
	# Ala da Luz: mesas de quem copia de manhã. Nada redondo, dourado ou alto: só espelho, pano,
	# fresta e Olho podem parecer mexer com a luz, e atrás deles não fica móvel.
	["obs_mesa_b", Vector2(0, -15.4), false, true], ["geral_cestos", Vector2(2, -18.9), false, true],
	["escr_potes", Vector2(7, -14.6), false, true], ["obs_mesa", Vector2(-.6, -5.1), false, true],
	["escr_escriba", Vector2(7, -9), false, true], ["escr_esteira", Vector2(0, -11.4), false, false],
	["sinos_braseiro_b", Vector2(6.8, -18.7), false, true], ["sinos_braseiro_b", Vector2(-2.6, -5.2), false, true],
	# Ala das Estantes: rolos do chão ao teto.
	["geral_estante_a", Vector2(11.2, -19.1), false, true], ["geral_estante_c", Vector2(14.6, -19.1), false, true],
	["geral_estante_a", Vector2(19.4, -19.1), false, true],
	["geral_estante_a", Vector2(9.9, -8), true, true], ["geral_estante_c", Vector2(9.9, -6), true, true],
	["geral_cestos", Vector2(19.9, -8), false, true], ["escr_mesa_b", Vector2(16.4, -5.3), false, true], ["escr_potes", Vector2(11.4, -5.2), false, true],
	["reg_papiro", Vector2(18.2, -11.6), false, false],
	["sinos_braseiro_b", Vector2(19.9, -5.3), false, true], ["cata_lampada", Vector2(10.3, -11.4), false, true], ["cata_lampada", Vector2(20, -12), false, true],
	# Ala dos Nomes: três sarcófagos e estelas de nomes. A mesa das plaquinhas é de life_house_names.gd.
	["arq_sarcofago", Vector2(4.5, 18), false, true], ["arq_sarcofago_c", Vector2(8.5, 18), false, true], ["arq_sarcofago_b", Vector2(13.5, 18), false, true],
	["escr_estela_b", Vector2(5, 15.2), false, true], ["escr_estela", Vector2(13, 15.2), false, true],
	["cata_canopos", Vector2(3.2, 21), false, true], ["sinos_oferenda", Vector2(3.4, 23), true, true], ["ped_estela_thoth", Vector2(12, 24.8), false, true],
	["sinos_braseiro_b", Vector2(3.4, 15.4), false, true], ["sinos_braseiro_b", Vector2(14.7, 15.4), false, true],
	["sinos_braseiro_b", Vector2(3.3, 24.7), false, true], ["sinos_braseiro_b", Vector2(14.7, 24.7), false, true],
	# Sala do Registro. As duas lâmpadas ladeiam a estela da pista.
	["geral_estante_a", Vector2(21.4, -.1), false, true], ["geral_estante_c", Vector2(24, -.1), false, true], ["geral_estante_a", Vector2(28.8, -.1), false, true],
	["escr_estela_grande", Vector2(26.4, 0), false, true], ["escr_mesa", Vector2(25.5, 9), false, true], ["escr_potes", Vector2(28, 9.1), false, true],
	["sinos_braseiro_b", Vector2(20.4, 9), false, true], ["sinos_braseiro_b", Vector2(31.2, .5), false, true], ["sinos_braseiro_b", Vector2(31.2, 9), false, true],
	["cata_lampada", Vector2(25.3, -.3), false, true], ["cata_lampada", Vector2(27.6, -.3), false, true],
	# Salão do Arquivista.
	["coluna_rubra", Vector2(39, 4), false, true], ["coluna_rubra", Vector2(47, 4), false, true],
	["coluna_rubra", Vector2(39, 9), false, true], ["coluna_rubra", Vector2(47, 9), false, true],
	["escr_estela_grande", Vector2(43, -1.9), false, true], ["geral_estante_c", Vector2(40.6, -2.1), false, true], ["geral_estante_c", Vector2(45.4, -2.1), false, true],
	["escr_escriba", Vector2(35.3, 1.4), false, true], ["escr_escriba_b", Vector2(35.3, 9), false, true],
	["sinos_braseiro_b", Vector2(35.5, -1.5), false, true], ["sinos_braseiro_b", Vector2(51, -1.5), false, true],
	["sinos_braseiro_b", Vector2(35.5, 12), false, true], ["sinos_braseiro_b", Vector2(51, 12), false, true],
	# Câmara da Palavra.
	["cata_pilar_djed", Vector2(57, .9), false, true], ["cata_pilar_djed", Vector2(61, .9), false, true], ["obs_babuino", Vector2(55.2, 3), true, true],
	["obs_babuino", Vector2(55.2, 8), true, true],
	["sinos_braseiro_b", Vector2(55.5, 1.5), false, true], ["sinos_braseiro_b", Vector2(63, 1.5), false, true],
	["sinos_braseiro_b", Vector2(55.5, 9), false, true], ["sinos_braseiro_b", Vector2(63, 9), false, true],
	# Nicho Selado.
	["obs_mesa_b", Vector2(21, 17.1), false, true], ["escr_esteira", Vector2(21.2, 21.6), false, false], ["vozes_estante_anforas", Vector2(18.9, 18), true, true],
	["cata_lampada", Vector2(23.1, 17.6), false, true],
]
const FIRES := {"sinos_braseiro_b": 5.0, "cata_lampada": 3.0}

## Os inimigos comuns da Casa e onde cada um espera (life_house.gd, ENEMIES). O Arquivista é de
## archivist_encounter.gd.
const ENEMY_PLACES := [
	{"id": "vida_escriba_01", "kind": "escriba", "tile": Vector2(14, 1)}, {"id": "vida_escriba_02", "kind": "escriba", "tile": Vector2(18, -6)},
	{"id": "vida_vigia_01", "kind": "vigia", "tile": Vector2(4, -15)}, {"id": "vida_vigia_02", "kind": "vigia", "tile": Vector2(13, 24)},
	{"id": "vida_selos_01", "kind": "selos", "tile": Vector2(6, 21)},
]

## O Escriba que um nome errado acorda na Ala dos Nomes.
const WOKEN := "vida_escriba_nomes"

## Quem está no mundo agora, entre os que as portas pedem em "world" (LifeHouse.sync_doors
## atualiza): a do Salão não se abre para uma sala vazia. Quem já foi vencido também conta.
static var present: Array = []

static var _cache := {}
static var _walls := {}


static func at(tile: Vector2) -> Vector2:
	return tile + Vector2(ORIGIN)


## Os inimigos que toda torre renova.
static func enemy_ids() -> Array:
	return ENEMY_PLACES.map(func(place): return place["id"]) + [WOKEN]


static func marker(id: String) -> Vector2:
	return at(MARKERS[id])


## Um tile do mundo está na área da Casa.
static func has_point(tile: Vector2) -> bool:
	return BOUNDS.has_point(tile)


static func room(id: String) -> Dictionary:
	for entry in ROOMS:
		if entry["id"] == id:
			return entry
	return {}


## Chão que se pisa: tile do mundo → id da sala.
static func tiles() -> Dictionary:
	if _cache.is_empty():
		for entry in PASSAGES + ROOMS:
			var id: String = entry.get("id", entry.get("room", ""))
			var rect: Rect2i = entry["rect"]
			for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
					if not is_wall(Vector2i(x, y)):
						_cache[Vector2i(x, y) + ORIGIN] = id
	return _cache


## Tiles locais das paredes baixas → id da sala.
static func inner_walls() -> Dictionary:
	if _walls.is_empty():
		for id in INNER_WALLS:
			for row in INNER_WALLS[id]:
				for x in range(row[1], row[2] + 1):
					if x not in row[3]:
						_walls[Vector2i(x, row[0])] = id
	return _walls


static func is_wall(local: Vector2i) -> bool:
	return inner_walls().has(local)


## A sala sob um tile do mundo, ou "" fora do chão.
static func room_at(tile: Vector2) -> String:
	return str(tiles().get(Vector2i(tile.round()), ""))


## O nome que o HUD mostra; nas passagens e entre um tile e outro continua o anterior.
static func area_name(tile: Vector2, area: String, previous: String) -> String:
	if not has_point(tile):
		return area
	var here := room(room_at(tile))
	if not here.is_empty() and here["rect"].has_point(Vector2i(tile.round()) - ORIGIN):
		return here["name"]
	return previous if ROOMS.any(func(entry): return entry["name"] == previous) else NAME


static func sound(tile: Vector2) -> String:
	return str(room(room_at(tile)).get("sound", "scribes"))


## As condições que faltam para a próxima porta do caminho principal, na ordem do desenho. Vazio
## quando a Casa está vencida.
static func missing(data: Dictionary) -> Array:
	for id in ["registro", "salao", "camara"]:
		var left := []
		for list in ["collected", "defeated"]:
			for wanted in door(id)["needs"].get(list, []):
				if wanted not in data.get(list, []):
					left.append(wanted)
		if not left.is_empty():
			return left
	return []


## O que Senu procura aqui, lido das mesmas condições das portas. `awake` diz se algo que falta já
## está no mundo (life_house.gd, awake): só o Arquivista pode não estar.
static func objective(data: Dictionary, awake: bool) -> String:
	var left := missing(data)
	if left.is_empty():
		return "A Casa da Vida tem de novo o nome do seu escriba."
	if left == ["vida_registro"]:
		if data.get("flags", {}).get("vida_khaemu", false):
			return "O registro se abriu. Leia o que está escrito nele."
		return "A porta do Registro se abriu. Encontre o nome que falta."
	if left == ["vida_arquivista"] and not awake:
		return "O nome voltou ao Registro. A porta do Salão ainda não responde."
	if left == ["vida_arquivista"]:
		return "A porta do Salão se abriu. Descubra quem ainda o guarda."
	var wings := PLATES.filter(func(plate): return plate[0] in left).map(func(plate): return plate[2])
	if wings.size() == 1:
		return "Encontre a placa do Registro na Ala %s." % wings[0]
	return "Encontre as placas do Registro nas alas %s." % ("da Luz, das Estantes e dos Nomes" if wings.size() == 3 else wings[0] + " e " + wings[1])


## Os encaixes da porta do Registro que já têm a sua placa.
static func sockets(data: Dictionary) -> Array:
	return PLATES.map(func(plate): return plate[0] in data.get("collected", []))


## A fala da porta do Registro conta os encaixes vazios.
static func sockets_text(data: Dictionary) -> String:
	var empty := PLATES.filter(func(plate): return plate[0] not in data.get("collected", [])).map(func(plate): return plate[1])
	match empty.size():
		3: return " Os três estão vazios."
		2: return " Faltam %s e %s." % empty
		1: return " Falta %s." % empty[0]
	return ""


# ---------------------------------------------------------------- portas

static func door(id: String) -> Dictionary:
	for entry in DOORS:
		if entry["id"] == id:
			return entry
	return {}


## A condição da porta, lida de um registro do save.
static func door_open(id: String, data: Dictionary) -> bool:
	var needs: Dictionary = door(id)["needs"]
	for flag in needs.get("flags", []):
		if not bool(data.get("flags", {}).get(flag, false)):
			return false
	for list in ["collected", "defeated"]:
		for wanted in needs.get(list, []):
			if wanted not in data.get(list, []):
				return false
	return needs.get("world", []).all(func(wanted): return wanted in present or wanted in data.get("defeated", []))


## Os passos que as portas fechadas impedem: [tile do mundo, tile vizinho] nos dois sentidos.
static func closed_steps(data: Dictionary) -> Dictionary:
	var result := {}
	for entry in DOORS:
		if door_open(entry["id"], data):
			continue
		var a: Vector2 = entry["a"]
		var b: Vector2 = entry["b"]
		var across := Vector2(.5, 0) if a.x == b.x else Vector2(0, .5)
		var length := roundi(a.distance_to(b))
		for index in range(length):
			var middle := at(a.lerp(b, (index + .5) / length))
			var near := Vector2i((middle - across).round())
			var far := Vector2i((middle + across).round())
			result[[near, far]] = true
			result[[far, near]] = true
	return result


## Todo chão a que se chega a pé desde a entrada com as portas deste registro.
static func reach(data: Dictionary) -> Dictionary:
	var closed := closed_steps(data)
	var start := Vector2i(marker("arrival").round())
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = tile + direction
			if tiles().has(next) and not seen.has(next) and not closed.has([tile, next]):
				seen[next] = true
				queue.append(next)
	return seen


## Onde a sombra da morte espera (tile do mundo): no lugar dela, ou diante da primeira porta que
## um registro mais antigo ainda tem fechada. A do Salão espera um passo antes, em (33, 5).
static func shade_place(tile: Vector2, data: Dictionary) -> Vector2:
	var local := Vector2i(tile.round()) - ORIGIN
	for entry in DOORS:
		if not door_open(entry["id"], data) and entry["beyond"].any(func(rect): return rect.has_point(local)):
			var front: Vector2 = entry["front"]
			return at(front - Vector2(1, 0) if entry["a"].x == entry["b"].x else front)
	return tile
