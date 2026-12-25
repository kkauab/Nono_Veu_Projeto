extends RefCounted

## Casas que Senu pode abrir. Cada interior é uma sala montada longe do Porto,
## no mesmo mundo, e só se chega a ela pela porta (docs/MUNDO_CASAS_LOJAS.md).
## Posições em tiles do mapa, como em port_layout.gd.

## Todo interior fica à direita desta linha, em pixels do mundo, além do mar
## desenhado pelo HarborWater (que vai até x = 4000).
const INTERIOR_MIN_X := 4400.0

const HOUSES := {
	"casa_guarda": {
		"name": "Casa da Guarda",
		"keeper": "Tarek",
		"rugs": [[Vector2(152.6, -8.1), Vector2(2.6, 1.5), Color("294b50")]],
		"district": "p4",
		# Exterior: o vão sob o toldo do armazém da Guarita, em (9, 18.5).
		"door": Vector2(8.6, 19.3),
		"outside": Vector2(8.2, 20.0),
		# Interior: 6 × 5 tiles; a soleira fica na parede de baixo à esquerda.
		"origin": Vector2i(150, -10),
		"size": Vector2i(6, 5),
		"theme": "stone",
		"color": Color("646453"),
		"wall": Color("6b6a58"),
		"exit": Vector2(152, -6),
		"spawn": Vector2(152, -6.75),
		"furniture": [
			["bed", Vector2(150.15, -9.0)],
			["tarek", Vector2(153.0, -9.0)],
			["table", Vector2(154.2, -7.7)],
			["crate", Vector2(155.0, -9.6)],
			["barrel", Vector2(154.9, -6.3)],
			["brazier", Vector2(152.6, -9.7)],
			# Detalhes (Gustavo, 14/12/2026; interiors_decor_v1): lanças e escudos de couro
			# de vaca, a jarra d'água da tropa, um senet largado no meio e as esteiras.
			["spear_rack", Vector2(154.05, -10.2)],
			["water_jar", Vector2(155.05, -8.55)],
			["senet", Vector2(151.25, -7.85)],
			["mats", Vector2(153.7, -6.1)]
		],
		"panels": false,
		"frieze": "kheker",
		"wall_decor": [
			["window_l", "left", -9.0],
			["cloak_pegs_l", "left", -7.2],
			# As armas da guarda vieram das paredes que não aparecem mais (24/12/2026).
			["khopesh_pair_r", "left", -10.0],
			["bow_quiver_l", "left", -6.0],
			# Os riscos dos turnos ficam logo acima do bilhete do baú.
			["tally_r", "right", 150.6],
			["patrol_map_r", "right", 155.05],
			# O bilhete do baú fica pregado na parede (antes era desenhado pelo objeto).
			["note", "y0", 151.4],
			# Paredes que só apareciam com a sala girada (o giro saiu em 24/12/2026; room_view.gd): x1, à
			# direita do fundo, e y1, a da porta.
			["window_l", "x1", -9.5],
			# y0 e y1 nunca aparecem juntas: mais uma contagem de turnos, perto da porta.
			["tally_r", "y1", 154.4]
		],
		"floor_marks": [
			["straw", Vector2(150.9, -8.1), .6],
			["straw", Vector2(153.6, -6.5), .5],
			["sand", Vector2(152.0, -6.2), .7],
			["cracks", Vector2(154.4, -6.9), .8],
			["cracks", Vector2(151.2, -9.5), .6]
		],
		"lights": [["window", "left", -9.0], ["window", "x1", -9.5], ["glow", Vector2(152.6, -9.7), 1.6]],
		"fixtures": [
			["house_chest", "bau_guarda", Vector2(150.25, -7.0)],
			["house_note", "nota_guarda", Vector2(151.4, -9.65)],
			["questgiver", "missao_tarek", Vector2(153.0, -8.1)]
		]
	},
	"emporio_merit": {
		"name": "Empório de Merit",
		"rugs": [[Vector2(193.0, -6.6), Vector2(3.8, 1.4), Color("35534d")]],
		# Os dois armazéns do Mercado têm o santuário e a estela do mercador diante
		# da porta; o empório usa o armazém vizinho, em (30, -0.25).
		"district": "p2",
		"door": Vector2(29.6, 0.55),
		"outside": Vector2(29.2, 1.25),
		"origin": Vector2i(190, -10),
		"size": Vector2i(7, 6),
		"theme": "mosaic",
		"color": Color("5e6557"),
		"wall": Color("7d725b"),
		"exit": Vector2(193, -5),
		"spawn": Vector2(193, -5.75),
		"furniture": [
			["shelf", Vector2(191.3, -10.3)],
			["shelf", Vector2(193.0, -10.3)],
			["shelf", Vector2(194.7, -10.3)],
			["merit", Vector2(193.4, -8.45)],
			["counter", Vector2(193.0, -8.0)],
			["brazier", Vector2(190.35, -9.6)],
			["amphora", Vector2(196.05, -8.6)],
			["amphora", Vector2(196.1, -7.7)],
			["amphora", Vector2(195.4, -9.4)],
			["crate", Vector2(190.5, -5.6)],
			# Detalhes (Gustavo, 14/12/2026; interiors_decor_v1): kyphi queimando no raio da
			# janela, almofariz de ervas, cestos de mirra, natrão e lótus, e o tanque de lótus.
			["incense", Vector2(191.0, -8.5)],
			["mortar", Vector2(190.6, -6.9)],
			["spice_baskets", Vector2(191.75, -5.5)],
			["lotus_basin", Vector2(195.2, -5.8)]
		],
		"panels": false,
		"frieze": "lotus",
		"wall_decor": [
			["window_l", "left", -8.4],
			["herbs_l", "left", -6.6],
			["perfume_niche_r", "left", -5.3],
			["nefertem_r", "right", 195.95],
			# Paredes que não aparecem no jogo: os escaninhos das receitas junto da porta.
			["window_l", "x1", -9.4],
			["recipe_scrolls_l", "y1", 190.9],
			["nefertem_r", "y1", 195.3]
		],
		"floor_marks": [
			["petals", Vector2(190.9, -7.6), .6],
			["petals", Vector2(195.0, -6.6), .5],
			["sand", Vector2(193.0, -5.3), .6],
			["cracks", Vector2(191.6, -9.3), .6],
			["cracks", Vector2(194.6, -6.8), .7]
		],
		"lights": [["window", "left", -8.4], ["window", "x1", -9.4], ["glow", Vector2(190.35, -9.6), 1.5]],
		"fixtures": [
			["shopkeeper", "loja_merit", Vector2(193.0, -7.45)]
		],
		"shop": "merit",
		"keeper": "Merit",
		"greeting": "Não lembro o nome destes frascos, mas reconheço cada um pelo cheiro. O bálsamo fecha feridas; a mirra o deixa mais forte."
	},
	"forja_nakht": {
		"name": "Forja de Nakht",
		"rugs": [[Vector2(235.3, -6.4), Vector2(2.8, 1.1), Color("493b2b")]],
		"district": "kilns",
		# O armazém do centro dos Fornos, em (65, -2.75).
		"door": Vector2(64.6, -1.95),
		"outside": Vector2(64.2, -1.25),
		"origin": Vector2i(232, -10),
		"size": Vector2i(8, 6),
		"theme": "stone",
		"color": Color("4f4a42"),
		"wall": Color("5f564a"),
		"exit": Vector2(235, -5),
		"spawn": Vector2(235, -5.75),
		"furniture": [
			["furnace", Vector2(233.5, -10.0)],
			["rack", Vector2(237.6, -10.3)],
			["nakht", Vector2(235.1, -8.7)],
			["anvil", Vector2(235.0, -7.8)],
			["tub", Vector2(238.5, -7.4)],
			["coal", Vector2(232.5, -6.4)],
			["barrel", Vector2(238.6, -5.6)],
			# Detalhes (Gustavo, 14/12/2026; interiors_decor_v1): fole de potes e cadinho
			# diante da boca do forno, bancada de fundição, lingotes, minério e carvão.
			["bellows", Vector2(232.4, -8.9)],
			["crucible", Vector2(233.7, -8.85)],
			["ore_basket", Vector2(232.3, -7.6)],
			["workbench", Vector2(237.5, -9.15)],
			["ingots", Vector2(239.0, -8.35)],
			["charcoal_sacks", Vector2(233.0, -5.3)],
			["chest_closed", Vector2(237.5, -5.3)],
			["amphora", Vector2(239.2, -6.1)]
		],
		"panels": false,
		"wall_decor": [
			["tools_board_l", "left", -8.4],
			["window_l", "left", -6.2],
			["shelf_molds_r", "right", 235.8],
			["djed_relief_r", "right", 239.05],
			# A tábua das lâminas prontas, entre as ferramentas e a janela.
			["blades_board_r", "left", -7.15],
			# Paredes que não aparecem no jogo: uma janela sobre a porta para o calor
			# sair e mais um quadro de ferramentas.
			["window_r", "x1", -6.4],
			["window_r", "y1", 232.8],
			["shelf_molds_r", "y1", 237.6]
		],
		"soot": [233.5],
		"floor_marks": [
			["ash", Vector2(233.5, -8.9), .9],
			["charcoal", Vector2(232.7, -6.0), .7],
			["scraps", Vector2(235.6, -7.9), .8],
			["scraps", Vector2(237.5, -8.6), .6],
			["cracks", Vector2(236.8, -6.2), 1.0],
			["cracks", Vector2(233.6, -6.6), .8]
		],
		"lights": [["hearth", "right", 233.5], ["window", "left", -6.2], ["window", "x1", -6.4], ["window", "y1", 232.8]],
		"fixtures": [
			["shopkeeper", "loja_nakht", Vector2(235.0, -7.1)]
		],
		"shop": "nakht",
		"keeper": "Nakht",
		"greeting": "O forno não apaga desde que eu cheguei, e não lembro como apagá-lo. Pelo menos o bronze ainda me obedece."
	},
	"tenda_adiam": {
		"name": "Tenda de Adiam",
		"district": "caravan",
		# O armazém do Portão das Caravanas, em (48, -2.75).
		"door": Vector2(47.6, -1.95),
		"outside": Vector2(47.2, -1.25),
		"origin": Vector2i(276, -10),
		"size": Vector2i(7, 5),
		"theme": "sand",
		"color": Color("7a6c53"),
		"wall": Color("8a5a3a"),
		"wall_style": "fabric",
		"rugs": [[Vector2(279, -7.6), Vector2(3.2, 1.8), Color("7a3a2c")]],
		"exit": Vector2(278, -6),
		"spawn": Vector2(278, -6.75),
		"furniture": [
			["easel", Vector2(277.0, -8.9)],
			["adiam", Vector2(278.92, -8.87)],
			["trade_chest", Vector2(279.0, -8.2)],
			["cords", Vector2(281.4, -10.3)],
			["saddle", Vector2(276.5, -6.5)],
			["crate", Vector2(281.9, -6.5)],
			["brazier", Vector2(276.35, -9.6)],
			# Detalhes (Gustavo, 14/12/2026; interiors_decor_v1): fardos lacrados, odres no
			# cavalete, almofadas com a bandeja de tâmaras e placas da Estrada do Sal.
			["bales", Vector2(276.45, -7.9)],
			["waterskins", Vector2(281.7, -8.9)],
			["cushions", Vector2(280.7, -7.2)],
			["salt_slabs", Vector2(280.3, -6.15)]
		],
		"wall_decor": [
			["flap_l", "left", -8.6],
			["tack_l", "left", -6.8],
			["kilim_r", "right", 278.35],
			# O couro das rotas e os cordões de amuletos, um de cada lado do kilim.
			["route_hide_r", "right", 279.65],
			["amulet_strings_l", "right", 277.05],
			# Paredes que não aparecem no jogo: a outra aba aberta e mais um kilim.
			["flap_l", "x1", -9.4],
			["kilim_r", "y1", 280.9]
		],
		"floor_marks": [
			["sand", Vector2(278.0, -6.3), .8],
			["sand", Vector2(281.6, -9.7), .5],
			["sand", Vector2(276.3, -9.1), .45],
			["straw", Vector2(277.0, -7.3), .5]
		],
		"lights": [["window", "left", -8.6], ["window", "x1", -9.4], ["glow", Vector2(276.35, -9.6), 1.5]],
		"fixtures": [
			["shopkeeper", "loja_adiam", Vector2(279.0, -7.55)]
		],
		"shop": "adiam",
		"keeper": "Adiam",
		"greeting": "Cada nó destes cordões é uma rota. Não confio na minha memória, então confio nos nós."
	},
	# Mercado das Cinzas (Gustavo, 15/12/2026): os dois armazéns do distrito passaram a
	# abrir. O santuário e a estela do mercador, que ficavam colados às portas, foram
	# afastados um pouco (port_layout.gd, MARKERS).
	"deposito_cargas": {
		"name": "Depósito das Cargas",
		# O registro do mercador, diante da porta, conta que as cargas chegaram e ninguém
		# lembrava quem as vendera: elas estão aqui, lacradas e sem dono.
		"district": "market",
		# O armazém da esquerda do Mercado, em (20, -3.5); mesmo vão do Empório.
		"door": Vector2(19.6, -2.7),
		"outside": Vector2(19.2, -2.0),
		"origin": Vector2i(320, -10),
		"size": Vector2i(8, 6),
		"theme": "wood",
		"color": Color("6b5a43"),
		"wall": Color("776d58"),
		"exit": Vector2(323, -5),
		"spawn": Vector2(323, -5.75),
		"rugs": [[Vector2(323.0, -7.5), Vector2(2.2, 1.3), Color("6b3a2a")]],
		"furniture": [
			["crate_stack", Vector2(320.05, -10.0)],
			["amphora_rack", Vector2(321.75, -10.2)],
			["huy", Vector2(323.0, -8.6)],
			["table", Vector2(323.0, -7.9)],
			["sealed_jars", Vector2(325.3, -10.05)],
			["crate_stack", Vector2(326.95, -10.0)],
			["bales", Vector2(320.0, -8.6)],
			["grain_sacks", Vector2(320.05, -7.25)],
			["rope_coils", Vector2(320.0, -5.95)],
			["barrel", Vector2(319.95, -4.95)],
			["brazier", Vector2(325.3, -8.55)],
			["ingots", Vector2(326.85, -8.55)],
			["salt_slabs", Vector2(326.9, -7.35)],
			["amphora", Vector2(326.95, -5.05)],
			["crate", Vector2(321.4, -5.15)]
		],
		"panels": false,
		"wall_decor": [
			["seal_tags_l", "x0", -8.6],
			["tack_l", "x0", -6.6],
			["cloak_pegs_l", "x0", -5.2],
			["manifest_board_r", "y0", 324.2],
			["window_r", "y0", 326.1],
			# Paredes da sala girada.
			["window_l", "x1", -8.8],
			["tally_r", "x1", -6.6],
			["window_r", "y1", 325.6]
		],
		"floor_marks": [
			["straw", Vector2(321.7, -6.5), .7],
			["straw", Vector2(325.5, -6.7), .5],
			["sand", Vector2(323.0, -5.2), .7],
			["sand", Vector2(320.6, -9.3), .4]
		],
		"lights": [["window", "y0", 326.1], ["window", "x1", -8.8], ["window", "y1", 325.6], ["glow", Vector2(325.3, -8.55), 1.5]],
		"fixtures": [
			["talker", "fala_huy", Vector2(323.0, -7.25)],
			["house_note", "nota_deposito", Vector2(324.2, -9.65)],
			["house_chest", "bau_deposito", Vector2(326.85, -6.1)]
		],
		"keeper": "Huy",
		"keeper_kind": "huy",
		"keeper_title": "Huy, guardião das cargas",
		"talk": [
			"Estas cargas desceram dos barcos com lacre, selo e etiqueta. Só faltou alguém lembrar de quem eram.",
			"Conto os jarros toda manhã e são sempre os mesmos. Às vezes acho que quem muda sou eu.",
			"O baú do canto também não tem dono. Se alguém precisa dele mais do que a poeira, é você.",
			"O registro do mercador, lá fora, lembra mais do que eu. Pelo menos ele não esquece o que escreveu."
		]
	},
	"casa_pesagem": {
		"name": "Casa de Pesagem",
		# Onde se pesa e registra o que entra no Mercado. A balança é a da pesagem do
		# coração: Thoth anota, e o peso justo é o de Maat.
		"district": "market",
		# O armazém da direita do Mercado, em (25, -3.5), junto ao santuário.
		"door": Vector2(24.6, -2.7),
		"outside": Vector2(24.2, -2.0),
		"origin": Vector2i(364, -10),
		"size": Vector2i(7, 6),
		"theme": "arena",
		"color": Color("8a8470"),
		"wall": Color("847a64"),
		"exit": Vector2(367, -5),
		"spawn": Vector2(367, -5.75),
		"rugs": [[Vector2(368.3, -7.0), Vector2(2.4, 1.2), Color("35534d")]],
		"furniture": [
			["weights_table", Vector2(365.0, -10.15)],
			["shelf", Vector2(367.6, -10.3)],
			["grain_sacks", Vector2(369.95, -9.95)],
			["great_balance", Vector2(366.9, -8.6)],
			["paser", Vector2(368.7, -8.6)],
			["scribe_desk", Vector2(368.7, -7.9)],
			["ingots", Vector2(364.0, -7.6)],
			["grain_sacks", Vector2(364.1, -5.1)],
			["amphora", Vector2(370.1, -8.6)],
			["amphora", Vector2(370.05, -7.9)],
			["bales", Vector2(370.0, -6.6)],
			["brazier", Vector2(364.25, -9.4)]
		],
		"panels": false,
		"frieze": "kheker",
		"wall_decor": [
			["window_l", "x0", -9.6],
			["thoth_relief_l", "x0", -8.1],
			["tariff_tablet_l", "x0", -6.3],
			# A pesagem do coração pintada sobre a mesa dos pesos.
			["weighing_scene_r", "y0", 365.0],
			["cubit_rods_r", "y0", 369.4],
			# Os rolos dos registros, entre a pesagem pintada e a estante.
			["recipe_scrolls_l", "y0", 366.2],
			# Paredes que não aparecem no jogo: as contas riscadas.
			["window_l", "x1", -9.4],
			["tally_r", "y1", 365.0],
			["window_r", "y1", 369.3]
		],
		"floor_marks": [
			["sand", Vector2(367.0, -5.2), .7],
			["scraps", Vector2(364.6, -9.3), .5],
			["cracks", Vector2(368.9, -6.2), .7],
			["cracks", Vector2(365.3, -6.9), .6]
		],
		"lights": [["window", "x0", -9.6], ["window", "x1", -9.4], ["window", "y1", 369.3], ["glow", Vector2(364.25, -9.4), 1.5]],
		"fixtures": [
			["talker", "fala_paser", Vector2(368.7, -7.25)],
			["house_note", "nota_pesagem", Vector2(364.4, -6.3)]
		],
		"keeper": "Paser",
		"keeper_kind": "paser",
		"keeper_title": "Paser, escriba da balança",
		"talk": [
			"Tudo o que entra no Mercado passa por esta balança. Ela não esquece o peso de nada; eu anoto, para não esquecer também.",
			"O prumo tem de cair rente à coluna. Se pende, alguém mentiu no peso, ou esqueceu o que trouxe.",
			"Dizem que, do outro lado, o coração é pesado contra uma pena. Aqui é só cevada e cobre. Por enquanto."
		]
	},
	# Os três armazéns restantes dos distritos (Gustavo, 15/12/2026). O santuário da
	# Primeira Palavra ficava colado à porta da sacristia e foi afastado (MARKERS).
	"sacristia_santuario": {
		"name": "Sacristia das Oferendas",
		# Onde se guarda o que vai ao santuário. Ptah criou o mundo dizendo o nome das
		# coisas: quem esquece um nome desfaz um pouco do mundo.
		"district": "hub",
		# O armazém do Santuário da Primeira Palavra, em (-3, -3.9).
		"door": Vector2(-3.4, -3.1),
		"outside": Vector2(-3.8, -2.4),
		"origin": Vector2i(408, -10),
		"size": Vector2i(7, 6),
		"theme": "crypt",
		"color": Color("5f5a50"),
		"wall": Color("6e6a5c"),
		"exit": Vector2(411, -5),
		"spawn": Vector2(411, -5.75),
		"rugs": [[Vector2(411.0, -7.5), Vector2(2.0, 1.4), Color("3a4f6a")]],
		"furniture": [
			["shelf", Vector2(408.6, -10.3)],
			["naos", Vector2(411.0, -10.15)],
			["lamp_stand", Vector2(409.95, -9.95)],
			["lamp_stand", Vector2(412.05, -9.95)],
			["offering_table", Vector2(411.0, -8.9)],
			["bales", Vector2(413.9, -10.0)],
			["iuny", Vector2(412.7, -8.0)],
			["incense", Vector2(413.5, -8.75)],
			["water_jar", Vector2(408.1, -8.7)],
			["lotus_basin", Vector2(408.3, -6.9)],
			["amphora", Vector2(414.0, -6.4)],
			["amphora", Vector2(414.05, -5.65)]
		],
		"panels": false,
		"frieze": "lotus",
		"wall_decor": [
			["window_l", "x0", -9.65],
			["ptah_relief_r", "x0", -8.0],
			["vestment_pegs_l", "x0", -6.3],
			["djed_relief_r", "y0", 409.85],
			["window_r", "y0", 413.6],
			# As ervas do incenso, acima do incensário.
			["herbs_l", "y0", 412.35],
			# Paredes que não aparecem no jogo: o nicho de Nefertem.
			["nefertem_r", "x1", -8.0],
			["window_l", "x1", -6.4],
			["window_r", "y1", 413.4]
		],
		"floor_marks": [
			["petals", Vector2(411.0, -8.2), .6],
			["ash", Vector2(413.5, -8.4), .35],
			["sand", Vector2(411.0, -5.2), .7],
			["cracks", Vector2(409.0, -6.2), .6]
		],
		"lights": [["window", "x0", -9.65], ["window", "y0", 413.6], ["window", "x1", -6.4], ["window", "y1", 413.4],
			["glow", Vector2(409.95, -9.95), 1.1], ["glow", Vector2(412.05, -9.95), 1.1]],
		"fixtures": [
			["talker", "fala_iuny", Vector2(412.7, -7.3)],
			["house_note", "nota_sacristia", Vector2(408.4, -8.0)]
		],
		"keeper": "Iuny",
		"keeper_kind": "iuny",
		"keeper_title": "Iuny, guardião das oferendas",
		"talk": [
			"Toda manhã ponho pão e cerveja diante de Ptah. Não lembro para quem eram as primeiras oferendas, mas a mesa lembra o lugar de cada coisa.",
			"Ptah fez o mundo dizendo o nome das coisas. Por isso tenho medo de esquecer os nomes: o que ninguém chama deixa de estar aqui.",
			"Os linhos daquela arca vestiam os sacerdotes. Dos sacerdotes eu não lembro; os linhos eu dobro todo dia.",
			"Se você cair lá fora, é na pedra da Primeira Palavra que volta a si. Descanse nela quando precisar: ela guarda o caminho de volta melhor do que eu."
		]
	},
	"salgadeira_estrada": {
		"name": "Salgadeira da Estrada",
		# O sal chega pela Estrada do Sal; o peixe, do porto. Aqui um encontra o outro.
		"district": "salt_road",
		# O armazém da Estrada do Sal, em (60, 12.3).
		"door": Vector2(59.6, 13.1),
		"outside": Vector2(59.2, 13.8),
		"origin": Vector2i(452, -10),
		"size": Vector2i(8, 6),
		"theme": "aqueduct",
		"color": Color("6a6a5e"),
		"wall": Color("7d7868"),
		"exit": Vector2(455, -5),
		"spawn": Vector2(455, -5.75),
		"rugs": [],
		"furniture": [
			["salting_vat", Vector2(453.2, -9.9)],
			["salting_vat", Vector2(455.5, -9.9)],
			["fish_rack", Vector2(457.9, -10.2)],
			["salt_heap", Vector2(452.2, -7.9)],
			["salt_slabs", Vector2(452.1, -6.6)],
			["nebet", Vector2(455.0, -8.5)],
			["fish_baskets", Vector2(456.5, -8.2)],
			["sealed_jars", Vector2(458.9, -8.4)],
			["barrel", Vector2(459.0, -7.2)],
			["bales", Vector2(458.9, -5.6)],
			["grain_sacks", Vector2(452.3, -5.2)]
		],
		"panels": false,
		"wall_decor": [
			["dried_fish_l", "x0", -9.0],
			["window_l", "x0", -7.2],
			["window_r", "y0", 454.35],
			["salt_tools_r", "y0", 456.6],
			["net_hooks_l", "x0", -5.7],
			# Paredes da sala girada.
			["tally_r", "x1", -8.6],
			["window_l", "x1", -6.6],
			["window_r", "y1", 457.6]
		],
		"floor_marks": [
			["salt", Vector2(452.8, -8.6), .8],
			["salt", Vector2(454.4, -9.1), .7],
			["salt", Vector2(456.8, -6.8), .5],
			["wet", Vector2(454.3, -8.9), .8],
			["wet", Vector2(457.9, -9.5), .6],
			["sand", Vector2(455.0, -5.2), .7]
		],
		"lights": [["window", "x0", -7.2], ["window", "y0", 454.35], ["window", "x1", -6.6], ["window", "y1", 457.6]],
		"fixtures": [
			["talker", "fala_nebet", Vector2(455.0, -7.75)],
			["house_chest", "bau_salgadeira", Vector2(457.2, -5.3)]
		],
		"keeper": "Nebet",
		"keeper_kind": "nebet",
		"keeper_title": "Nebet, a salgadeira",
		"talk": [
			"Peixe sem sal apodrece em três dias. Memória sem sal também. Aqui a gente salga as duas coisas.",
			"O sal vem pela estrada, nos camelos; o peixe vem do porto. Eu fico no meio, contando, salgando e esquecendo a conta.",
			"Pode levar o que estiver no baú do canto. Os caravaneiros pagam em óbolos e esquecem de buscar o troco."
		]
	},
	"armazem_cobre": {
		"name": "Armazém do Cobre",
		# O que os navios do cobre descarregam no cais: lingotes, minério, caldeirões, e
		# as âncoras de pedra que ninguém leva de volta.
		"district": "copper_dock",
		# O armazém do Cais do Cobre, em (48, 32.3).
		"door": Vector2(47.6, 33.1),
		"outside": Vector2(47.2, 33.8),
		"origin": Vector2i(496, -10),
		"size": Vector2i(8, 6),
		"theme": "stone",
		"color": Color("5d5a52"),
		"wall": Color("6b675b"),
		"exit": Vector2(499, -5),
		"spawn": Vector2(499, -5.75),
		"rugs": [[Vector2(499.6, -7.2), Vector2(2.2, 1.3), Color("2c4f4b")]],
		"furniture": [
			["oars_rack", Vector2(497.0, -10.2)],
			["amphora_rack", Vector2(499.6, -10.2)],
			["ingots", Vector2(496.1, -8.6)],
			["ore_basket", Vector2(496.1, -7.4)],
			["anchor_stones", Vector2(496.25, -6.0)],
			["wenamun", Vector2(499.6, -8.4)],
			["table", Vector2(499.6, -7.65)],
			["crate_stack", Vector2(503.0, -9.0)],
			["copper_vessels", Vector2(501.8, -8.0)],
			["rope_coils", Vector2(503.0, -7.4)],
			["barrel", Vector2(503.1, -5.4)],
			["brazier", Vector2(497.9, -8.9)]
		],
		"panels": false,
		"frieze": "kheker",
		"wall_decor": [
			["net_hooks_l", "x0", -8.8],
			["window_l", "x0", -6.8],
			["ship_relief_r", "y0", 501.45],
			["window_r", "y0", 503.1],
			# As etiquetas da carga, ao lado da janela.
			["seal_tags_l", "x0", -5.5],
			# Paredes que não aparecem no jogo: as contas do cais.
			["window_l", "x1", -9.3],
			["tally_r", "y1", 497.0],
			["window_r", "y1", 501.6]
		],
		"floor_marks": [
			["scraps", Vector2(496.6, -8.0), .5],
			["ore", Vector2(496.5, -7.0), .6],
			["wet", Vector2(499.0, -5.4), .7],
			["sand", Vector2(499.0, -5.2), .5],
			["cracks", Vector2(501.6, -6.3), .7]
		],
		"lights": [["window", "x0", -6.8], ["window", "y0", 503.1], ["window", "x1", -9.3], ["window", "y1", 501.6], ["glow", Vector2(497.9, -8.9), 1.4]],
		"fixtures": [
			["talker", "fala_wenamun", Vector2(499.6, -6.95)],
			["house_note", "nota_cobre", Vector2(501.45, -9.6)]
		],
		"keeper": "Wenamun",
		"keeper_kind": "wenamun",
		"keeper_title": "Wenamun, mestre do cais",
		"talk": [
			"O cobre chega do sul em lingotes de pele de boi. Ninguém do navio lembra o porto de onde veio, só o peso de cada um.",
			"Essas âncoras são de pedra furada. Quando o navio parte, sempre fica uma no fundo do cais. Já perdi a conta de quantas ficaram lá.",
			"Uma vez fui buscar cedro, longe, numa terra de montanhas. Voltei sem o cedro e sem saber por quê. Desde então fico no cais."
		]
	}
}

const CHEST_REWARDS := {"bau_guarda": 30, "bau_deposito": 25, "bau_salgadeira": 20}
## [título, texto, legenda da interação (opcional; o padrão é "Ler o bilhete")].
const NOTES := {
	"nota_guarda": ["O turno esquecido", "Rondei a guarita três vezes antes de lembrar por quê. Deixo escrito para não perder de novo: o soldo da guarda está no baú do canto.\n\nSe eu não voltar para buscar, é porque já não sei que ele é meu.\n\n— Bilhete fictício preso à parede"],
	"nota_deposito": ["A lista das cargas", "Doze jarros de óleo, selo do falcão. Quatro fardos de linho, selo raspado. Seis ânforas de vinho, uma sem selo. Cobre do sul, em lingotes.\n\nNinguém veio buscar. Copio a lista de novo a cada lua, para que ao menos ela se lembre.\n\n— Lista fictícia pregada na tábua", "Ler a lista das cargas"],
	"nota_pesagem": ["A tabela dos pesos", "Dez kite fazem um deben. Um saco de cevada vale dois deben de cobre; uma ânfora de óleo, cinco.\n\nOs números continuam gravados na pedra. O que ninguém lembra é por que as coisas valiam isso.\n\n— Estela fictícia da Casa de Pesagem", "Ler a tabela dos pesos"],
	"nota_sacristia": ["O hino da Primeira Palavra", "Ptah pensou com o coração e disse com a língua, e as coisas foram. Cada nome dito fez uma coisa existir.\n\nQuem esquece o nome de uma coisa a desfaz um pouco. Por isso escrevemos, e por isso lemos em voz alta.\n\n— Hino fictício gravado junto ao relevo", "Ler o hino na parede"],
	"nota_cobre": ["O registro do navio", "Quarenta lingotes de cobre, dois cestos de malaquita, seis caldeirões. Duas âncoras deixadas no cais.\n\nO nome do navio foi raspado da tábua e escrito de novo três vezes, cada vez com outra letra.\n\n— Registro fictício escrito sob o relevo do navio", "Ler o registro do navio"]
}

## Móvel que é o morador da casa: o lojista, Tarek ou quem só conversa.
static func keeper_kind(house: Dictionary) -> String:
	return str(house.get("keeper_kind", house.get("shop", "tarek")))

static func is_interior_point(point: Vector2) -> bool:
	return point.x >= INTERIOR_MIN_X

static func tiles_of(house: Dictionary) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var origin: Vector2i = house["origin"]
	var size: Vector2i = house["size"]
	for x in range(origin.x, origin.x + size.x):
		for y in range(origin.y, origin.y + size.y):
			tiles.append(Vector2i(x, y))
	return tiles
