extends RefCounted

## Catacumbas do Eco (A02, fase 6, 25/12/2026; docs/CATACUMBAS.md): só dados.
## Salas, passagens, labirinto, água, inimigos, peças e textos, em coordenadas locais.
## `at()` soma ORIGIN: as Catacumbas ficam a leste dos interiores, na escala 1:1 deles
## (port_layout.INTERIOR_X), longe do mar e do Porto. Só dados, sem preload de
## outros módulos: o HUD e o som ambiente também leem daqui.

const ORIGIN := Vector2i(660, 0)

## Contorno do mapa em tiles do mundo (com folga), para `has_point`.
const BOUNDS := Rect2(ORIGIN.x - 24, ORIGIN.y - 16, 74, 70)

## cut: cantos chanfrados, em tiles. wall: estilo das paredes do fundo (catacombs_ground.gd).
## sound: perfil de ambient_profiles.gd. Sala com "secret" só existe depois do Ren.
const ROOMS := [
	{"id": "cata_rotunda", "name": "Rotunda do Poço", "rect": Rect2i(0, 0, 13, 13), "cut": 3, "theme": "mosaic", "color": Color("6a6a6c"), "wall": "frieze", "sound": "vault"},
	{"id": "cata_banquete", "name": "Sala do Banquete", "rect": Rect2i(18, 1, 12, 11), "cut": 0, "theme": "mosaic", "color": Color("77695f"), "wall": "garland", "sound": "vault"},
	{"id": "cata_sombra", "name": "Câmara da Sombra", "rect": Rect2i(35, 2, 9, 9), "cut": 2, "theme": "crypt", "color": Color("55536a"), "wall": "shadows", "sound": "tomb"},
	{"id": "cata_vozes", "name": "Salão das Duas Vozes", "rect": Rect2i(33, 17, 13, 11), "cut": 0, "theme": "stone", "color": Color("66645e"), "wall": "voices", "sound": "vault"},
	{"id": "cata_alagado", "name": "Nível Alagado", "rect": Rect2i(14, 17, 14, 13), "cut": 0, "theme": "aqueduct", "color": Color("55686a"), "wall": "flooded", "sound": "flooded"},
	{"id": "cata_lamento", "name": "Capela do Lamento", "rect": Rect2i(-1, 18, 11, 10), "cut": 0, "theme": "mosaic", "color": Color("6f6660"), "wall": "mourners", "sound": "vault"},
	{"id": "cata_tumba", "name": "Tumba das Irmãs", "rect": Rect2i(-4, 34, 17, 15), "cut": 0, "theme": "crypt", "color": Color("575268"), "wall": "tomb", "sound": "tomb"},
	{"id": "cata_nichos", "name": "Galeria dos Nichos", "rect": Rect2i(-20, -1, 15, 15), "cut": 0, "theme": "crypt", "color": Color("5b5a60"), "wall": "loculi", "sound": "vault"},
	{"id": "cata_velado", "name": "Nicho Velado", "rect": Rect2i(-15, -12, 5, 6), "cut": 0, "theme": "crypt", "color": Color("5a5270"), "wall": "loculi", "sound": "tomb", "secret": true},
]

## Corredores de três tiles entre as salas; cada um pertence à sala para onde leva.
const PASSAGES := [
	{"rect": Rect2i(5, -7, 3, 7), "room": "cata_rotunda"},
	{"rect": Rect2i(13, 5, 5, 3), "room": "cata_banquete"},
	{"rect": Rect2i(30, 5, 5, 3), "room": "cata_sombra"},
	{"rect": Rect2i(38, 11, 3, 6), "room": "cata_vozes"},
	{"rect": Rect2i(28, 21, 5, 3), "room": "cata_alagado"},
	{"rect": Rect2i(10, 22, 4, 3), "room": "cata_lamento"},
	{"rect": Rect2i(3, 13, 3, 5), "room": "cata_rotunda"},
	{"rect": Rect2i(3, 28, 3, 6), "room": "cata_tumba"},
	{"rect": Rect2i(-9, 40, 5, 3), "room": "cata_tumba"},
	{"rect": Rect2i(-5, 5, 5, 3), "room": "cata_nichos"},
	{"rect": Rect2i(-14, -6, 3, 5), "room": "cata_velado", "secret": true},
	# O nicho atrás da segunda cabeça, fechado por grade até as duas vozes falarem juntas (entrega 2).
	{"rect": Rect2i(42, 15, 3, 2), "room": "cata_vozes"},
]
const PASSAGE_COLOR := Color("5d5c60")

## O poço da Rotunda: chão que falta, com as paredes descendo no escuro.
const WELL := Rect2i(5, 5, 3, 3)

## Nível Alagado: pedra seca, fossas fundas (não se atravessam); o resto é água rasa.
## A ilha do afogado no meio da primeira fossa. O tile ao sul dela continua fundo: lá a pedra
## sobe quando a sombra pisa a placa (catacombs_puzzles.gd).
const DRY := [Rect2i(26, 21, 2, 3), Rect2i(14, 22, 2, 3), Rect2i(14, 28, 2, 2), Rect2i(20, 22, 2, 2), Rect2i(17, 19, 1, 1)]
const DEEP := [Rect2i(16, 18, 3, 3), Rect2i(22, 19, 2, 6), Rect2i(18, 25, 2, 4), Rect2i(25, 26, 2, 2)]

## Galeria dos Nichos: quatro por quatro encontros de 2 × 2 tiles, ligados por estes vãos.
## Colunas e fileiras dos encontros, a partir do canto da sala.
const MAZE_STEPS := [0, 4, 9, 13]
## [coluna, fileira] do encontro de cima ou da esquerda; "h" liga à direita, "v" para baixo.
const MAZE_H := [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(2, 2), Vector2i(0, 3), Vector2i(1, 3)]
const MAZE_V := [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(0, 0), Vector2i(0, 2), Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]

const MARKERS := {
	"arrival": Vector2(6, -5.2), "ascend": Vector2(6, -7.0),
	"well_rest": Vector2(9.6, 2.9), "well_rest_spawn": Vector2(10.3, 3.7),
	"lament_rest": Vector2(6.8, 25.4), "lament_rest_spawn": Vector2(7.6, 26.3),
	"lever": Vector2(6.7, 18.9), "grate": Vector2(4, 16.7),
	"well": Vector2(6, 8.1), "banquet": Vector2(23.5, 7.1), "shadow": Vector2(39, 7.6), "voices": Vector2(39.6, 22.4),
	"lament": Vector2(.4, 21.6), "tombs": Vector2(-1.4, 38.4), "scripture": Vector2(-8.9, 41),
	"veil": Vector2(-13, -1.0),
	"nous_cata_banquete": Vector2(23.5, 4.05), "nous_cata_vozes": Vector2(43.9, 26.0),
	"nous_cata_alagado": Vector2(14.6, 28.7), "nous_cata_nichos": Vector2(-19.4, -.4), "nous_cata_velado": Vector2(-13, -10.2),
}
## A escada no limiar de Kauã (tiles do Porto) e onde Senu reaparece ao subir.
const THRESHOLD := {"descend": Vector2(-22.9, 25.0), "outside": Vector2(-22.0, 25.0)}
## Onde a sombra da morte espera se o caminho até ela voltou a fechar: diante da Porta das Três
## Lembranças (tiles do Porto) ou da laje sem nome (posição local).
const SHADE_WAITS := {"door": Vector2(4.4, 23.6), "slab": Vector2(-13, .2)}

## A grade do atalho, na boca norte da Capela.
const GRATE := {"a": Vector2(2.5, 17.5), "b": Vector2(5.5, 17.5)}

const NOUS := ["nous_cata_banquete", "nous_cata_vozes", "nous_cata_alagado", "nous_cata_nichos"]
const SECRET_NOUS := "nous_cata_velado"
const ID_SHORTCUT := "cata_atalho"
const ID_VEIL := "cata_parede_velada"

## Entrega 2: os três enigmas do Sheut (catacombs_puzzles.gd). IDs novos em `collected`.
const ID_SHEUT := "cata_sheut"
const ID_SHADOW_GRATE := "cata_grade_sombra"
const ID_DROWNED := "cata_ponte_afogado"
const ID_OFFERING := "cata_oferenda_afogado"
const ID_VOICES := "cata_duas_vozes"
## Migração em memória: quem já tinha chegado à Capela antes do lacre fica com a Tumba aberta.
const ID_TUMB_FREE := "cata_tumba_livre"
const ID_E2 := "cata_e2"

## Peças dos enigmas, em coordenadas locais. Grades: pontas a e b, na arte da grade do aqueduto.
const PUZZLE := {
	# Câmara da Sombra: um tile mais fundo que no desenho, para o corpo ficar no corredor, longe do pilar.
	# A alavanca fica junto à parede oeste: no meio do corredor, a tela a punha em cima do pilar do nicho.
	"shadow_grate": [Vector2(37.5, 12.5), Vector2(40.5, 12.5)], "shadow_lever": Vector2(38.2, 14.2),
	"shadow_read": Vector2(38.9, 11.85), "rite_stop": Vector2(39, 7.15),
	# Nível Alagado: a placa ocupa a ilha; o degrau é o tile ao sul dela.
	"drowned_plate": Vector2(17, 19), "drowned_step": Vector2i(17, 20), "drowned_ashore": Vector2(17, 21.5),
	# A sombra sem corpo que, antes da pedra subir, cruza a água funda até a ilha e some.
	"drowned_passer": [Vector2(17.4, 22.3), Vector2(17, 21.4), Vector2(17, 19)],
	# Salão das Duas Vozes: F no salão, S no nicho atrás da cabeça B. F fica na linha reta entre a
	# porta norte e a oeste (x + y = 56): quem entra pelo centro ou pela direita e só aperta para a
	# esquerda pisa nela; pela faixa esquerda (x = 38), passa ao lado.
	"voice_was": Vector2(35.7, 20.3), "voice_would": Vector2(43.0, 15.5), "voices_floor": Vector2(39.6, 22.4),
	# Sulcos de cada placa até a sua metade do desenho, só nos eixos do piso (na diagonal da tela um
	# traço reto vira poste). O de S sai pela grade, corre rente à parede norte, atrás da cabeça B,
	# e desce pela boca da porta.
	"groove_was": [Vector2(35.7, 20.72), Vector2(35.7, 22.03), Vector2(37.91, 22.03)],
	"groove_would": [Vector2(43.0, 15.92), Vector2(43.0, 17.0), Vector2(39.23, 17.0), Vector2(39.23, 20.71)],
	"voices_head_a": Vector2(35.0, 26.0),
	"niche_grate": [Vector2(41.5, 16.5), Vector2(44.5, 16.5)], "niche_ashore": Vector2(43.0, 17.6),
	# Tumba das Irmãs: o lacre no meio da passagem da Capela.
	"tomb_seal": [Vector2(2.5, 30.5), Vector2(5.5, 30.5)], "tomb_read": Vector2(4.0, 29.75), "tomb_ashore": Vector2(4.0, 28.9),
}
const PUZZLE_TEXTS := {
	"pedestal_after": ["O pedestal sem dono", "Um pedestal baixo, gasto por pés descalços. A sombra pintada na pedra agora tem dono.\n\nQuando Senu se move, ela se move um instante antes."],
	"rite": ["A sombra se solta", "A lâmpada se acende atrás do pedestal. A sombra de Senu se alonga até a pintura, cabe nela e volta, um passo à frente do corpo."],
	"shadow_grate": ["Uma grade baixa", "A alavanca está a dois passos, do outro lado. Nenhum braço alcança."],
	"shadow_grate_sheut": ["Uma grade baixa", "A alavanca está a dois passos, do outro lado. Nenhum braço alcança.\n\nMas a sombra de Senu cabe entre as barras (V)."],
	"offering": ["A oferenda do afogado", "Debaixo da laje, um vaso lacrado com cera e um punhado de óbolos. No lacre, um nome raspado e, por cima, outro, escrito por mão diferente.\n\nAlguém pagou para que este morto fosse lembrado. Outro alguém pagou para que fosse lembrado com outro nome."],
	"voices_open": ["As duas bocas", "Agora as duas falam juntas, e a frase é uma só:\n\n«Duas irmãs choravam por quem não tinha ninguém. Uma lembrava o que foi; a outra, o que poderia ter sido. Um dia choraram por um homem que ainda não tinha morrido.»\n\nSenu espera o resto. As bocas dizem só: «Ainda não.»"],
	# Só na terceira tentativa errada: lembra que as duas querem peso ao mesmo tempo, sem dizer
	# quem fica e quem vai (isso é a descoberta).
	"voices_hint": "Uma boca lembra o que foi; a outra espera o que seria. Nenhuma fala sozinha.",
	"tomb_seal": ["O lacre da Tumba", "Cordas de linho atravessam a passagem e se prendem num lacre de barro. Nele, duas bocas costuradas.\n\nSó falando juntas elas o desfazem."],
}
const PUZZLE_LABELS := {"shadow_lever": "Puxar a alavanca", "shadow_read": "Examinar a grade", "offering": "Recolher a oferenda", "tomb_read": "Examinar o lacre"}

## Inimigos comuns, renovados a cada torre. O do Nicho Velado é um Apagado e não volta.
const ENEMIES := [
	{"id": "conviva_01", "tile": Vector2(22.6, 9.4), "archetype": "guard"},
	{"id": "conviva_02", "tile": Vector2(28.2, 8.6), "archetype": "guard"},
	# O guardião serve a mesa pelo lado aberto do triclínio: de lá chega à entrada sem contornar leitos.
	{"id": "conviva_03", "tile": Vector2(24.0, 8.3), "archetype": "keeper"},
	{"id": "voz_que_foi", "tile": Vector2(36, 25.2), "archetype": "lancer"},
	{"id": "voz_que_seria", "tile": Vector2(43, 21.6), "archetype": "runner"},
	{"id": "afogado_01", "tile": Vector2(24.8, 18.4), "archetype": "guard"},
	{"id": "afogado_02", "tile": Vector2(20.4, 20.6), "archetype": "runner"},
	{"id": "afogado_03", "tile": Vector2(16.6, 27.0), "archetype": "lancer"},
	{"id": "guarda_nichos_01", "tile": Vector2(-15.5, 3.5), "archetype": "lancer"},
	{"id": "guarda_nichos_02", "tile": Vector2(-10.5, 12.5), "archetype": "runner"},
	{"id": "guarda_nichos_03", "tile": Vector2(-19.5, 3.6), "archetype": "keeper"},
]
const ERASED := {"id": "apagado_velado", "tile": Vector2(-12.6, -8.6)}

## Peças 3D+2D de Kauã (assets/world/bairros_3d_v1): [arte, centro da base, espelhada, sólida].
const PROPS := [
	# Rotunda: seis pilares em volta do poço, como em Kom el-Shoqafa.
	["cata_pilar_djed", Vector2(8.7, 6), false, true], ["cata_pilar_djed", Vector2(7.35, 8.5), false, true],
	["cata_coluna_quebrada", Vector2(4.65, 8.5), false, true], ["cata_pilar_djed", Vector2(3.3, 6), false, true],
	["cata_pilar_djed", Vector2(4.65, 3.5), false, true], ["cata_pilar_djed", Vector2(7.35, 3.5), false, true],
	["sinos_braseiro_b", Vector2(3.5, .3), false, true], ["sinos_braseiro_b", Vector2(.3, 3.6), false, true],
	["cata_canopos", Vector2(1.9, 1.9), false, true], ["arq_anubis", Vector2(11.0, 8.7), false, true],
	["arq_entulho", Vector2(8.5, 11.1), false, true],
	["sinos_braseiro_b", Vector2(5, -4.3), false, false],
	# Banquete: jarros da festa e a louça quebrada na saída.
	["geral_jarros_a", Vector2(18.9, 1.8), false, true], ["geral_jarros_b", Vector2(28.9, 1.7), false, true],
	["geral_jarros_b", Vector2(18.8, 10.6), true, true], ["arq_entulho_b", Vector2(28.4, 10.5), false, true],
	["sinos_braseiro", Vector2(20.5, 1.3), false, true], ["sinos_braseiro", Vector2(27.0, 1.3), false, true],
	["sinos_estatua", Vector2(18.6, 3.6), false, true], ["sinos_estatua", Vector2(18.6, 8.9), false, true],
	# Câmara da Sombra: babuínos de Thoth e uma só lâmpada, atrás do pedestal.
	["sinos_braseiro_b", Vector2(39, 3.0), false, true], ["obs_babuino", Vector2(37, 2.7), false, true],
	["obs_babuino", Vector2(41, 2.7), false, true], ["cata_lampada", Vector2(36.0, 4.0), false, false],
	["cata_canopos", Vector2(41.5, 8.1), false, true],
	# Duas Vozes: as duas cabeças olham para o mesmo ponto do chão.
	["geral_cabeca_a", Vector2(35.0, 26.0), true, true], ["geral_cabeca_b", Vector2(43.6, 18.9), false, true],
	["sinos_braseiro", Vector2(36.6, 17.5), false, true], ["sinos_braseiro", Vector2(33.5, 19.6), false, true],
	["cata_coluna_quebrada_b", Vector2(44.6, 22.6), false, true], ["arq_entulho", Vector2(38.2, 26.6), false, true],
	# Nível Alagado: o que a água derrubou.
	["sinos_estatua", Vector2(20.5, 17.9), false, true], ["cata_coluna_quebrada", Vector2(15.0, 20.7), false, true],
	["cata_coluna_quebrada_b", Vector2(20.8, 25.4), true, true], ["cata_pilar_djed", Vector2(24.6, 21.6), false, true],
	["sinos_braseiro", Vector2(26.9, 21.0), false, true], ["sinos_braseiro", Vector2(13.9, 28.9), false, true],
	["cata_lampada", Vector2(14.0, 21.9), false, false],
	["arq_sarcofago_b", Vector2(21.6, 28.2), false, true], ["cata_canopos", Vector2(20.6, 22.4), false, true],
	# Capela do Lamento.
	["sinos_oferenda", Vector2(-.3, 22.9), false, true], ["sinos_braseiro", Vector2(-.5, 20.2), false, true],
	["sinos_braseiro", Vector2(-.5, 25.4), false, true], ["sinos_estela", Vector2(1.4, 18.6), false, true],
	["cata_canopos", Vector2(8.9, 26.6), false, true], ["escr_esteira", Vector2(1.9, 25.4), false, false],
	# Tumba das Irmãs: dois sarcófagos iguais, um de cada lado da porta. O meio fica livre para a luta.
	["arq_sarcofago", Vector2(-2.7, 37.3), false, true], ["arq_sarcofago", Vector2(-2.7, 45.2), false, true],
	["cata_pilar_djed", Vector2(-3.4, 39.0), false, true], ["cata_pilar_djed", Vector2(-3.4, 43.4), false, true],
	["sinos_braseiro_b", Vector2(1.4, 34.6), false, true], ["sinos_braseiro_b", Vector2(7.0, 34.6), false, true],
	["arq_anubis", Vector2(10.6, 35.0), false, true], ["cata_canopos", Vector2(12.0, 47.8), false, true],
	["sinos_braseiro", Vector2(-3.5, 47.6), false, true],
	["cata_lampada", Vector2(-8.8, 39.8), false, false], ["cata_lampada", Vector2(-8.8, 42.2), false, false],
	# Galeria dos Nichos.
	["cata_lampada", Vector2(-7.2, -1.2), false, false], ["cata_lampada", Vector2(-20.2, 8.0), false, false],
	["cata_lampada", Vector2(-15.9, -1.2), false, false], ["arq_entulho_b", Vector2(-6.4, 12.6), false, true],
	["cata_canopos", Vector2(-20.1, 12.0), false, true], ["cata_canopos", Vector2(-10.1, -1.1), false, true],
]
const SECRET_PROPS := [
	["arq_sarcofago_c", Vector2(-14.3, -9.0), false, true], ["sinos_braseiro_b", Vector2(-11.2, -11.7), false, true],
	["cata_canopos", Vector2(-10.9, -7.4), false, true],
]

## Blocos de pedra: [retângulo em tiles (bordas), altura em px, cor, almofada]. Cada tile vira um
## nó próprio, para Senu passar atrás e na frente deles na ordem certa.
const BLOCKS := [
	# O parapeito do poço.
	[Rect2(4.25, 4.25, 3.5, .3), 9, Color("8d8678"), false], [Rect2(4.25, 4.5, .3, 3.25), 9, Color("8d8678"), false],
	[Rect2(7.45, 4.5, .3, 3.25), 9, Color("8d8678"), false], [Rect2(4.55, 7.45, 2.9, .3), 9, Color("8d8678"), false],
	# O triclínio: três leitos e a mesa.
	[Rect2(20.5, 2.5, 6, 1), 13, Color("857a69"), true], [Rect2(20.5, 3.5, 1, 4), 13, Color("857a69"), true],
	[Rect2(25.5, 3.5, 1, 4), 13, Color("857a69"), true], [Rect2(22.7, 4.6, 1.6, 1.6), 11, Color("94896f"), false],
	# O pedestal sem dono.
	[Rect2(38, 5, 2, 2), 7, Color("77748a"), false],
]

## Luz quente no chão: [tile, raio em px].
const LIGHTS := [
	[Vector2(3.5, .3), 92.0], [Vector2(.3, 3.6), 92.0], [Vector2(5, -4.3), 74.0], [Vector2(9.6, 2.9), 70.0],
	[Vector2(20.5, 1.3), 100.0], [Vector2(27.0, 1.3), 100.0], [Vector2(39, 3.0), 118.0], [Vector2(36.0, 4.0), 70.0],
	[Vector2(36.6, 17.5), 104.0], [Vector2(33.5, 19.6), 104.0], [Vector2(26.9, 21.0), 84.0], [Vector2(13.9, 28.9), 84.0], [Vector2(14.0, 21.9), 70.0],
	[Vector2(-.5, 20.2), 92.0], [Vector2(-.5, 25.4), 92.0], [Vector2(6.8, 25.4), 70.0],
	[Vector2(1.4, 34.6), 112.0], [Vector2(7.0, 34.6), 112.0], [Vector2(-3.5, 47.6), 96.0],
	[Vector2(-8.8, 39.8), 56.0], [Vector2(-8.8, 42.2), 56.0],
	[Vector2(-7.2, -1.2), 78.0], [Vector2(-20.2, 8.0), 78.0], [Vector2(-15.9, -1.2), 78.0],
]
const SECRET_LIGHTS := [[Vector2(-11.2, -11.7), 90.0]]

## Desenhos no piso: [centro, raio em px, cor].
const SEALS := [[Vector2(39, 6), 74.0, Color("8a84b4")], [Vector2(39.6, 22.4), 92.0, Color("a99a72")], [Vector2(4.4, 41), 168.0, Color("8e82a4")]]

const TEXTS := {
	"well": ["O poço das vozes", "Por aqui desciam os mortos, presos por cordas, antes de haver escada. Seis pilares guardam a volta.\n\nSenu se inclina. Lá de baixo sobe o som de um passo. É o dele. Só então ele move o pé."],
	"banquet": ["A mesa dos que ficaram", "Três leitos de pedra em volta de uma mesa. As famílias comiam aqui com os seus mortos e quebravam a louça ao sair, para que nada voltasse com elas.\n\nHá um lugar posto. A comida ainda está quente."],
	"shadow": ["O pedestal sem dono", "Um pedestal baixo, gasto por pés descalços. Na pedra alguém pintou uma sombra: ombros, um manto, uma khopesh. Falta quem a projete.\n\nA lâmpada está atrás do pedestal. A sombra de Senu aponta para ela."],
	"voices": ["As duas bocas", "Dois rostos de pedra olham para este ponto do chão. Um diz o que foi. O outro diz o que poderia ter sido.\n\nHoje falam ao mesmo tempo, e não se entende nenhum."],
	"lament": ["A parede das carpideiras", "Mulheres pintadas em fila, os braços erguidos. Eram pagas para chorar por quem não tinha família, e por isso sabiam o nome de todos.\n\nDuas foram raspadas, lado a lado. A tinta em volta delas é nova."],
	"tombs": ["Os dois sarcófagos", "Dois sarcófagos iguais, vazios. Nas tampas, o mesmo rosto. Em uma o nome foi escrito da direita para a esquerda; na outra, da esquerda para a direita.\n\nNão há pegadas no pó. Nem as de Senu."],
	"scripture": ["A Porta das Inscrições", "Uma porta coberta de escrita, do chão à verga. As linhas mudam enquanto Senu lê: alguém ainda está corrigindo o texto.\n\nNão há fechadura. Falta uma palavra."],
	# Depois das Irmãs do Eco (catacombs_life.gd troca o texto das três peças).
	"lament_after": ["A parede das carpideiras", "Mulheres pintadas em fila, os braços erguidos. Eram pagas para chorar por quem não tinha família, e por isso sabiam o nome de todos.\n\nDuas figuras, lado a lado. A tinta ainda está úmida."],
	"tombs_after": ["Os dois sarcófagos", "As tampas estão fechadas. Em uma o nome vai da direita para a esquerda: Tabes. Na outra, da esquerda para a direita: Sebat.\n\nHá pegadas no pó. São as de Senu."],
	"scripture_after": ["A Porta das Inscrições", "Uma porta coberta de escrita, do chão à verga. Duas linhas pararam de mudar.\n\nAinda falta uma palavra."],
	"grate": ["Uma grade de bronze", "A tranca está do outro lado. Por entre as barras vem cheiro de incenso e, mais fundo, um choro baixo."],
	"grate_inside": ["Uma grade de bronze", "Deste lado se vê a tranca: um braço de bronze que desce até a alavanca no chão. Do outro lado, o poço da Rotunda responde a cada passo."],
	"veil": ["Uma laje sem nome", "Entre tantos nichos, uma laje lisa, sem nome nenhum. Um vento frio passa por baixo dela."],
	"veil_ren": ["Uma laje sem nome", "Entre tantos nichos, uma laje lisa, sem nome nenhum. Um vento frio passa por baixo dela.\n\nPronuncie o nome diante dela (G)."],
}
const LABELS := {"well": "Olhar o poço", "banquet": "Examinar a mesa", "shadow": "Examinar o pedestal", "voices": "Ouvir as duas bocas",
	"lament": "Ver a pintura", "tombs": "Examinar os sarcófagos", "scripture": "Ler a porta", "grate": "Examinar a grade", "veil": "Examinar a laje"}

static var _cache := {}
static var _solids := {}


## O que Senu procura aqui embaixo, para o caderno de missões.
static func objective(collected: Array, defeated := []) -> String:
	if sisters_won(defeated):
		return "As vozes se calaram. A palavra da última porta não está aqui embaixo."
	if not ID_SHORTCUT in collected:
		return "Atravesse as Catacumbas e encontre a Capela do Lamento."
	if not tomb_open(collected, defeated):
		return "A Tumba das Irmãs está lacrada. Faça as duas vozes falarem juntas."
	return "Siga as vozes até a Tumba das Irmãs."


## As Irmãs do Eco caíram: só a vitória conta, não o Nous que elas deixam.
static func sisters_won(defeated: Array) -> bool:
	return "irmas_do_eco" in defeated


## O lacre da Tumba está aberto: as duas vozes falaram, o save é de antes do lacre, ou as Irmãs já
## caíram (quem as venceu com o lacre aberto por engano não fica preso nem trancado fora).
static func tomb_open(collected: Array, defeated := []) -> bool:
	return ID_VOICES in collected or ID_TUMB_FREE in collected or sisters_won(defeated)


## A missão do caderno, à parte da travessia do Porto. Aparece depois do limiar.
static func quest(collected: Array, defeated := []) -> Dictionary:
	var won := sisters_won(defeated)
	return {
		"id": "main_catacombs", "category": "main", "name": "As vozes sob o Porto",
		"giver": "Descida pelo limiar", "done": won,
		"objective": objective(collected, defeated),
		"flavor": "Uma escada desce no escuro do limiar. Lá embaixo, o som dos passos de Senu chega antes dos passos.",
		"steps": [["Receba a sombra do pedestal sem dono", ID_SHEUT in collected], ["Erga a grade da Capela do Lamento", ID_SHORTCUT in collected],
			["Rompa o lacre da Tumba das Irmãs", tomb_open(collected, defeated)], ["Siga as vozes até a Tumba das Irmãs", won]],
		"reward": "O que as vozes guardam"
	}


## Posição local → tiles do mundo.
static func at(tile: Vector2) -> Vector2:
	return tile + Vector2(ORIGIN)


static func marker(id: String) -> Vector2:
	return at(MARKERS[id])


## Um tile do mundo está na área das Catacumbas.
static func has_point(tile: Vector2) -> bool:
	return BOUNDS.has_point(tile)


static func is_shallow(tile: Vector2) -> bool:
	return tiles().get(Vector2i(tile.round()), {}).get("kind", "") == "shallow"


static func room(id: String) -> Dictionary:
	for entry in ROOMS:
		if entry["id"] == id:
			return entry
	return {}


## Tiles do mundo → {room, kind, theme, color}. kind: "floor", "shallow", "deep" ou "pit".
## Só "floor" e "shallow" se pisam. O Nicho Velado entra depois de revelado.
static func tiles(revealed := true) -> Dictionary:
	if _cache.has(revealed):
		return _cache[revealed]
	var result := {}
	for entry in ROOMS:
		if entry.get("secret", false) and not revealed:
			continue
		var rect: Rect2i = entry["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var tile := Vector2i(x, y)
				if _cut_away(entry, tile) or (entry["id"] == "cata_nichos" and not _maze_open(tile - rect.position)):
					continue
				result[tile + ORIGIN] = {"room": entry["id"], "kind": _kind(entry["id"], tile), "theme": entry["theme"], "color": entry["color"]}
	for passage in PASSAGES:
		if passage.get("secret", false) and not revealed:
			continue
		var rect: Rect2i = passage["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var tile := Vector2i(x, y) + ORIGIN
				if not result.has(tile):
					result[tile] = {"room": passage["room"], "kind": "floor", "theme": "crypt", "color": PASSAGE_COLOR}
	_cache[revealed] = result
	return result


static func _cut_away(entry: Dictionary, tile: Vector2i) -> bool:
	var cut := int(entry["cut"])
	if cut == 0:
		return false
	var rect: Rect2i = entry["rect"]
	var near := tile - rect.position
	var far := rect.end - Vector2i.ONE - tile
	return mini(near.x, far.x) + mini(near.y, far.y) < cut


static func _kind(id: String, tile: Vector2i) -> String:
	if id == "cata_rotunda" and WELL.has_point(tile):
		return "pit"
	if id != "cata_alagado":
		return "floor"
	for dry in DRY:
		if dry.has_point(tile):
			return "floor"
	for deep in DEEP:
		if deep.has_point(tile):
			return "deep"
	return "shallow"


## Um tile (a partir do canto da Galeria) é corredor do labirinto.
static func _maze_open(cell: Vector2i) -> bool:
	for column in range(4):
		for row in range(4):
			var node := Rect2i(MAZE_STEPS[column], MAZE_STEPS[row], 2, 2)
			if node.has_point(cell):
				return true
			if Vector2i(column, row) in MAZE_H:
				if Rect2i(node.end.x, node.position.y, MAZE_STEPS[column + 1] - node.end.x, 2).has_point(cell):
					return true
			if Vector2i(column, row) in MAZE_V:
				if Rect2i(node.position.x, node.end.y, 2, MAZE_STEPS[row + 1] - node.end.y).has_point(cell):
					return true
	return false


## A rocha entre os corredores da Galeria dos Nichos (tiles do mundo).
static func maze_solids() -> Dictionary:
	if _solids.is_empty():
		var rect: Rect2i = room("cata_nichos")["rect"]
		for x in range(rect.size.x):
			for y in range(rect.size.y):
				if not _maze_open(Vector2i(x, y)):
					_solids[Vector2i(x, y) + rect.position + ORIGIN] = true
	return _solids


static func walkable(entry: Dictionary) -> bool:
	return entry["kind"] in ["floor", "shallow"]


## A sala sob um tile do mundo, ou "" fora do chão.
static func room_at(tile: Vector2) -> String:
	var entry: Dictionary = tiles().get(Vector2i(tile.round()), {})
	return str(entry.get("room", ""))


static func room_name(id: String) -> String:
	return str(room(id).get("name", ""))


## Um tile do mundo está dentro da própria sala, e não no corredor que leva a ela.
static func in_room(tile: Vector2, id: String) -> bool:
	return Rect2i(room(id).get("rect", Rect2i())).has_point(Vector2i(tile.round()) - ORIGIN)


## O nome que o HUD mostra: `area` fora das Catacumbas; `previous` entre um tile e outro e nos
## corredores, até Senu entrar na sala. Quem acaba de descer ainda não tem sala anterior: o
## patamar da escada já diz o nome da Rotunda.
static func area_name(tile: Vector2, area: String, previous: String) -> String:
	if not has_point(tile):
		return area
	var id := room_at(tile)
	var here := room_name(id)
	if here == "":
		return previous if previous != "" else area
	if not in_room(tile, id) and ROOMS.any(func(entry): return entry["name"] == previous):
		return previous
	return here


static func sound(id: String) -> String:
	return str(room(id).get("sound", "vault"))


static func enemy_ids() -> Array:
	return ENEMIES.map(func(entry): return entry["id"])
