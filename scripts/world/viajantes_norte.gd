extends Node
## Viajantes nas três estradas do norte (docs/CONTINENTE_NORTE.md): camelos montados, condutores com carga e andarilhos, chegando e saindo.
## Pedido do Kauã em 22/12/2026. Só visual: sem corpo, sem conversa, sem missão e sem save. Nascem e somem fora da tela.
## O nó mora em continente_norte.gd; cada viajante entra no mundo ordenado por profundidade, como as peças da saída.
## Desligar: project.godot [nono_veu] arte_3d2d/viajantes_norte=false ou "-- --sem-viajantes".
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Sheet = preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const DIR := "res://assets/sprites/viajantes_norte_v1/"
const PERTO := 900.0         # px do Senu até a saída para a estrada acordar
const LONGE := 1200.0        # e para tudo sumir, bem fora da tela
const ALERTA := 560.0        # inimigo atento até aqui: ninguém entra na cena
const ESPERA := 100.0        # px de chão antes do vão: quem espera fica aqui, já na faixa dele
const LENTO := 14.0         # px/s, passo mais curto de quem ainda não tem a vez: chega quando o vão vaga, em vez de parar
const FREIO := 45.0          # px/s², arrancar e parar sem tranco
## Pontos em px do mundo, de longe até dentro do Porto. `fora` é quantos ficam antes do muro; a passagem vai de fora-2 a fora+1.
const ESTRADAS := {
	"alexandria": {"fora": 9, "pausa": Vector2(9, 22), "limite": 2, "pontos": [Vector2(1448, -1386), Vector2(1513, -1321), Vector2(1600, -1246), Vector2(1658, -1161), Vector2(1706, -1076), Vector2(1720, -1026), Vector2(1718, -991), Vector2(1710, -961), Vector2(1697, -944),
		Vector2(1663, -927), Vector2(1623, -908), Vector2(1590, -886), Vector2(1556, -861), Vector2(1498, -844), Vector2(1416, -796), Vector2(1404, -736), Vector2(1446, -676), Vector2(1498, -586), Vector2(1438, -508), Vector2(1348, -451), Vector2(1248, -391), Vector2(1168, -351)],
		# Gente a pé e mercadores. Ninguém montado: o cavaleiro não passa por baixo da verga.
		"grupos": [[3, ["mascate"]], [3, ["viajante"]], [2, ["mascate", "viajante"]], [2, ["andarilho"]], [2, ["condutor", "camelo_carga"]], [1, ["viajante", "andarilho"]]]},
	"caravanas": {"fora": 9, "pausa": Vector2(8, 20), "limite": 2, "pontos": [Vector2(3732, -716), Vector2(3602, -641), Vector2(3442, -544), Vector2(3272, -451), Vector2(3192, -394), Vector2(3148, -350), Vector2(3134, -304), Vector2(3098, -276), Vector2(3064, -258),
		Vector2(3051, -242), Vector2(3056, -216), Vector2(3050, -156), Vector2(3024, -91), Vector2(3002, -16), Vector2(2932, 44), Vector2(2792, 56), Vector2(2642, 70), Vector2(2462, 78), Vector2(2312, 89), Vector2(2208, 96), Vector2(2112, 144)],
		"grupos": [[3, ["camelo_montado"]], [3, ["condutor", "camelo_carga"]], [2, ["condutor", "camelo_carga", "camelo_carga"]], [2, ["camelo_montado", "camelo_deserto"]], [1, ["mascate"]], [1, ["camelo_montado", "camelo_carga"]]]},
	"deserto": {"fora": 10, "pausa": Vector2(40, 90), "limite": 1, "pontos": [Vector2(-2428, -489), Vector2(-2198, -419), Vector2(-2008, -369), Vector2(-1868, -330), Vector2(-1803, -325), Vector2(-1746, -306), Vector2(-1678, -272), Vector2(-1610, -242), Vector2(-1563, -220), Vector2(-1520, -220),
		Vector2(-1496, -210), Vector2(-1458, -190), Vector2(-1388, -222), Vector2(-1313, -230), Vector2(-1248, -252), Vector2(-1186, -292), Vector2(-1103, -332), Vector2(-968, -359), Vector2(-808, -352), Vector2(-678, -326), Vector2(-448, -264)],
		# Quase vazia: um andarilho de vez em quando, e mais raro um cavaleiro do deserto.
		"grupos": [[5, ["andarilho"]], [1, ["camelo_deserto"]]]}}
var game: Node
var layout: Node
var actors: Node2D
var rng := RandomNumberGenerator.new()
var estradas := {}           # nome -> Estrada
var grupos: Array[Grupo] = []
var alerta := false
var _portao := {}            # peça fechada, peça da frente e quadros do portão de Alexandria
var _abre := 0.0
var _tique := 0.0


## Um viajante: só desenha. O passo segue a distância andada, então o pé não escorrega.
class Viajante extends Node2D:
	static var folhas := {}
	var nome := ""
	var camelo := false
	var guia: Viajante       # quem segura a corda, no caso do camelo de carga
	var puxa: Viajante       # o camelo de carga, no caso do condutor
	var ao_lado := 0.0       # quanto o condutor anda ao lado da linha do camelo, à direita de quem viaja
	var junto := 0.0         # o que não encolhe na passagem do muro
	var atras := 0.0         # quanto vem atrás do primeiro do grupo, em px de chão
	var lado := 0.0          # posição na largura da estrada
	var desvio := 0.0        # o quanto saiu da linha para não passar por dentro do Senu
	var escolha := 0.0
	var olhar := 1
	var passo := 0.0
	var andando := false
	var _rumo := Vector2.ZERO
	var _tempo := 0.0
	var _quadro := -1
	var _apoio := PackedFloat32Array()
	var _sombra := PackedFloat32Array()   # a sombra fica no meio dos dois pés, não no pé mais à frente

	static func folha(nome_: String):
		if not folhas.has(nome_):
			var s = null
			if ResourceLoader.exists(DIR + nome_ + ".png") and FileAccess.file_exists(DIR + nome_ + ".json"): s = Sheet.new(DIR + nome_ + ".png", DIR + nome_ + ".json")
			folhas[nome_] = s
		return folhas[nome_]

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_to_group("viajantes_norte")
		camelo = nome.begins_with("camelo_")
		if camelo: return
		# O pivô do render é o meio dos pés; aqui a sola mais baixa de cada direção encosta na sombra.
		for clip in ["idle", "walk"]:
			for d in 8:
				var sola := 0.0
				for linha in folha(nome).clips[clip]["direcoes"][str(d)]: sola = maxf(sola, float(linha[5]) + float(linha[3]))
				_apoio.append(sola - 1.0)
				var solas: Array = folha(nome).clips[clip]["direcoes"][str(d)].map(func(linha: Array) -> float: return float(linha[5]) + float(linha[3]))
				solas.sort()
				_sombra.append(roundf(solas[solas.size() / 2] - sola))

	## Leva o viajante ao ponto novo. `achata` é quanto a tela encolhe a profundidade na câmera de cada arte.
	func mover(ponto: Vector2, delta: float) -> void:
		var antes := position
		position = ponto
		var foi := ponto - antes
		var chao := Vector2(foi.x, foi.y / (.5 if camelo else .70))
		var era := andando
		andando = chao.length() > .02
		_tempo += delta
		if andando:
			passo += chao.length()
			_rumo = _rumo.lerp(chao.normalized(), minf(1.0, delta * 9.0)) if _rumo != Vector2.ZERO else chao.normalized()
			virar(_rumo)
		if andando != era: _quadro = -1
		var agora := quadro()
		var par := guia if guia != null else puxa
		if agora != _quadro or par != null and andando:
			_quadro = agora
			queue_redraw()
			if is_instance_valid(par): par.queue_redraw()

	## Só troca de direção quando passa bem da metade do caminho: numa curva suave o desenho não fica trocando.
	func virar(rumo: Vector2, na_hora := false) -> void:
		if na_hora: _rumo = rumo.normalized()
		var falta := absf(angle_difference(olhar * PI / 4.0, rumo.angle()))
		if na_hora or falta > PI / 8.0 + .12:
			var novo := posmod(roundi(rumo.angle() / (PI / 4.0)), 8)
			if novo != olhar:
				olhar = novo
				_quadro = -1

	func clipe() -> String:
		return "walk" if andando else "idle"

	func quadro() -> int:
		var s = folha(nome)
		var volta := float(s.data["passada"])
		return s.frame_index(clipe(), fposmod(passo, volta) / volta * s.duration("walk") if andando else _tempo)

	func _draw() -> void:
		var s = folha(nome)
		var i := quadro()
		var largo := 22.0 if camelo else 8.0
		var baixo := 0.0 if camelo else _sombra[olhar + (8 if andando else 0)]
		draw_rect(Rect2(-largo + 3, -3 + baixo, largo * 2 - 6, 6), Color(.015, .025, .03, .20))
		draw_rect(Rect2(-largo, -1 + baixo, largo * 2, 2), Color(.015, .025, .03, .20))
		var cel: Array = s.cel(clipe(), olhar, i)
		var recorte: Rect2 = cel[0]
		draw_texture_rect_region(s.atlas, Rect2(cel[1] - Vector2(0, 0.0 if camelo else _apoio[olhar + (8 if andando else 0)]), recorte.size), recorte)
		# A corda vai por cima dos dois: desenha quem está mais perto da câmera.
		if is_instance_valid(guia) and position.y >= guia.position.y: _corda(self, guia)
		elif is_instance_valid(puxa) and position.y > puxa.position.y: _corda(puxa, self)

	## Do cabresto até a mão do lado do camelo, em px do mundo.
	static func fio(carga: Viajante, condutor: Viajante) -> Array[Vector2]:
		var a: Array = folha(carga.nome).clips[carga.clipe()]["ancoras"][str(carga.olhar)][carga.quadro()]["focinho"]
		var dx := carga.position.x - condutor.position.x
		return [carga.position + Vector2(a[0], a[1]), condutor.position + Vector2(signf(dx) * 5.0 if absf(dx) > 6.0 else 0.0, -19)]

	func _corda(carga: Viajante, condutor: Viajante) -> void:
		var pontas := fio(carga, condutor)
		var de := pontas[0] - position
		var ate := pontas[1] - position
		var folga := Vector2(signf(de.x - ate.x) * 2.0 if absf(de.x - ate.x) < 10.0 else 0.0, 4.0)
		var n := maxi(1, ceili(maxf(absf(ate.x - de.x), absf(ate.y - de.y)) * 1.5))
		var antes := Vector2.INF
		for k in n + 1:
			var f := float(k) / n
			var p := (de.lerp(ate, f) + folga * sin(f * PI)).round()
			if p != antes: draw_rect(Rect2(p, Vector2.ONE), Color("261812"))
			antes = p


## Uma estrada em linha contínua, medida em px de chão (a tela achata a profundidade pela metade).
class Estrada:
	var nome := ""
	var dados := {}
	var pontos := PackedVector2Array()
	var soma := PackedFloat32Array()
	var entra := 0.0         # começo e fim da passagem no muro
	var sai := 0.0
	var fim := 0.0
	var meio := Vector2.ZERO
	var acordada := false
	var pausa := 0.0
	var ultimo := -1
	var sentido := 1
	var obstaculos: Array = []   # nós com blocks_ground_point perto da estrada
	var pedras := PackedVector2Array()
	var pronta := false
	var cabe := [PackedFloat32Array(), PackedFloat32Array()]   # largura livre à direita e à esquerda, a cada PASSO px
	const PASSO := 16.0

	func _init(nome_: String, dados_: Dictionary) -> void:
		nome = nome_
		dados = dados_
		var p: Array = dados["pontos"]
		var marcos := PackedInt32Array()
		for i in p.size() - 1:
			marcos.append(pontos.size())
			var a: Vector2 = p[maxi(i - 1, 0)]
			var d: Vector2 = p[mini(i + 2, p.size() - 1)]
			for k in 10: pontos.append((p[i] as Vector2).cubic_interpolate(p[i + 1], a, d, k / 10.0))
		pontos.append(p[-1])
		soma.append(0.0)
		for i in range(1, pontos.size()): soma.append(soma[i - 1] + chao(pontos[i] - pontos[i - 1]).length())
		fim = soma[-1]
		entra = soma[marcos[int(dados["fora"]) - 2]]
		sai = soma[marcos[int(dados["fora"]) + 1]]
		meio = ponto((entra + sai) * .5)

	static func chao(v: Vector2) -> Vector2:
		return Vector2(v.x, v.y * 2.0)

	func _trecho(s: float) -> int:
		return clampi(soma.bsearch(clampf(s, 0.0, fim)) - 1, 0, pontos.size() - 2)

	func ponto(s: float) -> Vector2:
		var i := _trecho(s)
		return pontos[i].lerp(pontos[i + 1], clampf((s - soma[i]) / maxf(soma[i + 1] - soma[i], .001), 0.0, 1.0))

	## Rumo no chão, de fora para dentro, amaciado para os dois lados não quebrarem na dobra.
	func rumo(s: float) -> Vector2:
		return chao(ponto(s + 12.0) - ponto(s - 12.0)).normalized()

	func no(s: float, lateral: float) -> Vector2:
		var r := rumo(s)
		return ponto(s) + Vector2(-r.y, r.x * .5) * lateral

	## Posição de alguém na largura da estrada, sem encostar no que há dos lados.
	func lateral(quem: Viajante, s: float, sentido_: int) -> float:
		var l := quem.lado * aberta(s) + quem.junto + quem.ao_lado * sentido_
		var lista: PackedFloat32Array = cabe[0 if l >= 0.0 else 1]
		if lista.is_empty(): return l
		var k := clampf(s / PASSO, 0.0, lista.size() - 1.001)
		return signf(l) * minf(absf(l), lerpf(lista[int(k)], lista[int(k) + 1], k - int(k)))

	## 0 dentro da passagem do muro, 1 na estrada aberta.
	func aberta(s: float) -> float:
		return smoothstep(0.0, 90.0, maxf(entra - s, s - sai))


## Quem viaja junto: uma posição na estrada e a distância de cada um até o primeiro.
class Grupo:
	var estrada: Estrada
	var gente: Array[Viajante] = []
	var s := 0.0
	var sentido := 1             # 1 entra no Porto, -1 sai
	var v := 0.0
	var ritmo := 28.0
	var cauda := 0.0
	var parado := 0.0
	var vez := false             # reservou o vão; só um grupo por vez, até o último passar da faixa de espera

	func onde(quem: Viajante) -> float:
		return s - sentido * quem.atras

	## Distância que falta até a passagem; negativa depois que o primeiro entrou.
	func falta() -> float:
		return estrada.entra - s if sentido > 0 else s - estrada.sai

	func na_passagem() -> bool:
		return falta() < 0.0 and not saiu()

	## Quanto o último já andou depois do vão.
	func depois() -> float:
		var ultimo := s - sentido * cauda
		return ultimo - estrada.sai if sentido > 0 else estrada.entra - ultimo

	## Em quantos segundos chega à faixa de espera e em quantos devolve o vão, no passo de sempre.
	func janela() -> Vector2:
		return Vector2(maxf(0.0, falta() - ESPERA), falta() + estrada.sai - estrada.entra + cauda + ESPERA) / ritmo

	## O último já passou do muro.
	func saiu() -> bool:
		var ultimo := s - sentido * cauda
		return ultimo > estrada.sai if sentido > 0 else ultimo < estrada.entra


static func on() -> bool:
	if "--sem-viajantes" in OS.get_cmdline_user_args() or not Arte3D2D.on("viajantes_norte"): return false
	for nome in ["camelo_montado", "camelo_deserto", "camelo_carga", "andarilho", "mascate", "viajante", "condutor"]:
		if not ResourceLoader.exists(DIR + nome + ".png") or not FileAccess.file_exists(DIR + nome + ".json"): return false
	return true


func _ready() -> void:
	name = "ViajantesNorte"
	rng.randomize()
	for nome: String in ESTRADAS: estradas[nome] = Estrada.new(nome, ESTRADAS[nome])


func _exit_tree() -> void:
	for g in grupos:
		for quem in g.gente: if is_instance_valid(quem): quem.queue_free()
	grupos.clear()


## O muro baixo também está pintado no chão: onde a estrada o cruza, entra um remendo de terra batida por cima. Só desenho.
func remendar(chao: Node2D) -> void:
	if not FileAccess.file_exists(DIR + "remendos.json"): return
	var cantos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "remendos.json"))
	for nome: String in cantos:
		var arquivo := DIR + "remendo_%s.png" % nome
		if not ResourceLoader.exists(arquivo): continue
		var terra := Sprite2D.new()
		terra.texture = load(arquivo)
		terra.centered = false
		terra.position = Vector2(cantos[nome][0], cantos[nome][1])
		terra.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chao.add_child(terra)


## O portão de Alexandria se abre quando alguém chega e fecha depois. A peça fechada é a de sempre.
func portao(fechado: Node2D, classe: GDScript) -> void:
	if fechado == null or not ResourceLoader.exists(DIR + "portao_2.png"): return
	var frente: Node2D = classe.new()
	frente.texture = load(DIR + "portao_frente.png")
	frente.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# A verga e a torre da direita ficam na frente de quem está no vão; a base e a outra torre, atrás.
	frente.pivot = fechado.pivot + Vector2(0, 34)
	frente.position = fechado.position + Vector2(0, 34)
	frente.visible = false
	frente.add_to_group("continente_norte")
	fechado.get_parent().add_child(frente)
	_portao = {"peca": fechado, "frente": frente, "quadros": [fechado.texture, load(DIR + "portao_1.png"), load(DIR + "portao_2.png")], "agora": 0}


func _process(delta: float) -> void:
	if game == null or actors == null or not is_instance_valid(game.player): return
	delta = minf(delta, .05)
	var senu: Vector2 = game.player.global_position
	_tique -= delta
	if _tique <= 0.0:
		_tique = .25
		_acordar(senu)
	if grupos.is_empty() and _abre <= 0.0: return
	var seen := visto()
	for i in range(grupos.size() - 1, -1, -1):
		_andar(grupos[i], delta, senu)
		if _pode_sumir(grupos[i], seen, senu): _tirar(i)
	_mexer_portao(delta)


func visto() -> Rect2:
	var port := get_viewport()
	return port.get_canvas_transform().affine_inverse() * port.get_visible_rect()


func _acordar(senu: Vector2) -> void:
	alerta = _perigo(senu)
	for estrada: Estrada in estradas.values():
		var longe := senu.distance_to(estrada.meio)
		if not estrada.acordada:
			if longe > PERTO: continue
			estrada.acordada = true
			_preparar(estrada)
			# Já havia movimento antes de o Senu chegar.
			if not alerta and (estrada.nome != "deserto" or rng.randf() < .5): nascer(estrada, true)
			estrada.pausa = _pausa(estrada)
		elif longe > LONGE:
			estrada.acordada = false
			for i in range(grupos.size() - 1, -1, -1): if grupos[i].estrada == estrada: _tirar(i)
			continue
		if alerta: continue
		estrada.pausa -= .25
		if estrada.pausa <= 0.0 and _quantos(estrada) < int(estrada.dados["limite"]):
			estrada.pausa = _pausa(estrada) if nascer(estrada) else 2.0


func _pausa(estrada: Estrada) -> float:
	return rng.randf_range(estrada.dados["pausa"].x, estrada.dados["pausa"].y)


func _quantos(estrada: Estrada) -> int:
	return grupos.filter(func(g: Grupo) -> bool: return g.estrada == estrada).size()


func _perigo(senu: Vector2) -> bool:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is VeilEnemy and not enemy.dead and enemy.state != VeilEnemy.State.WAIT and enemy.state != VeilEnemy.State.DEAD and enemy.global_position.distance_to(senu) < ALERTA: return true
	return false


## O que há em volta da estrada, lido uma vez, quando o Senu chega perto pela primeira vez.
func _preparar(estrada: Estrada) -> void:
	if estrada.pronta: return
	estrada.pronta = true
	var caixa := Rect2(estrada.pontos[0], Vector2.ZERO)
	for p in estrada.pontos: caixa = caixa.expand(p)
	caixa = caixa.grow(110.0)
	for no in actors.get_children():
		if not no is Node2D or not caixa.has_point(no.position) or not no.visible: continue
		var solido: bool = no.is_in_group("world_obstacles") and no.has_method("blocks_ground_point")
		if not solido and not no.is_in_group("continente_norte") and not no.is_in_group("porto_natural"): continue
		for k in range(0, estrada.pontos.size(), 6):
			if estrada.pontos[k].distance_squared_to(no.position) < 100.0 * 100.0:
				if solido: estrada.obstaculos.append(no)
				else: estrada.pedras.append(no.position)
				break
	_medir(estrada)


## Quanto a estrada tem de largura livre de cada lado, já amaciado para ninguém dar guinada.
func _medir(estrada: Estrada) -> void:
	var total := ceili(estrada.fim / Estrada.PASSO) + 1
	for lado in 2:
		var bruto := PackedFloat32Array()
		for k in total:
			var s := minf(k * Estrada.PASSO, estrada.fim)
			var perto: Array = estrada.obstaculos.filter(func(no) -> bool: return is_instance_valid(no) and no.position.distance_to(estrada.ponto(s)) < 160.0)
			var largura := 12.0
			for l: float in [16.0, 22.0, 28.0, 34.0, 40.0]:
				if l > 18.0 and estrada.aberta(s) < .35 or not _solto(estrada, s, l if lado == 0 else -l, perto): break
				largura = l
			bruto.append(largura)
		var menor := PackedFloat32Array()
		for k in total:
			var m := 99.0
			for j in range(maxi(k - 3, 0), mini(k + 4, total)): m = minf(m, bruto[j])
			menor.append(m)
		var liso := PackedFloat32Array()
		for k in total:
			var soma := 0.0
			for j in range(k - 3, k + 4): soma += menor[clampi(j, 0, total - 1)]
			liso.append(soma / 7.0)
		estrada.cabe[lado] = liso


func _solto(estrada: Estrada, s: float, lateral: float, perto: Array) -> bool:
	var p := estrada.no(s, lateral)
	if s > estrada.sai + 12.0 and not layout.tiles.has(Vector2i((PortLayout.unproject(p) + Vector2(.5, .5)).floor())): return false
	for no in perto: if no.blocks_ground_point(p, 5.0): return false
	if absf(lateral) > 22.0:
		for pedra in estrada.pedras: if Estrada.chao(pedra - p).length() < 26.0: return false
	return true


## Dá para pisar ali, saindo da linha da estrada? Na passagem do muro, nunca.
func livre(estrada: Estrada, s: float, lateral: float) -> bool:
	if estrada.aberta(s) < .35: return false
	var p := estrada.no(s, lateral)
	if s > estrada.sai:
		var tile := PortLayout.unproject(p)
		for canto in [Vector2(.2, 0), Vector2(-.2, 0), Vector2(0, .2), Vector2(0, -.2)]:
			if not layout.tiles.has(Vector2i((tile + canto + Vector2(.5, .5)).floor())): return false
	for no in estrada.obstaculos:
		if is_instance_valid(no) and no.blocks_ground_point(p, 9.0): return false
	for pedra in estrada.pedras:
		if Estrada.chao(pedra - p).length() < 22.0: return false
	return true


## Põe um grupo novo na estrada, sempre fora da tela. `ja_andava` sorteia um lugar qualquer do caminho até ali.
func nascer(estrada: Estrada, ja_andava := false, qual := -1, sentido := 0) -> bool:
	var lista: Array = estrada.dados["grupos"]
	if qual < 0:
		var total := 0
		for k in lista.size(): if k != estrada.ultimo or lista.size() == 1: total += int(lista[k][0])
		var sorte := rng.randi_range(1, total)
		for k in lista.size():
			if k == estrada.ultimo and lista.size() > 1: continue
			sorte -= int(lista[k][0])
			if sorte <= 0:
				qual = k
				break
	if sentido == 0:
		# Quase sempre alterna, mas às vezes dois seguidos vão para o mesmo lado.
		sentido = -estrada.sentido if rng.randf() < .7 else estrada.sentido
	var atras := PackedFloat32Array()
	var nomes: Array = lista[qual][1]
	var cauda := 0.0
	for k in nomes.size():
		if k > 0:
			var antes := String(nomes[k - 1]).begins_with("camelo_")
			var agora := String(nomes[k]).begins_with("camelo_")
			cauda += 98.0 if antes and agora else 48.0 if antes or agora else 24.0
		atras.append(cauda)
	var g := Grupo.new()
	g.estrada = estrada
	g.sentido = sentido
	g.cauda = cauda
	g.ritmo = rng.randf_range(25.0, 28.0) if nomes.any(func(n) -> bool: return String(n).begins_with("camelo_")) else rng.randf_range(27.0, 33.0)
	g.v = g.ritmo
	var seen := visto().grow(30.0)
	var s := estrada.entra - ESPERA - 10.0 if sentido > 0 else estrada.sai + ESPERA + 10.0
	while true:
		if sentido > 0 and s - cauda < 6.0 or sentido < 0 and s + cauda > estrada.fim - 6.0: return false
		var ok := true
		for a in atras: if aparece(estrada.ponto(s - sentido * a), seen): ok = false
		for outro in grupos:
			if outro.estrada == estrada and outro.sentido == sentido and absf(outro.s - s) < outro.cauda + cauda + 90.0: ok = false
		g.s = s
		if not _combina(g): ok = false
		if ok: break
		s -= sentido * 16.0
	if ja_andava:
		var ponta := cauda + 6.0 if sentido > 0 else estrada.fim - cauda - 6.0
		var alvo := lerpf(s, ponta, rng.randf_range(0.0, .6))
		var serve := true
		for a in atras: if aparece(estrada.ponto(alvo - sentido * a), seen): serve = false
		g.s = alvo
		if not serve or not _combina(g): g.s = s
	var leva: bool = nomes.size() > 1 and nomes[0] == "condutor"
	for k in nomes.size():
		var quem := Viajante.new()
		quem.nome = nomes[k]
		quem.atras = atras[k]
		quem.lado = (16.0 if cauda > 30.0 or String(nomes[0]).begins_with("camelo_") else 12.0) * sentido
		if k > 0 and not String(nomes[k]).begins_with("camelo_"): quem.lado += 10.0 * sentido
		if leva:
			# O condutor anda à direita do camelo, um pouco à frente da cabeça: não tapa a corda nem o bicho.
			quem.lado = 20.0 * sentido
			quem.junto = -6.0 * sentido
			if k == 1:
				quem.guia = g.gente[0]
				g.gente[0].puxa = quem
		quem.passo = rng.randf_range(0.0, 34.0)
		if leva and k == 0: quem.ao_lado = 20.0
		quem.position = estrada.no(g.onde(quem), estrada.lateral(quem, g.onde(quem), sentido))
		g.gente.append(quem)
		actors.add_child(quem)
		var r := estrada.rumo(g.onde(quem)) * sentido
		quem.virar(r if quem.camelo else Vector2(r.x, r.y * .5 / .70), true)
	grupos.append(g)
	estrada.ultimo = qual
	estrada.sentido = sentido
	return true


## Dois grupos em sentidos opostos só saem juntos se o segundo puder chegar ao muro, sem parar, depois que o primeiro passou.
func _combina(novo: Grupo) -> bool:
	for outro in grupos:
		if outro.estrada != novo.estrada or outro.sentido == novo.sentido or outro.depois() > ESPERA - 10.0: continue
		var antes := outro
		var segue := novo
		if not outro.vez and novo.janela().x < outro.janela().x:
			antes = novo
			segue = outro
		if segue.janela().x * segue.ritmo / LENTO < antes.janela().y + 1.0: return false
	return true


## O desenho mais alto (o cavaleiro) tem 80 px acima do pé.
static func aparece(p: Vector2, seen: Rect2) -> bool:
	return seen.intersects(Rect2(p - Vector2(46, 86), Vector2(92, 100)))


func _andar(g: Grupo, delta: float, senu: Vector2) -> void:
	var estrada := g.estrada
	var quer := g.ritmo
	# Fim da linha com alguém olhando: para e espera sair da tela.
	var resto := (estrada.fim - 4.0 - g.s) if g.sentido > 0 else (g.s - 4.0)
	quer = minf(quer, sqrt(maxf(0.0, 2.0 * FREIO * (resto - 1.0))))
	# Antes do muro: espera a passagem vagar, o portão abrir e o combate acabar.
	var falta := g.falta()
	_pedir_vez(g, falta)
	if not g.vez and falta > ESPERA:
		# Alguém vem do outro lado e passa primeiro: encurta o passo desde longe.
		for outro in grupos:
			if outro.estrada != estrada or outro.sentido == g.sentido or outro.depois() > ESPERA - 10.0: continue
			if outro.vez or outro.janela().x < g.janela().x: quer = minf(quer, maxf(LENTO, (falta - ESPERA) / maxf(outro.janela().y, .1)))
	if not g.vez and falta > -1.0: quer = minf(quer, sqrt(maxf(0.0, 2.0 * FREIO * (falta - ESPERA))))
	elif falta > -1.0 and _portao_fechado(estrada): quer = minf(quer, sqrt(maxf(0.0, 2.0 * FREIO * (falta - 16.0))))
	# Não encosta no grupo da frente que vai para o mesmo lado.
	for outro in grupos:
		if outro == g or outro.estrada != estrada or outro.sentido != g.sentido: continue
		var espaco := (outro.s - g.s) * g.sentido - outro.cauda - 60.0
		if (outro.s - g.s) * g.sentido > 0.0: quer = minf(quer, sqrt(maxf(0.0, 2.0 * FREIO * espaco)))
	for quem in g.gente: quer = minf(quer, _senu_na_frente(g, quem, delta, senu))
	g.v = move_toward(g.v, quer, FREIO * 1.6 * delta)
	if g.v < .6 and quer < .6: g.v = 0.0
	g.parado = g.parado + delta if g.v == 0.0 else 0.0
	g.s += g.sentido * g.v * delta
	for quem in g.gente:
		# Subindo para a esquerda, a cabeça do camelo taparia o condutor: ali ele anda na frente.
		if quem.puxa != null and g.v > 4.0:
			var pontas := Viajante.fio(quem.puxa, quem)
			# Na curva fechada a corda esticaria: ele volta para a linha do camelo.
			var estica := pontas[0].distance_to(pontas[1]) > 50.0
			quem.ao_lado = move_toward(quem.ao_lado, 0.0 if estica or quem.puxa.olhar == 5 else 24.0 if quem.puxa.olhar in [2, 6] else 20.0, (22.0 if estica else 10.0) * delta)
		var s := g.onde(quem)
		quem.mover(estrada.no(s, estrada.lateral(quem, s, g.sentido) + quem.desvio), delta)


## Reserva e devolve o vão. Quem vai para o mesmo lado passa junto; sentidos opostos só se cruzam na estrada aberta, cada um na sua faixa.
func _pedir_vez(g: Grupo, falta: float) -> void:
	if g.vez:
		if g.depois() > ESPERA - 10.0 or alerta and falta > 20.0: g.vez = false
	elif falta > -1.0 and falta < ESPERA + 24.0 and not alerta:
		for outro in grupos: if outro != g and outro.estrada == g.estrada and outro.sentido != g.sentido and outro.vez: return
		g.vez = true


func _portao_fechado(estrada: Estrada) -> bool:
	return estrada.nome == "alexandria" and not _portao.is_empty() and _abre < 1.0


## O Senu no caminho: dá a volta pelo lado livre; sem lado, espera ele sair. Devolve a velocidade que ainda cabe.
func _senu_na_frente(g: Grupo, quem: Viajante, delta: float, senu: Vector2) -> float:
	var estrada := g.estrada
	var s := g.onde(quem)
	var r := estrada.rumo(s)
	var ate := Estrada.chao(senu - quem.position)
	var frente := ate.dot(r) * g.sentido
	var lado := ate.dot(Vector2(-r.y, r.x))
	var folga := 30.0 if quem.camelo else 22.0
	if frente < -folga or frente > 90.0 or absf(lado) > folga + 4.0:
		quem.escolha = 0.0
		if g.v > 4.0 and frente < -folga or absf(lado) > folga + 40.0 or absf(frente) > 120.0: quem.desvio = move_toward(quem.desvio, 0.0, 12.0 * delta)
		return INF
	var base := estrada.lateral(quem, s, g.sentido)
	if quem.escolha == 0.0: quem.escolha = -signf(lado) if absf(lado) > 1.0 else 1.0
	for tentativa in 2:
		var alvo := quem.desvio + lado + quem.escolha * (folga + 6.0)
		if absf(alvo) < 70.0 and livre(estrada, s, base + alvo) and livre(estrada, s + g.sentido * 24.0, base + alvo):
			quem.desvio = move_toward(quem.desvio, alvo, 20.0 * delta)
			return g.ritmo if absf(lado) > folga * .7 else sqrt(maxf(0.0, 2.0 * FREIO * (frente - folga))) if frente > 0.0 else 0.0
		quem.escolha = -quem.escolha
	return sqrt(maxf(0.0, 2.0 * FREIO * (frente - folga))) if frente > 0.0 else INF


func _pode_sumir(g: Grupo, seen: Rect2, _senu: Vector2) -> bool:
	if not g.saiu(): return false
	for quem in g.gente: if aparece(quem.position, seen.grow(24.0)): return false
	return true


func _tirar(i: int) -> void:
	for quem in grupos[i].gente: if is_instance_valid(quem): quem.queue_free()
	grupos.remove_at(i)


func _mexer_portao(delta: float) -> void:
	if _portao.is_empty() or not is_instance_valid(_portao["peca"]): return
	var abrir := false
	for g in grupos:
		if g.estrada.nome == "alexandria" and (g.na_passagem() or g.vez and g.falta() > 0.0 and g.falta() < 80.0): abrir = true
	_abre = move_toward(_abre, 1.0 if abrir else 0.0, delta / .8)
	var agora := 0 if _abre < .12 else 1 if _abre < .75 else 2
	if agora == _portao["agora"]: return
	_portao["agora"] = agora
	_portao["peca"].texture = _portao["quadros"][agora]
	_portao["peca"].queue_redraw()
	_portao["frente"].visible = agora > 0
