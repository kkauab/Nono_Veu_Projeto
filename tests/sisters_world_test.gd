extends SceneTree
## O mundo em volta das Irmãs do Eco (docs/CATACUMBAS.md), sem a luta: o choro que para, as duas
## trilhas, chamas e Selo, barra e título no HUD, balão e voz, e o que a vitória muda no lugar.
## A luta é um boneco posto em sisters_link.gd. Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Life = preload("res://scripts/world/catacombs_life.gd")
const Sisters = preload("res://scripts/world/sisters_link.gd")
const Bubble = preload("res://scripts/ui/npc_speech_bubble.gd")

## No lugar de sisters_encounter.gd.
class Doll extends RefCounted:
	var on := false
	var truth: Node2D
	func active(_game) -> bool: return on
	func boss(_game) -> Node2D: return truth

class Body extends Node2D:
	var health := 900.0
	var max_health := 900.0
	var half := 1
	var who := "tabes"

var checks := 0
var failures: Array[String] = []
var world: Node2D
var life: Node2D
var ground: Node2D
var doll := Doll.new()
var echo: Body

func _init() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func _finish(status: String) -> void:
	for failure in failures: print("FAIL ", failure)
	print("SISTERS_WORLD_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)

func _run() -> void:
	create_timer(120.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE sisters world test needs the real world; append -- --qa")
		quit(1)
		return
	Sisters.encounter = doll
	var session := "user://qa/sisters_world_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session))
	await _open(session + "/world.json")
	_check(life != null, "Life.of acha a vida das Catacumbas")
	if life == null:
		_finish("no_life")
		return
	_test_quest()
	await _test_lament()
	await _test_trails()
	await _test_fight()
	await _test_bubble()
	await _test_defeat()
	await _test_victory()
	await _test_return()
	_finish("ok")

func _open(path: String) -> void:
	world = MainScene.instantiate()
	world.qa_save_path = path
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	world.store.path = path
	world.opening_active = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	# O encontro de verdade, se houver, fica fora deste teste.
	for node in world.find_children("*", "", true, false):
		var script: Variant = node.get_script()
		if script != null and str(script.resource_path).ends_with("sisters_encounter.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for old in get_nodes_in_group("sister_echo"): old.remove_from_group("sister_echo")
	world.player.controls_enabled = false
	if not Sisters.won(world):
		doll.truth = Body.new()
		world.actors.add_child(doll.truth)
		doll.truth.position = Layout.iso(Plan.at(Vector2(2.6, 39.6)))
	echo = Body.new()
	echo.position = Layout.iso(Plan.at(Vector2(5.4, 39.6)))
	world.actors.add_child(echo)
	await _frames(3)
	life = Life.of(world)
	ground = world.get_meta("catacombs_ground")

func _frames(count: int) -> void:
	for index in range(count):
		await process_frame
		_dismiss()

func _dismiss() -> void:
	if paused:
		world.hud.show_overlay("")
		paused = false

func _wait(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await process_frame
		_dismiss()

func _place(tile: Vector2) -> void:
	world.player.reset_at(Layout.iso(Plan.at(tile)))
	world.player.controls_enabled = false

## Senu anda em linha reta (tiles locais por segundo).
func _walk(from: Vector2, speed: Vector2, seconds: float) -> void:
	_place(from)
	await _frames(2)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await process_frame
		_dismiss()
		world.player.global_position = Layout.iso(Plan.at(from + speed * (Time.get_ticks_msec() - start) / 1000.0))

func _item(id: String) -> Node:
	for item in get_nodes_in_group("interactables"):
		if str(item.get("item_id")) == id: return item
	return null

func _music() -> String:
	var music := world.get_node_or_null("VeilPlaceMusic")
	return music.theme_here() if music != null else "?"

func _test_quest() -> void:
	var before := Plan.quest([Plan.ID_SHEUT, "cata_atalho", Plan.ID_VOICES])
	_check(not before["done"] and not before["steps"][3][1], "sem a vitória a missão segue aberta")
	var after := Plan.quest([], ["irmas_do_eco"])
	_check(after["done"] and after["steps"][3][1] and after["steps"][2][1], "a missão fecha com a vitória")
	_check(str(after["objective"]).contains("As vozes se calaram"), "o objetivo diz que a palavra não está aqui embaixo")
	_check(not Plan.quest(["nous_cata_irmas"], [])["done"], "o Nous das Irmãs, sozinho, não fecha a missão")
	_check(Plan.objective(["cata_atalho", Plan.ID_VOICES]).contains("Siga as vozes"), "com um argumento só, o objetivo continua o de antes")
	for piece in Life.CHANGED:
		_check(Plan.TEXTS.has(piece + "_after"), "há texto novo para %s" % piece)

func _test_lament() -> void:
	var grate: Vector2 = life._grate()
	_place(Vector2(4, 26.5))
	await _wait(.9)
	_check(life.lament.playing and life.lament.global_position.distance_to(grate) < 2.0, "com a Tumba lacrada o choro continua na grade")
	world.store.data["collected"].append_array(["cata_atalho", Plan.ID_VOICES])
	_place(Vector2(4, 30.5))
	await _wait(1.0)
	_check(life.lament.playing and Layout.unproject(life.lament.global_position).y - Plan.ORIGIN.y > 34.0, "rompido o lacre, o choro segue à frente")
	_check(life.lament.volume_db > Life.LAMENT_DB - 3.0, "e se ouve (%.1f dB)" % life.lament.volume_db)
	_place(Vector2(4, 33.7))
	await _wait(.25)
	_check(not life.lament.playing, "em y 33.5 o choro para de repente")
	_check(life.trails.is_empty(), "e ainda não há trilha")
	_place(Vector2(4, 32.0))
	await _wait(.4)
	_check(not life.lament.playing, "um passo atrás ele não recomeça")

func _test_trails() -> void:
	_place(Vector2(4, 34.7))
	await _wait(.6)
	_check(life.trails.size() == 2, "em y 34.5 surgem duas trilhas (%d)" % life.trails.size())
	if life.trails.size() != 2: return
	var early := int(life.trails[0]["shown"])
	_check(early > 0 and early < life.trails[0]["steps"].size(), "as pegadas vêm uma a uma (%d)" % early)
	for index in range(2):
		var trail: Dictionary = life.trails[index]
		_check(trail["steps"].size() >= 6, "a trilha %d tem pegadas livres de peça (%d)" % [index + 1, trail["steps"].size()])
		_check(trail["steps"][-1]["at"].distance_to(Life.trail_ends()[index]) < 6.0, "a trilha %d para onde o corpo vai subir" % (index + 1))
	_check(Life.trail_ends()[0].distance_to(Layout.iso(Plan.at(Vector2(2.6, 39.6)))) < 1.0, "trail_ends devolve primeiro (2.6, 39.6)")
	_check(Life.trail_ends()[1].distance_to(Layout.iso(Plan.at(Vector2(5.4, 39.6)))) < 1.0, "e depois (5.4, 39.6)")
	_check(life.prints.is_empty(), "Senu ainda não deixa pegadas na Tumba")

func _test_fight() -> void:
	_place(Vector2(4, 36.8))
	await _frames(3)
	world.hud._area_time = 3.0
	doll.on = true
	await _wait(1.15)
	_check(life.trails.size() == 2, "as trilhas ainda estão no chão no gatilho")
	for trail in life.trails:
		_check(int(trail["shown"]) == trail["steps"].size(), "1 s depois do gatilho as trilhas estão completas")
	_check(world.hud._area_time <= .01, "o título da sala sai da tela (%.2f)" % world.hud._area_time)
	life.dim_flames(.3, .2)
	life.glow_seal(.6, .2)
	life.clear_trails(.2)
	await _wait(.4)
	_check(is_equal_approx(ground.tomb_fire, .3), "dim_flames baixa as chamas da Tumba (%.2f)" % ground.tomb_fire)
	_check(is_equal_approx(ground.fire_level(1.0), 1.0), "as outras salas não mudam")
	_check(is_equal_approx(ground.seal_glow, .6) and ground.get_node("SeloAceso").visible, "glow_seal acende o Selo em .6")
	_check(life.trails.is_empty(), "clear_trails apaga as trilhas")
	_check(_music() in ["", "?"], "silêncio na luta")
	var gatekeeper: Variant = world.boss
	world.hud.queue_redraw()
	await _frames(2)
	_check(world.boss == gatekeeper, "game.boss continua o mesmo")
	_check(Sisters.active(world) and Sisters.boss(world) == doll.truth, "a barra lê a verdadeira")
	_check(not life.lament.playing, "sem choro na luta")

func _test_bubble() -> void:
	echo.add_to_group("sister_echo")
	var pages := Bubble.paginate("TABES — Choramos por ele.\n\nSEBAT — Antes da hora.\n\nSENU — Digam os nomes.", ThemeDB.fallback_font, 20, 400)
	_check(pages.size() == 3 and pages[0]["speaker"] == "TABES" and pages[1]["speaker"] == "SEBAT" and pages[0]["text"] == "Choramos por ele.", "o balão separa TABES e SEBAT da fala")
	_check(Sisters.sister(world, "TABES") == doll.truth and Sisters.sister(world, "SEBAT") == echo, "na primeira metade a verdadeira é Tabes")
	doll.truth.who = "sebat"
	_check(Sisters.sister(world, "SEBAT") == doll.truth and Sisters.sister(world, "TABES") == echo, "depois da troca, Sebat")
	doll.truth.who = "tabes"
	world.hud.show_conversation("Irmãs do Eco", "TABES — Um homem desceu a escada.\n\nSEBAT — Teria voltado, se alguém o chamasse.\n\nSENU — Digam os nomes.")
	await process_frame
	await process_frame
	var bubble: Control = world.hud.find_child("NpcSpeechBubble", true, false)
	_check(bubble != null, "o balão abre")
	if bubble == null: return
	_check(bubble.speaker_label.text == "Tabes" and bubble._actor() == doll.truth, "a primeira página é de Tabes, sobre ela")
	_check(bubble.voice != null, "e tem voz")
	var heard: Array = []
	bubble.voice.syllable_played.connect(func(speaker, _expression, category, _stream): heard.append([speaker, category]))
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 1700: await process_frame
	_check(heard.size() >= 4 and heard.all(func(one): return one[0] == "TABES"), "as sílabas são de Tabes (%d)" % heard.size())
	_check(heard.size() > 0 and heard[-1][1] == "end_statement", "e a frase fecha")
	var quiet := heard.size()
	start = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 400: await process_frame
	_check(heard.size() == quiet, "a voz para sozinha no fim da frase")
	bubble.advance()
	_check(bubble.speaker_label.text == "Sebat" and bubble._actor() == echo, "a segunda é de Sebat, sobre o eco")
	bubble.advance()
	_check(bubble.speaker_label.text == "Senu" and bubble.voice._said.is_empty(), "Senu continua sem voz no balão")
	_check(VeilDialogueBabble.BORROWED["TABES"][1] != VeilDialogueBabble.BORROWED["SEBAT"][1], "as duas têm alturas diferentes")
	world.hud.show_overlay("")
	paused = false

## A morte de Senu, ou a fuga: o encontro para e a sala volta ao normal sem ninguém pedir.
func _test_defeat() -> void:
	# O encontro marca que já foram vistas; as trilhas que sobrarem somem com o fim da luta.
	world.store.data["collected"].append(Life.SEEN)
	life.start_trails(.1)
	doll.on = false
	await _wait(2.8)
	_check(is_equal_approx(ground.tomb_fire, 1.0) and ground.seal_glow <= .001, "acabou a luta: chamas acesas e Selo apagado")
	_check(life.trails.is_empty() and not life.won, "sem trilha e sem vitória")
	_check(not life.lament.playing, "perder a luta não traz o último choro")
	_place(Vector2(4, 20))
	await _wait(.9)
	_check(life.lament.playing and not life.lament_hushed, "de volta à Capela, o choro recomeça")
	_place(Vector2(4, 35))
	await _wait(.4)
	_check(life.trails.is_empty(), "na revanche não há trilha")
	# Cair em plena luta e acordar numa torre, fora das Catacumbas.
	doll.on = true
	await _wait(.6)
	world.player.reset_at(Layout.iso(Vector2(6, 8)))
	doll.on = false
	await _wait(2.8)
	_check(is_equal_approx(ground.tomb_fire, 1.0) and ground.seal_glow <= .001, "Senu longe: a Tumba também se refaz")

func _test_victory() -> void:
	_place(Vector2(4, 40))
	await _frames(3)
	_check(_item("cata_tombs").piece == "tombs" and not ground.repainted, "antes da vitória nada mudou")
	doll.on = true
	await _wait(.2)
	world.store.data["defeated"].append(Sisters.WON)
	await _frames(2)
	_check(life.won and not life.lament.playing, "a vitória é lida do save, e o choro ainda espera")
	doll.on = false
	await _wait(.6)
	_check(not life.lament.playing, "enquanto elas falam, na queda, ainda não há choro")
	doll.truth.queue_free()
	await _wait(1.0)
	_check(life.lament.playing and life.lament.volume_db < Life.LAMENT_DB - 4.0, "o choro volta uma vez, baixo (%.1f dB)" % life.lament.volume_db)
	await _wait(4.2)
	_check(not life.lament.playing, "e cessa")
	await _check_after("na hora")
	_place(Vector2(4, 20))
	await _wait(.8)
	_check(not life.lament.playing, "nem na Capela se ouve mais choro")

func _check_after(when: String) -> void:
	_check(ground.repainted, "as duas da Capela estão repintadas (%s)" % when)
	for piece in Life.CHANGED:
		var item := _item("cata_" + piece)
		_check(item != null and item.piece == piece + "_after", "%s tem texto novo (%s)" % [piece, when])
	var plates: Array = world.actors.find_children("NomeNaTampa", "", true, false)
	_check(plates.size() == 2 and plates[0].backwards != plates[1].backwards, "dois nomes nas tampas, um em cada sentido (%s, %d)" % [when, plates.size()])
	life.staying.clear()
	await _walk(Vector2(1.5, 41.5), Vector2(2.6, 0), 1.4)
	var left: int = life.staying.size()
	_check(left >= 4, "as pegadas de Senu ficam na Tumba (%s, %d)" % [when, left])
	await _wait(2.4)
	_check(life.staying.size() >= left, "e continuam lá depois (%s)" % when)
	_check(life.prints.is_empty() and life.trails.is_empty(), "sem pegada adiantada nem trilha (%s)" % when)
	_check(_music() in ["catacumbas_do_eco", "?"], "a música da área volta à Tumba (%s, '%s')" % [when, _music()])

## Uma partida carregada com a vitória no save: tudo já está mudado, sem o último choro.
func _test_return() -> void:
	_check(world.store.save_progress(), "o save de teste é gravado")
	var saved: String = world.store.path
	world.queue_free()
	await process_frame
	await process_frame
	await _open(saved)
	_check(Sisters.won(world), "a vitória volta do arquivo")
	_place(Vector2(4, 40))
	await _wait(.5)
	_check(not life.lament.playing, "ao carregar, o último choro não se repete")
	await _check_after("ao carregar")
