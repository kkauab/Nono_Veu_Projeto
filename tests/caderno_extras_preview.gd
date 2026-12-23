extends SceneTree
## Captura de QA (22/12/2026): virada de folha do caderno v2 em cinco instantes, o aviso
## "Mapa atualizado", o mapa à mão (página e inteiro) e as Anotações do Senu; com --abas, todas as
## páginas do caderno em 1080p e as Anotações em 720p. Salva em qa/caderno_legivel/.
## Precisa de janela: godot --path . -s tests/caderno_extras_preview.gd -- --qa [--abas]
const Main = preload("res://scenes/boot/main.tscn")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Skills = preload("res://scripts/progression/skill_catalog.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const OUT := "res://qa/caderno_legivel/"
var world
var failures := 0

func _init() -> void: _run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.size = Vector2i(1920, 1080)
	world = Main.instantiate()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	world.hud._process(.01)
	await process_frame
	if "--abas" in OS.get_cmdline_user_args():
		await _tabs()
		return
	# Aviso: o estado inicial não gera aviso; uma sala nova, um atalho e o mapa de rotas geram.
	var notice: Control = world.hud.get_node("MapNotice")
	notice._process(.01)
	_check(notice.notices.is_empty(), "sem aviso ao abrir a jornada")
	for id in ["market", "secret"]:
		if id not in world.store.data["visited"]: world.store.data["visited"].append(id)
	world.store.data["flags"]["aqueduct"] = true
	notice._process(.01)
	_check(notice.notices.size() >= 2, "sala nova e caminho novo geram aviso (%d)" % notice.notices.size())
	for n in notice.notices: n["time"] = 1.0
	await _capture("caderno_extras_aviso_mapa")
	# Virada de folha: Senu → Missões (para a frente) e Mapa → Senu (para trás).
	for pair in [["pause", "journal", "frente"], ["map", "pause", "tras"]]:
		world.hud.page_turn_enabled = false
		world.hud.show_overlay(pair[0])
		await process_frame
		await RenderingServer.frame_post_draw
		world.hud.page_turn_enabled = true
		world.hud.show_overlay(pair[1])
		await process_frame
		var turn: Node = world.hud.get_node_or_null("NotebookPageTurn")
		_check(turn != null, "virada criada (%s)" % pair[2])
		if turn == null: continue
		turn.set_process(false)
		for step in [.12, .3, .45, .62, .85]:
			turn._time = step * turn.DURATION
			turn.queue_redraw()
			await _capture("caderno_extras_virada_%s_%02d" % [pair[2], int(step * 100)])
		turn.queue_free()
	# Mapa à mão (página e mapa inteiro) e Anotações do Senu, com quase tudo visitado.
	world.hud.page_turn_enabled = false
	for room in ["hub", "p1", "market", "p2", "bridge", "p3", "garden", "p4", "pilgrim", "bellcourt", "archive", "scriptorium", "caravan", "kilns", "lower_dock", "copper_dock", "cistern", "isle"]:
		if room not in world.store.data["visited"]: world.store.data["visited"].append(room)
	for flag in ["opening_seen", "shortcut", "seal_bells"]: world.store.data["flags"][flag] = true
	world.hud.show_overlay("map")
	await _capture("caderno_extras_mapa_pagina")
	var sketch_view: Control = world.hud.find_child("NotebookSketch", true, false)
	_check(sketch_view != null and world.hud.find_child("NotebookMapPage", true, false).sketch.labels.size() >= 3, "o esboço da página desenha nomes de lugares")
	world.hud.show_overlay("chart")
	await create_timer(.6).timeout
	await _capture("caderno_extras_mapa_inteiro")
	var chart: Node = world.hud.get_node_or_null("PortChart")
	_check(chart != null and chart.sketch.labels.size() >= 8, "o mapa inteiro desenha os lugares visitados")
	if chart != null:
		chart.zoom_at(1.25, chart.VIEW.size * .5)
		chart.zoom_at(1.25, chart.VIEW.size * .5)
		chart.center_on_senu()
		await _capture("caderno_extras_mapa_inteiro_perto")
	world.hud.show_overlay("notes")
	await _capture("caderno_extras_anotacoes")
	var notes: Node = world.hud.find_child("NotebookNotesPage", true, false)
	_check(notes != null and notes.entries.size() >= 4, "as anotações liberadas aparecem (%d)" % (notes.entries.size() if notes != null else 0))
	if notes != null:
		notes.select_note("djedi")
		await _capture("caderno_extras_anotacoes_djedi")
	world.hud.show_overlay("")
	print("CADERNO EXTRAS failures=%d" % failures)
	quit(failures)

## Todas as abas com a jornada adiantada, que é quando as páginas ficam mais cheias.
func _tabs() -> void:
	world.hud.page_turn_enabled = false
	var data: Dictionary = world.store.data
	data["fragments"] = 5
	data["coins"] = 126
	data["weapons"].append("l01_adagas_reverso")
	world.player.weapon_unlocked[1] = true
	for id in Shop.ITEMS: Shop.grant(data, id)
	world._apply_upgrades(true)
	for room in Layout.ROOMS:
		if room["id"] not in ["secret", "echo_descent", "echo_gallery", "isle"] and room["id"] not in data["visited"]: data["visited"].append(room["id"])
	for id in ["merit", "nakht", "adiam", "tarek"]: data["collected"].append("quest_started_" + id)
	data["collected"].append("fisher_met")
	for flag in ["opening_seen", "shortcut", "seal_bells"]: data["flags"][flag] = true
	for page in ["pause", "journal", "map", "notes", "inventory", "settings", "controls", "exit"]:
		world.hud.set("_book_note_selected", "djedi")
		for id in ["sonho", "djedi", "cinzas", "vozes", "retorno", "lembrancas"]: data["flags"]["nota_" + id] = id != "vozes"
		if page == "notes": data["flags"]["nota_vozes"] = true
		world.hud.show_overlay(page)
		await _capture("aba_" + page)
	world.hud.set("_selected_quest", "merit")
	world.hud.show_overlay("journal")
	await _capture("aba_journal_merit")
	# A ficha mais cheia: estágio III, glifo, árvore inteira e o Ren.
	data["skills"] = Skills.ORDER.duplicate()
	data["souls"] = ["ren"]
	data["inscriptions"] = {"e01_khopesh_discipulo": "thoth"}
	data["weapon_stage"] = {"e01_khopesh_discipulo": 2}
	world._apply_upgrades(true)
	world.hud.show_overlay("pause")
	await _capture("aba_pause_cheia")
	# O mesmo em 1280 × 720.
	root.size = Vector2i(1280, 720)
	await process_frame
	world.hud._geometry()
	world.hud.show_overlay("notes")
	world.hud.find_child("NotebookNotesPage", true, false).select_note("djedi")
	await _capture("aba_notes_720")
	world.hud.show_overlay("")
	quit(failures)

func _check(ok: bool, label: String) -> void:
	if not ok: failures += 1
	print(("OK " if ok else "FALHA ") + label)

func _capture(id: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + id + ".png")
	print("CAPTURE ", id)
