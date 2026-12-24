extends SceneTree
## Bairros 3D no jogo real (bairros_3d.gd ligado): print do Mercado e dos Fornos como o jogador vê, 2x,
## com o Senu em pé, e lista das trocas. Uso: godot --path . --script res://tools/objetos_3d/bairros_jogo.gd -- --qa
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const ZOOM := 2
const SHOTS := [["market", Vector2(22.6, -3.2), Vector2i(1000, 600), Vector2(22.6, 0.6), "bairro_mercado_jogo", "Mercado das Cinzas — no jogo"],
	["kilns", Vector2(64.6, 2.2), Vector2i(1240, 760), Vector2(63.2, 1.6), "bairro_fornos_jogo", "Fornos do Bronze Esquecido — no jogo"],
	["garden", Vector2(17.4, 24.6), Vector2i(820, 560), Vector2(16.2, 25.6), "bairro_jardim_jogo", "Jardim Inundado — no jogo"],
	["fil_forn_leste", Vector2(74.6, 4.6), Vector2i(720, 520), Vector2(73.4, 5.2), "fileira_fornos_leste", "Casas de fileira — Fornos, leste"],
	["fil_forn_norte", Vector2(63.0, -6.0), Vector2i(1100, 520), Vector2(63.6, -4.4), "fileira_fornos_norte", "Casas de fileira — Fornos, norte"],
	["fil_merc", Vector2(22.0, -6.2), Vector2i(1300, 560), Vector2(21.0, -4.0), "fileira_mercado", "Casas de fileira — Mercado"],
	["fil_geral", Vector2(34.3, 7.3), Vector2i(4700, 2300), Vector2(38.0, 4.0), "fileiras_tres_bairros", "Mercado, Fornos e Jardim com o entorno", 0.55],
	["mapa_a", Vector2(34.3, 7.3), Vector2i(4700, 2300), Vector2(38.0, 4.0), "fileiras_mapa", "Casas do mapa todo — Mercado, Fornos e Jardim com o entorno", 0.55],
	["mapa_b", Vector2(10.0, -22.0), Vector2i(4700, 2300), Vector2(8.0, -14.0), "fileiras_mapa_norte", "Casas do mapa todo — Escribas, Arquivo, Três Sinos e Peregrinos", 0.55],
	["mapa_c", Vector2(66.0, 26.0), Vector2i(4700, 2300), Vector2(62.0, 20.0), "fileiras_mapa_leste", "Casas do mapa todo — Estrada do Sal, Farol, Reservatório e Observatório", 0.55],
	["porta_merit", Vector2(29.6, 0.2), Vector2i(360, 260), Vector2(29.6, 0.55), "porta_emporio_merit", "Casa com porta — Empório de Merit"],
	["pecas_a", Vector2(34.3, 7.3), Vector2i(4700, 2300), Vector2(38.0, 4.0), "pecas_mapa", "Peças do mapa todo — Mercado, Fornos e Jardim com o entorno", 0.55],
	["pecas_b", Vector2(10.0, -22.0), Vector2i(4700, 2300), Vector2(8.0, -14.0), "pecas_mapa_norte", "Peças do mapa todo — Escribas, Arquivo, Três Sinos e Peregrinos", 0.55],
	["pecas_c", Vector2(66.0, 26.0), Vector2i(4700, 2300), Vector2(62.0, 20.0), "pecas_mapa_leste", "Peças do mapa todo — Estrada do Sal, Farol, Reservatório e Observatório", 0.55],
	["arquivo", Vector2(5.0, -29.0), Vector2i(1500, 1000), Vector2(5.5, -24.0), "bairro_arquivo_jogo", "Arquivo dos Nomes Velados — sarcófagos, estantes, pilares e o templo"],
	["escribas", Vector2(4.5, -14.0), Vector2i(1500, 1000), Vector2(5.5, -8.5), "bairro_escribas_jogo", "Pátio dos Escribas — estantes, mesas, escribas e a sala de cópia"],
	["observatorio", Vector2(81.0, 34.0), Vector2i(1400, 950), Vector2(81.0, 39.5), "bairro_observatorio_jogo", "Observatório das Estrelas Mortas — esferas armilares, mostradores e mesas de cálculo"],
	["cais_esquecidos", Vector2(11.5, 5.0), Vector2i(1200, 800), Vector2(11.5, 9.5), "cais_esquecidos", "Cais dos Esquecidos — bacia fechada: barcos pequenos sem mastro"],
	["ponte_barqueiros", Vector2(35.5, 13.0), Vector2i(1200, 800), Vector2(35.5, 17.5), "ponte_barqueiros", "Ponte dos Barqueiros — balsa de travessia, sem navio"],
	["cais_mar_aberto", Vector2(36.0, 42.0), Vector2i(1500, 1000), Vector2(36.0, 47.0), "cais_mar_aberto", "Embarcadouro Velho e Cais do Cobre — navios grandes só no mar aberto"],
	["sinos", Vector2(25.0, -29.5), Vector2i(1500, 1000), Vector2(25.0, -23.5), "bairro_sinos_jogo", "Praça dos Três Sinos — esfinges, braseiros, estelas e o pórtico dos sinos"],
	["marco_templo", Vector2(6.0, -33.5), Vector2i(1000, 760), Vector2(9.5, -31.0), "marco_templo", "Templo do Arquivo — textura nova, terraços nos pilones"],
	["marco_farol", Vector2(82.0, 22.0), Vector2i(900, 900), Vector2(86.5, 25.5), "marco_farol", "Farol Partido — textura nova e brasa acesa"],
	["marco_obeliscos", Vector2(31.0, -18.0), Vector2i(800, 640), Vector2(33.0, -15.5), "marco_obeliscos", "Obelisco dos Peregrinos — granito e piramídio"],
	["marco_obelisco_sal", Vector2(64.5, 18.0), Vector2i(800, 640), Vector2(66.5, 20.5), "marco_obelisco_sal", "Obelisco da Estrada do Sal"],
	["marco_portal_caravanas", Vector2(42.0, 3.0), Vector2i(800, 640), Vector2(44.5, 5.0), "marco_portal_caravanas", "Portal das Caravanas — capitéis de pedra com friso"],
	["pecas_pier", Vector2(48.0, 36.5), Vector2i(1200, 700), Vector2(46.0, 35.0), "pecas_pier", "Píer do Cais do Cobre — redes, fardos e cordas novos"],
	["estrada_sal", Vector2(65.0, 18.5), Vector2i(1500, 1000), Vector2(66.5, 20.6), "bairro_estrada_sal_jogo", "Estrada das Cargas de Sal — montes de sal, caixas, barris e a banca"],
	["estrada_sal_monte", Vector2(66.5, 16.0), Vector2i(1000, 640), Vector2(67.6, 16.6), "estrada_sal_monte_perto", "Estrada do Sal — o monte marco e a carroça, de perto"],
	["estrada_sal_banca", Vector2(61.0, 15.0), Vector2i(1000, 640), Vector2(62.4, 15.6), "estrada_sal_banca_perto", "Estrada do Sal — a banca e o armazém, de perto"],
	["vozes", Vector2(33.0, 2.5), Vector2i(1500, 1000), Vector2(32.6, 2.4), "bairro_vozes_jogo", "Armazém das Vozes — no jogo"],
	["vozes_perto", Vector2(31.5, 1.0), Vector2i(1000, 640), Vector2(31.8, 2.2), "vozes_armazem_perto", "Armazém das Vozes — o Empório de Merit, de perto"],
	["caravanas", Vector2(48.0, 2.5), Vector2i(1500, 1000), Vector2(48.6, 4.6), "bairro_caravanas_jogo", "Portão das Caravanas — no jogo"],
	["caravanas_perto", Vector2(47.5, -0.5), Vector2i(1000, 640), Vector2(47.0, 0.4), "caravanas_armazem_perto", "Portão das Caravanas — a Tenda de Adiam, de perto"],
	["caravanas_patio", Vector2(54.0, 2.5), Vector2i(1000, 640), Vector2(52.8, 3.4), "caravanas_patio_perto", "Portão das Caravanas — camelos e cocho, de perto"],
	["farol", Vector2(81.0, 18.5), Vector2i(1500, 1000), Vector2(81.6, 17.6), "bairro_farol_jogo", "Terraço do Farol Partido — no jogo"],
	["farol_perto", Vector2(80.0, 13.5), Vector2i(1000, 640), Vector2(80.4, 14.6), "farol_portico_perto", "Terraço do Farol — pórtico, braseiros e lenha, de perto"],
	["catacumbas", Vector2(-20.0, 25.0), Vector2i(1300, 900), Vector2(-17.6, 25.2), "bairro_catacumbas_jogo", "Limiar das Catacumbas — no jogo"],
	["catacumbas_perto", Vector2(-21.0, 22.0), Vector2i(1000, 640), Vector2(-19.6, 23.2), "catacumbas_nichos_perto", "Catacumbas — muros com nichos, djed e canópicos, de perto"],
	["vozes_r2", Vector2(32.0, 1.5), Vector2i(1200, 800), Vector2(31.8, 2.4), "vozes_teto_perto", "Armazém das Vozes — teto do Empório e ânforas novas"],
	["caravanas_r2", Vector2(46.5, 0.5), Vector2i(1200, 800), Vector2(46.8, 2.2), "caravanas_poco_perto", "Portão das Caravanas — poço de arenito e fardos variados"],
	["soterrado", Vector2(-6.5, 38.5), Vector2i(1300, 900), Vector2(-7.6, 39.8), "bairro_soterrado_jogo", "Santuário Soterrado da Maré — no jogo"],
	["soterrado_perto", Vector2(-6.5, 35.0), Vector2i(1000, 640), Vector2(-5.6, 36.4), "soterrado_portico_perto", "Soterrado — pórtico, colunas tombadas e estátua, de perto"],
	["farol_r2", Vector2(79.5, 15.0), Vector2i(1200, 800), Vector2(80.4, 15.4), "farol_retoques_perto", "Farol — braseiro com pedestal, pórtico, armas e lenha"],
	["catacumbas_r2", Vector2(-21.0, 23.0), Vector2i(1200, 800), Vector2(-19.4, 24.2), "catacumbas_retoques_perto", "Catacumbas — nichos com luz, djed e colunas quebradas"],
	["escadaria", Vector2(25.0, -14.0), Vector2i(1600, 1000), Vector2(23.6, -12.6), "bairro_escadaria_jogo", "Escadaria dos Peregrinos — no jogo"],
	["escadaria_perto", Vector2(23.5, -18.0), Vector2i(1000, 640), Vector2(24.4, -16.4), "escadaria_portico_perto", "Escadaria — pórtico dos peregrinos e esteiras, de perto"],
	["porta_sacristia", Vector2(-3.4, -3.4), Vector2i(360, 260), Vector2(-3.4, -3.1), "porta_sacristia", "Casa com porta — Sacristia"]]

var world: Node2D

func _init() -> void:
	_run.call_deferred()

## Nunca regrava um print já enviado: -- --rev=r3 escolhe o sufixo (padrão: rascunho).
var rev := "rascunho"

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rev="): rev = arg.substr(6)
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	print("BAIRROS3D on=", Bairros3D.on(), " trocas=", Bairros3D.applied.size())
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--so="): only = arg.substr(5)
	for shot in SHOTS:
		if only != "" and shot[0] != only: continue
		var view: Vector2i = shot[2]
		var zoom: float = shot[6] if shot.size() > 6 else float(ZOOM)
		world.player.global_position = Layout.iso(shot[3])
		var sub := SubViewport.new()
		sub.size = Vector2i(Vector2(view) * zoom)
		sub.world_2d = world.world_view.world_2d
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		root.add_child(sub)
		var layer := CanvasLayer.new()
		sub.add_child(layer)
		var band := ColorRect.new()
		band.color = Color(0.06, 0.09, 0.1, 0.82)
		band.size = Vector2(view.x * zoom, 34)
		layer.add_child(band)
		var label := Label.new()
		label.position = Vector2(12, 4)
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Color("f2dfb0"))
		label.text = shot[5]
		layer.add_child(label)
		var center := Layout.iso(shot[1])
		for i in 20:
			sub.canvas_transform = Transform2D(0, Vector2(zoom, zoom), 0, Vector2(view) * zoom * .5 - center.round() * zoom)
			await process_frame
		await RenderingServer.frame_post_draw
		sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/%s_%s.png" % [shot[4], rev]))
		print("PRINT ", shot[4], "_", rev)
		sub.queue_free()
	quit()
