extends RefCounted
## Bairros 3D (docs/BAIRROS_3D.md): troca o desenho das peças de cena de cada bairro pronto pelas peças 3D
## de tools/blender/objetos_3d/bairros.py (assets/world/bairros_3d_v1/), peça por peça, pela posição.
##
## Só desenho e profundidade: os IDs, as portas, as interações e a colisão antiga ficam. As casas que
## cresceram (1,5x) ganham também a base nova, medida no Blender, por trás da antiga. Peças novas sem
## antecessora (marco, tapetes, sacos, jarros) entram como enfeite, as sólidas com base própria.
## Cada conjunto vale só dentro do retângulo do seu bairro (Layout.ROOMS).
##
## Liga com a chave Arte3D2D "objetos" (padrão). Para voltar: `-- --objetos-antigos` ou
## project.godot [nono_veu] arte_3d2d/objetos=false. Ganchos: port_art.draw_prop/draw_prop_columns
## (desenho), port_demo._build_objects (apply) e bird_life (pousos).
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Restantes = preload("res://scripts/world/restantes_3d.gd")
const DIR := "res://assets/world/bairros_3d_v1/"
## O portal do Mercado espera a posição final dos pés (sessão do mapa): fica desligado até lá.
const PORTAL_PRONTO := true
## Posição final do portal (sessão do mapa, 22/12): pivô em tiles e a base em quatro partes (pés e restos de
## muro, px a partir do pivô no espaço da arte; o espelho da peça vale por cima). O vão entre os pés fica livre;
## o resto de muro sul é curto para manter a folga lateral de hoje.
const PORTAL_TILE := Vector2(27.25, 1.58)
const PORTAL_FEET := [
	[Vector2(-75.9, -41.4), Vector2(-55.9, -51.4), Vector2(-35.8, -41.4), Vector2(-55.9, -31.3)],
	[Vector2(54.6, 3.8), Vector2(74.7, 13.9), Vector2(54.6, 23.9), Vector2(34.5, 13.9)],
	[Vector2(-108.5, -61.5), Vector2(-96.0, -67.7), Vector2(-55.9, -51.4), Vector2(-75.9, -41.4)],
	[Vector2(74.7, 13.9), Vector2(91.0, 24.0), Vector2(74.7, 32.0), Vector2(54.6, 23.9)]]

## Por bairro (id de Layout.ROOMS): troca por tipo, ou "tipo@x;y" para uma peça só (a específica ganha);
## lista = variantes alternadas pela posição.
const SWAPS := {
	"market": {"warehouse@20;-3.5": "merc_deposito", "warehouse@25;-3.5": "merc_pesagem", "warehouse": ["merc_casa", "merc_casa_b"],
		"stall@18;-1": "merc_banca_peixe", "stall@24;3.5": "merc_banca_tamaras", "crate": "merc_balanca", "barrel": "merc_jarros",
		"kit_cestos": "merc_cestos", "torch": "merc_tocha", "pillar": "merc_tecidos", "arch": "merc_portal",
		"kit_anforas": "merc_jarros_chao", "kit_sacos": "merc_sacos"},
	"kilns": {"warehouse@65;-2.8": "forn_forja", "warehouse@73.2;-6.1": "forn_casa", "warehouse": "forn_casa", "kit_forno@68;1.1": "forn_grande",
		"kit_forno@59.4;-2.6": "forn_menor", "kit_forno@61.4;-3.1": "forn_menor_b", "kit_bigorna": ["forn_bigorna", "forn_bigorna_b"],
		"kit_anforas": ["forn_agua", "forn_agua_b", "forn_agua_c"], "kit_lenha": ["forn_lenha", "forn_lenha_b", "forn_lenha_c"], "wall": "forn_muro", "torch": "forn_braseiro", "pillar": "forn_torre",
		"crate": "forn_caixa", "rubble": "forn_escoria", "barrel": "forn_tina"},
	# Jardim Inundado (ficha 8.3): o poço vira a fonte de duas bocas (marco, mesma base), o arco vira pérgula de vinha
	# com os pilares nos pés do arco, o braseiro vira lamparina de lótus e a estátua, um íbis.
	"garden": {"kit_poco": "jard_fonte", "kit_shaduf": "jard_shaduf", "arch": "jard_pergola", "torch": "jard_lampiao",
		"statue": "jard_estatua", "kit_papiro_moita": ["jard_papiro_a", "jard_papiro_b", "jard_papiro_c"], "kit_lenha": "jard_lenha"},
	# Praça dos Três Sinos: esfinges de nemes listrado, braseiros alternados no muro norte, estelas variadas.
	# Os três sinos do jogo (sino da lua, do sol e da estrela) não mudam.
	"bellcourt": {"kit_esfinge": "sinos_esfinge", "kit_oferenda@21.8;-31.7": "sinos_oferenda", "kit_oferenda@20.2;-30.6": "sinos_oferenda_b",
		"kit_oferenda@30;-31.3": "sinos_oferenda", "torch@19;-35": "sinos_braseiro", "torch@23;-35": "sinos_braseiro_b",
		"torch@27;-35": "sinos_braseiro", "torch@31;-35": "sinos_braseiro_b", "statue": "sinos_estatua",
		"kit_estela@29.6;-25": "sinos_estela", "kit_estela@28.8;-24.3": "escr_estela_b", "kit_estela@22;-35.4": "escr_estela",
		"kit_estela@24;-35": "sinos_estela", "kit_estela@26.2;-35": "escr_estela_b", "kit_estela": "sinos_estela"},
	# Pátio dos Escribas: estantes de rolos, mesas de escriba, escribas sentados alternando com a estátua-cubo,
	# a sala de cópia com esteira no lugar da banca e braseiros alternados no muro norte.
	"scriptorium": {"kit_estante@-2;-19.4": "geral_estante_a", "kit_estante@0.8;-19": "geral_estante_b", "kit_estante@9.8;-19": "geral_estante_c",
		"kit_estante@11.4;-18.2": "geral_estante_a", "kit_estante@10.8;-10.4": "geral_estante_b", "kit_estante@9.2;-9.7": "geral_estante_c",
		"kit_mesa_escriba@1.1;-16.1": "escr_mesa", "kit_mesa_escriba@9.6;-15.2": "escr_mesa_b", "kit_mesa_escriba@2;-10.8": "escr_mesa_b",
		"kit_mesa_escriba@9.9;-10.6": "escr_mesa", "kit_estela@2;-15.9": "escr_estela", "kit_estela@0.8;-15.2": "sinos_estela",
		"kit_estela@9.9;-16.1": "escr_estela_grande", "kit_estela@1.1;-10.6": "escr_estela_b", "kit_estela@-3.5;-18.9": "sinos_estela",
		"stall": "escr_toldo", "torch@-1;-19": "sinos_braseiro", "torch@3;-19": "sinos_braseiro_b", "torch@11;-19": "sinos_braseiro",
		"torch@12.6;-18.6": "sinos_braseiro_b", "statue@-2;-13.5": "escr_escriba", "statue@-2.6;-12.2": "sinos_estatua",
		"statue@8.6;-15.6": "escr_escriba_b", "statue@10.6;-15.6": "sinos_estatua", "statue@12.6;-15.6": "escr_escriba"},
	# Arquivo dos Nomes Velados: sarcófagos variados, Anúbis na arca no lugar da estátua, entulho gravado e
	# braseiros alternados no muro norte (estantes, mesas e estelas vêm das peças gerais).
	"archive": {"kit_sarcofago@2.4;-31.3": "arq_sarcofago", "kit_sarcofago@0.8;-30.6": "arq_sarcofago_c",
		"kit_sarcofago@1.1;-25.2": "arq_sarcofago_b", "kit_sarcofago@-2.6;-31.2": "arq_sarcofago_b",
		"kit_sarcofago": ["arq_sarcofago", "arq_sarcofago_b", "arq_sarcofago_c"], "statue": "arq_anubis",
		"rubble": "arq_entulho_b", "torch@-1;-35": "sinos_braseiro", "torch@3;-35": "sinos_braseiro_b", "torch": "sinos_braseiro",
		"kit_estante@1.1;-31.5": "geral_estante_a", "kit_estante@11.3;-33.1": "geral_estante_b", "kit_estante@12.4;-33.6": "geral_estante_c",
		"kit_estante@12.8;-31.8": "geral_estante_a", "kit_estante": ["geral_estante_b", "geral_estante_c"],
		"kit_mesa_escriba": ["escr_mesa", "escr_mesa_b"], "kit_estela@2;-25": "escr_estela", "kit_estela@0.8;-24.3": "sinos_estela",
		"kit_estela": ["escr_estela", "escr_estela_b", "sinos_estela"]},
	# Observatório das Estrelas Mortas: esfera armilar de bronze como marco (a marca de Iri fica 105 px à direita,
	# livre), estelas com o céu pintado, mesas de cálculo com merkhet e clepsidra, babuíno de Thoth no pedestal.
	"oracle": {"kit_esfera@84.2;31.9": "obs_esfera_grande", "kit_esfera": "obs_esfera_b", "kit_estela": ["obs_estela", "obs_estela_b"],
		"kit_mesa_escriba": ["obs_mesa", "obs_mesa_b"], "statue": "obs_babuino", "torch@77;28": "sinos_braseiro",
		"torch": "sinos_braseiro_b"},
	# Estrada das Cargas de Sal: o monte de sal com pá e cesto como marco, montes menores, caixas de sal, barris
	# e a banca de toldo ocre; braseiros de bronze nas tochas.
	"salt_road": {"kit_sal_monte@68.68;15.5": "sal_monte_marco", "kit_sal_monte": ["sal_monte_b", "sal_monte_c"],
		"crate": ["sal_caixa", "geral_caixa_a", "geral_caixa_b"], "barrel": ["geral_barril_a", "geral_barril_b"],
		"stall": "sal_banca", "torch": ["sinos_braseiro", "sinos_braseiro_b"],
		# Acabamento r2 (23/12): sacos de sal claros, blocos de sal no lugar das pedras chatas, tendas e carroças.
		"kit_sacos": ["sal_sacos_a", "sal_sacos_b"], "rubble": ["sal_blocos_a", "sal_blocos_b"],
		"kit_tenda@58;19.56": "sal_tenda", "kit_tenda@60.62;22.7": "terra_tenda_a",
		"kit_tenda@70.24;14.84": "terra_tenda_b", "kit_tenda": ["sal_tenda", "terra_tenda_a", "terra_tenda_b"], "kit_carroca": ["geral_carroca_a", "geral_carroca_b"]},
	# Armazém das Vozes: o Empório de Merit em pedra de cais com as cornetas dos pregoeiros (porta e base iguais).
	"p2": {"warehouse@30;-0.25": "vozes_armazem", "torch": "merc_tocha",
		"crate": ["geral_caixa_a", "geral_caixa_b"], "barrel": ["geral_barril_a", "geral_barril_b"]},
	# Portão das Caravanas: armazém da Tenda de Adiam (porta e base iguais às do Depósito do Mercado), bancas de
	# tecido e especiaria, postes com lanterna; caixotes, tonéis, tendas e carroças vêm das peças gerais.
	"caravan": {"warehouse@48;-2.75": "carav_armazem", "stall": ["carav_banca_tecidos", "carav_banca_especiarias"],
		"torch": "carav_lanterna", "kit_poco": "carav_poco",
		"kit_sacos": ["geral_fardos_a", "carav_selas", "geral_fardos_b", "geral_fardos_c"], "crate": ["geral_caixa_a", "geral_caixa_b"], "barrel": ["geral_barril_a", "geral_barril_b"]},
	# Terraço do Farol Partido: braseiros de sinal nas tochas, blocos caídos da cornija, lenha e jarros de óleo,
	# pórtico com o olho de Hórus no lugar do arco; o farol segue com o marco_farol (MARCOS).
	"beacon": {"torch": "farol_braseiro", "rubble": ["farol_bloco", "farol_bloco_b"], "kit_lenha": "farol_lenha",
		# Só dois abrigos de lenha; nos outros lugares, blocos da cornija, corda e jarros de óleo.
		"kit_lenha@80.6;13.8": "farol_bloco", "kit_lenha@78.8;12.0": "geral_corda_a", "kit_lenha@74.2;11.6": "farol_jarros_oleo",
		"kit_anforas": "farol_jarros_oleo", "arch": "farol_portico", "crate": ["geral_caixa_a", "geral_caixa_b"],
		"barrel": ["geral_barril_a", "geral_barril_b"]},
	# Limiar das Catacumbas: muros com nichos, lamparinas, pilares djed, Anúbis no lugar das estátuas.
	"a02": {"kit_estela": ["cata_pilar_djed", "cata_coluna_quebrada", "cata_coluna_quebrada_b"], "wall": "cata_muro_nichos", "torch": "cata_lampada", "pillar": "cata_pilar_djed", "statue": "arq_anubis",
		"rubble": ["arq_entulho", "arq_entulho_b"]},
	# Santuário Soterrado da Maré: pórtico afundado, colunas tombadas com cracas, estátua enterrada até o peito,
	# muros com a marca das marés e braseiros de bronze esverdeado.
	"buried": {"arch": "soter_portico", "rubble": "soter_coluna", "statue": "soter_estatua", "wall": "soter_muro",
		"torch": "soter_braseiro",
		# As duas cabeças ficavam uma por cima da outra: a de trás vira a mão de pedra, na mesma duna e base (24/12).
		"kit_cabeca_soterrada@-9.0;35.9": "soter_mao"},
	# Escadaria dos Peregrinos: pórtico na boca norte (onde chegam os viajantes da estrada das caravanas; só os
	# pés do arco têm base), estelas votivas, banca da aguadeira, esteiras de oração e braseiros.
	"pilgrim": {"arch": "pere_portico", "statue": ["pere_estela", "pere_estela_b"], "stall": "pere_banca_agua",
		"kit_tapete": "pere_esteiras", "torch": ["sinos_braseiro", "sinos_braseiro_b"],
		# A pedra cinza chata perto do obelisco (e a outra do bairro): blocos de arenito quente deitados e partidos,
		# com lascas em volta (24/12; o entulho cinza lia como cadeira).
		"rubble": ["pere_entulho", "pere_entulho_b"],
		# Os três altares de oferenda: o altar de pedra com vela e oferendas (o suporte _b fica para a Praça dos Sinos).
		"kit_oferenda": "sinos_oferenda"},
}
## Peças novas (nome, tile, sólida). O mastro fica sobre o muro, sem colisão (PORTO_NATURAL §8.1).
const NOVAS := {
	"market": [["merc_mastro", Vector2(23.4, -6.0), false], ["merc_tapete", Vector2(16.6, -2.0), false],
		["merc_sacos", Vector2(22.3, -4.0), true], ["merc_jarros_chao", Vector2(26.6, -1.4), true],
		["merc_tapete", Vector2(17.6, 2.6), false], ["merc_sacos", Vector2(20.6, 3.6), true], ["merc_jarros_chao", Vector2(18.4, -4.3), true]],
	# Metade sul do pátio (fora das faixas de rota e do pátio dos moldes; bairro_mapa.gd -- --so=kilns).
	"kilns": [["forn_lenha_b", Vector2(59.2, 9.0), true], ["forn_bigorna_b", Vector2(68.0, 9.0), true],
		["forn_agua_c", Vector2(71.6, 9.0), true], ["forn_lenha_c", Vector2(72.0, 5.6), true]],
	# Fora das faixas de rota (tools/objetos_3d/bairro_mapa.gd -- --so=garden), longe dos itens e do sicômoro.
	"garden": [["jard_banco", Vector2(16.1, 20.0), true], ["jard_vasos", Vector2(19.9, 20.1), true],
		["jard_jarras", Vector2(13.9, 22.3), true], ["jard_canteiro", Vector2(21.2, 20.1), false], ["jard_vasos", Vector2(14.7, 29.3), true]],
	# Marco do bairro: pórtico dos sinos sobre o muro norte, sem colisão; estandartes nos cantos da praça, fora das rotas.
	"bellcourt": [["sinos_portico", Vector2(24.4, -36.85), false], ["sinos_estandarte", Vector2(18.2, -33.8), false],
		["sinos_estandarte", Vector2(31.2, -33.8), false]],
	# Vida no centro do pátio, fora das rotas (bairro_mapa.gd -- --so=scriptorium): rolos secando, tinta e varal.
	"scriptorium": [["escr_esteira", Vector2(0.4, -13.4), false], ["escr_potes", Vector2(1.6, -12.4), false],
		["escr_varal", Vector2(2.2, -17.8), false], ["escr_esteira_b", Vector2(12.2, -11.8), false],
		["escr_potes", Vector2(13.2, -8.6), false]],
	# Carga das Vozes (candidatas; conferir com bairro_mapa.gd -- --so=p2): estante de ânforas no muro leste,
	# guindaste no canto nordeste (fora das ânforas e da faixa de rota), longe do carregador (36;5) e da porta de Merit.
	"p2": [["vozes_estante_anforas", Vector2(38.6, 4.3), true], ["vozes_guindaste", Vector2(37.2, -0.4), true]],
	# Pátio das caravanas (conferidas com bairro_mapa.gd -- --so=caravan, fora das faixas de rota): camelos e cocho
	# no canto leste, longe do descanso (52;-1), cavalete de selas junto ao muro sul.
	"caravan": [["terra_camelo_deitado_a", Vector2(55.0, 1.6), true], ["terra_camelo_pe_b", Vector2(54.0, 5.4), true],
		["carav_bebedouro", Vector2(55.0, -0.3), true], ["carav_selas", Vector2(44.4, 8.4), true]],
	# Espelho de sinal (conferido com bairro_mapa.gd -- --so=beacon), fora da faixa de rota e da pista dos vigias.
	"beacon": [["farol_espelho", Vector2(82.6, 18.6), true]],
	# Vasos canópicos (conferidos com bairro_mapa.gd -- --so=a02), longe da faixa de rota e da passagem para a arena.
	"a02": [["cata_canopos", Vector2(-18.2, 22.2), true]],
	# Conchas e poça da maré (rasas, conferidas com bairro_mapa.gd -- --so=buried, fora da faixa de rota), longe do altar da
	# água (-6;38), da marca de Iri (-4;35,5) e do Nous (-10;42).
	"buried": [["soter_conchas", Vector2(-10.4, 40.2), false], ["soter_poca", Vector2(-5.4, 40.4), false]],
	# Cajados dos peregrinos (sem colisão; conferidos com bairro_mapa.gd -- --so=pilgrim, a 2 tiles da faixa), longe da rota
	# dos viajantes (25;-19..-21) e da memória (30;-17).
	"pilgrim": [["pere_cajados", Vector2(18.6, -8.4), false]]
}
## Brasa no chão em frente às bocas (px a partir do pivô, raio) e fumaça nas chaminés (px a partir do pivô).
const GLOW := {"rest_braseiro_pedra": [[Vector2(0, -42), 24.0]], "rest_braseiro_cais": [[Vector2(0, -48), 24.0]],
	"rest_braseiro_ruina": [[Vector2(0, -38), 24.0]],
	"soter_braseiro": [[Vector2(0, -20), 14.0]],
	"farol_braseiro": [[Vector2(0, -46), 22.0]],
	"forn_grande": [[Vector2(0, -3), 34.0]], "forn_menor": [[Vector2(0, -5), 26.0]], "forn_forja": [[Vector2(-29, -5), 34.0]],
	"forn_braseiro": [[Vector2(0, -10), 18.0]], "jard_lampiao": [[Vector2(0, -4), 14.0]],
	"marco_farol": [[Vector2(0, -314), 62.0]], "sinos_braseiro": [[Vector2(0, -22), 16.0]], "sinos_braseiro_b": [[Vector2(0, -20), 16.0]]}
const SMOKE := {"forn_grande": [Vector2(0, -127)], "forn_forja": [Vector2(2, -220)], "forn_menor_b": [Vector2(0, -85)],
	"forn_torre": [Vector2(0, -85)], "forn_casa": [Vector2(0, -173)]}
## Sombra no chão sob a vela de pano (polígono em px a partir do pivô).
const SHADE := {"merc_tecidos": [Vector2(-14, -2), Vector2(12, -15), Vector2(92, 25), Vector2(66, 38)]}
## Alcance das fileiras de casas em volta de um bairro (tiles além do retângulo).
const ROW_REACH := 4.0
## Alcance maior onde a fileira inteira encosta no bairro (as duas colunas a leste dos Fornos).
const ROW_REACH_ROOM := {"kilns": 6.6}
## Casas de fileira (base de ~1 tile, a mesma colisão da casa antiga) nas fileiras em volta dos bairros.
## A escolha anda uma variação a cada 1,3 tile, então casas vizinhas nunca são iguais.
const ROWS := {
	"market": ["merc_fileira_a", "merc_fileira_b", "merc_fileira_c"],
	"kilns": ["forn_fileira_a", "forn_fileira_b", "forn_fileira_c"],
	"garden": ["jard_fileira_a", "jard_fileira_b", "jard_fileira_c"],
}
## Paleta das casas de fileira no resto do mapa, pela sala onde a casa está ou pela mais próxima.
const ZONE_THEME := {
	"salt_road": "sal", "beacon": "sal",
	"caravan": "carav", "p2": "carav", "pilgrim": "carav", "bridge": "carav",
	"scriptorium": "pedra", "archive": "pedra", "bellcourt": "pedra", "oracle": "pedra", "cloister": "pedra",
	"secret": "pedra", "echo_gallery": "pedra", "echo_descent": "pedra", "a02": "pedra", "buried": "pedra",
	"aqueduct": "jard", "cistern": "jard", "sluice": "jard", "reservoir": "jard", "p3": "jard",
	"p1": "cais", "lower_dock": "cais", "copper_dock": "cais", "hub": "pedra", "p4": "cais", "b1": "cais",
}
## Peças lisas da leva antiga trocadas em todo o mapa fora dos bairros prontos (os bairros têm as suas).
const GLOBAL := {"kit_lenha": "jard_lenha", "crate": ["geral_caixa_a", "geral_caixa_b"],
	"barrel": ["geral_barril_a", "geral_barril_b"], "kit_papiro_moita": ["jard_papiro_a", "jard_papiro_b", "jard_papiro_c"],
	"kit_rede": ["geral_rede_a", "geral_rede_b"], "kit_sacos": ["geral_fardos_a", "geral_fardos_b", "geral_fardos_c"],
	"kit_anforas": ["geral_jarros_a", "geral_jarros_b", "merc_jarros_chao"], "kit_corda": ["geral_corda_a", "geral_corda_b"],
	"kit_carroca": ["geral_carroca_a", "geral_carroca_b"], "kit_tenda": ["geral_tenda_a", "geral_tenda_b"],
	"kit_estela": ["escr_estela", "escr_estela_b", "geral_estela_c"], "kit_poco": ["geral_poco_a", "geral_poco_b"],
	"kit_armas": ["geral_armas_a", "geral_armas_b"], "kit_cestos": ["geral_cestos", "merc_cestos"],
	"kit_estante": ["geral_estante_a", "geral_estante_b", "geral_estante_c"], "kit_mesa_escriba": ["escr_mesa", "escr_mesa_b"],
	"kit_oferenda": ["sinos_oferenda", "sinos_oferenda_b"], "kit_tapete": "merc_tapete",
	"stall": ["merc_banca_peixe", "merc_banca_tamaras"], "pillar": ["geral_obelisco_a", "geral_obelisco_b", "geral_obelisco_c"],
	"kit_sarcofago": ["arq_sarcofago", "arq_sarcofago_b", "arq_sarcofago_c"], "kit_cabeca_soterrada": ["geral_cabeca_a", "geral_cabeca_b"],
	"rubble": ["arq_entulho", "arq_entulho_b"], "kit_shaduf": "jard_shaduf",
	"statue": ["geral_obelisco_a", "geral_obelisco_c", "geral_obelisco_b"]}
## Peças gerais que entram também nos bairros prontos quando o bairro não tem versão própria delas
## (o obelisco pequeno era a peça que mais se repetia idêntica no mapa inteiro).
## Peças cuja arte não traz sombra no chão: ficam com a base pintada antiga (world_prop.draw_ground).
const SOMBRA_ANTIGA: Array[String] = []
const EM_TODA_PARTE := ["pillar", "statue", "kit_sarcofago", "kit_cabeca_soterrada", "kit_tenda", "kit_sacos", "kit_carroca",
	"kit_anforas", "kit_poco", "kit_lenha", "kit_armas", "kit_estela",
	# Os altares de oferenda antigos (caixa bege e verde, tampo laranja) que sobravam na Escadaria (24/12).
	"kit_oferenda"]
## Marcos grandes: a mesma forma, base, porta e colisão do monumento antigo, com a textura nova, em qualquer bairro.
const MARCOS := {"grand_temple": "marco_templo", "lighthouse": "marco_farol", "grand_obelisk": "marco_obelisco", "grand_arch": "marco_arco"}
## Peças que mudam de lugar (tipo@x;y → tile novo): a touceira que tapava os pilares da pérgula; a cabeça soterrada e a
## estela que cobriam o braseiro norte da Ilha do Bennu.
const MOVES := {"kit_papiro_moita@12.6;26": Vector2(11.5, 26.7),
	"kit_cabeca_soterrada@40.94;64.7": Vector2(38.6, 65.4), "kit_estela@41.84;64.9": Vector2(42.7, 64.4)}
## Tipos cuja base cresceu com a peça nova: a base nova entra junto da antiga.
const GROWN := ["carav_armazem", "vozes_armazem", "merc_deposito", "merc_pesagem", "merc_casa", "merc_casa_b", "forn_casa",
	"rest_casa_sal", "rest_templete_claustro", "rest_templete_ibis"]

static var _entries: Dictionary = {}
static var applied: Array = []
## Casas de fileira já escolhidas ([tile, peça]), para a vizinha nunca repetir a mesma.
static var _rows_taken: Array = []
## Tempo da troca ao abrir o mundo (ms), para os testes de desempenho.
static var apply_ms := 0.0
static var BASE_WEDGE := PackedVector2Array([Vector2(0, -2), Vector2(4000, -2002), Vector2(-4000, -2002)])


static func on() -> bool:
	return Arte3D2D.on("objetos") and FileAccess.file_exists(DIR + "merc_deposito.json")


static func reset() -> void:
	_entries.clear()
	applied.clear()


## Arte de uma peça: textura, pivô, tamanho, bases (px a partir do pivô) e o fundo de cada coluna.
static func entry(name: String) -> Dictionary:
	if _entries.has(name):
		return _entries[name]
	var result := {}
	var meta_path := DIR + name + ".json"
	var png := DIR + name + ".png"
	if FileAccess.file_exists(meta_path):
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		var texture: Texture2D = load(png) if ResourceLoader.exists(png) else null
		if texture == null and FileAccess.file_exists(png):
			texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(png)))
		if meta is Dictionary and texture != null:
			var image := texture.get_image()
			if image.is_compressed():
				image.decompress()
			var feet: Array[PackedVector2Array] = []
			for polygon in meta.get("foundations", []):
				var points := PackedVector2Array()
				for point in polygon:
					points.append(Vector2(point[0], point[1]))
				points = Geometry2D.convex_hull(points)
				if points.size() <= 3:
					continue
				points.remove_at(points.size() - 1)
				for clipped in Geometry2D.intersect_polygons(points, BASE_WEDGE):
					if clipped.size() >= 3:
						feet.append(clipped)
			result = {"name": name, "texture": texture, "image": image, "pivot": Vector2i(meta["pivot"][0], meta["pivot"][1]),
				"canvas": Vector2i(meta["canvas"][0], meta["canvas"][1]), "height": float(meta.get("height_px", 64)),
				"foundations": feet, "ancoras": meta.get("ancoras", {})}
	_entries[name] = result
	return result


## A peça de cena (PortProp) por trás de um desenho: o próprio nó ou as colunas fatiadas dele.
static func art_for(canvas: CanvasItem) -> Dictionary:
	var prop: Variant = canvas if canvas is PortProp else canvas.get("prop")
	if prop == null or not prop is Node or not prop.has_meta("bairro3d"):
		return {}
	return prop.get_meta("bairro3d")


## Gancho de port_art.draw_prop: desenha a peça inteira no pivô.
static func draw(canvas: CanvasItem, art: Dictionary) -> void:
	var prop: Node2D = canvas
	# O barril desenhava o caixote em 0,72: a peça nova vem no tamanho dela.
	canvas.draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if prop.get("mirror") == true else 1, 1))
	canvas.draw_texture(quadro(art, float(prop.get("_time"))), -Vector2(art["pivot"]))


## Textura da peça no instante `time`: os braseiros têm três quadros de fogo.
static func quadro(art: Dictionary, time: float) -> Texture2D:
	var k := posmod(int(time * 7.0), 3)
	if k > 0 and art["name"] in Restantes.FOGO:
		var other := entry("%s_f%d" % [art["name"], k])
		if not other.is_empty():
			return other["texture"]
	return art["texture"]


## Peça 3D das ilhas (isle.gd), centrada no nó como a folha isle_v1; vazia com --objetos-antigos.
static func ilha_3d(piece: String, at: Vector2) -> Dictionary:
	var name: String = Restantes.ilha(piece, at) if on() else ""
	return entry(name) if name != "" else {}


static func draw_ilha(canvas: CanvasItem, art: Dictionary, time: float) -> void:
	canvas.draw_texture(quadro(art, time), -Vector2(art["pivot"]) - Restantes.centro(art))


## Gancho de port_art.draw_prop_columns: um trecho de colunas, contadas a partir do pivô.
static func draw_columns(canvas: CanvasItem, art: Dictionary, from: int, to: int) -> void:
	var pivot: Vector2i = art["pivot"]
	var size: Vector2i = art["canvas"]
	canvas.draw_texture_rect_region(art["texture"], Rect2(from, -pivot.y, to - from, size.y), Rect2(from + pivot.x, 0, to - from, size.y))


static func _room_of(tile: Vector2) -> String:
	for room in Layout.ROOMS:
		if SWAPS.has(room["id"]) and Rect2(room["rect"]).grow(.3).has_point(tile):
			return room["id"]
	return ""


## Casas das fileiras em volta do bairro (fora de qualquer sala, na terra além dos muros): entram com as
## casas do bairro mais próximo. As de outra sala (p2, estrada do sal) ficam para o bairro delas.
static func _row_of(tile: Vector2, reach := ROW_REACH) -> String:
	for room in Layout.ROOMS:
		if Rect2(room["rect"]).has_point(tile):
			return ""
	var best := ""
	var gap := reach
	for room in Layout.ROOMS:
		if not SWAPS.has(room["id"]):
			continue
		var rect := Rect2(room["rect"])
		var d := tile.distance_to(tile.clamp(rect.position, rect.end))
		if reach == ROW_REACH:
			d -= float(ROW_REACH_ROOM.get(room["id"], ROW_REACH)) - ROW_REACH
		if d < gap:
			gap = d
			best = room["id"]
	return best


static func _pick(room: String, kind: String, tile: Vector2) -> String:
	var name := ""
	var table: Dictionary = SWAPS[room]
	for key: String in table:
		var hit := key == kind
		if key.contains("@") and key.get_slice("@", 0) == kind:
			var at := Vector2(float(key.get_slice("@", 1).get_slice(";", 0)), float(key.get_slice(";", 1)))
			hit = at.distance_to(tile) < .15
		if not hit:
			continue
		var value: Variant = table[key]
		name = value[int(abs(round(tile.x * 3.0 + tile.y * 7.0))) % value.size()] if value is Array else str(value)
		if key.contains("@"):
			break
	if name == "merc_portal" and not PORTAL_PRONTO:
		return ""
	return name


## Chamado por port_demo depois de montar a cena: troca as peças dos bairros prontos.
static func apply(actors: Node2D) -> void:
	var started := Time.get_ticks_usec()
	applied.clear()
	_rows_taken.clear()
	if not on():
		return
	for prop in actors.get_children():
		if prop is PortProp:
			swap(prop)
	# Peças que entram depois (casas soltas do porto natural): trocadas quando ficam prontas.
	if actors.get_node_or_null("Bairros3DTicker") == null:
		var ticker := Ticker.new()
		ticker.name = "Bairros3DTicker"
		actors.add_child(ticker)
	if not actors.child_entered_tree.is_connected(_late):
		actors.child_entered_tree.connect(_late)
	for room in NOVAS:
		for item in NOVAS[room]:
			var art := entry(item[0])
			if art.is_empty():
				continue
			var decor := Decor.new()
			decor.add_to_group("bairro3d_tick")
			decor.art = art
			decor.solid = item[2]
			decor.position = Layout.iso(item[1])
			decor.name = "Bairro3D_%s" % item[0]
			actors.add_child(decor)
			_extras(decor, item[0])
			applied.append({"tile": item[1], "kind": "nova", "peca": item[0]})
	apply_ms = (Time.get_ticks_usec() - started) / 1000.0



static func _zone_of(tile: Vector2) -> String:
	var best := ""
	var gap := INF
	for room in Layout.ROOMS:
		var rect := Rect2(room["rect"])
		var d := tile.distance_to(tile.clamp(rect.position, rect.end))
		if d < gap:
			gap = d
			best = room["id"]
	return best


static func _row_house(list: Array, tile: Vector2) -> String:
	var start := posmod(int(floor((tile.x + tile.y) / 1.3)), list.size())
	var best := ""
	var best_hits := 99
	for k in list.size():
		var name: String = list[(start + k) % list.size()]
		var hits := 0
		for taken: Array in _rows_taken:
			if taken[1] == name and Vector2(taken[0]).distance_to(tile) < 2.7:
				hits += 1
		if hits < best_hits:
			best_hits = hits
			best = name
	_rows_taken.append([tile, best])
	return best


static func _late(node: Node) -> void:
	if node is PortProp and on() and not node.has_meta("bairro3d"):
		node.ready.connect(swap.bind(node), CONNECT_ONE_SHOT)


## Troca o desenho de uma peça (e o que vem junto: base, brilho, fumaça) se ela tiver versão nova.
static func swap(prop: PortProp) -> void:
	var tile := Layout.unproject(prop.position)
	var room := _room_of(tile)
	var name := ""
	if room == "" and prop.kind == "warehouse":
		var row := _row_of(tile)
		if ROWS.has(row):
			name = _row_house(ROWS[row], tile)
		else:
			# Leva geral: as outras casas de toldo azul ganham a casa de fileira com a paleta da região.
			var tema: String = ZONE_THEME.get(_zone_of(tile), "cais")
			name = _row_house(["%s_fileira_a" % tema, "%s_fileira_b" % tema, "%s_fileira_c" % tema], tile)
	if name != "":
		pass
	elif MARCOS.has(prop.kind):
		name = MARCOS[prop.kind]
		# O obelisco da Estrada do Sal tem crosta de sal, lascado e outra ordem de sinais.
		if prop.kind == "grand_obelisk" and tile.x > 50.0:
			name = "marco_obelisco_sal"
	elif room == "" and GLOBAL.has(prop.kind):
		# Fora dos bairros prontos: a peça lisa da leva antiga ganha a versão texturizada geral.
		var value: Variant = GLOBAL[prop.kind]
		# Variações escolhidas para a vizinha nunca repetir a mesma peça.
		name = _row_house(value, tile) if value is Array else str(value)
	elif room != "":
		name = _pick(room, prop.kind, tile)
		if name == "" and prop.kind in EM_TODA_PARTE:
			var value: Variant = GLOBAL[prop.kind]
			name = _row_house(value, tile) if value is Array else str(value)
	if name == "":
		# O que nenhum bairro trocou (restantes_3d.gd).
		name = Restantes.pick(prop.kind, tile)
	if name == "":
		return
	var art := entry(name)
	if art.is_empty():
		return
	prop.set_meta("bairro3d", art)
	# A arte nova traz a própria sombra: sai a base pintada antiga (a colisão e _foundations não mudam).
	if name not in SOMBRA_ANTIGA:
		prop._ground_shade.clear()
	for key: String in MOVES:
		var at := Vector2(float(key.get_slice("@", 1).get_slice(";", 0)), float(key.get_slice(";", 1)))
		if key.get_slice("@", 0) == prop.kind and at.distance_to(tile) < .15:
			prop.position = Layout.iso(MOVES[key])
	if name == "merc_portal":
		_place_portal(prop)
	_reslice(prop, art, name != "merc_portal")
	# Só ganha base nova quem já era sólido: casas de enfeite além dos muros seguem sem colisão.
	if name in GROWN and prop._blocks:
		_add_base(prop, art)
	_extras(prop, name)
	prop.queue_redraw()
	applied.append({"tile": tile, "kind": prop.kind, "peca": name})


## Refaz as colunas da fachada com o desenho novo (mesma regra de world_prop._slice_art) e o fundo de cada
## coluna usado no esmaecer, indexado como world_prop espera (coluna + pivô do tipo antigo).
static func _reslice(prop: PortProp, art: Dictionary, art_feet := true) -> void:
	var image: Image = art["image"]
	var pivot: Vector2i = art["pivot"]
	# O fundo de cada coluna é medido uma vez por peça (varrer a imagem custa caro ao abrir o jogo).
	if not art.has("bottom"):
		art["bottom"] = PortProp.Art._measure_bottom(image, Vector2i.ZERO, image.get_width(), pivot.y)
	var bottom: PackedFloat32Array = art["bottom"]
	var feet: Array[PackedVector2Array] = []
	for polygon in prop._foundations:
		var flat := PackedVector2Array()
		for point in polygon:
			flat.append(Vector2(-point.x if prop.mirror else point.x, point.y))
		feet.append(flat)
	if art_feet:
		for polygon in art["foundations"]:
			feet.append(polygon)
	var line: PackedFloat32Array = PortProp.Art._clamp_to_foundations(PortProp.Art._ground_from(bottom, pivot.x), feet, pivot.x)
	prop._height = art["height"]
	prop._width = art["canvas"].x * .25
	if prop._ground_line.is_empty():
		return
	for child in prop.get_children():
		if child is PortProp.ArtColumns:
			prop.remove_child(child)
			child.queue_free()
	# Fundo e linha do chão no índice que _hides usa (coluna a partir do pivô antigo).
	var old_px := PortProp.Art.pivot_x(prop.kind)
	var shifted_line := PackedFloat32Array()
	var shifted_bottom := PackedFloat32Array()
	var size := maxi(prop._ground_line.size(), old_px + image.get_width() - pivot.x)
	shifted_line.resize(size)
	shifted_bottom.resize(size)
	shifted_line.fill(NAN)
	shifted_bottom.fill(NAN)
	for x in range(image.get_width()):
		var index := x - pivot.x + old_px
		if index >= 0 and index < size:
			shifted_line[index] = line[x]
			shifted_bottom[index] = bottom[x]
	prop._ground_line = shifted_line
	prop._art_bottom = shifted_bottom
	var column := 0
	while column < line.size():
		if is_nan(line[column]):
			column += 1
			continue
		var end := column
		var front := -INF
		var lowest := -INF
		while end < line.size() and end < column + PortProp.SLICE_WIDTH and _same_slice(line, bottom, column, end):
			front = maxf(front, line[end])
			lowest = maxf(lowest, bottom[end])
			end += 1
		var slice := PortProp.ArtColumns.new()
		slice.prop = prop
		slice.from = column - pivot.x
		slice.to = end - pivot.x
		slice.lowest = lowest
		slice.position = Vector2(-slice.to if prop.mirror else slice.from, roundf(front))
		prop.add_child(slice)
		column = end


static func _same_slice(line: PackedFloat32Array, bottom: PackedFloat32Array, first: int, column: int) -> bool:
	if is_nan(line[column]):
		return false
	var first_overhangs := line[first] != bottom[first]
	var overhangs := line[column] != bottom[column]
	return overhangs == first_overhangs and absf(bottom[column] - bottom[first]) <= 6 and absf(line[column] - line[first]) <= 2.5


## O portal vai para a posição final dos pés: sai a colisão dos pés do arco antigo, entra a base em quatro partes.
static func _place_portal(prop: PortProp) -> void:
	prop.position = Layout.iso(PORTAL_TILE)
	for child in prop.get_children():
		if child is StaticBody2D:
			prop.remove_child(child)
			child.queue_free()
	var feet: Array[PackedVector2Array] = []
	var body := StaticBody2D.new()
	body.name = "BaseBairro3D"
	body.collision_layer = 1
	body.collision_mask = 6
	for polygon in PORTAL_FEET:
		var points := PackedVector2Array()
		for point: Vector2 in polygon:
			points.append(Vector2(-point.x if prop.mirror else point.x, point.y))
		feet.append(points)
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = points
		collider.shape = shape
		body.add_child(collider)
	prop.add_child(body)
	prop._foundations = feet
	prop.set_meta("bairro3d_feet", feet)
	prop._ground_shade.clear()
	for polygon in feet:
		prop._ground_shade.append_array(Geometry2D.offset_polygon(polygon, 2.0))
	prop._blocks = true
	if not prop.is_in_group("world_obstacles"):
		prop.add_to_group("world_obstacles")


## A casa que cresceu ganha a base nova (atrás da antiga): colisão e rotas dos moradores enxergam o tamanho novo.
static func _add_base(prop: PortProp, art: Dictionary) -> void:
	var body := StaticBody2D.new()
	body.name = "BaseBairro3D"
	body.collision_layer = 1
	body.collision_mask = 6
	var mirrored: Array[PackedVector2Array] = []
	for polygon in art["foundations"]:
		var points := PackedVector2Array()
		for point in polygon:
			points.append(Vector2(-point.x if prop.mirror else point.x, point.y))
		mirrored.append(points)
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = points
		collider.shape = shape
		body.add_child(collider)
	prop.add_child(body)
	prop._foundations.append_array(mirrored)
	prop._blocks = true
	if not prop.is_in_group("world_obstacles"):
		prop.add_to_group("world_obstacles")


static func _extras(node: Node2D, name: String) -> void:
	var flip := Vector2(-1, 1) if node.get("mirror") == true else Vector2.ONE
	for g in GLOW.get(name, []):
		var glow := Glow.new()
		glow.add_to_group("bairro3d_tick")
		glow.radius = g[1]
		glow.position = g[0] * flip
		node.add_child(glow)
	for at in SMOKE.get(name, []):
		var smoke := Smoke.new()
		smoke.add_to_group("bairro3d_tick")
		smoke.position = at * flip
		smoke.z_index = 40
		smoke.t = fposmod(node.position.x * .013 + node.position.y * .007, 1.0)
		node.add_child(smoke)
	if SHADE.has(name):
		var shade := Shade.new()
		for point in SHADE[name]:
			shade.points.append(point * flip)
		shade.z_index = -1
		node.add_child(shade)


## Peça nova sem antecessora: desenho no pivô, ordenada pelo pé; as sólidas com a base medida no Blender.
## Esmaece quando o Senu passa atrás dela (como as peças de cena).
class Decor extends Node2D:
	var art: Dictionary
	var solid := false
	var _feet: Array[PackedVector2Array] = []
	var _hero: Node2D
	var _tick := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if solid:
			_feet = art["foundations"]
			if not _feet.is_empty():
				var body := StaticBody2D.new()
				body.collision_layer = 1
				body.collision_mask = 6
				for polygon in _feet:
					var collider := CollisionShape2D.new()
					var shape := ConvexPolygonShape2D.new()
					shape.points = polygon
					collider.shape = shape
					body.add_child(collider)
				add_child(body)
				add_to_group("world_obstacles")

	func blocks_ground_point(point: Vector2, clearance: float = 0.0) -> bool:
		var local := to_local(point)
		for polygon in _feet:
			if Geometry2D.is_point_in_polygon(local, polygon):
				return true
			for edge in range(polygon.size()):
				if local.distance_to(Geometry2D.get_closest_point_to_segment(local, polygon[edge], polygon[(edge + 1) % polygon.size()])) < clearance:
					return true
		return false

	func _draw() -> void:
		draw_texture(art["texture"], -Vector2(art["pivot"]))

	## Só decide o alvo (10 vezes por segundo); a transição anda a cada quadro no Ticker.
	func tick(_delta: float) -> void:
		if not is_instance_valid(_hero):
			_hero = get_tree().get_first_node_in_group("player") as Node2D
		_target = 1.0
		if is_instance_valid(_hero) and _hero.global_position.distance_squared_to(global_position) > 360000.0:
			_fade_to(_target)
			return
		if is_instance_valid(_hero):
			var offset := _hero.global_position - global_position
			var pivot: Vector2i = art["pivot"]
			var size: Vector2i = art["canvas"]
			# Atrás = acima do pé da peça e dentro do desenho, com a cabeça escondida.
			if offset.y < -2 and offset.y > -float(art["height"]) and offset.x > -pivot.x and offset.x < size.x - pivot.x:
				var image: Image = art["image"]
				var x := int(offset.x) + pivot.x
				var y := int(offset.y) - 20 + pivot.y
				if x >= 0 and x < image.get_width() and y >= 0 and y < image.get_height() and image.get_pixel(x, y).a > .5:
					_target = .45
		_fade_to(_target)

	func _fade_to(target: float) -> void:
		if not is_equal_approx(modulate.a, target) and not Ticker.fading.has(self):
			Ticker.fading.append(self)

	var _target := 1.0


## Um só relógio para brasas, fumaça e esmaecer das peças novas: anda a cada 0,1 s e só para o que está
## na tela (as peças não têm _process próprio).
class Ticker extends Node2D:
	## Peças novas no meio do esmaecer: andam a cada quadro.
	static var fading: Array = []
	var _clock := 0.0

	func _process(delta: float) -> void:
		# Esmaecer suave a cada quadro, só nas peças em transição.
		for index in range(fading.size() - 1, -1, -1):
			var node: Variant = fading[index]
			if not is_instance_valid(node):
				fading.remove_at(index)
				continue
			node.modulate.a = move_toward(node.modulate.a, node._target, delta * 5)
			if is_equal_approx(node.modulate.a, node._target):
				fading.remove_at(index)
		_clock += delta
		if _clock < .1:
			return
		var step := _clock
		_clock = 0.0
		var view := get_viewport()
		if view == null:
			return
		var rect := (view.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, view.get_visible_rect().size)).grow(260.0)
		for node in get_tree().get_nodes_in_group("bairro3d_tick"):
			if rect.has_point(node.global_position):
				node.tick(step)


## Brilho de brasa no chão (elipses 2:1 somadas), pulsando devagar.
class Glow extends Node2D:
	var radius := 30.0
	var _time := 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func tick(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.85 + 0.15 * sin(_time * 2.3 + position.x)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
		for k in 6:
			var r := radius * (1.0 - k / 6.0)
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.45, 0.12, (0.07 + 0.02 * k) * pulse))


## Fumaça leve: baforadas cinzentas subindo e abrindo com o vento.
class Smoke extends Node2D:
	var t := 0.0
	var _clock := 0.0

	func tick(delta: float) -> void:
		t = fposmod(t + delta * .12, 1.0)
		queue_redraw()

	func _draw() -> void:
		for k in 9:
			var f := fposmod(k / 9.0 + t, 1.0)
			var p := Vector2(18.0 * f + 5.0 * sin(f * 6.0 + k), -90.0 * f).round()
			var r := roundf(5.0 + 15.0 * f)
			draw_circle(p, r, Color(0.36, 0.34, 0.33, 0.5 * (1.0 - f)))
			draw_circle(p + Vector2(-r * .3, -r * .3).round(), roundf(r * .55), Color(0.55, 0.52, 0.5, 0.3 * (1.0 - f)))


## Sombra translúcida no chão (sob a vela de pano).
class Shade extends Node2D:
	var points := PackedVector2Array()

	func _draw() -> void:
		draw_colored_polygon(points, Color(.02, .025, .03, .22))


## Pouso de ave numa peça trocada: o alto da arte na coluna do pivô (x, altura acima do chão); ZERO se não houver.
static func perch(prop: Node) -> Vector2:
	if not prop.has_meta("bairro3d"):
		return Vector2.ZERO
	var art: Dictionary = prop.get_meta("bairro3d")
	var image: Image = art["image"]
	var pivot: Vector2i = art["pivot"]
	for dx in [0, -2, 2, -4, 4, -8, 8]:
		var x: int = pivot.x + dx
		if x < 0 or x >= image.get_width():
			continue
		for y in range(image.get_height()):
			if image.get_pixel(x, y).a > .5:
				return Vector2(dx * (-1 if prop.get("mirror") == true else 1), pivot.y - y)
	return Vector2.ZERO
