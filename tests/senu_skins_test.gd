extends SceneTree
## Vestes do Senu (senu_skins.gd): liberar, vestir, gravar, página do caderno, aviso e arte completa.
## godot --headless --path . -s tests/senu_skins_test.gd -- --qa
const Main = preload("res://scenes/boot/main.tscn")
const Skins = preload("res://scripts/progression/senu_skins.gd")
const View = preload("res://scripts/actors/senu_3d2d_view.gd")
const Remo = preload("res://scripts/world/senu_remo_view.gd")
const Store = preload("res://scripts/save/save_store.gd")
var passed := 0
var failures := 0


func _init() -> void: _run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else:
		failures += 1
		print("FALHA ", what)


func _run() -> void:
	_rules()
	_art()
	await _in_game()
	print("SENU_SKINS passed=%d failures=%d" % [passed, failures])
	quit(1 if failures > 0 else 0)


func _rules() -> void:
	var data := Store.fresh_data()
	_check(Skins.available(data) == ["base"], "jornada nova só tem a roupa de sempre")
	_check(not Skins.wear("chacal", data) and not data.has("skin"), "veste bloqueada não se veste")
	_check(not Skins.wear("nada", data), "veste que não existe não se veste")
	for pair in [["irmas_do_eco", "eco"], ["vida_arquivista", "escriba"], ["porteiro", "porteiro"]]:
		data["defeated"].append(pair[0])
		_check(Skins.unlocked(pair[1], data), pair[1] + " libera com o chefe vencido")
	data["visited"].append_array(["isle", "ibis"])
	_check(not Skins.unlocked("mare", data) and Skins.how("mare", data) == "Falta visitar: Recife do Navio", "maré pede as três ilhas")
	data["visited"].append("wreck")
	_check(Skins.unlocked("mare", data), "maré libera com as três ilhas")
	Skins.night_defeated("vulto", data)
	_check(not Skins.unlocked("chacal", data) and "Chacal" in Skins.how("chacal", data), "chacal pede os dois tipos da noite")
	Skins.night_defeated("guard", data)
	Skins.night_defeated("chacal", data)
	_check(Skins.unlocked("chacal", data) and Skins.available(data).size() == 6, "as seis liberadas")
	_check(Skins.wear("chacal", data) and Skins.worn(data) == "chacal" and View.skin == "chacal", "vestir troca a veste e o desenho")
	# Save: vai e volta; antigo sem o campo abre; valor estranho vale como a roupa de sempre.
	var path := "user://qa/skins_%d.json" % Time.get_ticks_usec()
	var store := Store.new(path)
	store.data = data
	_check(store.save_progress(), "grava")
	var again := Store.new(path)
	_check(again.load_progress() and Skins.worn(again.data) == "chacal", "a veste volta com a jornada")
	again.data.erase("skin")
	again.save_progress()
	_check(Store.new(path).load_progress() and Skins.worn(again.data) == "base", "save antigo, sem veste, abre")
	again.data["skin"] = "de_uma_versao_futura"
	again.save_progress()
	_check(Store.new(path).load_progress() and Skins.worn(again.data) == "base", "veste desconhecida vale como a de sempre")
	again.data["skin"] = "eco"
	again.data["defeated"] = []
	_check(Skins.worn(again.data) == "base", "veste ainda não liberada vale como a de sempre")
	for file in [path, path + ".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


## Cada veste tem todos os atlas, com os mesmos clipes, tempos e eventos da roupa de sempre.
func _art() -> void:
	var names := []
	for group in View.SETS: names.append_array(View.SETS[group])
	for skin in Skins.SKINS:
		var id: String = skin["id"]
		_check(Skins.face(id) != null, "rosto de " + id)
		if id == Skins.BASE: continue
		for name in names:
			var base = View.sheet(name, "")
			var sheet = View.sheet(name, id)
			if sheet == base:
				_check(false, "%s sem o atlas %s" % [id, name])
				continue
			_check(sheet.clips.keys() == base.clips.keys(), "%s/%s: mesmos clipes" % [id, name])
			for clip in base.clips:
				var a: Dictionary = base.clips[clip]
				var b: Dictionary = sheet.clips[clip]
				var same: bool = a["ticks"] == b["ticks"] and a["eventos"] == b["eventos"] and a.get("passada") == b.get("passada")
				var inside := true
				for d in range(8):
					for row in b["direcoes"][str(d)]:
						inside = inside and Rect2(Vector2.ZERO, sheet.atlas.get_size()).encloses(Rect2(row[0], row[1], row[2], row[3]))
				_check(same and inside, "%s/%s/%s: tempos e recortes" % [id, name, clip])
		View.skin = id
		View.forget()
		Remo.wear(id)
		var rowing := Remo.data()
		_check(Remo._path != Remo.PATH and rowing["clipes"].keys() == ["parado", "remar", "virar_estibordo", "virar_bombordo"], id + " rema")
	Skins.apply({})
	_check(View.skin == "" and Remo._path == Remo.PATH, "volta à roupa de sempre")


func _in_game() -> void:
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var rewards: Node = world.get_node("SkinRewards")
	_check(rewards.known == ["base"], "jornada nova começa só com a roupa de sempre")
	world.store.data["defeated"].append("porteiro")
	rewards._look = 0.0
	rewards._process(.1)
	_check("porteiro" in rewards.known and rewards._queue == ["porteiro"], "a vitória entra na fila do aviso")
	rewards._look = 0.0
	rewards._process(10.0)
	var notice = world.hud._corner_notice
	_check("Bronze do Porteiro" in notice._source and notice._parts["icon"] == "vestes/porteiro", "o aviso diz o nome e mostra o rosto")
	rewards.restart()
	_check(rewards._queue.is_empty() and "porteiro" in rewards.known, "recarregar não avisa de novo")
	# Página do caderno.
	world.hud.show_overlay("skins")
	await process_frame
	await process_frame
	var page = world.hud.find_child("NotebookSkinsPage", true, false)
	_check(page != null and world.hud.find_child("NotebookTab_skins", true, false) != null, "o caderno tem a página Vestes")
	_check(page.selected == "base" and page.get_node("SkinWear").disabled, "abre na veste em uso")
	page.get_node("Skin_chacal").pressed.emit()
	_check(page.selected == "chacal" and page.get_node("SkinWear").disabled, "a bloqueada se vê, mas não se veste")
	page.wear()
	_check(Skins.worn(world.store.data) == "base", "nem por fora do botão")
	page.get_node("Skin_porteiro").pressed.emit()
	_check(not page.get_node("SkinWear").disabled, "a liberada se veste")
	var stats := [world.player.max_health, world.player.equipped_weapon().id, world.player.dodge_duration]
	page.get_node("SkinWear").pressed.emit()
	_check(Skins.worn(world.store.data) == "porteiro" and View.skin == "porteiro", "Vestir troca a veste")
	_check(stats == [world.player.max_health, world.player.equipped_weapon().id, world.player.dodge_duration], "a veste não muda Senu")
	page.get_node("SkinTurnLeft").pressed.emit()
	page.get_node("SkinClip_golpe_2").pressed.emit()
	_check(page.direction == 2 and page.clip == "golpe_2", "gira e golpeia")
	for weapon in range(world.player.weapons.size()):
		world.player.weapon_unlocked[weapon] = true
		world.player.equip_weapon(weapon)
		for row in page.CLIPS:
			_check(View.find(page._group(), row[0]) != "", "%s com a arma %d" % [row[0], weapon])
	await process_frame
	var size: Vector2 = page.get_node("SkinWear").get_meta("design_rect").position
	for skin in Skins.SKINS:
		page.select_skin(skin["id"])
		await process_frame
		if page.has_meta("text_bottom"): _check(float(page.get_meta("text_bottom")) <= size.y, "texto de %s cabe na página" % skin["id"])
	world.hud.show_overlay("")
	_check(world.has_unsaved_progress(), "a troca fica para a próxima torre, como o resto")
	world.queue_free()
	await process_frame
	View.wear("base")
