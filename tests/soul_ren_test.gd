extends SceneTree
## Fase 5, entrega 3: o Ren (alma do Nome) e a Galeria dos Nomes Apagados no mundo real.
## Obter o Ren, abrir a parede velada com G, o escudo dos Apagados, o nicho do Nous secreto,
## a árvore desvelada e o campo `souls` do save. Precisa do mundo: -- --qa (arquivo em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const Gallery = preload("res://scripts/world/names_gallery.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const Catalog = preload("res://scripts/progression/skill_catalog.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")

var checks := 0
var failures: Array[String] = []
var world: Node2D

func _init() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func _run() -> void:
	create_timer(180.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE soul_ren test needs the real world; append -- --qa")
		quit(1)
		return
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	var session_dir := "user://qa/soul_ren_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	world.store.path = session_dir + "/world.json"
	var pieces := {}
	for item in get_nodes_in_group("interactables"):
		if item is Gallery.GalleryFixture: pieces[item.piece] = item
	_check(pieces.size() == 5, "Cartucho, parede, pedra, nicho e escada existem (%s)" % [pieces.keys()])
	var erased := get_nodes_in_group("erased_enemies")
	_check(erased.size() == 3, "Três Apagados na Galeria")
	_check(InputMap.has_action(Gallery.ACTION), "A ação do Ren (G) existe")
	# Antes do Ren.
	var data: Dictionary = world.store.data
	_check(not data.has("souls") and Catalog.veiled(data, "boca_de_apep"), "Jornada nova: sem almas, folhas de Apep veladas")
	world.player.position = pieces["descent"].position + Vector2(0, 30)
	_check(not Gallery.speak(world), "Sem o Ren, G não faz nada")
	world.activate(pieces["descent"])
	world.hud.show_overlay("")
	_check(not pieces["descent"].opened and not Gallery.inside(world), "A parede velada não abre sem o nome")
	# O cartucho devolve o Ren.
	world.player.position = pieces["cartouche"].position + Vector2(8, 22)
	_check(world.activate(pieces["cartouche"]) and Souls.has(data, "ren"), "O cartucho apagado devolve o Ren")
	world.hud.show_overlay("")
	_check(data["souls"] == ["ren"] and "ren_cartucho" in data["collected"], "Save: souls = [ren] e o cartucho lembrado")
	_check(not Catalog.veiled(data, "boca_de_apep"), "Com o Ren, as folhas de Apep aparecem na árvore")
	world.activate(pieces["cartouche"])
	world.hud.show_overlay("")
	_check(data["souls"].size() == 1, "Reler o cartucho não duplica a alma")
	var body: Dictionary = Sheet.body(world.player, data)
	_check(body["rows"].any(func(row): return row[0] == "Alma" and row[1] == "Ren · o Nome"), "A ficha do Senu mostra a alma pelo nome")
	# G diante da parede.
	world.player.position = pieces["descent"].position + Vector2(0, 30)
	_check(Gallery.speak(world) and pieces["descent"].opened and Gallery.ID_WALL in data["collected"], "G abre a parede dos nomes raspados")
	_check(world.activate(pieces["descent"]), "A parede aberta desce à Galeria")
	await create_timer(.7).timeout
	_check(Gallery.inside(world) and world.current_room == "archive", "Senu está na Galeria; o setor segue o Arquivo")
	await physics_frame
	await physics_frame
	_check(world.current_room == "archive", "Na Galeria o setor não vira o Cais")
	# Apagados: imunes até ouvirem o nome.
	var first: Node = erased[0]
	for enemy in erased: enemy.set_physics_process(false)
	var health: int = first.health
	first.receive_hit(30, world.player.position, false)
	_check(first.health == health and first.shielded, "Apagado com escudo não sofre dano")
	world.player.position = first.position + Vector2(0, 40)
	world.player.controls_enabled = true
	_check(Gallery.speak(world) and not first.shielded, "O Ren quebra o escudo de quem está perto")
	first.receive_hit(30, world.player.position, false)
	_check(first.health == health - 30, "Sem escudo, o Apagado se fere")
	first.reset_enemy()
	_check(first.shielded, "Renovar os inimigos devolve o escudo")
	# Nicho do Nous secreto.
	var fragments: int = int(data["fragments"])
	world.player.position = pieces["niche"].position + Vector2(10, 24)
	world.activate(pieces["niche"])
	world.hud.show_overlay("")
	_check(int(data["fragments"]) == fragments and not pieces["niche"].opened, "O nicho selado não dá o Nous sem o nome")
	Gallery.speak(world)
	_check(pieces["niche"].opened, "G abre o nicho")
	_check(world.activate(pieces["niche"]) and int(data["fragments"]) == fragments + 1 and not pieces["niche"].active, "O Nous secreto do Porto: +1, uma vez")
	_check(not world.activate(pieces["niche"]) and int(data["fragments"]) == fragments + 1, "O Nous não se pega duas vezes")
	# Pedra de Apep.
	var xp: int = int(data.get("xp", 0))
	world.player.position = pieces["stone"].position + Vector2(0, 24)
	world.activate(pieces["stone"])
	world.hud.show_overlay("")
	_check(Gallery.ID_STONE in data["collected"] and int(data.get("xp", 0)) > xp, "A pedra do nome de Apep conta a história e dá experiência uma vez")
	# Volta ao Arquivo.
	world.player.position = pieces["exit"].position + Vector2(0, -16)
	_check(world.activate(pieces["exit"]), "A escada sobe ao Arquivo")
	await create_timer(.7).timeout
	_check(not Gallery.inside(world) and world.current_room == "archive", "De volta ao Arquivo dos Nomes Velados")
	# Save: souls grava e volta; valores ruins são recusados.
	_check(world.store.save_progress(), "O save grava com souls")
	var loaded := SaveStore.new(world.store.path)
	_check(loaded.load_progress() and loaded.data.get("souls") == ["ren"], "souls volta do disco")
	var bad := SaveStore.fresh_data()
	for value in [["ren", "ren"], ["ka"], "ren", [7]]:
		bad["souls"] = value
		_check(not loaded._valid(bad), "souls inválido é recusado: %s" % [value])
	bad.erase("souls")
	_check(loaded._valid(bad), "Save sem souls continua válido")
	_finish("")

func _finish(reason: String) -> void:
	if reason != "": failures.append(reason)
	print("SOUL REN checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
