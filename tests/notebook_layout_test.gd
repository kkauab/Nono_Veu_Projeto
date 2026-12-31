extends SceneTree
## Exercise real book text at both supported preview sizes, including the
## longest skill titles and every discovered inventory item. No journey saves.
const Main = preload("res://scenes/boot/main.tscn")
const Inventory = preload("res://scripts/ui/inventory_book_page.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Skills = preload("res://scripts/progression/skill_catalog.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Notes = preload("res://scripts/ui/senu_notes.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
var checks := 0
var failures: Array[String] = []

func _init() -> void: _run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var world = Main.instantiate()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	world.store.data["fragments"] = 50
	world.store.data["weapons"] = ["e01_khopesh_discipulo", "l01_adagas_reverso"]
	for room in Layout.ROOMS: world.store.data["visited"].append(room["id"])
	# Todas as anotações do Senu liberadas, para medir cada página.
	for flag in ["opening_seen", "shortcut", "seal_bells", "boss", "complete", "vida_estela_1", "vida_estela_2", "vida_estela_3", "vida_estela_4", "vida_estela_5", "vida_khaemu"]: world.store.data["flags"][flag] = true
	for id in Shop.ITEMS: Shop.grant(world.store.data, id)
	world.store.data["collected"].append_array(["quest_mirra", "quest_tenaz", "quest_escala", "fisher_knot", "isle_net", "vida_registro", "vida_nicho_diario"])
	world.store.data["defeated"].append("vida_arquivista")
	# "--largura=1920" roda só um tamanho, para dividir a suíte em processos paralelos.
	var only := 0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--largura="): only = int(argument.get_slice("=", 1))
	for dimensions in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		if only > 0 and dimensions.x != only: continue
		root.size = dimensions
		await process_frame
		world.hud._geometry()
		for page in ["pause", "settings", "controls", "exit", "journal", "map", "notes", "inventory"]:
			world.hud.show_overlay(page)
			await process_frame
			await process_frame
			var book: Control = world.hud.get_node("PauseNotebook")
			if page == "journal":
				var journal: Control = book.get_node("QuestJournalBook")
				await process_frame
				for entry in journal.entries:
					journal.select_quest(entry["id"])
					await process_frame
					await _check_ink(book, str(dimensions.x) + " journal " + str(entry["id"]))
					var row: Button = journal.rows[entry["id"]]
					var viewport: Rect2 = journal.list_scroll.get_global_rect()
					var bounds := row.get_global_rect()
					_check(bounds.position.y >= viewport.position.y - 1 and bounds.end.y <= viewport.end.y + 1, "Selected quest row must remain fully visible: " + str(entry["id"]))
			elif page == "notes":
				var notes: Control = book.get_node("NotebookNotesPage")
				_check(notes.entries.size() == Notes.ENTRIES.size(), "All of Senu's notes unlock with their story flags")
				for entry in notes.entries:
					notes.select_note(entry["id"])
					await process_frame
					await _check_ink(book, str(dimensions.x) + " notes " + str(entry["id"]))
					# Em 1440p a letra sobe para 48 px reais e a entrada longa rola dentro da página.
					if dimensions.x <= 1920: _check(notes.entry_bottom() <= 860.0, str(dimensions.x) + " note fits its page: " + str(entry["id"]))
			elif page == "inventory":
				for entry in book.get_meta("inventory_entries"):
					Inventory.select_item(book, entry["id"])
					await process_frame
					_check_text(book, str(dimensions.x) + " inventory " + str(entry["id"]))
					await _check_ink(book, str(dimensions.x) + " inventory " + str(entry["id"]))
			elif page == "map":
				var chart: Control = book.get_node("NotebookMapPage")
				for room in chart.rooms:
					chart.select_room(room["id"])
					await process_frame
					_check_text(book, str(dimensions.x) + " map " + str(room["id"]))
					await _check_ink(book, str(dimensions.x) + " map " + str(room["id"]))
			else:
				_check_text(book, str(dimensions.x) + " " + page)
				await _check_ink(book, str(dimensions.x) + " " + page)
				if page == "controls": await _check_soul_key(world, book, str(dimensions.x))
				if page == "pause":
					await _check_character_flow(book, str(dimensions.x))
					# A ficha mais cheia que o jogo permite: estágio II e III, glifo, árvore e o Ren.
					var data: Dictionary = world.store.data
					var kept := data.duplicate(true)
					data["skills"] = Skills.ORDER.duplicate()
					data["souls"] = ["ren"]
					data["xp"] = 99999
					data["inscriptions"] = {"e01_khopesh_discipulo": "thoth"}
					world._apply_upgrades(false)
					for stage in [1, 2]:
						data["weapon_stage"] = {"e01_khopesh_discipulo": stage}
						await _check_ink(book, "%d ficha cheia %d" % [dimensions.x, stage])
						await _check_character_flow(book, "%d ficha cheia %d" % [dimensions.x, stage])
					for key in ["skills", "souls", "xp", "inscriptions", "weapon_stage"]:
						if kept.has(key): data[key] = kept[key]
						else: data.erase(key)
					world._apply_upgrades(false)
	world.hud.show_overlay("")
	world.queue_free()
	await process_frame
	print("NOTEBOOK LAYOUT checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _check_text(book: Control, caption: String) -> void:
	var factor: float = book._ui_scale
	for button: Button in book.find_children("*", "Button", true, false):
		if button.text.is_empty() or button.name == "NotebookClose" or str(button.name).begins_with("Room_"): continue
		var bounds := button.get_global_rect()
		bounds.position = (bounds.position - book.global_position) / factor
		bounds.size /= factor
		var left := bounds.position.x < 480
		_check(bounds.position.x >= (155 if left else 520) - 1 and bounds.end.x <= (450 if left else 845) + 1, caption + ": button crosses the page margin: " + button.text)
	for label: Label in book.find_children("*", "Label", true, false):
		if not label.has_meta("notebook_text_box"): continue
		var box: Rect2 = label.get_meta("notebook_text_box")
		_check(label.size.y <= box.size.y * factor + 1, caption + ": text exceeds allocated height: " + label.text)
		var bounds := label.get_global_rect()
		bounds.position = (bounds.position - book.global_position) / factor
		bounds.size /= factor
		var on_left := bounds.position.x < 480
		_check(bounds.position.x >= (155 if on_left else 520) - 1 and bounds.end.x <= (450 if on_left else 845) + 1, caption + ": text crosses the page margin: " + label.text)
		var face := label.get_theme_font("font")
		var point_size := label.get_theme_font_size("font_size")
		for word in label.text.split(" "):
			_check(face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x <= label.size.x + 1, caption + ": word cannot fit without breaking: " + word)

## Letra maior (22/12/2026): cada texto desenhado fica dentro da sua página e não cobre outro. O que
## está fora da vista de uma coluna que rola não conta; os nomes dentro do mapa têm teste próprio.
func _check_ink(book: Control, caption: String) -> void:
	Ink.trace = []
	book.queue_redraw()
	for node in book.find_children("*", "Control", true, false): node.queue_redraw()
	await process_frame
	await process_frame
	var seen: Array = []
	var unit: float = .5 * book._ui_scale
	for item: Dictionary in Ink.trace:
		var canvas: Control = item["canvas"]
		if not is_instance_valid(canvas) or canvas.name == "NotebookSketch": continue
		var rect: Rect2 = item["rect"]
		rect.position += (canvas.global_position - book.global_position) / unit
		var scroll := canvas.get_parent() as ScrollContainer
		if scroll != null:
			var view: Rect2 = scroll.get_meta("design_rect")
			if rect.position.y < view.position.y - 1 or rect.end.y > view.end.y + 1: continue
		# Fólio e lacre "Esc" ficam no pé do livro.
		if rect.position.y >= 870: continue
		var left := rect.position.x < 940
		_check(rect.position.x >= (312 if left else 1012) and rect.end.x <= (892 if left else 1592) and rect.position.y >= 76 and rect.end.y <= 868, caption + ": texto fora da página: %s %s" % [item["text"], rect])
		for other in seen:
			if other[0].begins_with(item["text"]) or str(item["text"]).begins_with(other[0]): continue
			if other[1].intersects(rect.grow(-1)): _check(false, caption + ": textos sobrepostos: %s / %s" % [other[0], item["text"]])
		seen.append([str(item["text"]), rect])
	Ink.trace = null
	_check(seen.size() > 0, caption + ": a página desenhou texto")

## A tecla do Ren (25/12/2026) entra nos controles só depois de recuperado, e a página ainda cabe.
func _check_soul_key(world: Node, book: Control, caption: String) -> void:
	var data: Dictionary = world.store.data
	var kept: Variant = data.get("souls")
	var drawn := func() -> bool:
		Ink.trace = []
		book.queue_redraw()
		await process_frame
		await process_frame
		var found: bool = Ink.trace.any(func(item: Dictionary) -> bool: return str(item["text"]) == "Ren · o Nome")
		Ink.trace = null
		return found
	data.erase("souls")
	_check(not await drawn.call(), caption + ": sem o Ren, os controles não entregam o segredo")
	data["souls"] = ["ren"]
	_check(await drawn.call(), caption + ": com o Ren, os controles mostram a tecla dele")
	await _check_ink(book, caption + " controles com o Ren")
	if kept == null: data.erase("souls")
	else: data["souls"] = kept

func _check(value: bool, caption: String) -> void:
	checks += 1
	if not value:
		failures.append(caption)
		push_error(caption)

## Caderno v2 (16/12/2026): a ficha de Senu é desenhada (texto em pixels da janela); confere que as
## duas páginas terminam antes do número de página, mesmo com tudo descoberto.
func _check_character_flow(book: Control, caption: String) -> void:
	await process_frame
	_check(float(book.get_meta("senu_bottom", 0.0)) > 0.0, caption + ": the Senu sheet was drawn")
	_check(float(book.get_meta("senu_bottom", 9999.0)) <= book.FOLIO_Y - 8.0, caption + ": the Senu sheet ends above the folio")
	# Em 1440p (letra de 48 px reais) a página da arma pode rolar.
	if not caption.begins_with("2560"): _check(float(book.get_meta("weapon_bottom", 9999.0)) <= book.FOLIO_Y - 8.0, caption + ": the weapon page ends above the folio (%.0f)" % float(book.get_meta("weapon_bottom", 9999.0)))
