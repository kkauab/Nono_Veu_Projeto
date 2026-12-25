extends SceneTree
## Música dos bairros e da luta do Porteiro no jogo real, com save isolado (-- --qa).
const Main = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Place = preload("res://scripts/audio/place_music.gd")
const Boss = preload("res://scripts/actors/nameless_gatekeeper.gd")
var checks := 0
var failures: Array[String] = []
var game: Node2D
var music: Node
var fight: Node


func _initialize() -> void: _run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


## Anda o relógio da música sem esperar o tempo real.
func pass_time(node: Node, seconds: float) -> void:
	for step in range(ceili(seconds / .05)): node._process(.05)


func go(room: String) -> void:
	game.current_room = room
	pass_time(music, 8.0)


func sounding() -> Array:
	return music._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing)


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: print("MUSIC TIMEOUT"); quit(1))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE music test needs -- --qa")
		quit(1)
		return
	for room in Layout.ROOMS: check(Place.ROOM_THEME.has(room["id"]), "sala sem música: %s" % room["id"])
	for theme in Place.themes():
		var stream := load(Place.FOLDER + theme + ".ogg") as AudioStreamOggVorbis
		check(stream != null and stream.get_length() > 60 and stream.loop, "tema inteiro e em laço: %s" % theme)
	game = Main.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	var folder := "user://qa/music_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	game.store.path = folder + "/world.json"
	game.set_physics_process(false)
	game.hud.show_overlay("")
	music = game.get_node_or_null("VeilPlaceMusic")
	fight = game.gatekeeper_encounter.get_node_or_null("GatekeeperMusic")
	check(music != null and fight != null, "os dois maestros existem no jogo")
	music.set_process(false)
	fight.set_process(false)
	for i in range(200):
		if Place.themes().all(func(t: String) -> bool: return music._stream(t) != null): break
		await process_frame
	await _test_places()
	_test_fight()
	paused = false
	print("MUSIC RESULT checks=%d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _test_places() -> void:
	for room in Layout.ROOMS:
		go(room["id"])
		var expected: String = Place.SILENCE if room["id"] == "b1" else Place.ROOM_THEME[room["id"]]
		check(music.current == expected, "%s toca %s (tocou %s)" % [room["id"], expected, music.current])
		check(sounding().size() == (0 if expected == "" else 1), "%s: um só tema depois da troca" % room["id"])
	go("market")
	check(absf(sounding()[0].volume_db - (Place.BASE_DB + music._duck)) < .1 and sounding()[0].bus == "Musica", "volume cheio no bus Musica")
	# Passar pela borda não troca; ficar troca, e no meio os dois soam.
	game.current_room = "kilns"
	pass_time(music, 1.0)
	game.current_room = "market"
	pass_time(music, 1.0)
	check(music.current == "mercado_das_cinzas" and sounding().size() == 1, "passar pela borda não troca a música")
	game.current_room = "kilns"
	pass_time(music, 3.5)
	check(music.current == "fornos_do_bronze" and sounding().size() == 2, "a troca funde os dois temas")
	game.current_room = "market"
	pass_time(music, 9.0)
	check(music.current == "mercado_das_cinzas" and sounding().size() == 1, "voltar no meio da troca termina num tema só")
	# Casa e conversa baixam; o mar tem tema próprio; abertura e cena calam.
	var open_air: float = music._duck
	game.inside_house = "forja"
	pass_time(music, 2.0)
	check(music._duck <= Place.HOUSE_DB + .1 and music.current == "mercado_das_cinzas", "dentro de casa o tema do bairro fica baixo")
	game.inside_house = ""
	pass_time(music, 2.0)
	check(absf(music._duck - open_air) < .1, "na rua o volume volta")
	game.at_sea = true
	pass_time(music, 8.0)
	check(music.current == Place.SEA_THEME, "no mar toca o tema das ilhas")
	game.at_sea = false
	go("p1")
	game.opening_active = true
	pass_time(music, 2.0)
	check(sounding().is_empty(), "a abertura cala a música")
	game.opening_active = false
	pass_time(music, 4.0)
	check(music.current == "porto_dos_esquecidos" and sounding().size() == 1, "depois da abertura entra o tema do Porto")


func loud(player: AudioStreamPlayer) -> bool: return player.playing and player.volume_db > -20


func _test_fight() -> void:
	var boss: Boss = game.boss
	game.current_room = "b1"
	pass_time(music, 6.0)
	check(sounding().is_empty(), "a arena espera em silêncio")
	pass_time(fight, .2)
	check(not fight.first.playing, "sem luta, sem música de luta")
	for full in [true, false]:
		boss.start_fight()
		pass_time(fight, .3)
		pass_time(music, 2.0)
		check(loud(fight.first) and not fight.second.playing and sounding().is_empty(), "a fase 1 entra com a luta")
		boss.receive_hit(boss.health - boss.max_health / 2 + 1, boss.global_position + Vector2(20, 0), false)
		check(boss.mode == Boss.Mode.TRANSITION, "a metade da vida abre a transição")
		pass_time(fight, 2.5)
		check(not fight.first.playing and not fight.second.playing and not fight.turn.playing, "antes do grito, silêncio")
		boss.play_vocal("scream")
		pass_time(fight, .2)
		check(loud(fight.turn) and not fight.second.playing, "o grito dispara a virada")
		if full:
			fight.turn.finished.emit()
			pass_time(fight, .2)
			check(loud(fight.second), "a fase 2 entra no fim da virada, mesmo com a fala aberta")
		boss.resume_phase_two()
		pass_time(fight, .3)
		check(loud(fight.second), "a fase 2 acompanha a luta")
		boss.performance.cancel_attack()
		boss.reset_enemy()
		pass_time(fight, 3.0)
		check(not fight.first.playing and not fight.turn.playing and not fight.second.playing, "morrer cala a luta")
	boss.set_loaded_defeat()
	game.store.data["flags"]["boss"] = true
	pass_time(music, 5.0)
	check(music.current == "patio_das_memorias", "com o Porteiro vencido, a arena ganha música")
