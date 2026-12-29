extends Node2D

## Cena viva do Cais do Cobre (docs/MUNDO_VIDA.md): o navio do Cobre encosta devagar, lança as cordas e desce a
## prancha; dois marinheiros descem fardos e sobem caixas; os dois estivadores do Cobre trazem as caixas do armazém e
## levam os fardos; dois passageiros desembarcam e dois embarcam; a prancha sobe e o navio parte com todos a bordo.
## Só arte e rotina: nada aqui é gravado no save. Existe apenas com Senu por perto (PERTO/LONGE); chegando no meio
## da escala, a cena se adianta até o ponto certo antes de aparecer.
## Os estivadores são os moradores de verdade (port_life_catalog.gd): a cena os conduz e os devolve à rotina quando
## Senu fala com eles, com luta por perto, com a marca "em_missao" no nó ou com Senu longe. A conversa sempre vence.
## Volta ao cais antigo: `--objetos-antigos` ou `--sem-cais-vivo`.

const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Moradores = preload("res://scripts/world/townsfolk_3d2d_art.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const DIR := "res://assets/sprites/carga_v1/"
const NAVIO := "cobre"
## Morador que a cena conduz -> atlas de carga com a mesma roupa.
const ESTIVADORES := {"estivador_cobre_1": "marinheiro_carga", "carregador_cobre": "carregador_carga"}
const PARADO := {"estivador_cobre_1": "estivador", "carregador_cobre": "carregador"}
const PERTO := 700.0
const LONGE := 900.0
const LUTA := 150.0
## Px a mais de água entre o casco e o cais, para a prancha ter vão.
const AFASTA := 8.0
## Escala do navio: a cena leva 80 a 95 s; terminando antes, ele parte antes; atrasando, espera até LIMITE.
const ATRACADO := 100.0
const RECOLHE := 6.0
const LIMITE := 150.0
const LIFT := 40.0        ## altura do convés acima da linha d'água
const PASSO := .06        ## passo da simulação ao adiantar
const PASSO_CICLO := 34.0 ## px por ciclo do andar com carga
## De onde vêm e para onde vão os passageiros, em tiles: longe, fora da tela.
const SAIDAS := [Vector2(45, 6), Vector2(57, 31)]

var ship: Node2D
var nav
var pessoas: Dictionary = {}
var ativa := false
## Noite alta (port_routine.gd): o navio atraca sozinho, sem embarque nem carga.
var recolhido := false
var t := -1.0             ## segundos desde que atracou; negativo antes
var recolhe := -1.0       ## segundos desde que a prancha começou a subir
var gente: Array = []
var ciclo := 0
var _adianta := false
var _retardatarios: Array = []
var _voltas: Array = []
var _rotas: Dictionary = {}
var _reserva: Dictionary = {}
var _vizinhos: Array = []
var _hero: Node2D
var _luta := 0.0
var _vela := 0.0
var _vela_arte := ""
var _a_bordo: Dictionary = {}
var _rng := RandomNumberGenerator.new()
# Geometria do cais, medida uma vez.
var vaga := Vector2.ZERO
var along := Vector2.ZERO
var side := Vector2.ZERO
var rail := Vector2.ZERO
var foot := Vector2.ZERO
var on_quay := Vector2.ZERO
var cabecos: Array[Vector2] = []
var conves: Conves
var prancha := 0.0
var cordas := [0.0, 0.0]
var corda_firme := 0.0
var pilha_desce: Pilha    ## fardos no convés
var pilha_sobe: Pilha     ## caixas embarcadas
var pilha_fardos: Pilha   ## fardos no cais
var pilha_caixas: Pilha   ## caixas no cais, para embarcar


static func ligado() -> bool:
	return not "--sem-cais-vivo" in OS.get_cmdline_user_args() and Objetos3D.on() and Arte3D2D.on("moradores") and Volumes.carrega()


## Antes de o navio entrar no mundo: encosta devagar, um pouco mais longe do cais, e fica o tempo da cena.
static func prepara_navio(navio: Node2D) -> void:
	if navio.ship_id == NAVIO and ligado():
		navio.afasta = AFASTA
		navio.suave = true
		navio.dock_time = ATRACADO


static func build(game, navios: Dictionary, moradores: Dictionary, caminhos) -> Node2D:
	if not ligado() or not navios.has(NAVIO) or str(navios[NAVIO].berth_heading).is_empty():
		return null
	var cena = new()
	cena.name = "CaisVivo"
	cena.ship = navios[NAVIO]
	cena.nav = caminhos
	for id in ESTIVADORES:
		if moradores.has(id):
			cena.pessoas[id] = moradores[id]
	game.actors.add_child(cena)
	return cena


## Senu falou com um morador: se a cena o conduz, ele volta à rotina na hora.
static func conversa(morador: Node) -> void:
	if morador.has_meta("cais_vivo"):
		var cena = morador.get_meta("cais_vivo")
		if is_instance_valid(cena):
			cena.solta(morador)


## Atlas de carga (tools/blender/personagens_3d2d/carga_v1.py) e desenho de um volume solto (fardo ou caixa).
class Volumes:
	static var folhas: Dictionary = {}
	static var prontas := false

	static func carrega() -> bool:
		if folhas.is_empty():
			for nome in ["marinheiro_carga", "carregador_carga", "exemplo_fardo"]:
				if not ResourceLoader.exists(DIR + nome + ".png") or not FileAccess.file_exists(DIR + nome + ".json"):
					return false
				folhas[nome] = [load(DIR + nome + ".png"), JSON.parse_string(FileAccess.get_file_as_string(DIR + nome + ".json"))]
			folhas["fardo"] = folhas["exemplo_fardo"]
			folhas["caixa"] = [folhas["marinheiro_carga"][0], folhas["marinheiro_carga"][1]["caixa_exemplo"]]
			prontas = true
		return prontas

	static func pinta(canvas: CanvasItem, tipo: String, at: Vector2, dir: int) -> void:
		var f: Array = folhas[tipo][1][str(dir)]
		canvas.draw_texture_rect_region(folhas[tipo][0], Rect2(at + Vector2(f[4], f[5]), Vector2(f[2], f[3])), Rect2(f[0], f[1], f[2], f[3]))


## Pilha de volumes: cresce e diminui um a um.
class Pilha extends Node2D:
	var itens: Array[String] = []
	var dir := 1
	var at := Vector2.ZERO

	func pinta(canvas: CanvasItem) -> void:
		for i in itens.size():
			var linha := i / 3
			var coluna := i % 3
			Volumes.pinta(canvas, itens[i], Vector2((coluna - 1) * 9 + linha * 3, -linha * 8 + coluna * 2), dir)

	func _draw() -> void:
		pinta(self)


## Tudo o que fica por cima do navio, num nó só que ordena junto com ele: vela trocando, prancha, cordas, gente e carga.
class Conves extends Node2D:
	var cena

	func _draw() -> void:
		cena.pinta_conves(self)


## Quem trabalha ou viaja na cena. A rota é uma lista de tarefas [nome, ...]; ver `advance`.
class Gente extends Node2D:
	var cena
	var folha := ""           ## atlas de carga, ou "" para passageiro
	var npc := ""             ## morador 3D+2D: o passageiro, ou o repouso de quem carrega
	var pessoa: Node2D        ## morador de verdade conduzido por esta figura
	var tinta := Color.WHITE
	var at := Vector2.ZERO
	var rota: Array = []
	var passo := 0
	var speed := 34.0
	var clip := "carga_andar"
	var dir := 2
	var relogio := 0.0
	var andado := 0.0
	var carga := ""
	var alto := false         ## no convés ou na prancha: quem desenha é o Conves
	var livre := false        ## já não segura a partida do navio
	var presente := true
	var espera := 0.0         ## tempo esperando alguém sair da frente
	var vazio := 0.0          ## tempo esperando um volume que não chega
	var quieto := 0.0
	var atravessa := 0.0
	var parado := false
	var _corpo: AnimatableBody2D

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if pessoa != null:
			return
		_corpo = AnimatableBody2D.new()
		_corpo.sync_to_physics = false
		_corpo.collision_layer = 0
		_corpo.collision_mask = 0
		var forma := CollisionShape2D.new()
		var circulo := CircleShape2D.new()
		circulo.radius = 5.0
		forma.shape = circulo
		_corpo.add_child(forma)
		add_child(_corpo)

	func ocupada() -> bool:
		return passo < rota.size()

	## Quanto falta para alguém deixar livre o caminho até 16 px à frente.
	func _barrado(alvo: Vector2) -> bool:
		var frente := (alvo - at).normalized()
		for outra in cena.gente:
			if outra != self and outra.presente and outra.alto == alto and _na_frente(outra.at, frente):
				return true
		if not alto and not cena._adianta:
			for vizinho in cena._vizinhos:
				if is_instance_valid(vizinho) and vizinho.visible and not vizinho.has_meta("cais_vivo") and _na_frente(vizinho.position, frente):
					return true
		return false

	func _na_frente(ponto: Vector2, frente: Vector2) -> bool:
		var d := ponto - at
		return d.length() < 16.0 and d.dot(frente) > 4.0

	func advance(dt: float) -> void:
		atravessa = maxf(0.0, atravessa - dt)
		var antes := at
		if ocupada():
			_tarefa(rota[passo], dt)
		quieto = 0.0 if at != antes or clip != "carga_andar" else quieto + dt
		relogio += dt if quieto > 0.0 else 0.0

	func _tarefa(job: Array, dt: float) -> void:
		match job[0]:
			"desde":     # espera o tempo da cena
				if cena.t >= float(job[1]):
					passo += 1
			"alto":
				alto = bool(job[1])
				passo += 1
			"livre":
				livre = true
				passo += 1
			"some":      # anda até o fim e só some fora da tela
				if cena.fora_da_tela(at):
					presente = false
					passo += 1
			"pega":      # um por vez em cada lugar apertado
				var dono = cena._reserva.get(job[1])
				parado = dono != null and is_instance_valid(dono) and dono != self
				if not parado:
					cena._reserva[job[1]] = self
					passo += 1
			"solta":
				if cena._reserva.get(job[1]) == self:
					cena._reserva.erase(job[1])
				passo += 1
			"pausa":
				job[1] = float(job[1]) - dt
				if float(job[1]) <= 0.0:
					passo += 1
			"andar", "prancha":
				_anda(job[1] if job[0] == "andar" else cena.ponto_prancha(float(job[1])), dt)
			"pegar", "colocar":
				_mexe(job, dt)

	func _anda(alvo: Vector2, dt: float) -> void:
		# Não atravessa ninguém: espera até 2,5 s e então passa, sem corpo, para nunca trancar o cais nem Senu.
		var barrado := _barrado(alvo)
		parado = barrado and espera < 2.5
		if parado:
			espera += dt
			return
		if not barrado:
			espera = 0.0
		elif atravessa <= 0.0:
			atravessa = 1.5
		var falta := alvo - at
		if falta.length() > .5:
			dir = Moradores.direction_of(falta)
		var anda := minf(speed * dt, falta.length())
		andado += anda
		clip = "carga_andar"
		if falta.length() <= speed * dt:
			at = alvo
			passo += 1
		else:
			at += falta.normalized() * anda

	## ["pegar"|"colocar", direção, pilha ou null]. Sem pilha é a porta do armazém: sempre há o que pegar e onde deixar.
	func _mexe(job: Array, dt: float) -> void:
		var pilha: Pilha = job[2]
		var pega: bool = job[0] == "pegar"
		if clip != "carga_" + job[0]:
			dir = job[1]
			if pega and pilha != null and pilha.itens.is_empty():
				vazio += dt
				# Ninguém mais vai trazer (um estivador saiu para conversar): segue de mãos vazias.
				if vazio > 3.0 and not cena.vem_mais(pilha):
					vazio = 0.0
					passo += 1
				return
			if not pega and carga == "":
				passo += 1
				return
			clip = "carga_" + job[0]
			relogio = 0.0
			vazio = 0.0
		relogio += dt
		var info: Dictionary = Volumes.folhas[folha][1]["clipes"][clip]
		if relogio >= float(info["tempo_contato"]):
			if not pega and carga != "":
				if pilha != null:
					pilha.itens.append(carga)
					pilha.queue_redraw()
				carga = ""
			elif pega and carga == "":
				if pilha == null:
					carga = "caixa"
				elif pilha.itens.is_empty():   # outro levou o último
					clip = "carga_andar"
					return
				else:
					carga = pilha.itens.pop_back()
					pilha.queue_redraw()
		if relogio >= float(info["duracao"]):
			relogio = 0.0
			clip = "carga_andar"
			passo += 1

	func andando() -> bool:
		return not parado and ocupada() and rota[passo][0] in ["andar", "prancha"]

	## Leva a figura para a tela: o nó, o corpo e o morador de verdade.
	func mostra() -> void:
		visible = presente and not alto
		if visible:
			position = at
			queue_redraw()
		var camada := 4 if visible and atravessa <= 0.0 and cena.visible else 0
		if pessoa != null:
			pessoa.position = at
			pessoa._body.collision_layer = camada
		elif _corpo.collision_layer != camada:
			_corpo.collision_layer = camada

	func _draw() -> void:
		draw_rect(Rect2(-7, -2, 14, 4), Color(.01, .025, .03, .22))
		draw_rect(Rect2(-5, -3, 10, 6), Color(.01, .025, .03, .14))
		if pessoa != null and pessoa.highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 17, 0, TAU, 24, Color("dcc28c"), 1)
			draw_set_transform(Vector2.ZERO)
		pinta(self)

	func pinta(canvas: CanvasItem) -> void:
		var anda := andando()
		if folha == "":
			var c := "carry_walk" if anda else "carry_idle"
			if not Moradores.has_clip(npc, c):
				c = "walk" if anda else "idle"
			Moradores.draw(canvas, npc, c, Moradores.walk_time(npc, andado) if anda else relogio, dir, tinta)
			return
		# Parado de mãos vazias por um instante: respira, em vez de congelar no passo.
		if carga == "" and quieto > .8 and Moradores.has_clip(npc, "idle"):
			Moradores.draw(canvas, npc, "idle", relogio, dir, tinta)
			return
		var info: Dictionary = Volumes.folhas[folha][1]["clipes"][clip]
		var quadros: Array = info["direcoes"][str(dir)]
		var i := 0
		if clip != "carga_andar":
			i = mini(int(relogio * 8.0), quadros.size() - 1)
		elif anda:
			i = int(fposmod(andado, PASSO_CICLO) / PASSO_CICLO * quadros.size()) % quadros.size()
		var f: Array = quadros[i]
		var mao: Array = info["carga"][str(dir)][i]
		var na_frente: bool = info["carga_na_frente"][str(dir)]
		if carga != "" and not na_frente:
			Volumes.pinta(canvas, carga, Vector2(mao[0], mao[1]), dir)
		canvas.draw_texture_rect_region(Volumes.folhas[folha][0], Rect2(Vector2(f[4], f[5]), Vector2(f[2], f[3])), Rect2(f[0], f[1], f[2], f[3]), tinta)
		if carga != "" and na_frente:
			Volumes.pinta(canvas, carga, Vector2(mao[0], mao[1]), dir)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	y_sort_enabled = true
	vaga = ship.arrive[ship.arrive.size() - 1]
	along = Objetos3D.heading_vector(ship.berth_heading)
	side = ship.lado_do_cais()
	rail = ponto(-38, 20, LIFT + 4)
	foot = ponto(-74, _borda(-74) + 14)
	on_quay = foot + side * 14.0
	cabecos = [ponto(118, _borda(118) + 6), ponto(-124, _borda(-124) + 6)]
	for lugar in cabecos:
		var cabeco := PortProp.new()
		cabeco.kind = "bollard"
		cabeco.tint = Color("797b65")
		cabeco.solid = false
		cabeco.position = lugar
		add_child(cabeco)
		if Bairros3D.on():
			Bairros3D.swap(cabeco)
	_prepara_rotas()


## Calcula ao montar o mundo os caminhos que não mudam, para a primeira chegada não engasgar.
func _prepara_rotas() -> void:
	ativa = true
	_adianta = true
	conves = null
	pilha_desce = _pilha(Vector2.ZERO, 1, false)
	pilha_sobe = _pilha(Vector2.ZERO, 1, false)
	pilha_fardos = _pilha(ponto(-84, 126), 1, false)
	pilha_caixas = _pilha(ponto(-138, 112), 3, false)
	_elenco()
	for n in gente + [pilha_desce, pilha_sobe, pilha_fardos, pilha_caixas]:
		n.free()
	gente.clear()
	_adianta = false
	ativa = false


## Ponto do cais: `a` px ao longo do navio (proa positiva), `s` px do navio para o cais, `alto` px acima da água.
func ponto(a: float, s: float, alto := 0.0) -> Vector2:
	return vaga + along * a + side * s - Vector2(0, alto)


func _borda(a: float) -> float:
	for k in 200:
		if Objetos3D.over_floor(ponto(a, k)) and Objetos3D.over_floor(ponto(a, k + 10)):
			return float(k)
	return 60.0


func ponto_prancha(k: float) -> Vector2:
	var erguida := rail + (foot - rail).normalized() * 16.0 + Vector2(0, -20)
	return rail.lerp(erguida.lerp(foot, prancha), k)


func fora_da_tela(p: Vector2) -> bool:
	if _adianta:
		return true
	var view := get_viewport()
	var tela := view.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, view.get_visible_rect().size)
	return not tela.grow_individual(48, 24, 48, 72).has_point(p)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group("player") as Node2D
		if _hero == null:
			return
	_confere_voltas()
	_segue_retardatarios(delta)
	var longe := _hero.global_position.distance_to(on_quay)
	if not ativa:
		if not recolhido and longe < PERTO and ship.state in ["arriving", "docked"]:
			abre()
		return
	if longe > LONGE or ship.state == "away":
		fecha()
		return
	if _adianta:
		_adiantar(longe)
		return
	avanca(delta)


## Monta a cena do navio que chega ou, já atracado, adianta até o momento da escala.
func abre() -> void:
	_limpa_retardatarios()
	ativa = true
	ciclo += 1
	_rng.seed = ciclo
	t = -1.0
	recolhe = -1.0
	prancha = 0.0
	cordas = [0.0, 0.0]
	corda_firme = 0.0
	_vela = 0.0
	_vela_arte = ""
	_reserva.clear()
	_vizinhos = [_hero]
	for morador in get_tree().get_nodes_in_group("townsfolk"):
		if morador.position.distance_to(on_quay) < 420.0:
			_vizinhos.append(morador)
	conves = Conves.new()
	conves.cena = self
	conves.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(conves)
	pilha_desce = _pilha(ponto(-4, 4, LIFT), 1, false)
	pilha_sobe = _pilha(ponto(-20, 6, LIFT), 3, false)
	pilha_fardos = _pilha(ponto(-84, 126), 1, true)
	pilha_caixas = _pilha(ponto(-138, 112), 3, true)
	pilha_desce.itens.assign(["fardo", "fardo", "fardo", "fardo"])
	_adianta = ship.state == "docked"
	visible = not _adianta
	_elenco()
	if _adianta:
		pilha_caixas.itens.assign(["caixa", "caixa"])
		t = 0.0
		return
	_embarca_todos(vaga)
	_navega()


## Encerra: devolve os estivadores, solta quem ainda está à vista para sair a pé e apaga o resto.
func fecha() -> void:
	for id in pessoas:
		solta(pessoas[id])
	for g in gente:
		if g.presente and not g.alto and visible and not fora_da_tela(g.at):
			if g.rota.is_empty() or g.rota[-1][0] != "some":
				g.rota = _caminho(g.at, PortLayout.iso(SAIDAS[0])) + [["some"]]
				g.passo = 0
			_retardatarios.append(g)
		else:
			g.queue_free()
	gente.clear()
	for p in [pilha_fardos, pilha_caixas]:
		if p.itens.is_empty() or fora_da_tela(p.at):
			p.queue_free()
		else:
			_retardatarios.append(p)
	for n in [pilha_desce, pilha_sobe, conves]:
		n.queue_free()
	_a_bordo.clear()
	_reserva.clear()
	_adianta = false
	visible = true
	ativa = false


func _segue_retardatarios(delta: float) -> void:
	for n in _retardatarios.duplicate():
		if n is Gente and n.ocupada():
			n.advance(delta)
			n.mostra()
		if fora_da_tela(n.at):
			_retardatarios.erase(n)
			n.queue_free()


func _limpa_retardatarios() -> void:
	for n in _retardatarios:
		n.queue_free()
	_retardatarios.clear()


func _pilha(at: Vector2, dir: int, no_cais: bool) -> Pilha:
	var p := Pilha.new()
	p.at = at
	p.position = at
	p.dir = dir
	p.visible = no_cais   # a do convés é pintada pelo Conves
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	return p


## Variação pequena por escala, para duas não saírem iguais.
func _j(x: float, folga: float) -> float:
	return x + _rng.randf_range(-folga, folga)


## Tarefas de andar por chão livre, em volta do cenário (port_life.gd Paths), com as rotas guardadas.
func _caminho(de: Vector2, ate: Vector2) -> Array:
	var chave := [de.round(), ate.round()]
	if not _rotas.has(chave):
		_rotas[chave] = nav.route(de, ate)
	var out: Array = []
	for p in _rotas[chave]:
		out.append(["andar", p])
	return out


func _figura(folha: String, npc: String, speed: float, at: Vector2, rota: Array) -> Gente:
	var g := Gente.new()
	g.cena = self
	g.folha = folha
	g.npc = npc
	g.speed = _j(speed, speed * .1)
	g.at = at
	g.rota = rota
	gente.append(g)
	return g


func _elenco() -> void:
	gente.clear()
	var proa := ponto(50, 4, LIFT)
	var leme := ponto(-28, 15, LIFT)
	_figura("marinheiro_carga", "marinheiro", 38.0, proa, _rota_marinheiro(6.0, .3, on_quay - along * 26.0 + side * 6.0, proa))
	_figura("marinheiro_carga", "marinheiro", 34.0, leme, _rota_marinheiro(9.0, .6, on_quay - along * 26.0 + side * 24.0, leme)).tinta = Color(.94, .96, 1.0)
	var curvas := [ponto(-168, 158), ponto(-112, 178)]
	var i := 0
	for id in pessoas:
		var p: Node2D = pessoas[id]
		if not p.get_meta("em_missao", false):
			_estivador(id, p, 40.0 - i * 4.0, curvas[i], .3 * (i + 1))
		i += 1
	# Passageiros: dois descem e vão embora a pé; dois chegam a pé e sobem antes de a prancha recolher.
	var corredor := ponto(-12, 30, LIFT)
	var pe := on_quay + side * 8.0 + along * 10.0
	for d in [["peregrina", 14.0, ponto(10, 12, LIFT), 26.0, ponto(-104, 178), 0], ["caravaneiro", 22.0, ponto(24, -6, LIFT), 31.0, ponto(-60, 200), 1]]:
		_figura("", d[0], d[3], d[2], [["alto", true], ["desde", _j(d[1], 1.0)], ["pega", "prancha"], ["andar", corredor], ["andar", rail],
			["prancha", 1.0], ["alto", false], ["andar", pe], ["solta", "prancha"], ["livre"]] + _caminho(pe, d[4]) + _caminho(d[4], PortLayout.iso(SAIDAS[d[5]])) + [["some"]])
	for e in [["velho", 40.0, 21.0, ponto(-104, 92), ponto(16, 14, LIFT), 1], ["aguadeira", 42.0, 28.0, ponto(-38, 98), ponto(28, -4, LIFT), 0]]:
		_embarque(e[0], e[1], e[2], e[3], e[4], PortLayout.iso(SAIDAS[e[5]]))
	for g in gente:
		if g.rota[0][0] == "alto":
			g.alto = true
		add_child(g)


## Do posto ao fardo do convés, desce, larga no cais, pega uma caixa, sobe, larga no convés; duas viagens e volta ao posto.
func _rota_marinheiro(inicio: float, pausa: float, espera_em: Vector2, posto: Vector2) -> Array:
	var fardos := pilha_fardos.at
	var caixas := pilha_caixas.at
	var r: Array = [["alto", true], ["desde", _j(inicio, 1.0)]]
	for k in 2:
		r += [["pega", "conves_sai"], ["andar", pilha_desce.at + Vector2(7, 2)], ["solta", "conves_entra"], ["pegar", 5, pilha_desce],
			["pega", "prancha"], ["andar", rail], ["solta", "conves_sai"], ["prancha", 1.0], ["alto", false], ["andar", on_quay],
			["solta", "prancha"], ["andar", fardos + along * 34.0 - side * 10.0], ["pega", "fardos_mar"], ["andar", fardos + along * 10.0 - side * 3.0],
			["colocar", 1, pilha_fardos], ["pausa", maxf(0.0, _j(pausa, .2))], ["pega", "caixas_mar"], ["solta", "fardos_mar"],
			["andar", caixas + along * 10.0 - side * 4.0], ["pegar", 3, pilha_caixas], ["andar", espera_em], ["solta", "caixas_mar"],
			["pega", "prancha"], ["andar", foot], ["alto", true], ["prancha", 0.0], ["andar", rail - along * 6.0],
			["pega", "conves_entra"], ["andar", pilha_sobe.at + Vector2(7, 2)], ["solta", "prancha"], ["colocar", 5, pilha_sobe]]
	return r + [["andar", posto], ["solta", "conves_entra"]]


## O morador de verdade: enquanto o navio chega, traz a primeira caixa; depois troca fardos por caixas.
func _estivador(id: String, p: Node2D, speed: float, curva: Vector2, pausa: float) -> void:
	var casa: Vector2 = p.stops.filter(func(s): return s["act"] == "drop")[0]["at"]
	var fardos := pilha_fardos.at - along * 10.0 + side * 7.0
	var caixas := pilha_caixas.at - along * 10.0 + side * 6.0
	var traz: Array = [["colocar", 7, null], ["pegar", 7, null]] + _caminho(casa, curva) + [["pega", "caixas_terra"], ["andar", caixas], ["colocar", 3, pilha_caixas]]
	var leva: Array = [["pausa", pausa], ["pega", "fardos_terra"], ["solta", "caixas_terra"], ["andar", fardos], ["pegar", 1, pilha_fardos],
		["andar", curva + along * 14.0 + side * 12.0], ["solta", "fardos_terra"]] + _caminho(curva + along * 14.0 + side * 12.0, casa)
	var espera: Array = [["solta", "caixas_terra"], ["andar", curva], ["desde", 12.0], ["pega", "caixas_terra"]]
	var g: Gente
	if _adianta:
		g = _figura(ESTIVADORES[id], PARADO[id], speed, curva, espera.slice(2) + leva + traz.duplicate(true) + leva.duplicate(true) + [["colocar", 7, null]])
	else:
		g = _figura(ESTIVADORES[id], PARADO[id], speed, p.position, _caminho(p.position, casa) + traz + espera + leva + traz.duplicate(true) + leva.duplicate(true) + [["colocar", 7, null]])
		g.carga = "caixa" if p.carrying else ""
		_assume(g, p)
	g.set_meta("morador", id)


## Quem embarca já vem a caminho, fora da tela, e chega perto da prancha em `chega` s. Se Senu estaria vendo o
## ponto de partida, começa mais longe; sem lugar escondido, não vem desta vez.
func _embarque(npc: String, chega: float, speed: float, ate: Vector2, posto: Vector2, origem: Vector2) -> void:
	var vem := PackedVector2Array([origem])
	for job in _caminho(origem, ate):
		vem.append(job[1])
	var falta := speed * chega
	var de := vem.size() - 1
	var at := vem[de]
	while de > 0 and (falta > 0.0 or not fora_da_tela(at)):
		var trecho := at.distance_to(vem[de - 1])
		var anda := minf(maxf(falta, 24.0), trecho)
		at = at.move_toward(vem[de - 1], anda)
		falta -= anda
		if at.is_equal_approx(vem[de - 1]):
			de -= 1
	if not fora_da_tela(at):
		return
	var rota: Array = [["desde", 0.0]]
	for p in vem.slice(de):
		rota.append(["andar", p])
	_figura("", npc, speed, at, rota + [["pega", "prancha"], ["andar", foot], ["alto", true], ["prancha", 0.0], ["andar", rail],
		["solta", "prancha"], ["andar", ponto(-12, 30, LIFT)], ["andar", posto]])


## A figura passa a conduzir o morador: mesma posição, colisão e conversa; quem desenha é ela.
func _assume(g: Gente, p: Node2D) -> void:
	g.pessoa = p
	p.set_meta("cais_vivo", self)
	p.set_physics_process(false)
	p.self_modulate.a = 0.0


## Devolve um estivador à rotina de sempre, de onde está e com o que tem na mão.
func solta(p: Node2D) -> void:
	for g in gente:
		if g.pessoa == p:
			g.pessoa = null
			for lugar in _reserva.keys():
				if _reserva[lugar] == g:
					_reserva.erase(lugar)
			gente.erase(g)
			p.carrying = g.carga != ""
			_volta(p)
			g.queue_free()
			break
	if p.has_meta("cais_vivo"):
		p.remove_meta("cais_vivo")
		p.self_modulate.a = 1.0
		p._body.collision_layer = 4
		p.set_physics_process(true)
		p.queue_redraw()


## Próxima parada pelo caminho livre a partir daqui; a rota do catálogo volta assim que ele chega.
func _volta(p: Node2D) -> void:
	var qual := "drop" if p.carrying else "ship"
	for k in p.stops.size():
		if p.stops[k]["act"] == qual:
			_voltas.append([p, p.stops[k], p.stops[k]["path"]])
			p.stops[k]["path"] = nav.route(p.position, p.stops[k]["at"])
			p._stop = k
			p._waypoint = 0
			p._acting = false
			p._clock = 0.0
			return


func _confere_voltas() -> void:
	for v in _voltas.duplicate():
		if v[0]._acting or not is_same(v[0].stops[v[0]._stop], v[1]) or v[0].has_meta("cais_vivo"):
			v[1]["path"] = v[2]
			_voltas.erase(v)


## Ainda há quem traga volume para esta pilha?
func vem_mais(pilha: Pilha) -> bool:
	for g in gente:
		for k in range(g.passo, g.rota.size()):
			if g.rota[k][0] == "colocar" and g.rota[k][2] == pilha and (g.carga != "" or k > g.passo):
				return true
	return false


## Escala já em andamento: roda a cena escondida até alcançar o relógio do navio, um pouco por quadro.
func _adiantar(longe: float) -> void:
	var passos := 40 if longe > 480.0 else 4000
	var alvo: float = ship._clock if ship.state == "docked" else INF
	while passos > 0 and t < alvo and ship.state == "docked" and recolhe < 0.0:
		_simula(PASSO)
		passos -= 1
	if t < alvo and recolhe < 0.0 and ship.state == "docked":
		return
	if ship.state != "docked":   # partiu antes de a cena ficar pronta: fica para a próxima escala
		fecha()
		return
	_adianta = false
	visible = true
	for g in gente:
		if g.has_meta("morador"):
			_assume(g, pessoas[g.get_meta("morador")])
	_mostra()


func avanca(delta: float) -> void:
	_luta += delta
	if _luta > .25:
		_luta = 0.0
		_olha_em_volta()
	match ship.state:
		"docked":
			_simula(delta)
		"arriving":
			for g in gente:
				if not g.alto:
					g.advance(delta)
			_navega()
		_:
			if t >= 0.0:
				_partida()
			for g in gente:
				if not g.alto:
					g.advance(delta)
			_vela = maxf(0.0, _vela - delta)
			_navega()
	_mostra()


## Um passo com o navio na vaga.
func _simula(dt: float) -> void:
	if t < 0.0:   # acabou de encostar: todos no lugar exato
		_navega()
		t = 0.0
		_vela = 1.2
		_vela_arte = Objetos3D.trade_art("arriving", ship.berth_heading)
	t += dt
	_vela = maxf(0.0, _vela - dt)
	if recolhe < 0.0:
		cordas = [clampf((t - .5) / 2.0, 0, 1), clampf((t - 1.5) / 2.0, 0, 1)]
		corda_firme = clampf((t - 3.0) / 1.5, 0, 1)
		prancha = clampf((t - 4.0) / 3.0, 0, 1)
		if t > 20.0 and (t > LIMITE or gente.all(func(g): return g.livre or not g.ocupada() or g.has_meta("morador"))):
			recolhe = 0.0
			ship._clock = ship.dock_time - RECOLHE
		else:
			ship._clock = minf(ship._clock, ship.dock_time - RECOLHE)
	else:
		recolhe += dt
		prancha = 1.0 - clampf(recolhe / 3.0, 0, 1)
		corda_firme = 1.0 - clampf(recolhe - 2.5, 0, 1)
		var solta_corda := 1.0 - clampf((recolhe - 3.5) / 2.0, 0, 1)
		cordas = [solta_corda, solta_corda]
	for g in gente.duplicate():
		g.advance(dt)


func _partida() -> void:
	t = -1.0
	prancha = 0.0
	cordas = [0.0, 0.0]
	_vela = 1.2
	_vela_arte = Objetos3D.trade_art("docked", ship.berth_heading)
	_embarca_todos(ship.position)


## Guarda onde cada um está no convés, para girar e andar junto com o navio.
func _embarca_todos(navio: Vector2) -> void:
	_a_bordo.clear()
	for n in [pilha_desce, pilha_sobe] + gente.filter(func(g): return g.alto):
		_a_bordo[n] = [n.at - navio + Vector2(0, LIFT), n.dir]


func _navega() -> void:
	var giro: int = Objetos3D.HEADINGS[ship.heading] - Objetos3D.HEADINGS[ship.berth_heading]
	for n in _a_bordo:
		if not is_instance_valid(n):
			continue
		var no_chao := Vector2(_a_bordo[n][0].x, _a_bordo[n][0].y * 2.0).rotated(-deg_to_rad(giro))
		n.at = ship.position + Vector2(no_chao.x, no_chao.y * .5 - LIFT)
		n.dir = posmod(int(_a_bordo[n][1]) - giro / 45, 8)


func _mostra() -> void:
	for g in gente:
		g.mostra()
	conves.position = ship.position + Vector2(0, 1)
	conves.modulate.a = ship.modulate.a
	conves.queue_redraw()


## Luta perto de um estivador, ou missão que o usa: ele volta à rotina.
func _olha_em_volta() -> void:
	for id in pessoas:
		var p: Node2D = pessoas[id]
		if not p.has_meta("cais_vivo"):
			continue
		if p.get_meta("em_missao", false):
			solta(p)
			continue
		for inimigo in get_tree().get_nodes_in_group("enemies"):
			if inimigo is Node2D and inimigo.position.distance_to(p.position) < LUTA and not inimigo.get("dead") and int(inimigo.get("state")) != 0:
				solta(p)
				break


func pinta_conves(c: Node2D) -> void:
	var o := c.position
	if _vela > 0.0 and ship.heading == ship.berth_heading:
		# A vela muda em três passos: a arte de antes, só acima do convés, sumindo por cima do navio.
		var arte: Dictionary = Objetos3D.entry(_vela_arte)
		if not arte.is_empty():
			var pivo := Vector2(arte["pivot"])
			var cima := Vector2(arte["texture"].get_width(), pivo.y - 46.0)
			c.draw_texture_rect_region(arte["texture"], Rect2(Vector2(0, -1) - pivo, cima), Rect2(Vector2.ZERO, cima), Color(1, 1, 1, .66 if _vela > .6 else .33))
	if prancha > 0.0:
		_pinta_prancha(c, rail - o, ponto_prancha(1.0) - o)
	var de := [ponto(50, 4, LIFT) - Vector2(0, 12), ponto(-50, 2, LIFT) - Vector2(0, 12)]
	for i in 2:
		_pinta_corda(c, de[i] - o, cabecos[i] - Vector2(0, 7) - o, cordas[i])
	var todos: Array = [pilha_desce, pilha_sobe] + gente.filter(func(g): return g.alto and g.presente)
	todos.sort_custom(func(a, b): return a.at.y < b.at.y)
	for n in todos:
		c.draw_set_transform((n.at - o).round())
		n.pinta(c)
	c.draw_set_transform(Vector2.ZERO)


func _pinta_prancha(c: Node2D, a: Vector2, b: Vector2) -> void:
	var n := (b - a).orthogonal().normalized() * 6.0
	c.draw_colored_polygon(PackedVector2Array([a - n, a + n, b + n, b - n]), Color("7a5432"))
	for k in 3:
		var tabua := n * (-.34 + .34 * k)
		c.draw_line(a + tabua, b + tabua, Color("5e4026"), 1.0)
	c.draw_line(a - n, b - n, Color("3a2716"), 1.0)
	c.draw_line(a + n, b + n, Color("9a7248"), 1.0)
	for k in [.33, .7]:
		var p := a.lerp(b, k)
		c.draw_line(p - n * 1.15, p + n * 1.15, Color("3a2716"), 2.0)
		c.draw_line(p - n * 1.15 + Vector2(0, -1), p + n * 1.15 + Vector2(0, -1), Color("a57c4e"), 1.0)


## Corda do costado ao cabeço, com barriga que diminui quando firma.
func _pinta_corda(c: Node2D, a: Vector2, cabeco: Vector2, fora: float) -> void:
	if fora <= 0.0:
		return
	var b := a.lerp(cabeco, fora)
	var barriga := lerpf(14.0, 5.0, corda_firme) - (1.0 - fora) * 10.0
	var pontos := PackedVector2Array()
	for k in 13:
		var s := k / 12.0
		pontos.append(a.lerp(b, s) + Vector2(0, barriga * 4.0 * s * (1.0 - s)))
	c.draw_polyline(pontos, Color("2a1d12"), 3.0)
	c.draw_polyline(pontos, Color("b8996a"), 1.0)
