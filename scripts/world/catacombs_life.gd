extends Node2D

## Vida das Catacumbas do Eco (docs/CATACUMBAS.md): aqui o eco vem antes. Pegadas que chegam
## antes de Senu, a sombra pintada no pedestal, a gota que cai depois do anel, o passo que sobe
## do poço, a mesa ainda quente, o choro atrás da grade, o pó na luz da Tumba e os bichos.
##
## Tudo mora neste módulo; catacombs.gd só chama build. Nada aqui tem colisão nem grava no
## save. Só trabalha com Senu dentro das Catacumbas e para junto com o jogo (pausa da árvore).
## Duas camadas: o chão (abaixo dos atores) e o ar (acima deles); mesa e pedestal são peças
## próprias na ordem por profundidade.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Ground = preload("res://scripts/world/catacombs_ground.gd")
const Threat = preload("res://scripts/world/fauna_threat.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const SenuView = preload("res://scripts/actors/senu_3d2d_view.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Sisters = preload("res://scripts/world/sisters_link.gd")
const LAMENT := preload("res://assets/audio/ambient/cata_lamento_loop.wav")
const WELL_STEP := preload("res://assets/audio/ambient/cata_poco_passo.wav")
const STEP := preload("res://assets/audio/ambient/cata_passo.wav")
const WINGS := preload("res://assets/audio/ambient/cata_morcego.wav")

const GOLD := Color("dcc28c")
const VIOLET := Color("8a7fb8")
const DUST := Color(.86, .82, .72)
const INK := Color(.06, .06, .10, .74)

## Pegadas: a cada STRIDE px andados, uma pegada a AHEAD px à frente, um pé de cada vez.
const STRIDE := 18.0
const AHEAD := [40.0, 58.0]
const PRINT_LIFE := 1.8
const PRINT_FADE := .35
const PRINT_ALPHA := .6
const MAX_PRINTS := 10
## Na Tumba não há pegadas no pó, nem as de Senu (texto "tombs"). Depois das Irmãs as dele ficam:
## um rastro atrás dos passos, que dura até ele sair das Catacumbas.
const NO_PRINTS := ["cata_tumba"]
const TOMB := "cata_tumba"
const MAX_STAYING := 90
## Antes das Irmãs do Eco, pelas alturas (y local) da descida à Tumba: com o lacre rompido o choro
## passa da grade para a frente de Senu; em HUSH_AT ele para no meio de um soluço; em TRAILS_AT duas
## trilhas de pegadas vêm do lado dos sarcófagos, sem ninguém, e param onde os corpos vão subir.
const LAMENT_DB := -15.0
const LAMENT_AHEAD := Vector2(4.0, 37.0)
const LAMENT_MOVES := 25.0
const HUSH_AT := 33.5
const TRAILS_AT := 34.5
const TRAIL_PATHS := [[Vector2(-1.6, 37.9), Vector2(2.6, 39.6)], [Vector2(-1.4, 44.0), Vector2(5.4, 39.6)]]
const TRAIL_SECONDS := 2.6
const SEEN := "cata_irmas_vistas"
## Chamas da Tumba e brilho do Selo durante a luta, se o encontro não pedir outros.
const FIGHT_FIRE := .4
const FIGHT_SEAL := .6
const SARCOPHAGI := [Vector2(-2.7, 37.3), Vector2(-2.7, 45.2)]
## Peças de leitura que mudam de texto com a vitória (Plan.TEXTS, "_after").
const CHANGED := ["lament", "tombs", "scripture"]
const LINEN := Color("b9ad8c")
## A lâmpada atrás do pedestal, para onde a sombra de Senu aponta (texto "shadow").
const LAMP := Vector2(36.0, 4.0)
const PEDESTAL := Vector2(39.0, 6.0)
const TABLE := Vector2(23.5, 5.4)
## Salas quietas onde só o pó se mexe na luz.
const DUST_ROOMS := ["cata_tumba", "cata_sombra", "cata_velado", "cata_nichos"]
## Salão das Duas Vozes: as duas cabeças e o ponto do chão para onde olham.
const MOUTHS := [Vector2(35.0, 26.0), Vector2(43.6, 18.9)]
const LISTEN := Vector2(39.6, 22.4)
## Gotas ao contrário: água rasa perto deste ponto do Nível Alagado.
const DRIP_AREA := Vector2(21.0, 23.0)
const DRIP_REACH := 5.0
const RING_LIFE := 1.4
const DROP_FALL := Vector2(.8, 1.2)
const DROP_END := 1.45
## O passo que sobe do poço: Senu parado perto do parapeito.
const WELL_NEAR := 3.6
const WELL_WAIT := .8
const WELL_OWED := 2.5
## Bichos, em tiles locais. Morcegos penduram na parede cheia do fundo mais perto do tile.
const SCARABS := [Vector2(22.2, 7.6), Vector2(27.6, 9.6), Vector2(19.8, 6.4), Vector2(2.8, 3.0), Vector2(10.0, 9.8),
	Vector2(-6.5, 11.6), Vector2(-19.4, 10.6)]
const BATS := [["cata_rotunda", Vector2(9.0, 0.0)], ["cata_nichos", Vector2(-11.0, -1.0)], ["cata_nichos", Vector2(-19.0, 6.0)]]
## Distância de fuga por nível de ameaça (fauna_threat.gd): parado, andando, correndo, atacando.
const SCARAB_FLEE := [34.0, 56.0, 80.0, 100.0]
const BAT_FLEE := [70.0, 110.0, 150.0, 190.0]
## Peças que ardem: [largura da base e altura mínima da chama, px abaixo do topo da figura].
const FIRES := {"sinos_braseiro": [Vector2(9, 9), 3.0], "sinos_braseiro_b": [Vector2(9, 9), 3.0],
	"soter_braseiro": [Vector2(9, 9), 3.0], "cata_lampada": [Vector2(4, 6), 1.0]}
## Pegadas no chão escuro (Nichos, Sombra, Velado): mais claras e mais fortes.
const DARK_FLOOR := .37
## O vulto que vem antes: Senu atravessa o chão por onde ainda vai passar. Raro e curto; nunca na
## Tumba (lá vive a sombra do Sheut) nem com inimigo acordado por perto.
const WRAITH_WAIT := Vector2(24.0, 40.0)
const WRAITH_SPEED := 58.0
const WRAITH_REACH := 170.0
const WRAITH_ALPHA := .36
const NO_WRAITH := ["cata_tumba"]
## A corrente de ar da Galeria dos Nichos: fiapos de pó rentes ao chão que correm pelos corredores
## do labirinto rumo ao Nous (o mesmo caminho das pegadas); depois dele, vagueiam.
const DRAFT_MAX := 16
const DRAFT_SPEED := .45
const DRAFT_NEAR := 7.0

var game: Node
var hero: Node2D
var ground: Node2D
var air: Node2D
var lament: AudioStreamPlayer2D
var room := ""
## Lidos pelo teste.
var prints: Array = []
var drops: Array = []
var scarabs: Array = []
var bats: Array = []
var shadow_reach := 0.0
var well_echoes := 0
var own_steps := 0
var _clock := 0.0
var _last_at := Vector2.INF
var _motion := Vector2.ZERO
var _travel := 0.0
var _foot := 1
var _serial := 0
var _guide := {}
var _obstacles: Array = []
var _obstacle_tick := 0.0
var _drip_tiles: Array[Vector2] = []
var _drip_wait := 1.5
var _motes: Array = []
var _mote_wait := 0.0
var _rings: Array = []
var _ring_wait := 2.0
var _still := 0.0
var _echoed := false
var _owed := 0.0
var _dust_lights: Array = []
var _fire_tiles := {}
var _entered_at := Vector2.INF
var _wraith_wait := 14.0
var wraith: Node2D
## Quantos vultos já passaram (lido pelo teste).
var wraiths := 0
## Fiapos de pó da corrente de ar (lido pelo teste).
var drafts: Array = []
## Irmãs do Eco. `trails` são as duas trilhas de antes da luta; `staying`, as pegadas de Senu na
## Tumba depois dela; `won` e `fighting`, o que se leu do save e do encontro (lidos pelos testes).
var trails: Array = []
var staying: Array = []
var won := false
var fighting := false
var lament_hushed := false
var _trail_rate := 0.0
var _trail_fade := 0.0
var _farewell := 0.0
var _farewell_owed := false
var _lament_ahead := false
var _lament_level := 1.0


## O nó desta partida, para o encontro das Irmãs (sisters_encounter.gd), ou null.
static func of(game_node) -> Node2D:
	return game_node.world_stage.get_node_or_null("CatacombsLife") as Node2D


static func build(game_node) -> Node2D:
	var life: Node2D = load("res://scripts/world/catacombs_life.gd").new()
	life.name = "CatacombsLife"
	life.game = game_node
	life.ground = game_node.get_meta("catacombs_ground")
	game_node.world_stage.add_child(life)
	return life


func _ready() -> void:
	z_index = -12
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	air = Node2D.new()
	air.name = "CatacombsAir"
	air.z_index = 3
	air.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	air.visible = false
	air.draw.connect(_draw_air)
	game.world_stage.add_child.call_deferred(air)
	lament = AudioStreamPlayer2D.new()
	lament.name = "ChoroDaGrade"
	lament.stream = LAMENT
	lament.bus = "Ambiente"
	lament.volume_db = LAMENT_DB
	lament.max_distance = 620.0
	lament.attenuation = 1.6
	lament.position = _grate()
	add_child(lament)
	for tile in ground.tiles:
		var local := Vector2(tile - Plan.ORIGIN)
		if ground.tiles[tile]["kind"] == "shallow" and local.distance_to(DRIP_AREA) <= DRIP_REACH:
			_drip_tiles.append(Vector2(tile))
	for light in Plan.LIGHTS + Plan.SECRET_LIGHTS + [[LAMP, 62.0]]:
		var where := Plan.room_at(Plan.at(light[0]))
		if where in DUST_ROOMS:
			_dust_lights.append([Layout.iso(Plan.at(light[0])), float(light[1]), where])
	_dress.call_deferred()


## Peças que precisam do resto montado: mesa, pedestal, luz da lâmpada e bichos.
func _dress() -> void:
	for block in Plan.BLOCKS:
		var rect: Rect2 = block[0]
		for kind in ["pedestal", "table"]:
			if rect.has_point(PEDESTAL if kind == "pedestal" else TABLE):
				var paint := TopPaint.new()
				paint.kind = kind
				paint.rect = rect
				paint.height = float(block[1])
				paint.life = self
				game.actors.add_child(paint)
	var lit := false
	for light in Plan.LIGHTS:
		lit = lit or (light[0] as Vector2).distance_to(LAMP) < .5
	if not lit:
		var pool = Ground.LightPool.new()
		pool.position = Layout.iso(Plan.at(LAMP))
		pool.radius = 62.0
		pool.shapes = ground._lit_shapes(LAMP, pool.position)
		game.world_stage.add_child(pool)
		pool.z_index = -14
	for prop in Plan.PROPS + Plan.SECRET_PROPS:
		if FIRES.has(prop[0]):
			_fire_tiles[Layout.iso(Plan.at(prop[1])).round()] = prop[1]
	_dress_niches()
	wraith = Wraith.new()
	wraith.name = "VultoQueVemAntes"
	game.actors.add_child(wraith)
	_refresh_obstacles()
	for home in SCARABS:
		var at := Layout.iso(Plan.at(home))
		if floor_ok(at):
			scarabs.append({"home": at, "at": at, "goal": at, "wait": randf_range(.5, 2.5), "state": "idle", "time": 0.0, "dir": Vector2.RIGHT})
	for bat in BATS:
		var anchor := _bat_anchor(bat[0], Plan.at(bat[1]))
		if anchor.x != INF:
			bats.append({"wall": anchor, "at": anchor + Vector2(0, -52), "state": "hang", "time": 0.0, "fade": 1.0, "vel": Vector2.ZERO})


## Galeria dos Nichos: nos nichos abertos dos blocos do labirinto (catacombs.gd, Block), um pano de
## linho que a corrente de ar balança ou um amuleto que pega a luz, alternados.
## Filhos do bloco, saem na mesma ordem por profundidade dele.
func _dress_niches() -> void:
	for node in game.actors.get_children():
		if node.get("niches") != true or int(node.get("number")) % 3 != 0:
			continue
		var number := int(node.get("number"))
		var faces := []
		if node.get("show_front"):
			faces.append([Vector2(-32, 0), Vector2(0, 16)])
		if node.get("show_side"):
			faces.append([Vector2(0, 16), Vector2(32, 0)])
		for index in range(faces.size()):
			var kind := posmod(number / 3 + index, 2)
			var niche := NicheLife.new()
			niche.name = "Nicho"
			niche.a = faces[index][0]
			niche.b = faces[index][1]
			niche.height = float(node.get("height"))
			niche.linen = kind == 0
			niche.phase = fposmod(number * 1.7 + index, TAU)
			niche.life = self
			node.add_child(niche)


## O meio da parede cheia do fundo (não a da esquerda) mais perto do tile, no chão.
func _bat_anchor(room_id: String, near: Vector2) -> Vector2:
	var chunk := ground.get_node_or_null("Sala_" + room_id)
	var best := Vector2.INF
	if chunk == null:
		return best
	var target := Layout.iso(near)
	for wall in chunk.walls:
		if not wall["full"] or wall["left"]:
			continue
		var middle: Vector2 = chunk.position + (wall["a"] + wall["b"]) * .5
		if best.x == INF or middle.distance_to(target) < best.distance_to(target):
			best = middle
	return best


# ---------------------------------------------------------------- relógio

func _process(delta: float) -> void:
	if not is_instance_valid(hero):
		hero = game.player if is_instance_valid(game.player) else null
		if hero == null:
			return
	var tile := Layout.unproject(hero.global_position)
	if not visible and not fighting and not _farewell_owed and trails.is_empty() and not Plan.has_point(tile):
		return
	# Antes de sair: quem morre na luta acorda numa torre, e a Tumba não pode ficar às escuras.
	_update_sisters(delta, tile)
	if not Plan.has_point(tile):
		if visible:
			_sleep()
		return
	if not visible:
		visible = true
		air.visible = true
		_last_at = Vector2.INF
	_clock += delta
	var here := Plan.room_at(tile)
	if here != "" and here != room:
		_entered_at = hero.global_position
	if here != "":
		room = here
	_obstacle_tick -= delta
	if _obstacle_tick <= 0.0:
		_refresh_obstacles()
	var step := _move(delta)
	_update_prints(delta, step)
	_update_shadow(delta, tile)
	_update_drops(delta)
	_update_well(delta)
	_update_fauna(delta)
	_update_wraith(delta)
	_update_drafts(delta)
	_update_lament(delta, tile)
	queue_redraw()
	air.queue_redraw()


## Senu saiu das Catacumbas: nada fica rodando nem soando.
func _sleep() -> void:
	visible = false
	air.visible = false
	prints.clear()
	drops.clear()
	_motes.clear()
	_rings.clear()
	trails.clear()
	staying.clear()
	shadow_reach = 0.0
	lament.stop()
	_farewell = 0.0
	if is_instance_valid(wraith):
		wraith.stop()


## Quanto Senu andou neste quadro (e a direção, suavizada).
func _move(delta: float) -> float:
	var at := hero.global_position
	var step := at.distance_to(_last_at) if _last_at.x != INF else 0.0
	if step > 40.0:
		# Viagem ou renascimento: a direção antiga não vale mais.
		step = 0.0
		_travel = 0.0
		_motion = Vector2.ZERO
	elif delta > 0.0 and _last_at.x != INF:
		_motion = _motion.lerp((at - _last_at) / delta, clampf(delta * 10.0, 0.0, 1.0))
	_last_at = at
	return step


func _refresh_obstacles() -> void:
	_obstacle_tick = 2.0
	_obstacles.clear()
	for node in get_tree().get_nodes_in_group("world_obstacles"):
		if node is Node2D and node.has_method("blocks_ground_point") and Plan.has_point(Layout.unproject(node.global_position)):
			_obstacles.append(node)
	_light_fires()


## Uma chama viva em cada braseiro e lâmpada (também nos do Nicho Velado, que chegam depois). A
## semente é a do tile, a mesma da poça de luz dele: chama e luz respiram juntas.
func _light_fires() -> void:
	for node in game.actors.get_children():
		var art: Variant = node.get("art")
		if not art is Dictionary or not FIRES.has(art.get("name", "")) or node.has_meta("chama") or not _fire_tiles.has(node.position):
			continue
		var flame = Ground.Flame.new()
		flame.name = "Chama"
		flame.ground = ground
		flame.seed = Ground.fire_seed(_fire_tiles[node.position])
		flame.stir = Ground.fire_stir(_fire_tiles[node.position])
		flame.size = FIRES[art["name"]][0]
		flame.position = Vector2(0, roundf(node.top() + FIRES[art["name"]][1]))
		node.add_child(flame)
		node.set_meta("chama", flame)


## Chão de pedra livre: sem água (a rasa vale com `wet`), parede, vazio ou peça por perto.
func floor_ok(at: Vector2, wet := false) -> bool:
	for offset in [Vector2.ZERO, Vector2(8, 0), Vector2(-8, 0), Vector2(0, 5), Vector2(0, -5)]:
		var entry: Dictionary = ground.tiles.get(Vector2i(Layout.unproject(at + offset).round()), {})
		var kind := str(entry.get("kind", ""))
		if kind != "floor" and not (wet and kind == "shallow"):
			return false
	for node in _obstacles:
		if is_instance_valid(node) and node.global_position.distance_to(at) < 110.0 and node.blocks_ground_point(at, 4.0):
			return false
	return true


# ---------------------------------------------------------------- pegadas

func _update_prints(delta: float, step: float) -> void:
	var at := hero.global_position
	for footprint in prints:
		footprint["age"] += delta
		if footprint["gone"] < 0.0 and (at.distance_to(footprint["at"]) < 11.0 or footprint["age"] > PRINT_LIFE):
			footprint["gone"] = 0.0
		elif footprint["gone"] >= 0.0:
			footprint["gone"] += delta
		if footprint["gone"] < 0.0 and veiled():
			footprint["gone"] = 0.0
	prints = prints.filter(func(footprint: Dictionary) -> bool: return footprint["gone"] < PRINT_FADE)
	if won and room == TOMB:
		if not bool(hero.get("dead")) and _motion.length() >= 25.0:
			_leave_print(step)
		return
	if room in NO_PRINTS or bool(hero.get("dead")) or _motion.length() < 25.0 or veiled():
		return
	_travel += step
	if _travel < STRIDE:
		return
	_travel = 0.0
	_foot = -_foot
	var guided: bool = room == "cata_nichos" and not "nous_cata_nichos" in game.store.data["collected"]
	var spot := _guided_spot() if guided else _ahead_spot()
	if spot.is_empty() or not floor_ok(spot["at"], true) or Plan.room_at(Layout.unproject(spot["at"])) in NO_PRINTS:
		return
	# Na água rasa a pegada é um anel que abre antes do passo.
	var wet := Plan.is_shallow(Layout.unproject(spot["at"]))
	for footprint in prints:
		if footprint["at"].distance_to(spot["at"]) < 7.0:
			return
	_serial += 1
	var under: Dictionary = ground.tiles.get(Vector2i(Layout.unproject(spot["at"]).round()), {})
	var dark := Color(under.get("color", Color.WHITE)).get_luminance() < DARK_FLOOR
	prints.append({"id": _serial, "at": spot["at"], "dir": spot["dir"], "age": 0.0, "gone": -1.0, "guided": guided, "wet": wet, "dark": dark})
	if prints.size() > MAX_PRINTS:
		prints.pop_front()


# ---------------------------------------------------------------- Irmãs do Eco

## Lê a vitória e a luta. Tudo aqui se desfaz sozinho: acabou a luta, por morte, fuga ou vitória,
## as chamas sobem e o Selo se apaga, mesmo que o encontro não peça.
func _update_sisters(delta: float, tile: Vector2) -> void:
	if Sisters.won(game) != won:
		won = not won
		_repaint_world()
	var now: bool = Sisters.active(game)
	if now != fighting:
		fighting = now
		if now:
			hush_lament()
			if not trails.is_empty():
				end_trails(1.0)
			dim_flames(FIGHT_FIRE, 1.2)
			glow_seal(FIGHT_SEAL, 9.0)
			staying.clear()
			_farewell_owed = not won
		else:
			dim_flames(1.0, 2.5)
			glow_seal(0.0, 1.5)
			clear_trails()
	# Só depois da última fala: o encontro tira os corpos quando elas se calam.
	if won and not fighting and _farewell_owed and Sisters.boss(game) == null:
		last_lament()
	_update_trails(delta, tile - Vector2(Plan.ORIGIN))


## Do lado dos sarcófagos vêm duas trilhas, sem ninguém. Só na primeira visita.
func _update_trails(delta: float, local: Vector2) -> void:
	if trails.is_empty():
		if room == TOMB and visible and not won and not fighting and local.y >= TRAILS_AT and local.y < TRAILS_AT + 6.0 \
				and Sisters.present() and not SEEN in game.store.data["collected"]:
			start_trails()
		return
	if not fighting and local.y < HUSH_AT - 3.0:
		clear_trails()
	if _trail_fade > 0.0:
		_trail_fade -= delta
		if _trail_fade <= 0.0:
			trails.clear()
		return
	for trail in trails:
		var before := int(trail["shown"])
		trail["shown"] = minf(trail["steps"].size(), trail["shown"] + trail["steps"].size() * _trail_rate * delta)
		if int(trail["shown"]) > before and before % 2 == 0:
			_sound(STEP, trail["steps"][before]["at"], -17.0)


func start_trails(seconds := TRAIL_SECONDS) -> void:
	trails.clear()
	_trail_fade = 0.0
	_trail_rate = 1.0 / maxf(.05, seconds)
	for path in TRAIL_PATHS:
		var from := Layout.iso(Plan.at(path[0]))
		var to := Layout.iso(Plan.at(path[1]))
		var direction := (to - from).normalized()
		var side := Vector2(-direction.y, direction.x) * 3.0
		var steps := []
		var count := int(from.distance_to(to) / STRIDE)
		for index in range(count + 1):
			# Contadas a partir do fim: as duas últimas param juntas, no ponto exato.
			var at := (to - direction * STRIDE * maxi(0, count - 1 - index) + side * (1 if index % 2 == 0 else -1)).round()
			if floor_ok(at):
				steps.append({"at": at, "dir": direction})
		trails.append({"steps": steps, "shown": 0.0, "end": to})


## As trilhas acabam em `seconds`, de onde estiverem.
func end_trails(seconds := 1.0) -> void:
	if trails.is_empty():
		start_trails(seconds)
		return
	var left := 0.0
	for trail in trails:
		left = maxf(left, 1.0 - trail["shown"] / maxf(1.0, trail["steps"].size()))
	_trail_rate = left / maxf(.05, seconds)


func clear_trails(seconds := .8) -> void:
	if not trails.is_empty() and _trail_fade <= 0.0:
		_trail_fade = maxf(.01, seconds)


## Onde as duas trilhas param, em pixels do mundo: ali os corpos sobem.
static func trail_ends() -> Array[Vector2]:
	return [Layout.iso(Plan.at(TRAIL_PATHS[0][1])), Layout.iso(Plan.at(TRAIL_PATHS[1][1]))]


func dim_flames(level: float, seconds := 1.0) -> void:
	ground.dim_flames(level, seconds)


func glow_seal(level: float, seconds := .8) -> void:
	ground.glow_seal(level, seconds)


## O choro para agora, no meio do que estiver, e só volta com Senu fora da Tumba.
func hush_lament() -> void:
	lament_hushed = true


## Depois da vitória: uma vez, baixo, do meio do Selo, e nunca mais.
func last_lament(seconds := 4.5) -> void:
	_farewell_owed = false
	_farewell = seconds
	_lament_level = 0.0
	lament.position = Layout.iso(Plan.at(Plan.SEALS[2][0]))
	lament.volume_db = -60.0
	lament.play(2.0)


func _grate() -> Vector2:
	return Layout.iso(Plan.at((Plan.GRATE["a"] + Plan.GRATE["b"]) * .5))


func _update_lament(delta: float, tile: Vector2) -> void:
	if _farewell > 0.0:
		_farewell -= delta
		# Entra em meio segundo e se apaga nos últimos dois.
		_lament_level = move_toward(_lament_level, clampf(_farewell / 2.0, 0.0, 1.0), delta * 2.0)
		lament.volume_db = LAMENT_DB - 5.0 + linear_to_db(maxf(.002, _lament_level))
		if _farewell <= 0.0:
			lament.stop()
		return
	if won:
		if lament.playing:
			lament.stop()
		return
	var local := tile - Vector2(Plan.ORIGIN)
	if room != TOMB:
		lament_hushed = false
	elif local.y >= HUSH_AT:
		lament_hushed = true
	# Com o lacre rompido o choro chama de dentro da Tumba: some na grade e volta à frente.
	var ahead: bool = room in [TOMB, "cata_lamento"] and local.y >= LAMENT_MOVES and Plan.tomb_open(game.store.data["collected"], game.store.data["defeated"])
	# O corte é seco (.05 s, só para não estalar); a passagem de um lugar ao outro, macia.
	_lament_level = move_toward(_lament_level, 0.0 if lament_hushed or ahead != _lament_ahead else 1.0, delta * (20.0 if lament_hushed else 2.5))
	if ahead != _lament_ahead and _lament_level <= 0.0:
		_lament_ahead = ahead
		lament.position = Layout.iso(Plan.at(LAMENT_AHEAD)) if ahead else _grate()
	lament.volume_db = LAMENT_DB + linear_to_db(maxf(.001, _lament_level))
	if hero.global_position.distance_to(lament.position) < 800.0 and not (lament_hushed and _lament_level <= 0.0):
		if not lament.playing:
			lament.play(randf() * 10.0)
	elif lament.playing:
		lament.stop()


## O que a vitória muda no lugar: a Capela, os nomes nas tampas e três textos.
func _repaint_world() -> void:
	ground.repaint(won)
	for item in get_tree().get_nodes_in_group("interactables"):
		for piece in CHANGED:
			if str(item.get("item_id")) == "cata_" + piece:
				item.piece = piece + ("_after" if won else "")
	for node in game.actors.get_children():
		var art: Variant = node.get("art")
		if not art is Dictionary or art.get("name", "") != "arq_sarcofago":
			continue
		for index in range(SARCOPHAGI.size()):
			if node.position.distance_to(Layout.iso(Plan.at(SARCOPHAGI[index]))) > 24.0:
				continue
			var written: Node = node.get_node_or_null("NomeNaTampa")
			if won and written == null:
				var plate := LidName.new()
				plate.name = "NomeNaTampa"
				plate.position = node.get("_shift")
				plate.backwards = index == 0
				node.add_child(plate)
			elif not won and written != null:
				written.queue_free()


## Na Tumba em paz as pegadas vêm depois dos passos, como em qualquer chão, e ficam.
func _leave_print(step: float) -> void:
	_travel += step
	if _travel < STRIDE:
		return
	_travel = 0.0
	_foot = -_foot
	var direction := _motion.normalized()
	var at := (hero.global_position + Vector2(-direction.y, direction.x) * 3.0 * _foot).round()
	if not floor_ok(at) or staying.any(func(old: Dictionary) -> bool: return old["at"].distance_to(at) < 5.0):
		return
	staying.append({"at": at, "dir": direction})
	if staying.size() > MAX_STAYING:
		staying.pop_front()


## Um pé no plano do chão: dedos, planta e calcanhar ao longo do passo.
func _draw_foot(at: Vector2, direction: Vector2, color: Color, full: bool) -> void:
	var flat := Vector2(direction.x, direction.y * .6)
	_spot(self, at + flat * 3.0 - Vector2(1, 1), Vector2(2, 2), color)
	_spot(self, at + flat * 1.0 - Vector2(1, 0), Vector2(2, 2) if full else Vector2(2, 1), Color(color, color.a * .75))
	_spot(self, at - flat * 2.0 - Vector2(1, 1), Vector2(2, 2), Color(color, color.a * .9))


func _draw_sisters() -> void:
	for index in range(staying.size()):
		# As mais velhas se apagam antes de sair da lista.
		var old := clampf((index + MAX_STAYING - staying.size()) / 12.0, 0.0, 1.0)
		_draw_foot(staying[index]["at"], staying[index]["dir"], Color(DUST, .62 * old), true)
	var fade := clampf(_trail_fade / .8, 0.0, 1.0) if _trail_fade > 0.0 else 1.0
	for trail in trails:
		for index in range(int(trail["shown"])):
			var fresh := clampf(1.0 - (trail["shown"] - index) / 4.0, 0.0, 1.0)
			_draw_foot(trail["steps"][index]["at"], trail["steps"][index]["dir"], Color(DUST.lerp(VIOLET.lightened(.55), fresh), .92 * fade), true)
	if won and room == TOMB:
		_draw_fallen_ropes()
		_draw_settled_lines()


## As cordas do lacre, no chão ao pé dos dois marcos.
func _draw_fallen_ropes() -> void:
	var ends: Array = Plan.PUZZLE["tomb_seal"]
	var a := Layout.iso(Plan.at(ends[0]))
	var b := Layout.iso(Plan.at(ends[1]))
	for side in [[a, b], [b, a]]:
		var along: Vector2 = (side[1] - side[0]).normalized()
		for rope in range(3):
			var last: Vector2 = side[0] + along * 11.0 + Vector2(0, rope * 3 - 1)
			for bend in range(1, 6):
				var next: Vector2 = side[0] + along * (11.0 + bend * (4.0 + rope)) + Vector2(0, rope * 3 - 1 + sin(bend * 1.9 + rope * 2.0) * 2.0)
				draw_line(last.round() + Vector2(0, 1), next.round() + Vector2(0, 1), Color(.01, .02, .03, .4), 1)
				draw_line(last.round(), next.round(), LINEN.darkened(rope * .1), 1)
				last = next


## Porta das Inscrições: duas linhas pararam de mudar, uma em ouro e outra em violeta.
func _draw_settled_lines() -> void:
	var door := Layout.iso(Plan.at(Vector2(-9.5, 41)))
	var wall := func(along: float, height: float) -> Vector2: return door + Vector2(-32, 16) * along + Vector2(0, -height)
	var blank := Color("1c1b22")
	for line in [[32.0, Color("e6c46c"), true], [27.0, Color("b9a4f2"), false]]:
		var low: float = line[0] - 2.0
		draw_primitive(PackedVector2Array([wall.call(-.95, low), wall.call(.95, low), wall.call(.95, low + 4.5), wall.call(-.95, low + 4.5)]),
			PackedColorArray([blank, blank, blank, blank]), PackedVector2Array())
		for column in range(13):
			# A mesma linha, lida nos dois sentidos.
			var letter: int = column if line[2] else 12 - column
			if letter in [4, 9]:
				continue
			_spot(self, wall.call(-.88 + column * .147, line[0]), Vector2(1 + (letter * 5) % 3, 2 if letter % 2 == 0 else 1), line[1])


## Na direção em que Senu anda, um pé de cada lado.
func _ahead_spot() -> Dictionary:
	var direction := _motion.normalized()
	var side := Vector2(-direction.y, direction.x) * 3.0 * _foot
	return {"at": (hero.global_position + direction * AHEAD[0 if _foot > 0 else 1] + side).round(), "dir": direction}


## Galeria dos Nichos: as pegadas seguem o corredor que leva ao Nous, não a direção de Senu.
func _guided_spot() -> Dictionary:
	if _guide.is_empty():
		_guide = guide_field()
	var tile := Vector2i(Layout.unproject(hero.global_position).round())
	if not _guide.has(tile) or _guide[tile] == 0:
		return {}
	var path: Array[Vector2i] = [tile]
	for count in range(2):
		var next := path[-1]
		for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _guide.get(path[-1] + direction, 9999) < _guide.get(next, 9999):
				next = path[-1] + direction
		if next == path[-1]:
			break
		path.append(next)
	# Um pé no próximo tile do caminho, o outro no seguinte; se uma peça ocupa um, vale o outro.
	var first := mini(1 if _foot > 0 else 2, path.size() - 1)
	for index in [first, 3 - first]:
		if index <= 0 or index >= path.size():
			continue
		var direction := (Layout.iso(Vector2(path[index])) - Layout.iso(Vector2(path[index - 1]))).normalized()
		var side := Vector2(-direction.y, direction.x) * 3.0 * _foot
		for at in [(Layout.iso(Vector2(path[index])) + side).round(), Layout.iso(Vector2(path[index])).round()]:
			if floor_ok(at):
				return {"at": at, "dir": direction}
	return {}


## Distância em passos de cada tile da Galeria até o Nous dela.
static func guide_field() -> Dictionary:
	var start := Vector2i(Plan.marker("nous_cata_nichos").round())
	var field := {start: 0}
	var queue: Array[Vector2i] = [start]
	var all := Plan.tiles(false)
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = tile + direction
			var entry: Dictionary = all.get(next, {})
			if field.has(next) or entry.get("room", "") != "cata_nichos" or not Plan.walkable(entry):
				continue
			field[next] = field[tile] + 1
			queue.append(next)
	return field


# ---------------------------------------------------------------- sombra, gota, poço

func _update_shadow(delta: float, tile: Vector2) -> void:
	var near := (tile - Plan.at(PEDESTAL)).length() - 1.0
	var wanted := 0.0
	if room == "cata_sombra" and not bool(hero.get("dead")):
		wanted = 1.0 - smoothstep(1.0, 2.2, near)
	shadow_reach = move_toward(shadow_reach, wanted, delta * 1.4)


func _update_drops(delta: float) -> void:
	for drop in drops:
		drop["age"] += delta
	drops = drops.filter(func(drop: Dictionary) -> bool: return drop["age"] < DROP_END)
	if _drip_tiles.is_empty() or room != "cata_alagado":
		return
	_drip_wait -= delta
	if _drip_wait > 0.0:
		return
	_drip_wait = randf_range(2.2, 3.8)
	var at := (Layout.iso(_drip_tiles.pick_random()) + Vector2(randf_range(-12, 12), randf_range(-5, 5))).round()
	drops.append({"at": at, "age": 0.0})
	# O som vem com o anel, antes da gota.
	if Sfx.has_bank("water_plop"):
		Sfx.play(self, "water_plop", at, -13.0, .85)


func well_mouth() -> Vector2:
	return Layout.iso(Plan.at(Vector2(Plan.WELL.position) + Vector2(Plan.WELL.size - Vector2i.ONE) * .5))


func _update_well(delta: float) -> void:
	var mouth := well_mouth()
	if hero.global_position.distance_to(mouth) > 560.0:
		_motes.clear()
		_rings.clear()
		return
	_mote_wait -= delta
	if _mote_wait <= 0.0:
		_mote_wait = .16
		var spread := randf_range(-1.0, 1.0)
		_motes.append({"at": mouth + Vector2(spread * 38.0, randf_range(-8, 8) * (1.0 - absf(spread))), "age": 0.0, "life": randf_range(2.0, 3.4), "gold": randf() < .4})
	for mote in _motes:
		mote["age"] += delta
		mote["at"] += Vector2(sin(mote["age"] * 2.0 + mote["life"]) * 4.0, -15.0) * delta
	_motes = _motes.filter(func(mote: Dictionary) -> bool: return mote["age"] < mote["life"])
	for ring in _rings:
		ring["age"] += delta
	_rings = _rings.filter(func(ring: Dictionary) -> bool: return ring["age"] < 2.2)
	_ring_wait -= delta
	if _ring_wait <= 0.0:
		_ring_wait = randf_range(3.5, 5.0)
		_rings.append({"at": mouth, "age": 0.0, "strong": false})
	# O passo: primeiro sobe do poço, depois Senu o cumpre.
	var near := (Layout.unproject(hero.global_position) - Layout.unproject(mouth)).length() < WELL_NEAR
	_owed = maxf(0.0, _owed - delta)
	if _motion.length() < 12.0:
		_still += delta
		if near and _still > WELL_WAIT and not _echoed:
			_echoed = true
			_owed = WELL_OWED
			well_echoes += 1
			_rings.append({"at": mouth, "age": 0.0, "strong": true})
			_sound(WELL_STEP, mouth, -8.0)
	elif _still > 0.0:
		if _owed > 0.0:
			own_steps += 1
			_sound(STEP, hero.global_position, -14.0)
		_owed = 0.0
		_still = 0.0
		_echoed = false


func _sound(stream: AudioStream, at: Vector2, volume: float) -> void:
	var pool = Sfx.pool_for(self)
	if pool != null:
		pool.play_stream(stream, at, volume, randf_range(.96, 1.04), "Ambiente")


# ---------------------------------------------------------------- corrente de ar dos Nichos

func _update_drafts(delta: float) -> void:
	if room != "cata_nichos":
		drafts.clear()
		return
	if _guide.is_empty():
		_guide = guide_field()
	var home := Vector2i(Layout.unproject(hero.global_position).round())
	var found: bool = "nous_cata_nichos" in game.store.data["collected"]
	for wisp in drafts:
		wisp["age"] += delta
		wisp["t"] += delta * DRAFT_SPEED
		if wisp["t"] >= 1.0:
			wisp["t"] -= 1.0
			wisp["tile"] = wisp["next"]
			wisp["next"] = _draft_next(wisp["tile"], found)
	drafts = drafts.filter(func(wisp: Dictionary) -> bool: return wisp["age"] < wisp["life"] and wisp["next"] != wisp["tile"])
	if drafts.size() < DRAFT_MAX:
		var tile: Vector2i = home + Vector2i(randi_range(-7, 7), randi_range(-7, 7))
		if _guide.has(tile) and Vector2(tile - home).length() <= DRAFT_NEAR:
			var next := _draft_next(tile, found)
			if next != tile:
				drafts.append({"tile": tile, "next": next, "t": randf(), "age": 0.0, "life": randf_range(5.0, 8.0), "lane": randf_range(-6.0, 6.0)})


## O tile seguinte da corrente: ladeira abaixo até o Nous; com ele recolhido, qualquer vizinho.
func _draft_next(tile: Vector2i, wander: bool) -> Vector2i:
	var best := tile
	var options: Array[Vector2i] = []
	for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var near: Vector2i = tile + direction
		if not _guide.has(near):
			continue
		options.append(near)
		if _guide[near] < _guide.get(best, 9999):
			best = near
	if wander and not options.is_empty():
		return options[posmod(tile.x * 3 + tile.y * 5, options.size())]
	return best


func _draw_drafts() -> void:
	for wisp in drafts:
		var fade: float = minf(1.0, wisp["age"] / 1.2) * clampf((wisp["life"] - wisp["age"]) / 1.5, 0.0, 1.0)
		var from := Layout.iso(Vector2(wisp["tile"]))
		var to := Layout.iso(Vector2(wisp["next"]))
		var along := (to - from).normalized()
		var at: Vector2 = (from.lerp(to, wisp["t"]) + Vector2(-along.y, along.x) * wisp["lane"]).round()
		# Três tiras curtas, a da frente mais forte: o pó arrastado deixa rastro.
		for band in range(3):
			var width := 16 - band * 5
			_spot(self, at - along * band * 5.0 + Vector2(-width / 2, band - 1), Vector2(width, 1), Color(DUST, (.16 - band * .04) * fade))


# ---------------------------------------------------------------- o vulto que vem antes

func _update_wraith(delta: float) -> void:
	if wraith.active:
		# A sombra de verdade saiu: o vulto não anda ao lado dela.
		if veiled():
			wraith.stop()
		return
	_wraith_wait -= delta
	if _wraith_wait > 0.0:
		return
	# Sem lugar para passar agora: tenta de novo logo, não espera o ciclo inteiro.
	_wraith_wait = randf_range(WRAITH_WAIT.x, WRAITH_WAIT.y) if summon_wraith() else 4.0


## Senu, fraco e claro, sai um passo à frente dele e anda até a porta por onde ainda vai sair
## (a mais longe de onde entrou). Só em pedra livre, do começo ao fim do caminho.
func summon_wraith() -> bool:
	if room == "" or room in NO_WRAITH or bool(hero.get("dead")) or enemy_awake() or veiled():
		return false
	var door := _far_door()
	var from := hero.global_position
	if door.x == INF or from.distance_to(door) < 90.0:
		return false
	var direction := (door - from).normalized()
	var start := (from + direction * 26.0).round()
	var end := (from + direction * minf(from.distance_to(door) - 12.0, WRAITH_REACH)).round()
	for step in range(0, int(start.distance_to(end)) + 1, 8):
		if not floor_ok(start + direction * step, true):
			return false
	wraiths += 1
	wraith.begin(start, end, WRAITH_SPEED, WRAITH_ALPHA)
	return true


## A sombra solta, a promessa ou o rito do pedestal: o vulto e as pegadas se calam.
func veiled() -> bool:
	return Sheut.capturing(game) or Sheut.promising(game) or game.has_meta("sheut_rite")


## Algum inimigo das Catacumbas acordado (perseguindo ou atacando) na sala ou perto de Senu.
func enemy_awake() -> bool:
	for enemy in get_tree().get_nodes_in_group("crypt_enemies"):
		if not is_instance_valid(enemy) or bool(enemy.get("dead")) or int(enemy.get("state")) in [0, 6]:
			continue
		if enemy.global_position.distance_to(hero.global_position) < 500.0 or Plan.room_at(Layout.unproject(enemy.global_position)) == room:
			return true
	return false


## A boca de corredor da sala atual mais longe de onde Senu entrou.
func _far_door() -> Vector2:
	var area := Rect2(Plan.room(room)["rect"]).grow(1.0)
	var since := _entered_at if _entered_at.x != INF else hero.global_position
	var best := Vector2.INF
	for passage in Plan.PASSAGES:
		if passage.get("secret", false) and not ground.revealed:
			continue
		var rect := Rect2(passage["rect"])
		if not area.intersects(rect):
			continue
		# O ponto do corredor colado à sala.
		var mouth := Layout.iso(Plan.at(rect.get_center().clamp(area.position + Vector2.ONE, area.end - Vector2(2, 2))))
		if best.x == INF or mouth.distance_to(since) > best.distance_to(since):
			best = mouth
	return best


# ---------------------------------------------------------------- bichos

func _update_fauna(delta: float) -> void:
	var level := Threat.level(hero)
	var at := hero.global_position
	for scarab in scarabs:
		if scarab["home"].distance_to(at) > 640.0 and scarab["state"] != "gone":
			continue
		scarab["time"] += delta
		match scarab["state"]:
			"gone":
				if scarab["time"] > 9.0 and scarab["home"].distance_to(at) > 200.0:
					scarab["state"] = "idle"
					scarab["at"] = scarab["home"]
					scarab["time"] = 0.0
			"flee":
				var away: Vector2 = (scarab["at"] - at).normalized()
				var next: Vector2 = scarab["at"] + away * 60.0 * delta
				if floor_ok(next):
					scarab["at"] = next
					scarab["dir"] = away
				if scarab["time"] > 1.2:
					scarab["state"] = "gone"
					scarab["time"] = 0.0
			_:
				if scarab["at"].distance_to(at) < SCARAB_FLEE[level]:
					scarab["state"] = "flee"
					scarab["time"] = 0.0
				elif scarab["state"] == "walk":
					var goal: Vector2 = scarab["goal"]
					scarab["dir"] = (goal - scarab["at"]).normalized()
					scarab["at"] = (scarab["at"] as Vector2).move_toward(goal, 9.0 * delta)
					if scarab["at"].distance_to(goal) < .5:
						scarab["state"] = "idle"
						scarab["wait"] = randf_range(1.0, 3.0)
				else:
					scarab["wait"] -= delta
					if scarab["wait"] <= 0.0:
						var goal: Vector2 = (scarab["home"] + Vector2(randf_range(-26, 26), randf_range(-13, 13))).round()
						scarab["wait"] = randf_range(.5, 1.5)
						if floor_ok(goal) and floor_ok((goal + scarab["at"]) * .5):
							scarab["goal"] = goal
							scarab["state"] = "walk"
	for bat in bats:
		bat["time"] += delta
		match bat["state"]:
			"hang":
				bat["fade"] = minf(1.0, bat["fade"] + delta * 1.5)
				if bat["wall"].distance_to(at) < BAT_FLEE[level]:
					bat["state"] = "fly"
					bat["time"] = 0.0
					var away: Vector2 = (bat["wall"] - at).normalized()
					bat["vel"] = Vector2(away.x * 70.0 + (20.0 if away.x >= 0.0 else -20.0), -50.0)
					_sound(WINGS, bat["at"], -12.0)
			"fly":
				bat["vel"] += Vector2(sin(bat["time"] * 9.0) * 40.0, -40.0) * delta
				bat["at"] += bat["vel"] * delta
				bat["fade"] = clampf(1.0 - (bat["time"] - .8) / .8, 0.0, 1.0)
				if bat["time"] > 1.6:
					bat["state"] = "gone"
					bat["time"] = 0.0
			"gone":
				if bat["time"] > 12.0 and bat["wall"].distance_to(at) > 320.0:
					bat["state"] = "hang"
					bat["at"] = bat["wall"] + Vector2(0, -52)
					bat["fade"] = 0.0
					bat["time"] = 0.0


# ---------------------------------------------------------------- desenho

## Em quadrilátero, não draw_rect: assim sai no mesmo lote das linhas e não abre uma chamada a cada troca.
func _spot(canvas: CanvasItem, at: Vector2, size: Vector2, color: Color) -> void:
	var corner := at.round()
	canvas.draw_primitive(PackedVector2Array([corner, corner + Vector2(size.x, 0), corner + size, corner + Vector2(0, size.y)]),
		PackedColorArray([color, color, color, color]), PackedVector2Array())


## Camada do chão: pegadas, a sombra esticada, anéis, vozes do poço, tinta fresca e bichos.
func _draw() -> void:
	if not is_instance_valid(hero):
		return
	for footprint in prints:
		var alpha: float = PRINT_ALPHA * minf(1.0, footprint["age"] / .25)
		if footprint["gone"] >= 0.0:
			alpha *= 1.0 - footprint["gone"] / PRINT_FADE
		var direction: Vector2 = footprint["dir"]
		if footprint["wet"]:
			draw_set_transform(footprint["at"], 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 3.0 + minf(footprint["age"], 1.0) * 6.0, 0, TAU, 16, Color(.74, .92, .90, alpha), 1)
			draw_set_transform(Vector2.ZERO)
			continue
		# Um pé no plano do chão: dedos, planta e calcanhar ao longo do passo. No chão escuro o
		# pó fica mais claro e mais cheio; no claro continua discreto.
		var dark: bool = footprint.get("dark", false)
		var tone := VIOLET.lightened(.45).lerp(DUST, minf(1.0, footprint["age"] / .6))
		if dark:
			tone = tone.lightened(.25)
			alpha = minf(1.0, alpha * 1.45)
		_draw_foot(footprint["at"], direction, Color(tone, alpha), dark)
	_draw_sisters()
	_draw_drafts()
	if shadow_reach > .01:
		_draw_long_shadow()
	for drop in drops:
		if drop["age"] < RING_LIFE:
			var t: float = drop["age"] / RING_LIFE
			draw_set_transform(drop["at"], 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 3.0 + t * 20.0, 0, TAU, 24, Color(.74, .92, .90, (1.0 - t) * .7), 1)
			if t > .2:
				draw_arc(Vector2.ZERO, 1.0 + (t - .2) * 13.0, 0, TAU, 16, Color(.74, .92, .90, (1.0 - t) * .4), 1)
			draw_set_transform(Vector2.ZERO)
	for mote in _motes:
		var t: float = mote["age"] / mote["life"]
		_spot(self, mote["at"], Vector2(2, 2), Color(GOLD if mote["gold"] else VIOLET.lightened(.35), sin(t * PI) * .85))
	for ring in _rings:
		var t: float = ring["age"] / 2.2
		draw_set_transform(ring["at"] + Vector2(0, -t * 34.0), 0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 30.0 + t * 16.0, 0, TAU, 28, Color(GOLD if ring["strong"] else VIOLET.lightened(.3), (1.0 - t) * (.55 if ring["strong"] else .3)), 1)
		draw_set_transform(Vector2.ZERO)
	_draw_fresh_paint()
	_draw_two_voices()
	for scarab in scarabs:
		if scarab["state"] == "gone" or scarab["home"].distance_to(hero.global_position) > 700.0:
			continue
		var body: Vector2 = (scarab["at"] as Vector2).round()
		var moving: bool = scarab["state"] in ["walk", "flee"]
		var facing: float = 1.0 if scarab["dir"].x >= 0.0 else -1.0
		# Kheper: casco verde-bronze com brilho, cabeça escura para onde anda, patas no passo.
		_spot(self, body + Vector2(-2, 1), Vector2(4, 1), Color(.01, .02, .03, .35))
		_spot(self, body + Vector2(-2, -2), Vector2(4, 3), Color("2c3324"))
		_spot(self, body + Vector2(-1, -2), Vector2(2, 1), Color("86a872"))
		_spot(self, body + Vector2(2 if facing > 0.0 else -3, -1), Vector2(1, 1), Color("15130f"))
		var stride := moving and int(_clock * 14.0) % 2 == 0
		for leg in [Vector2(-3, -1), Vector2(2, 0)] if stride else [Vector2(-3, 0), Vector2(2, -1)]:
			_spot(self, body + leg, Vector2(1, 1), Color("15130f"))
	for bat in bats:
		if bat["state"] == "hang":
			_draw_hanging_bat(bat["at"], bat["fade"])


## A sombra de Senu se estica para a lâmpada, ao contrário da luz.
func _draw_long_shadow() -> void:
	var shape := long_shadow(0.0)
	if not shape.is_empty():
		draw_colored_polygon(shape, Color(.02, .02, .06, .5 * shadow_reach))


## O contorno da sombra no chão (ou erguido `lift` px, para o tampo do pedestal), em pixels do
## mundo; vazio quando ela ainda é curta demais para ter forma.
func long_shadow(lift: float) -> PackedVector2Array:
	if not is_instance_valid(hero) or shadow_reach < .05:
		return PackedVector2Array()
	var feet := Layout.unproject(hero.global_position)
	var lamp := Plan.at(LAMP)
	var along := (lamp - feet).normalized()
	var side := Vector2(-along.y, along.x)
	var length := minf(feet.distance_to(lamp) * .8, 2.6) * shadow_reach
	if length < .4:
		return PackedVector2Array()
	var outline := PackedVector2Array()
	# Um lado do corpo, a volta da cabeça e o outro lado: [ao longo (fração), largura (tiles)].
	var body := [[0.0, .13], [.55, .17], [.7, .19], [.78, .07]]
	for point in body:
		outline.append(Layout.iso(feet + along * length * point[0] + side * point[1]) + Vector2(0, lift))
	for index in range(1, 8):
		var angle := index * PI / 8.0
		outline.append(Layout.iso(feet + along * (length * .87 + sin(angle) * .11) + side * cos(angle) * .1) + Vector2(0, lift))
	for index in range(body.size() - 1, -1, -1):
		outline.append(Layout.iso(feet + along * length * body[index][0] - side * body[index][1]) + Vector2(0, lift))
	return outline


## As duas carpideiras raspadas: a tinta em volta delas ainda brilha, e escorre.
func _draw_fresh_paint() -> void:
	if room != "cata_lamento" and room != "cata_rotunda":
		return
	for y in [21, 22]:
		var center := Layout.iso(Plan.at(Vector2(-1, y)))
		var a := center + Vector2(-32, 0)
		var b := center + Vector2(0, -16)
		var wall := func(u: float, h: float) -> Vector2: return a.lerp(b, u) + Vector2(0, -h)
		var pulse := .5 + .5 * sin(_clock * 2.2 + y)
		var frame := PackedVector2Array([wall.call(.13, 8), wall.call(.87, 8), wall.call(.87, 50), wall.call(.13, 50), wall.call(.13, 8)])
		# Repintadas, perdem a moldura da raspagem: fica só a tinta úmida.
		if not won:
			for index in range(4):
				draw_line(frame[index], frame[index + 1], Color(1.0, .66, .38, .25 + .45 * pulse), 1)
		# Um reflexo úmido atravessa a pintura nova de tempos em tempos.
		var sweep := fposmod(_clock * .25 + (y - 21) * .5, 1.6)
		if sweep < 1.0:
			draw_line(wall.call(.16 + sweep * .62, 12), wall.call(.2 + sweep * .62, 46), Color(1.0, .85, .66, .22 * sin(sweep * PI)), 2)
		# Um brilho úmido corre pela moldura.
		var around := fposmod(_clock * .22 + y * .5, 1.0) * 4.0
		var edge := int(around)
		if not won:
			_spot(self, frame[edge].lerp(frame[edge + 1], around - edge) - Vector2(0, 1), Vector2(2, 1), Color(1.0, .9, .7, .85))
		# Um fio de tinta desce devagar da borda de baixo.
		var run := fposmod(_clock * .18 + y * .37, 1.0)
		var top: Vector2 = wall.call(.3 + (y - 21) * .38, 8)
		var paint := Color("b4683c") if not won else (Color("e2b85c") if y == 21 else Color("a596dc"))
		draw_line(top.round(), (top + Vector2(0, 1 + run * 5.0)).round(), Color(paint, .8 * (1.0 - run * .6)), 1)


## As duas bocas falam ao mesmo tempo: ondas saem das duas cabeças e se cruzam no ponto do chão.
func _draw_two_voices() -> void:
	if room != "cata_vozes":
		return
	var target := Layout.iso(Plan.at(LISTEN))
	for mouth in MOUTHS:
		var origin := Layout.iso(Plan.at(mouth))
		var toward := (target - origin).normalized()
		for wave in range(3):
			var t := fposmod(_clock * .35 + wave / 3.0, 1.0)
			var at := origin.lerp(target, t)
			var reach := 6.0 + t * 10.0
			# Um arco curto, de frente para o ponto, no plano do chão.
			var arc := PackedVector2Array()
			for step in range(7):
				var angle := toward.angle() + (step - 3) * .22
				arc.append(at + Vector2.from_angle(angle) * Vector2(reach, reach * .5))
			draw_polyline(arc, Color(GOLD, .32 * sin(t * PI)), 1)


func _draw_hanging_bat(at: Vector2, fade: float) -> void:
	var sway := roundf(sin(_clock * 1.3 + at.x) * .6)
	var body := (at + Vector2(sway, 0)).round()
	var tone := Color("221d2a", fade)
	_spot(self, body + Vector2(0, -1), Vector2(1, 1), tone)
	_spot(self, body + Vector2(-1, 0), Vector2(3, 4), tone)
	_spot(self, body + Vector2(-2, 1), Vector2(1, 3), Color("332c3e", fade))
	_spot(self, body + Vector2(2, 1), Vector2(1, 3), Color("332c3e", fade))
	_spot(self, body + Vector2(-1, 4), Vector2(1, 1), Color("4a4258", fade))
	_spot(self, body + Vector2(1, 4), Vector2(1, 1), Color("4a4258", fade))


## Camada do ar: a gota que cai depois do anel, o pó nos fachos da Tumba, os morcegos em voo.
func _draw_air() -> void:
	if not is_instance_valid(hero):
		return
	for drop in drops:
		var age: float = drop["age"]
		if age >= DROP_FALL.x and age < DROP_FALL.y:
			var t := (age - DROP_FALL.x) / (DROP_FALL.y - DROP_FALL.x)
			var at: Vector2 = drop["at"] + Vector2(0, -70.0 * (1.0 - t * t))
			_spot(air, at + Vector2(0, -4), Vector2(1, 4), Color(.84, .96, .96, .9))
			_spot(air, at + Vector2(0, -9), Vector2(1, 4), Color(.84, .96, .96, .3))
		elif age >= DROP_FALL.y:
			_spot(air, drop["at"] + Vector2(-1, -1), Vector2(3, 1), Color(.85, .97, .97, .6 * (1.0 - (age - DROP_FALL.y) / (DROP_END - DROP_FALL.y))))
	if room in DUST_ROOMS:
		for index in range(_dust_lights.size()):
			var light: Array = _dust_lights[index]
			var center: Vector2 = light[0]
			if light[2] != room or center.distance_to(hero.global_position) > 700.0:
				continue
			var reach: float = light[1] * .6
			for mote in range(20):
				var seed := float(mote * 7 + index * 13)
				var height := fposmod(seed * 4.3 + _clock * 3.5, 64.0)
				var at := center + Vector2(sin(_clock * .13 + seed * 1.7) * reach, cos(_clock * .09 + seed * 2.3) * reach * .5 - height)
				var twinkle := .55 + .45 * sin(_clock * 1.7 + seed)
				# Mais claro perto da luz, como pó que atravessa o facho.
				var below := at + Vector2(0, height)
				if not ground.tiles.has(Vector2i(Layout.unproject(below).round())):
					continue
				var lit := 1.0 - clampf(below.distance_to(center) / reach, 0.0, 1.0) * .6
				_spot(air, at, Vector2(2, 2) if mote % 5 == 0 else Vector2.ONE, Color(1.0, .88, .66, .85 * sin(height / 64.0 * PI) * twinkle * lit))
	for bat in bats:
		if bat["state"] != "fly":
			continue
		var body: Vector2 = (bat["at"] as Vector2).round()
		var tone := Color("221d2a", bat["fade"])
		var up := int(bat["time"] * 16.0) % 2 == 0
		_spot(air, body + Vector2(-1, -1), Vector2(2, 3), tone)
		for flip in [-1.0, 1.0]:
			var elbow := body + Vector2(flip * 4.0, -2.0 if up else 1.0)
			air.draw_line(body + Vector2(flip, 0), elbow, tone, 1)
			air.draw_line(elbow, body + Vector2(flip * 7.0, -4.0 if up else 3.0), tone, 1)


## O nome na tampa de um sarcófago, sobre a arte de Kauã: os mesmos cinco sinais, escritos da
## direita para a esquerda (Tabes, ouro velho) ou da esquerda para a direita (Sebat, violeta).
class LidName extends Node2D:
	## Pixels de cada sinal numa célula de 3 por 4.
	const SIGNS := [[Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(1, 1), Vector2(1, 2), Vector2(1, 3)],
		[Vector2(1, 0), Vector2(0, 1), Vector2(2, 1), Vector2(0, 2), Vector2(2, 2), Vector2(0, 3)],
		[Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 2), Vector2(2, 2), Vector2(0, 3), Vector2(1, 3)],
		[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, 2), Vector2(1, 2), Vector2(2, 3)],
		[Vector2(1, 0), Vector2(2, 0), Vector2(0, 1), Vector2(1, 2), Vector2(2, 3), Vector2(1, 3)]]
	## Do peito aos pés da figura, a partir do pivô da arte.
	const FROM := Vector2(-20, -33)
	const ALONG := Vector2(5, 2)
	var backwards := false

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var ink := Color("ffdf86") if backwards else Color("cbb8ff")
		for index in range(SIGNS.size()):
			var cell := FROM + ALONG * index
			draw_rect(Rect2(cell + Vector2(-1, -1), Vector2(6, 6)), Color("3a2418"))
		for index in range(SIGNS.size()):
			var cell := FROM + ALONG * index
			# A mesma fila nas duas tampas. Virados para trás, os sinais se leem da direita: Tabes.
			for dot: Vector2 in SIGNS[SIGNS.size() - 1 - index]:
				draw_rect(Rect2(cell + Vector2(2.0 - dot.x if backwards else dot.x, dot.y), Vector2.ONE), ink)


## A face de cima de um bloco de catacombs_layout: o pedestal com a sombra pintada e a mesa posta.
## Fica no canto da frente do bloco, para sair depois dele na ordem por profundidade; esmaece
## quando Senu passa atrás.
class TopPaint extends Node2D:
	## O quadro de Senu que vira a sombra pintada, e quantos tiles vale cada pixel dele.
	## (O golpe pesado de perfil: manto, pernas abertas e a khopesh estendida se leem já na silhueta.)
	const SHADOW_CLIP := "pesado"
	const SHADOW_FACING := 4
	const SHADOW_TIME := .25
	const SHADOW_SCALE := 1.5 / 44.0
	var kind := ""
	var rect := Rect2()
	var height := 0.0
	var life: Node2D
	var _time := 0.0
	var _alpha := 1.0
	var _reach := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		position = Layout.iso(Plan.at(rect.end)) + Vector2(0, 1)

	func _process(delta: float) -> void:
		var hero: Node2D = life.hero
		if not is_instance_valid(hero) or hero.global_position.distance_to(global_position) > 600.0:
			return
		_time += delta
		var offset := hero.global_position - global_position
		var behind := offset.y < -2.0 and offset.y > -90.0 and absf(offset.x) < rect.size.x * 32.0 + 12.0
		var target := .35 if behind else 1.0
		var changed: bool = not is_equal_approx(_alpha, target) or life.shadow_reach != _reach
		_reach = life.shadow_reach
		_alpha = move_toward(_alpha, target, delta * 4.0)
		if kind == "table" or changed:
			queue_redraw()

	## Um ponto do tampo, de (0, 0) no canto do fundo a (1, 1) no da frente.
	func top(u: float, v: float) -> Vector2:
		return (Layout.iso(Plan.at(rect.position + rect.size * Vector2(u, v))) - Vector2(0, height) - position).round()

	func _quad(points: PackedVector2Array, color: Color) -> void:
		draw_primitive(points, PackedColorArray([color, color, color, color]), PackedVector2Array())

	func _draw() -> void:
		if kind == "pedestal":
			_painted_shadow()
		else:
			_feast()

	## A sombra de Senu deitada no tampo, com a cabeça para a lâmpada: um quadro real dele de perfil,
	## achatado no plano da pedra como sombra.
	func _painted_shadow() -> void:
		_cast_shadow()
		var sheet_name := SenuView.find("espada", SHADOW_CLIP)
		if sheet_name.is_empty():
			return
		var sheet = SenuView.sheet(sheet_name)
		var cel: Array = sheet.cel(SHADOW_CLIP, SHADOW_FACING, sheet.frame_index(SHADOW_CLIP, SHADOW_TIME))
		var region: Rect2 = cel[0]
		var center := rect.get_center()
		var along := (LAMP - center).normalized()
		var side := Vector2(-along.y, along.x)
		var feet := center - along * .8
		var origin := _flat(feet)
		# Um pixel do quadro vale SHADOW_SCALE tiles: de lado, e da sola para a cabeça (rumo à lâmpada).
		var x_axis := _flat(feet + side * SHADOW_SCALE) - origin
		var y_axis := origin - _flat(feet + along * SHADOW_SCALE)
		draw_set_transform_matrix(Transform2D(x_axis, y_axis, origin))
		draw_texture_rect_region(sheet.atlas, Rect2(cel[1], region.size), region, Color(0, 0, 0, INK.a * _alpha))
		draw_set_transform_matrix(Transform2D.IDENTITY)

	## Um tile do tampo em pixels deste nó, sem arredondar (para a transformação da sombra).
	func _flat(tile: Vector2) -> Vector2:
		return Layout.iso(Plan.at(tile)) - Vector2(0, height) - position

	## O pedaço da sombra esticada de Senu que sobe no tampo, por cima da pintura.
	func _cast_shadow() -> void:
		var shape: PackedVector2Array = life.long_shadow(-height)
		if shape.is_empty():
			return
		var face := PackedVector2Array([top(0, 0), top(1, 0), top(1, 1), top(0, 1)])
		var moved := PackedVector2Array()
		for point in shape:
			moved.append(point - position)
		for part in Geometry2D.intersect_polygons(moved, face):
			draw_colored_polygon(part, Color(.02, .02, .06, .5 * life.shadow_reach))

	## A mesa posta: pão, figos, uma tigela ainda quente e o vapor dela.
	func _feast() -> void:
		var shade := _alpha
		var rim := Color("2e2118", .9 * shade)
		var bowl := top(.6, .5)
		var bread := top(.3, .36)
		var cup := top(.28, .74)
		var figs := top(.66, .2)
		# Pão redondo, com o corte em cima.
		draw_rect(Rect2(bread + Vector2(-5, -3), Vector2(10, 5)), rim)
		draw_rect(Rect2(bread + Vector2(-4, -3), Vector2(8, 4)), Color("b3803f", shade))
		draw_rect(Rect2(bread + Vector2(-3, -4), Vector2(6, 2)), Color("d6a55c", shade))
		draw_line(bread + Vector2(-2, -3), bread + Vector2(2, -3), Color("7d5428", shade), 1)
		# Figos num prato raso.
		draw_rect(Rect2(figs + Vector2(-5, 0), Vector2(10, 3)), rim)
		draw_rect(Rect2(figs + Vector2(-4, 0), Vector2(8, 2)), Color("a86a44", shade))
		for offset in [Vector2(-3, -2), Vector2(0, -3), Vector2(1, -1)]:
			draw_rect(Rect2(figs + offset, Vector2(3, 3)), Color("4e2a3e", shade))
		draw_rect(Rect2(figs + Vector2(1, -3), Vector2(1, 1)), Color("9a6a80", shade))
		# Tigela de barro com o cozido.
		draw_rect(Rect2(bowl + Vector2(-7, -2), Vector2(14, 6)), rim)
		draw_rect(Rect2(bowl + Vector2(-6, -1), Vector2(12, 4)), Color("8c4a2c", shade))
		draw_rect(Rect2(bowl + Vector2(-5, 3), Vector2(10, 1)), Color("5e3020", shade))
		draw_rect(Rect2(bowl + Vector2(-5, -2), Vector2(10, 2)), Color("7a4a1e", shade))
		draw_rect(Rect2(bowl + Vector2(-4, -2), Vector2(3, 1)), Color("c48a4a", shade))
		# Taça de bronze.
		draw_rect(Rect2(cup + Vector2(-3, -7), Vector2(6, 8)), rim)
		draw_rect(Rect2(cup + Vector2(-2, -6), Vector2(4, 4)), Color("a8803c", shade))
		draw_rect(Rect2(cup + Vector2(-1, -2), Vector2(2, 3)), Color("7c5a2a", shade))
		draw_rect(Rect2(cup + Vector2(-2, -6), Vector2(4, 1)), Color("e8c472", shade))
		# Vapor: dois fios que sobem, balançam e somem acima da mesa.
		for puff in range(14):
			var f := fposmod(puff / 14.0 + _time * .32, 1.0)
			var lean := sin(f * 6.0 + _time * 1.2 + puff % 2 * 2.0) * (1.0 + f * 4.0)
			var at := bowl + Vector2(lean + (puff % 2) * 3.0 - 1.0, -3.0 - f * 38.0)
			draw_rect(Rect2(at.round(), Vector2(2, 2 if f < .4 else 1)), Color(.93, .92, .88, .62 * (1.0 - f) * shade))


## O vulto que vem antes: o quadro de andar de Senu, claro e fraco (luz somada, cor de pó), que
## atravessa o chão até a porta e some. Fica entre os atores, na ordem por profundidade.
class Wraith extends Node2D:
	var active := false
	var _from := Vector2.ZERO
	var _to := Vector2.ZERO
	var _time := 0.0
	var _length := 1.0
	var _alpha := .3
	var _facing := 2

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
		visible = false

	func begin(from: Vector2, to: Vector2, speed: float, alpha: float) -> void:
		_from = from
		_to = to
		_time = 0.0
		_length = maxf(.6, from.distance_to(to) / speed)
		_alpha = alpha
		var heading := to - from
		_facing = SenuView.direction_of(Vector2(heading.x, heading.y * 2.0))
		position = from
		active = true
		visible = true

	func stop() -> void:
		active = false
		visible = false

	## Quanto aparece agora, de 0 a 1: entra em .35 s e sai nos últimos .5 s.
	func strength() -> float:
		return minf(1.0, _time / .35) * clampf((_length - _time) / .5, 0.0, 1.0) if active else 0.0

	func _process(delta: float) -> void:
		if not active:
			return
		_time += delta
		if _time >= _length:
			stop()
			return
		position = _from.lerp(_to, _time / _length).round()
		queue_redraw()

	func _draw() -> void:
		var shine := _alpha * strength()
		SenuView.draw_clip(self, "espada", "andar", _time, _facing, Vector2.ZERO, Color(.92, .84, .68, shine))


## Dentro de um nicho aberto do labirinto: o linho balança, ou o amuleto brilha de tempos em tempos.
class NicheLife extends Node2D:
	const STEP := 1.0 / 10.0
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var height := 20.0
	var linen := true
	var phase := 0.0
	var life: Node2D
	var _time := 0.0
	var _tick := 0.0

	func _process(delta: float) -> void:
		if not is_instance_valid(life.hero) or not life.visible or life.hero.global_position.distance_to(global_position) > 700.0:
			return
		_time += delta
		_tick -= delta
		if _tick <= 0.0:
			_tick = STEP
			queue_redraw()

	func _at(u: float, h: float) -> Vector2:
		return (a.lerp(b, u) + Vector2(0, -h)).round()

	func _draw() -> void:
		var high := height * .84
		var low := height * .16
		if linen:
			# O pano pende da boca do nicho e a ponta vai e volta.
			var top := _at(.68, high - 1)
			var tone := Color("b9ad8c").darkened(.28)
			for row in range(int(high - low) - 3):
				var sway := roundf(sin(_time * 1.4 + phase - row * .4) * row / 9.0 * 2.0)
				life._spot(self, top + Vector2(sway, row), Vector2(2, 1), tone if row % 3 else tone.darkened(.3))
		else:
			var at := _at(.62, low + 2)
			var flash := pow(maxf(0.0, sin(_time * 1.6 + phase)), 6.0)
			life._spot(self, at, Vector2(2, 1), Color("c9a25a").darkened(.35 - flash * .45))
			if flash > .08:
				for arm in [Vector2(2, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(1, -1), Vector2(0, 1)]:
					life._spot(self, at + arm, Vector2.ONE, Color(1.0, .92, .66, flash * .8))
