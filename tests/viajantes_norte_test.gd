extends SceneTree
## Viajantes das estradas do norte (scripts/world/viajantes_norte.gd): nascem e somem fora da tela, não atravessam parede nem o Senu,
## não têm corpo, não mexem no progresso, esperam o combate e o portão, e não gastam nada longe dali.
const Main = preload("res://scenes/boot/main.tscn")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Viajantes = preload("res://scripts/world/viajantes_norte.gd")
const SAIDAS := {"alexandria": Vector2(-1.5, -35.2), "caravanas": Vector2(27.4, -34.6), "deserto": Vector2(-18.6, 10.0)}
var checks := 0
var failures: Array[String] = []
var world
var node

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)
		push_error(text)

func _monta():
	seed(7)
	var w = Main.instantiate()
	root.add_child(w)
	for k in 4: await process_frame
	w.hud.show_overlay("")
	paused = false
	w.player.controls_enabled = false
	w.player.set_physics_process(false)
	return w

func _corpos(w) -> Array:
	var lista := []
	for no in w.find_children("*", "CollisionObject2D", true, false):
		if no is StaticBody2D: lista.append([no.global_position.round(), no.collision_layer, no.get_shape_owners().size()])
	lista.sort()
	return lista

func _mudou(antes, depois, onde: String) -> void:
	if antes is Dictionary and depois is Dictionary:
		for chave in depois: _mudou(antes.get(chave), depois[chave], onde + "/" + str(chave))
	elif JSON.stringify(antes) != JSON.stringify(depois): print("MUDOU ", onde, ": ", str(antes).left(120), " -> ", str(depois).left(120))

func _remendos(w) -> int:
	return w.layout.find_children("*", "Sprite2D", true, false).filter(func(q) -> bool: return q.texture != null and "remendo_" in q.texture.resource_path).size()

func _senu(ponto: Vector2) -> void:
	world.player.global_position = ponto
	world.player.get_node("IsometricCamera").reset_smoothing()
	for k in 3: await process_frame

func _limpa() -> void:
	for i in range(node.grupos.size() - 1, -1, -1): node._tirar(i)
	for e in node.estradas.values():
		e.acordada = false
		e.pausa = 0.0
	node._abre = 0.0
	node._tique = 0.0

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	Arte3D2D.set_on("viajantes_norte", false)
	world = await _monta()
	var sem := _corpos(world)
	var dados_sem := JSON.stringify(world.store.data)
	check(world.layout.find_child("ViajantesNorte", true, false) == null, "com a chave desligada não há viajantes")
	check(_remendos(world) == 0, "com a chave desligada o muro fica como era")
	world.queue_free()
	for k in 3: await process_frame
	Arte3D2D.set_on("viajantes_norte", true)
	world = await _monta()
	node = world.layout.find_child("ViajantesNorte", true, false)
	check(node != null, "o nó dos viajantes está no mundo")
	if node == null:
		_fim()
		return
	node.set_process(false)
	node.rng.seed = 11
	check(_corpos(world) == sem, "colisões iguais com e sem viajantes")
	var dados_antes := JSON.stringify(world.store.data)
	check(dados_antes == dados_sem, "progresso igual com e sem viajantes")
	check(_remendos(world) == 2, "o chão se abre nas duas brechas do muro")
	_folhas()
	_estradas()
	for inimigo in get_nodes_in_group("enemies"): inimigo.set_physics_process(false)
	for nome: String in SAIDAS: await _vida(nome)
	await _carga()
	await _senu_no_meio()
	await _combate()
	await _longe()
	await _muro()
	# "visited" muda porque o próprio teste leva o Senu às três saídas e o mundo anota os bairros.
	var era: Dictionary = JSON.parse_string(dados_antes)
	var ficou: Dictionary = JSON.parse_string(JSON.stringify(world.store.data))
	era.erase("visited")
	ficou.erase("visited")
	_mudou(era, ficou, "")
	check(JSON.stringify(ficou) == JSON.stringify(era), "nada no progresso mudou depois de todo o movimento, fora os bairros visitados")
	_fim()

func _fim() -> void:
	print("VIAJANTES NORTE CHECKS: ", checks, " passed=", checks - failures.size(), " failures=", failures)
	quit(0 if failures.is_empty() else 1)

func _folhas() -> void:
	for nome in ["camelo_montado", "camelo_deserto", "camelo_carga", "andarilho", "mascate", "viajante", "condutor"]:
		var s = Viajantes.Viajante.folha(nome)
		check(s != null and s.has_clip("walk") and s.has_clip("idle"), nome + " anda e para")
		if s == null: continue
		check(float(s.data["passada"]) > 20.0, nome + " sabe o tamanho do passo")
		for d in 8: check(s.clips["walk"]["direcoes"][str(d)].size() == s.clips["walk"]["ticks"].size(), "%s direção %d" % [nome, d])

## Ninguém pisa em objeto, casa ou fora do chão, nem na largura toda da estrada.
func _estradas() -> void:
	for estrada in node.estradas.values():
		node._preparar(estrada)
		var bate := 0
		var fora := 0
		var s := 2.0
		while s < estrada.fim:
			for lateral in [0.0, 12.0, -12.0, 16.0, -16.0, 22.0, -22.0]:
				var p: Vector2 = estrada.no(s, lateral * estrada.aberta(s))
				for no in estrada.obstaculos: if no.blocks_ground_point(p, 3.0): bate += 1
				if s > estrada.sai + 12.0 and not world.layout.tiles.has(Vector2i((PortLayout.unproject(p) + Vector2(.5, .5)).floor())): fora += 1
			s += 8.0
		check(bate == 0, "%s não passa por dentro de nada (%d)" % [estrada.nome, bate])
		check(fora == 0, "%s fica no chão do Porto depois do muro (%d)" % [estrada.nome, fora])
		check(estrada.fim - estrada.sai > 700.0 and estrada.entra > 700.0, estrada.nome + " é longa o bastante para sumir fora da tela")

## Alguns minutos de movimento com o Senu parado na saída.
func _vida(nome: String) -> void:
	_limpa()
	await _senu(PortLayout.iso(SAIDAS[nome]))
	var estrada = node.estradas[nome]
	estrada.pausa = 0.0
	var vistos := {}
	var antes := {}
	var nasceu := 0
	var surgiu := 0
	var sumiu := 0
	var salto := 0.0
	var parede := 0
	var fechado := 0
	var entrou := 0
	var saiu := 0
	var cheio := 0
	var seguidos := 0
	var ultimo := -1
	var seen: Rect2 = node.visto()
	var passou := {}
	var cruza := INF
	var espera := 0.0
	for t in (7200 if nome != "deserto" else 14400):
		var atuais := {}
		node._process(1.0 / 30.0)
		var na_estrada: Array = node.grupos.filter(func(g) -> bool: return g.estrada == estrada)
		cheio = maxi(cheio, na_estrada.size())
		for g in na_estrada:
			if g.saiu() and not passou.has(g):
				passou[g] = true
				if g.sentido > 0: entrou += 1
				else: saiu += 1
			if g.falta() > -1.0 and not node.alerta and g.gente.any(func(q) -> bool: return Viajantes.aparece(q.position, seen)): espera = maxf(espera, g.parado)
			for quem in g.gente:
				atuais[quem] = quem.position
				if not vistos.has(quem):
					vistos[quem] = true
					nasceu += 1
					if Viajantes.aparece(quem.position, seen): surgiu += 1
				elif antes.has(quem): salto = maxf(salto, Viajantes.Estrada.chao(quem.position - antes[quem]).length())
				if t % 6 == 0:
					for no in estrada.obstaculos: if no.blocks_ground_point(quem.position, 2.0): parede += 1
				if nome == "alexandria" and g.na_passagem() and node._portao["agora"] != 2: fechado += 1
		if na_estrada.size() > 1:
			for a in na_estrada[0].gente:
				for b in na_estrada[1].gente: cruza = minf(cruza, Viajantes.Estrada.chao(a.position - b.position).length())
		if estrada.ultimo != ultimo: ultimo = estrada.ultimo
		for quem in antes: if not atuais.has(quem) and Viajantes.aparece(antes[quem], seen): sumiu += 1
		antes = atuais
	check(nasceu > (4 if nome != "deserto" else 1), "%s tem movimento (%d)" % [nome, nasceu])
	check(entrou > 0 and saiu > 0, "%s tem gente entrando e saindo (%d e %d)" % [nome, entrou, saiu])
	check(surgiu == 0, "%s: ninguém nasce à vista (%d)" % [nome, surgiu])
	check(sumiu == 0, "%s: ninguém some à vista (%d)" % [nome, sumiu])
	check(salto < 2.6, "%s: ninguém dá salto (%.2f px)" % [nome, salto])
	check(parede == 0, "%s: ninguém atravessa objeto (%d)" % [nome, parede])
	check(fechado == 0, "%s: ninguém atravessa o portão fechado (%d)" % [nome, fechado])
	check(cruza > 19.0, "%s: dois grupos se cruzam sem passar um por dentro do outro (%.1f)" % [nome, cruza])
	check(espera <= 2.0, "%s: ninguém espera a vez parado por mais de 2 s (%.1f)" % [nome, espera])
	check(cheio <= int(estrada.dados["limite"]), "%s: poucos ao mesmo tempo (%d)" % [nome, cheio])
	for quem in antes: check(not quem is CollisionObject2D and quem.find_children("*", "CollisionObject2D", true, false).is_empty() and not quem.is_in_group("enemies") and not quem.is_in_group("townsfolk"), "viajante é só desenho")
	print("VIDA ", nome, " nasceram ", nasceu, " entraram ", entrou, " saíram ", saiu, " maior passo ", snappedf(salto, .01), " cruzam a ", snappedf(cruza, .1), " maior espera ", snappedf(espera, .1))

## O camelo de carga vai com a corda esticada até a mão, com o condutor ao lado, e ninguém raspa em nada.
func _carga() -> void:
	for nome in ["alexandria", "caravanas"]:
		var estrada = node.estradas[nome]
		var qual: int = estrada.dados["grupos"].find_custom(func(g) -> bool: return g[1] == ["condutor", "camelo_carga"])
		for sentido in [1, -1]:
			_limpa()
			await _senu(PortLayout.iso(SAIDAS[nome]))
			for e in node.estradas.values(): e.pausa = 9999.0; e.acordada = true
			check(node.nascer(estrada, false, qual, sentido), "%s %d: a carga sai" % [nome, sentido])
			if node.grupos.is_empty(): continue
			var g = node.grupos[0]
			var condutor = g.gente[0]
			var camelo = g.gente[1]
			var curta := INF
			var longa := 0.0
			var onde_longa := ""
			var bate := 0
			var ao_lado := 0
			var quadros := 0
			for t in 3000:
				node._process(1.0 / 30.0)
				if node.grupos.is_empty(): break
				var pontas: Array = Viajantes.Viajante.fio(camelo, condutor)
				curta = minf(curta, pontas[0].distance_to(pontas[1]))
				if pontas[0].distance_to(pontas[1]) > longa:
					longa = pontas[0].distance_to(pontas[1])
					onde_longa = "s=%d dir=%d lado=%.0f" % [int(g.s), camelo.olhar, condutor.ao_lado]
				quadros += 1
				var r: Vector2 = estrada.rumo(g.onde(condutor))
				if absf(Viajantes.Estrada.chao(condutor.position - estrada.ponto(g.onde(condutor))).dot(Vector2(-r.y, r.x)) - Viajantes.Estrada.chao(camelo.position - estrada.ponto(g.onde(camelo))).dot(Vector2(-estrada.rumo(g.onde(camelo)).y, estrada.rumo(g.onde(camelo)).x))) > 8.0: ao_lado += 1
				if t % 3 == 0:
					for quem in g.gente:
						for no in estrada.obstaculos: if no.blocks_ground_point(quem.position, 2.0): bate += 1
			check(camelo.guia == condutor and condutor.puxa == camelo, "%s %d: a corda liga os dois" % [nome, sentido])
			check(curta > 5.0 and longa < 62.0, "%s %d: a corda nunca some nem estica demais (%.1f a %.1f)" % [nome, sentido, curta, longa])
			check(ao_lado > quadros * .5, "%s %d: o condutor anda ao lado do camelo (%d de %d)" % [nome, sentido, ao_lado, quadros])
			check(bate == 0, "%s %d: a carga não raspa em nada (%d)" % [nome, sentido, bate])
			print("CARGA ", nome, " ", sentido, " corda ", snappedf(curta, .1), " a ", snappedf(longa, .1), " (", onde_longa, ") ao lado ", ao_lado, "/", quadros)

## Com o Senu parado no meio da estrada, eles dão a volta ou esperam, sem passar por dentro dele.
func _senu_no_meio() -> void:
	for nome: String in SAIDAS:
		var estrada = node.estradas[nome]
		for caso in [[0, 1], [0, -1], [mini(1, estrada.dados["grupos"].size() - 1), 1]]:
			_limpa()
			await _senu(PortLayout.iso(SAIDAS[nome]))
			node.nascer(estrada, false, caso[0], caso[1])
			for e in node.estradas.values(): e.pausa = 9999.0; e.acordada = true
			world.player.global_position = estrada.ponto(estrada.sai + 150.0)
			var perto := INF
			var passou := false
			for t in 3000:
				node._process(1.0 / 30.0)
				if node.grupos.is_empty():
					passou = true
					break
				for quem in node.grupos[0].gente: perto = minf(perto, Viajantes.Estrada.chao(quem.position - world.player.global_position).length())
			check(perto > 15.0, "%s %s: ninguém passa por dentro do Senu (%.1f)" % [nome, caso, perto])
			check(passou or node.grupos[0].parado > 1.0 or node.grupos[0].v > 0.0, "%s %s: ninguém trava" % [nome, caso])
			print("DESVIO ", nome, " ", caso, " distância mínima ", snappedf(perto, .1), " passou ", passou)

## Inimigo atento por perto: quem está fora espera, e ninguém novo aparece.
func _combate() -> void:
	_limpa()
	await _senu(PortLayout.iso(SAIDAS["caravanas"]))
	var inimigo = null
	for e in get_nodes_in_group("enemies"): if e is VeilEnemy and not e.dead: inimigo = e; break
	check(inimigo != null, "há um inimigo para o teste")
	if inimigo == null: return
	var estrada = node.estradas["caravanas"]
	node.nascer(estrada, false, 0, 1)
	var estado = inimigo.state
	var lugar: Vector2 = inimigo.global_position
	inimigo.global_position = world.player.global_position + Vector2(60, 40)
	inimigo.state = VeilEnemy.State.CHASE
	var dentro := 0
	for t in 1800:
		node._process(1.0 / 30.0)
		for g in node.grupos: if g.falta() < 0.0: dentro += 1
	check(dentro == 0, "em combate ninguém entra na cena (%d)" % dentro)
	check(node.grupos.size() == 1 and node.grupos[0].v == 0.0, "quem vinha espera antes do muro")
	inimigo.state = estado
	inimigo.global_position = lugar
	for t in 900: node._process(1.0 / 30.0)
	check(node.grupos.is_empty() or node.grupos[0].falta() < 0.0 or node.grupos.size() > 1, "com a calma, a viagem segue")

func _longe() -> void:
	await _senu(PortLayout.iso(Vector2(62, 20)))
	for t in 20: node._process(1.0 / 30.0)
	check(node.grupos.is_empty() and get_nodes_in_group("viajantes_norte").filter(func(q) -> bool: return not q.is_queued_for_deletion()).is_empty(), "longe do norte não existe viajante nenhum")
	var inicio := Time.get_ticks_usec()
	for t in 2000: node._process(1.0 / 60.0)
	var gasto := (Time.get_ticks_usec() - inicio) / 2000.0
	check(gasto < 40.0, "longe do norte o custo é quase nada (%.1f us)" % gasto)
	print("LONGE ", snappedf(gasto, .1), " us por quadro")

## O muro que sumiu do desenho continua segurando o Senu.
func _muro() -> void:
	for caso in [[Vector2(26, -35.6), Vector2(0, -2.5)], [Vector2(25.7, -35.6), Vector2(0, -2.5)], [Vector2(-18.8, 11), Vector2(-2.5, 0)], [Vector2(-18.8, 10.4), Vector2(-2.5, 0)], [Vector2(-1.5, -35.6), Vector2(0, -2.5)]]:
		var de: Vector2 = PortLayout.iso(caso[0])
		world.player.global_position = de
		await physics_frame
		await physics_frame
		check(world.player.test_move(Transform2D(0, de), PortLayout.iso(caso[0] + caso[1]) - de), "o Senu não sai por %s" % caso[0])
