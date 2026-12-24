extends SceneTree
## Cena viva do Cais do Cobre (cais_vivo.gd): 12 escalas inteiras sem ninguém preso nem sobreposto, carga que fecha,
## conversa, luta, missão e distância devolvem os estivadores à rotina, e quem chega no meio encontra a cena no ponto.
## Uso: godot --headless --path . --script res://tests/cais_vivo_test.gd -- --qa

const CaisVivo = preload("res://scripts/world/cais_vivo.gd")
const Life = preload("res://scripts/world/port_life.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const DT := 1.0 / 20.0
const ESCALAS := 12

var world: Node
var cena
var ship: Node2D
var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, texto: String) -> void:
	checks += 1
	if not ok:
		failures.append(texto)
		print("FALHA ", texto)


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		push_error("cais_vivo_test precisa de -- --qa")
		quit(1)
		return
	world = load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await physics_frame
	await physics_frame
	world.hud.show_overlay("")
	check(world.store.path.begins_with("user://qa/"), "nunca usa o progresso real")
	var save_antes := JSON.stringify(world.store.data)
	cena = world.actors.get_node_or_null("CaisVivo")
	check(cena != null, "a cena está no mundo")
	if cena == null:
		_fim()
		return
	ship = cena.ship
	for inimigo in get_nodes_in_group("enemies"):
		inimigo.set_physics_process(false)
	# O teste conduz navio, cena e moradores à mão, no mesmo compasso.
	for n in [ship, cena] + get_nodes_in_group("townsfolk"):
		n.set_physics_process(false)
	world.player.controls_enabled = false
	_geometria()
	await _escalas()
	await _chega_no_meio()
	await _conversa()
	await _luta_e_missao()
	await _longe()
	var antes: Dictionary = JSON.parse_string(save_antes)
	var agora: Dictionary = JSON.parse_string(JSON.stringify(world.store.data))
	var mudou := agora.keys().filter(func(k): return JSON.stringify(agora[k]) != JSON.stringify(antes.get(k)))
	mudou.erase("visited")   # Senu passou por salas novas
	check(mudou.is_empty(), "a cena não muda nada no save %s" % [mudou])
	_fim()


func _fim() -> void:
	print("CAIS_VIVO %d verificações, %d falhas" % [checks, failures.size()])
	quit(1 if failures.size() > 0 else 0)


func _senu(at: Vector2) -> void:
	world.player.reset_at(at)
	world.player.set_physics_process(false)


func _passo(dt := DT) -> void:
	ship.advance(dt)
	cena._physics_process(dt)
	for id in cena.pessoas:
		var p: Node2D = cena.pessoas[id]
		if not p.has_meta("cais_vivo"):
			p.advance(dt)
		p.set_physics_process(false)


func _ate(estado: String, limite := 400.0) -> bool:
	var passou := 0.0
	while ship.state != estado and passou < limite:
		_passo()
		passou += DT
	return ship.state == estado


func _livre(p: Vector2) -> bool:
	return Objetos3D.over_floor(p)


func _geometria() -> void:
	for sail in ["enrolada", "aberta"]:
		var nome := "navio_%s_%s_cheio" % [ship.berth_heading, sail]
		var folga := 40
		for g in range(0, 41):
			if Objetos3D._on_floor(Objetos3D._sampled(nome, "linha_dagua", g), cena.vaga) or Objetos3D._on_floor(Objetos3D._sampled(nome, "chao", g), cena.vaga):
				folga = g
				break
		check(folga >= 14 and folga < 40, "vela %s: %d px de água entre o casco e o cais" % [sail, folga])
	for p in [cena.foot, cena.on_quay, cena.cabecos[0], cena.cabecos[1]]:
		check(_livre(p), "ponto do cais em chão firme %s" % p)


func _escalas() -> void:
	_senu(cena.ponto(-210, 60))
	var sem_colisao := 0
	for n in ESCALAS:
		check(_ate("away"), "escala %d: o navio parte" % n)
		check(_ate("arriving"), "escala %d: o navio volta" % n)
		_passo()
		check(cena.ativa and not cena._adianta, "escala %d: a cena começa na chegada" % n)
		check(cena.gente.size() == 8, "escala %d: oito pessoas (%d)" % [n, cena.gente.size()])
		for id in cena.pessoas:
			check(cena.pessoas[id].has_meta("cais_vivo"), "escala %d: %s trabalha na cena" % [n, id])
		var junto := {}
		var pior := 0.0
		var pior_quem := ""
		var fora := 0
		var sumiu := 0
		var vistos := {}
		var atracado := 0.0
		var barco: Vector2 = ship.position
		var salto := 0.0
		var antes := {}
		while ship.state != "away" and atracado < 200.0:
			_passo()
			if ship.state == "docked":
				atracado += DT
			if not cena.ativa:
				break
			var g: Array = cena.gente
			for i in g.size():
				var a = g[i]
				if antes.has(a) and not a.alto and not antes[a][1]:
					salto = maxf(salto, a.at.distance_to(antes[a][0]))
				antes[a] = [a.at, a.alto]
				if not a.alto and a.presente and not _livre(a.at):
					fora += 1
				if a.presente:
					vistos[a] = true
				elif vistos.has(a) and not cena.fora_da_tela(a.at):
					sumiu += 1
				for j in range(i + 1, g.size()):
					var b = g[j]
					var chave := "%d_%d" % [i, j]
					if a.presente and b.presente and a.alto == b.alto and a.at.distance_to(b.at) < 8.0:
						junto[chave] = junto.get(chave, 0.0) + DT
						if junto[chave] > pior:
							pior = junto[chave]
							pior_quem = "%s/%s t=%.0f" % [a.npc, b.npc, cena.t]
					else:
						junto[chave] = 0.0
			if ship.state == "leaving" and cena.ativa and cena.t < 0.0 and atracado > 0.0:
				barco = ship.position
				var a_bordo: int = g.filter(func(x): return x.alto).size()
				var chave2 := "bordo%d" % n
				if not junto.has(chave2):
					junto[chave2] = 1.0
					check(a_bordo == 4, "escala %d: partem dois marinheiros e dois passageiros (%d)" % [n, a_bordo])
					check(cena.pilha_sobe.itens.size() == 4 and cena.pilha_desce.itens.is_empty(), "escala %d: quatro caixas embarcadas e nenhum fardo esquecido" % n)
					check(cena.pilha_fardos.itens.is_empty() and cena.pilha_caixas.itens.is_empty(), "escala %d: cais sem sobras %s" % [n, [cena.pilha_fardos.itens.size(), cena.pilha_caixas.itens.size()]])
		check(atracado >= 45.0 and atracado <= 100.5, "escala %d: %.0f s atracado" % [n, atracado])
		check(pior <= .6, "escala %d: ninguém dentro de ninguém (%.2f s, %s)" % [n, pior, pior_quem])
		check(fora == 0, "escala %d: todos em chão firme (%d)" % [n, fora])
		check(sumiu == 0, "escala %d: ninguém some à vista" % n)
		check(salto <= 5.0, "escala %d: ninguém dá salto (%.1f px)" % [n, salto])
		_passo()
		check(not cena.ativa, "escala %d: a cena termina com o navio longe" % n)
		for id in cena.pessoas:
			check(not cena.pessoas[id].has_meta("cais_vivo") and cena.pessoas[id].self_modulate.a == 1.0, "escala %d: %s volta à rotina" % [n, id])
		print("  escala %d: %.1f s atracado, encontro mais longo %.2f s" % [n, atracado, pior])
		await process_frame


## Senu chega com o navio já atracado: a cena aparece no ponto certo, e não do começo.
func _chega_no_meio() -> void:
	_senu(cena.on_quay + Vector2(0, -3000))
	_ate("away")
	_ate("docked")
	for i in int(40.0 / DT):
		_passo()
	check(not cena.ativa, "longe do cais não há cena")
	_senu(cena.ponto(-210, 60))
	var antes := Time.get_ticks_msec()
	_passo()
	_passo()
	var custo := Time.get_ticks_msec() - antes
	check(cena.ativa and not cena._adianta and cena.visible, "a cena aparece adiantada")
	check(absf(cena.t - ship._clock) < 1.0 and cena.t > 35.0, "no mesmo relógio do navio (%.0f / %.0f)" % [cena.t, ship._clock])
	print("  adiantar 40 s: %d ms" % custo)
	check(_ate("leaving"), "e termina a escala")
	await process_frame


func _na_escala(segundos: float) -> void:
	_senu(cena.ponto(-210, 60))
	_ate("away")
	_ate("docked")
	for i in int(segundos / DT):
		_passo()


func _conversa() -> void:
	await _na_escala(24.0)
	var p: Node2D = cena.pessoas["carregador_cobre"]
	check(p.has_meta("cais_vivo"), "o carregador está na cena")
	var onde := p.position
	Life.activate(world, p)
	check(not p.has_meta("cais_vivo") and p.self_modulate.a == 1.0, "falar com o carregador o devolve à rotina")
	world.hud.show_overlay("")
	paused = false
	check(p.position == onde, "sem sair do lugar")
	check(p.has_meta("cais_vivo") == false and p._body.collision_layer == 4, "com o corpo de sempre")
	var rotas: Array = p.stops.map(func(s): return s["path"])
	check(_ate("leaving"), "o navio parte mesmo com um a menos")
	check(cena.recolhe >= 0.0 and cena.gente.filter(func(x): return x.alto).size() == 4, "e com todos a bordo")
	_ate("away")
	for i in int(60.0 / DT):
		_passo()
	var certo := true
	for k in p.stops.size():
		certo = certo and p.stops[k]["path"][-1] == p.stops[k]["at"]
	check(certo and cena._voltas.filter(func(v): return v[0] == p and (p._acting or p._stop != v[1])).is_empty(), "a rota do catálogo volta (%d)" % rotas.size())
	await process_frame


func _luta_e_missao() -> void:
	await _na_escala(15.0)
	var p: Node2D = cena.pessoas["estivador_cobre_1"]
	var inimigo: Node2D = get_nodes_in_group("enemies")[0]
	var casa := inimigo.position
	inimigo.position = p.position + Vector2(60, 0)
	for i in 10: _passo()
	check(p.has_meta("cais_vivo"), "inimigo parado não interrompe")
	inimigo.state = 1
	inimigo.position = p.position + Vector2(60, 0)
	for i in 10: _passo()
	check(not p.has_meta("cais_vivo"), "luta perto devolve o estivador")
	inimigo.state = 0
	inimigo.position = casa
	var q: Node2D = cena.pessoas["carregador_cobre"]
	_ate("away")
	q.set_meta("em_missao", true)
	_ate("docked")
	for i in 20: _passo()
	check(cena.ativa and not q.has_meta("cais_vivo"), "morador em missão fica fora da cena")
	q.remove_meta("em_missao")
	check(_ate("leaving"), "e o navio parte assim mesmo")


func _longe() -> void:
	await _na_escala(20.0)
	check(cena.ativa, "cena em andamento")
	_senu(cena.on_quay + Vector2(0, -3000))
	_passo()
	check(not cena.ativa, "Senu longe encerra a cena")
	for id in cena.pessoas:
		check(not cena.pessoas[id].has_meta("cais_vivo"), "%s volta à rotina com Senu longe" % id)
	# A câmera ainda vem atrás de Senu: quem estava à vista só some quando sai dela.
	for i in 90:
		await physics_frame
	_passo()
	check(cena.get_children().filter(func(n): return n is CaisVivo.Gente and not n.is_queued_for_deletion()).is_empty(), "ninguém fica esquecido no cais")
	check(_ate("away"), "o navio segue o ciclo sozinho")
