extends Node2D

const Layout = preload("res://scripts/world/port_layout.gd")
const Hud = preload("res://scripts/ui/game_hud_v6.gd")
const LoadingVeil = preload("res://scripts/ui/loading_veil.gd")
const Inputs = preload("res://scripts/core/input_bindings.gd")
const SkinRewards = preload("res://scripts/progression/skin_rewards.gd")
const AimMark = preload("res://scripts/world/aim_mark.gd")
const GameCursor = preload("res://scripts/ui/game_cursor.gd")
const Dressing = preload("res://scripts/world/port_dressing.gd")
## Abertura em teatro de sombras. "-- --abertura-antiga" volta à anterior, com retratos.
const Opening = preload("res://scripts/ui/opening_shadow.gd")
const FormerOpening = preload("res://scripts/ui/opening_cutscene.gd")
const LEVER_FLAGS := {"alavanca": "shortcut", "alavanca_aqueduct": "aqueduct", "alavanca_eco": "echo"}
const Story = preload("res://scripts/world/port_story.gd")
const Life = preload("res://scripts/world/port_life.gd")
const BirdLife = preload("res://scripts/world/bird_life.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const AnimalLife = preload("res://scripts/world/animal_life.gd")
const Skills = preload("res://scripts/progression/skill_catalog.gd")
const Quests = preload("res://scripts/world/port_quests.gd")
const Ambient = preload("res://scripts/audio/ambient_audio.gd")
const PlaceMusic = preload("res://scripts/audio/place_music.gd")
const Gatekeeper=preload("res://scripts/actors/nameless_gatekeeper.gd")
const GatekeeperFight=preload("res://scripts/actors/porteiro_luta/porteiro_luta.gd")
const GatekeeperEncounter=preload("res://scripts/world/gatekeeper_encounter.gd")
var gatekeeper_encounter: Node
var store: DemoSaveStore
var player: SenuPlayer
var actors: Node2D
var hud: Control
var shortcut: PortGate
var exit_gate: PortGate
var aqueduct_gate: PortGate
var boss_entry_gate: PortGate
var echo_gate: PortGate
var boss: VeilEnemy
var nearest: PortInteractable
var current_room := "hub"
var respawning := false
var qa_mode := false
## Tests may reopen a specific isolated slot; normal play never uses this field.
var qa_save_path := ""
var checkpoints: Dictionary = {}
var layout: PortLayout
var world_view: SubViewport
var world_container: SubViewportContainer
var world_stage: Node2D
var opening_active := false
var _opening_player: Control
var _opening_layer: CanvasLayer
var _perception_tick := 0.0
var _enemy_renewal_pending := false
var _last_anchored_data: Dictionary = {}

func _ready() -> void:
	Inputs.install()
	qa_mode = "--qa" in OS.get_cmdline_user_args()
	var slot:="user://qa/run_%d.json"%Time.get_ticks_usec() if qa_mode else "user://progress.json"
	if qa_mode and qa_save_path.begins_with("user://qa/") and not qa_save_path.contains(".."):slot=qa_save_path
	store = DemoSaveStore.new(slot)
	store.load_progress()
	# Starting a new journey changes memory until the first tower anchors it.
	# The previous disk slot is retained if the player leaves before that point.
	if get_tree().has_meta("nono_fresh_journey"):
		get_tree().remove_meta("nono_fresh_journey")
		store.data = DemoSaveStore.fresh_data()
		store.loaded_existing = false
	_last_anchored_data = store.data.duplicate(true)
	checkpoints = {"hub": Layout.MARKERS["hub_spawn"], "s1": Layout.MARKERS["s1"], "market_rest": Layout.MARKERS["market_rest"], "caravan_rest": Layout.MARKERS["caravan_rest"], "cistern_rest": Layout.MARKERS["cistern_rest"], "oracle_rest": Layout.MARKERS["oracle_rest"]}
	get_tree().auto_accept_quit = false
	_build_world_view()
	LoadingVeil.step(.30)
	layout = Layout.new()
	world_stage.add_child(layout)
	LoadingVeil.step(.38)
	actors = Node2D.new()
	actors.name = "DepthSortedWorld"
	actors.y_sort_enabled = true
	world_stage.add_child(actors)
	_build_objects()
	player = SenuPlayer.new()
	player.name = "Senu"
	player.position = Layout.iso(checkpoints[store.data["checkpoint"]])
	actors.add_child(player)
	_apply_upgrades(true)
	player.configure_weapons(store.data)
	player.equip_weapon(DemoSaveStore.WEAPONS.find(store.data["equipped"]))
	player.stats_changed.connect(_stats_changed)
	player.died.connect(_on_player_died)
	player.combat_feedback.connect(_feedback)
	# Fase 3: cada acerto enche o domínio da arma na mão (weapon_families.gd).
	player.enemy_struck.connect(func(weapon_id: String): Families.on_strike(self, weapon_id))
	var camera := Camera2D.new()
	camera.name = "IsometricCamera"
	camera.position = Vector2(0, -20)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7
	camera.zoom = Vector2.ONE
	player.add_child(camera)
	for enemy_data in Layout.ENEMY_SPAWNS:
		_spawn_enemy(enemy_data["id"], enemy_data["tile"], enemy_data.get("boss", false), enemy_data.get("archetype", "guard"))
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "Interface"
	add_child(ui_layer)
	hud = Hud.new()
	hud.game = self
	ui_layer.add_child(hud)
	SkinRewards.build(self)
	AimMark.build(self)
	GameCursor.build(self)
	gatekeeper_encounter=GatekeeperEncounter.new()
	add_child(gatekeeper_encounter)
	gatekeeper_encounter.setup(self)
	DeathShade.build(self)
	Sheut.install(self)
	if get_tree().has_meta("nono_autostart"):
		get_tree().remove_meta("nono_autostart")
		start_journey()
	elif not qa_mode:
		hud.show_overlay("intro")
	LoadingVeil.finish()
	for capture_mode in ["--capture", "--capture-menu", "--capture-tree", "--capture-arena", "--capture-cais", "--capture-market", "--capture-garden", "--capture-map", "--capture-daggers", "--capture-bells", "--capture-oracle", "--capture-cistern", "--capture-caravan", "--capture-echo"]:
		if qa_mode and capture_mode in OS.get_cmdline_user_args():
			hud.show_overlay("")
			if capture_mode == "--capture-menu":
				hud.show_overlay("intro")
			elif capture_mode == "--capture-tree":
				store.data["fragments"] = 3
				hud.show_overlay("tree")
			elif capture_mode == "--capture-arena":
				player.reset_at(Layout.iso(Layout.MARKERS["capture_arena"]))
				current_room = "b1"
				camera.reset_smoothing()
			elif capture_mode == "--capture-daggers":
				player.weapon_unlocked[1] = true
				player.equip_weapon(1)
				player.reset_at(Layout.iso(Layout.MARKERS["capture_market"]))
				current_room = Layout.room_at(player.position)
				camera.reset_smoothing()
			elif capture_mode in ["--capture-cais", "--capture-market", "--capture-garden", "--capture-bells", "--capture-oracle", "--capture-cistern", "--capture-caravan", "--capture-echo"]:
				var marker: String = capture_mode.trim_prefix("--").replace("-", "_")
				player.reset_at(Layout.iso(Layout.MARKERS.get(marker, Layout.MARKERS["alavanca_aqueduct"])))
				current_room = Layout.room_at(player.position)
				camera.reset_smoothing()
			elif capture_mode == "--capture-map":
				for room_data in Layout.ROOMS:
					if room_data["id"] not in store.data["visited"]:
						store.data["visited"].append(room_data["id"])
				store.data["flags"]["shortcut"] = true
				store.data["flags"]["aqueduct"] = true
				store.data["flags"]["echo"] = true
				hud.show_overlay("map")
			_capture.call_deferred(capture_mode.trim_prefix("--capture"))

func _build_world_view() -> void:
	# The world keeps its pixel grid; the HUD renders in the full-size window.
	world_container = SubViewportContainer.new()
	world_container.name = "PixelWorldContainer"
	world_container.stretch = true
	world_container.stretch_shrink = 2
	world_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_container.focus_mode = Control.FOCUS_NONE
	world_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(world_container)
	world_view = SubViewport.new()
	world_view.name = "PixelWorld"
	world_view.size = Vector2i(640, 360)
	world_view.disable_3d = true
	world_view.world_2d = World2D.new()
	world_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	world_view.snap_2d_transforms_to_pixel = true
	world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_container.add_child(world_view)
	world_stage = Node2D.new()
	world_stage.name = "PortWorld"
	world_view.add_child(world_stage)
	get_viewport().size_changed.connect(_resize_world_view)
	_resize_world_view()

func _resize_world_view() -> void:
	if world_container != null:
		world_container.size = get_viewport_rect().size

func world_to_ui(point: Vector2) -> Vector2:
	if world_view == null or world_container == null: return point
	var canvas_point := world_view.get_canvas_transform() * point
	return world_container.position + canvas_point * world_container.size / Vector2(world_view.size)

func _build_objects() -> void:
	Dressing.populate(actors)
	LoadingVeil.step(.66)
	# Bairros 3D: Mercado e Fornos com as peças novas (só desenho; volta com --objetos-antigos).
	Bairros3D.apply(actors)
	LoadingVeil.step(.80)
	for id in checkpoints:
		_add_item(id, "shrine", Layout.MARKERS[id], "Meditar · salvar e renovar inimigos")
	_add_item("inscricao", "inscription", Layout.MARKERS["inscricao"], "Ler a inscrição de Iri")
	for id in ["nous_cais", "nous_patio", "nous_arena", "nous_market", "nous_garden", "nous_dock", "nous_aqueduct", "nous_archive", "nous_kilns", "nous_beacon", "nous_reservoir", "nous_buried"]:
		_add_item(id, "nous", Layout.MARKERS[id], "Recolher Fragmento de Nous")
	_add_item("adagas", "daggers", Layout.MARKERS["adagas"], "Encontrar Adagas do Reverso")
	_add_item("alavanca", "lever", Layout.MARKERS["alavanca"], "Abrir o retorno ao santuário")
	_add_item("alavanca_aqueduct", "lever", Layout.MARKERS["alavanca_aqueduct"], "Destravar o aqueduto do mercado")
	_add_item("alavanca_eco", "lever", Layout.MARKERS["alavanca_eco"], "Erguer a grade do santuário")
	_add_item("selo", "gate", Layout.MARKERS["selo"], "Examinar o selo das Catacumbas")
	_add_item("memory_market", "memory", Layout.MARKERS["memory_market"], "Ler o registro do mercador")
	_add_item("memory_dock", "memory", Layout.MARKERS["memory_dock"], "Ler a memória do barqueiro")
	_add_item("cache", "cache", Layout.MARKERS["cache"], "Examinar o relicário da alcova")
	for id in ["bells_clue", "water_clue", "stars_clue", "memory_pilgrim", "memory_copper"]:
		_add_item(id, "clue", Layout.MARKERS[id], "Ler a inscrição da ordem")
	for id in ["bell_moon", "bell_sun", "bell_star"]:
		_add_item(id, "bell", Layout.MARKERS[id], "Tocar o sino")
	for id in ["valve_two", "valve_three", "valve_drain", "valve_reset"]:
		_add_item(id, "valve", Layout.MARKERS[id], "Operar a comporta")
	_add_item("water_altar", "water_altar", Layout.MARKERS["water_altar"], "Oferecer a maré ao santuário")
	for id in ["star_sun", "star_moon", "star_eye"]:
		_add_item(id, "dial", Layout.MARKERS[id], "Girar o obelisco")
	_add_item("stars_altar", "stars_altar", Layout.MARKERS["stars_altar"], "Verificar o alinhamento")
	_add_item("sealed_entry", "boss_lock", Layout.MARKERS["sealed_entry"], "Examinar a Porta das Três Lembranças")
	# Fase 4: a estela que ensina o glifo da mente de Thoth, no Arquivo dos Nomes Velados.
	_add_item("glifo_thoth", "glyph", Layout.MARKERS["glifo_thoth"], "Ler a estela de Thoth")
	shortcut = _make_gate("shortcut", "shortcut")
	aqueduct_gate = _make_gate("aqueduct", "aqueduct")
	exit_gate = _make_gate("boss", "boss")
	boss_entry_gate = _make_gate("boss_entry", "boss")
	echo_gate = _make_gate("echo", "echo")
	Story.build(self)
	Houses.build(self)
	Quests.build(self)
	# Barco de Sabu e Ilha do Bennu (Gustavo, 27/10/2026; docs/MUNDO_BARCO_ILHA.md).
	# Antes da vida: ilhas e Claustro põem peças que os caminhos, poleiros e casas precisam ver.
	Isle.build(self)
	# Fase 5: o Ren no fundo do Arquivo e a Galeria dos Nomes Apagados (módulo próprio).
	NamesGallery.build(self)
	# Fase 6: Catacumbas do Eco, abaixo do limiar (módulo próprio; docs/CATACUMBAS.md).
	Catacombs.build(self)
	# Casa da Vida, atrás da porta do templo do Arquivo (módulo próprio; docs/CASA_DA_VIDA.md).
	LifeHouse.build(self)
	LoadingVeil.step(.84)
	# Dia e noite: antes da vida, que precisa desviar dos postes novos (docs/DIA_E_NOITE.md).
	DayNight.build(self)
	Life.build(self)
	LoadingVeil.step(.94)
	BirdLife.build(self)
	AnimalLife.build(self)
	Sea.build(self)
	Ambient.build(self)
	PlaceMusic.build(self)
	DayNight.finish(self)
	refresh_seals()

func _make_gate(gate_id: String, flag: String) -> PortGate:
	var definition: Dictionary = Layout.GATES[gate_id]
	var a := Layout.iso(definition["a"])
	var b := Layout.iso(definition["b"])
	var gate := PortGate.new()
	gate.gate_id = gate_id
	gate.position = (a + b) * .5
	gate.end_a = a - gate.position
	gate.end_b = b - gate.position
	gate.opened = store.data["flags"].get(flag, false)
	actors.add_child(gate)
	return gate

func _add_item(id: String, kind: String, tile: Vector2, label: String) -> void:
	if id in store.data["collected"] and kind not in ["cache", "daggers"]:
		return
	if LEVER_FLAGS.has(id) and store.data["flags"].get(LEVER_FLAGS[id], false):
		return
	var item := PortInteractable.new()
	item.item_id = id
	item.kind = kind
	item.label = label
	item.position = Layout.iso(tile)
	if kind in ["cache", "daggers"] and id in store.data["collected"]:
		item.active = false
		item.opened = true
	actors.add_child(item)

func _spawn_enemy(id: String, tile: Vector2, is_boss: bool = false, archetype: String = "guard") -> void:
	if id in store.data["defeated"] or (is_boss and store.data["flags"]["boss"]):
		return
	var enemy: VeilEnemy = (Gatekeeper if GatekeeperFight.former(get_tree()) else GatekeeperFight).new() if is_boss and id=="porteiro" else VeilEnemy.new()
	enemy.enemy_id = id
	enemy.is_boss = is_boss
	enemy.archetype = archetype
	enemy.target = player
	enemy.position = Layout.iso(tile)
	# Antes de _on_enemy_defeated, que registra o inimigo como vencido e salva.
	enemy.defeated.connect(_drop_loot.bind(enemy))
	enemy.defeated.connect(_on_enemy_defeated)
	actors.add_child(enemy)
	if is_boss:
		boss = enemy

func _physics_process(_delta: float) -> void:
	if player == null or hud == null or respawning:
		return
	_perception_tick -= _delta
	if _perception_tick <= 0.0:
		_perception_tick = .25
		_update_skill_perception()
	DeathShade.track(self)
	# No barco (ou saltando para ele), o mar cuida do quadro: atracar e as ânforas.
	if Sea.update(self, _delta):
		return
	# Dentro de uma casa, Layout.room_at responderia "p1" para qualquer tile; o setor
	# continua sendo o distrito da porta, já visitado.
	# Nas Catacumbas também: o distrito delas é o limiar (a02).
	# E na Casa da Vida: o distrito é o Arquivo.
	var room := "a02" if Catacombs.inside(self) else "archive" if LifeHouse.inside(self) else (current_room if Houses.inside(self) or NamesGallery.inside(self) else Layout.room_at(player.position))
	if room != current_room or room not in store.data["visited"]:
		current_room = room
		if room not in store.data["visited"]:
			store.data["visited"].append(room)
			Quests.refresh(self)
			_save()
		if room == "a02" and not store.data["flags"]["complete"]:
			store.data["flags"]["complete"] = true
			_save()
			if gatekeeper_encounter == null or not gatekeeper_encounter.open_threshold(): hud.show_dialog("O eco se abre", "O Porteiro caiu. Além deste limiar, as vozes das Catacumbas esperam por Senu.\n\nUma escada se abre no chão do limiar. Ao norte, uma galeria estreita sobe na direção do santuário.")
	# Com a sombra solta, o E e o aviso de interação são dela (soul_sheut.gd).
	if Sheut.capturing(self): return
	nearest = null
	var distance := INF
	for item in get_tree().get_nodes_in_group("interactables"):
		item.highlighted = false
		if not item.active:
			continue
		var candidate: float = player.position.distance_to(item.position)
		if candidate < 43.0 and candidate - item.priority < distance:
			distance = candidate - item.priority
			nearest = item
	if nearest != null:
		nearest.highlighted = true
	if Input.is_action_just_pressed("interact") and nearest != null:
		var kind := nearest.kind
		if activate(nearest):
			_senu_gesture(kind)
	if Input.is_action_just_pressed("use_item"):
		use_balm()

func activate(item: PortInteractable) -> bool:
	# A porta das casas é alcançada do ponto de saída, que no Porto 1,5× fica mais longe.
	if not is_instance_valid(item):
		return false
	var reach := 44.0 * (Layout.WORLD_SCALE if item.kind == "door" else 1.0)
	if not item.active or player.position.distance_to(item.position) > reach:
		return false
	if gatekeeper_encounter!=null and gatekeeper_encounter.activate(item):return true
	match item.kind:
		"townsfolk", "vendor":
			return Life.activate(self, item)
		"iri_mark", "iri_relic", "npc", "fisher_bell":
			return Story.activate(self, item)
		"door", "house_chest", "house_note", "shopkeeper", "questgiver", "talker":
			return Houses.activate(self, item)
		"quest_object":
			return Quests.activate(self, item)
		"boat_moor":
			return Sea.activate(self, item)
		"isle_npc", "isle_brazier", "isle_altar", "isle_net":
			return Isle.activate(self, item)
		"clue", "bell", "valve", "water_altar", "dial", "stars_altar", "boss_lock":
			return _activate_puzzle(item)
		"shrine":
			return _rest_at_shrine(item)
		"nous":
			if not store.collect(item.item_id):
				return false
			item.active = false
			_save()
			hud.toast("+1 Fragmento de Nous · [T] Árvore das Emanações")
		"daggers":
			if not store.collect(item.item_id, 0):
				return false
			store.data["weapons"].append(DemoSaveStore.WEAPONS[1])
			player.weapon_unlocked[1] = true
			item.active = false
			_save()
			hud.toast("Adagas do Reverso encontradas · [Tab] trocar arma")
		"lever":
			var flag: String = LEVER_FLAGS[item.item_id]
			store.data["flags"][flag] = true
			{"shortcut": shortcut, "aqueduct": aqueduct_gate, "echo": echo_gate}[flag].open()
			item.active = false
			_save()
			if flag == "echo":
				hud.show_dialog("A grade do Eco", "A grade cede. Do outro lado está o Santuário da Primeira Palavra, onde a jornada começou.\n\nAs vozes das Catacumbas e o santuário agora estão a poucos passos um do outro.")
			else:
				hud.toast("Aqueduto aberto · o jardim agora se liga ao mercado." if flag == "aqueduct" else "O portão cedeu. O caminho de volta sempre esteve aqui.")
		"memory":
			store.data["flags"][item.item_id] = true
			_save()
			if item.item_id == "memory_market":
				hud.show_dialog("O registro do mercador", "As cargas chegaram, mas ninguém lembrava quem as havia vendido. O relicário da ordem responde a duas testemunhas: o comércio e a travessia.\n\nO barqueiro deixou seu registro no píer inferior. A alcova esquecida fica além do pátio.\n\n— Memória fictícia do Porto")
			else:
				hud.show_dialog("A memória do barqueiro", "A água não levou a minha lembrança. Ela foi escondida entre as pedras da alcova, junto à memória do mercado. Duas marcas despertam o relicário.\n\nO jardim inundado guarda o mecanismo que devolve o caminho ao mercado.\n\n— Memória fictícia do Porto")
		"cache":
			var memories := int(store.data["flags"].get("memory_market", false)) + int(store.data["flags"].get("memory_dock", false))
			if memories < 2:
				hud.show_dialog("O relicário das testemunhas", "Duas marcas permanecem apagadas no bronze. Memórias reconhecidas: %d de 2.\n\nProcure o registro do mercador e a memória do barqueiro, no píer inferior. Este segredo é opcional; o caminho principal continua aberto." % memories)
				return false
			if not store.collect(item.item_id, 2):
				return false
			item.opened = true
			item.active = false
			_save()
			hud.toast("Relicário desperto · +2 Fragmentos de Nous", Color("e2c693"), 5)
		"glyph":
			var first: bool = not bool(store.data["flags"].get("glyph_thoth", false))
			store.data["flags"]["glyph_thoth"] = true
			_save()
			hud.show_dialog("A estela de Thoth", "O íbis olha para baixo, para quem lê. Sob o disco da lua, o escriba dos deuses anotou: “Quem guarda o nome de uma coisa a mantém de pé.”\n\n" + ("Senu aprende o glifo da mente de Thoth. Grave-o numa arma na Forja de uma torre: a cada três acertos, o alvo perde o equilíbrio." if first else "O glifo da mente de Thoth já está com Senu. Ele se grava numa arma na Forja de uma torre."))
		"inscription":
			hud.show_dialog("As últimas palavras de Iri", "“As pessoas do cais perderam mais que os nomes. Algo escreve por cima de suas memórias.\n\nSe eu não voltar, procura a guarita. A passagem antiga leva de volta à Primeira Palavra.”\n\n— Inscrição fictícia encontrada por Senu")
		"gate":
			hud.toast("O selo se desfez. Siga até as Catacumbas." if store.data["flags"]["boss"] else "O Porteiro Sem Nome sustenta este selo.")
	return true

## Gesto do Senu 3D+2D depois de uma interação aceita (só desenho; player.gd ignora com --senu-antigo).
const GESTURE_PICK := ["nous", "daggers", "house_chest", "quest_object", "iri_relic", "isle_net"]
func _senu_gesture(kind: String) -> void:
	if kind == "shrine":
		_touch_totem_gesture()
	elif kind in GESTURE_PICK:
		player.play_gesture("pegar", .62)
	elif kind in ["townsfolk", "vendor", "npc", "isle_npc", "shopkeeper", "questgiver", "door", "boat_moor"]:
		return
	else:
		player.play_gesture("interagir", .55)

func _rest_at_shrine(item: PortInteractable) -> bool:
	if Sheut.refuses(self): return false
	if _enemy_renewal_pending or Time.get_ticks_msec() < _tower_closed_until or (house_busy and not tower_travelling):
		return false
	var previous_checkpoint: String = store.data["checkpoint"]
	var previous_items: Dictionary = store.data["items"].duplicate(true)
	var previous_towers: Array = store.data["towers"].duplicate()
	store.data["checkpoint"] = item.item_id
	Tower.remember_tower(store.data, item.item_id)
	Shop.refill(store.data)
	if not _save_enemy_cycle():
		store.data["checkpoint"] = previous_checkpoint
		store.data["items"] = previous_items
		store.data["towers"] = previous_towers
		return false
	# Cancel pending strikes before the renewed enemies enter the world.
	player.reset_at(player.global_position)
	for projectile in get_tree().get_nodes_in_group("mercury_projectiles"):
		if projectile.get_parent() == actors:
			projectile.set_physics_process(false)
			projectile.queue_free()
	_enemy_renewal_pending = true
	_renew_enemies.call_deferred()
	hud.toast("Memória ancorada · vida restaurada · inimigos renovados · progresso salvo")
	_open_tower(item)
	return true

## Only a tower anchors a fresh encounter cycle. Memory updates elsewhere
## retain defeated IDs and never write a save or renew an encounter.
func _save_enemy_cycle() -> bool:
	var previous: Array = store.data["defeated"].duplicate()
	var ordinary_ids := {}
	for spawn in Layout.ENEMY_SPAWNS:
		if not spawn.get("boss", false):
			ordinary_ids[spawn["id"]] = true
	for id in Catacombs.Plan.enemy_ids() + LifeHouse.Plan.enemy_ids():
		ordinary_ids[id] = true
	store.data["defeated"] = previous.filter(func(id): return not ordinary_ids.has(id))
	if _persist_progress():
		return true
	store.data["defeated"] = previous
	return false

func _renew_enemies() -> void:
	var present := {}
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is VeilEnemy or enemy.get_parent() != actors:
			continue
		if enemy.dead or enemy.is_queued_for_deletion() or (enemy.is_boss and store.data["flags"]["boss"]) or present.has(enemy.enemy_id):
			# queue_free cannot be cancelled by reset_enemy; replace the body.
			actors.remove_child(enemy)
			enemy.queue_free()
			continue
		present[enemy.enemy_id] = true
		enemy.reset_enemy()
	for spawn in Layout.ENEMY_SPAWNS:
		if not present.has(spawn["id"]):
			_spawn_enemy(spawn["id"], spawn["tile"], spawn.get("boss", false), spawn.get("archetype", "guard"))
	Catacombs.renew(self, present)
	LifeHouse.renew(self, present)
	_enemy_renewal_pending = false

func seals_found() -> int:
	var count := 0
	for id in ["seal_bells", "seal_water", "seal_stars"]:
		count += int(store.data["flags"].get(id, false))
	return count

func refresh_seals() -> void:
	if boss_entry_gate != null and (seals_found() == 3 or store.data["flags"]["boss"]) and (gatekeeper_encounter==null or not gatekeeper_encounter.gate_locked):
		boss_entry_gate.open()
	var puzzles: Dictionary = store.data["puzzles"]
	for object in get_tree().get_nodes_in_group("interactables"):
		if object.get_parent() != actors:
			continue
		var id: String = object.item_id
		if object.kind == "bell":
			object.opened = store.data["flags"]["seal_bells"]
			object.active = not object.opened
			var note: String = id.trim_prefix("bell_")
			# Sinos já tocados na sequência atual ficam com um brilho leve.
			object.puzzle_value = 1 if note in puzzles["bells"] else 0
			object.label = "Tocar sino da " + {"moon": "Lua", "sun": "Aurora", "star": "Estrela"}[note] + " · %d/3 notas" % puzzles["bells"].size()
		elif object.kind in ["valve", "water_altar"]:
			object.opened = store.data["flags"]["seal_water"]
			object.active = not object.opened
			object.puzzle_value = int(puzzles["water"])
			var verb: String = {"valve_two": "Fonte menor +2", "valve_three": "Fonte maior +3", "valve_drain": "Drenar uma marca", "valve_reset": "Recircular · zerar as fontes", "water_altar": "Conferir oferenda da maré"}[id]
			object.label = verb + " · nível %d/6" % int(puzzles["water"])
		elif object.kind == "dial":
			var index := ["star_sun", "star_moon", "star_eye"].find(id)
			object.puzzle_value = int(puzzles["stars"][index])
			object.opened = store.data["flags"]["seal_stars"]
			object.active = not object.opened
			object.label = "Girar " + ["Sol", "Lua", "Olho"][index] + " · " + ["Norte", "Leste", "Sul", "Oeste"][object.puzzle_value]
		elif object.kind == "stars_altar":
			object.opened = store.data["flags"]["seal_stars"]
			object.active = not object.opened
		elif object.kind == "boss_lock":
			object.opened = seals_found() == 3 or store.data["flags"]["boss"]
			object.label = "Porta das Três Lembranças · %d/3 selos" % seals_found()
		elif object.kind == "gate":
			object.opened = store.data["flags"]["boss"]
			object.label = "Examinar o selo desfeito" if object.opened else "Examinar o selo das Catacumbas"
		object.queue_redraw()

func _award_seal(flag: String, title: String) -> bool:
	if store.data["flags"][flag]:
		return false
	var required_clue: String = {"seal_bells": "bells_clue", "seal_water": "water_clue", "seal_stars": "stars_clue"}[flag]
	if not store.data["flags"][required_clue]:
		var place: String = {"bells_clue": "Arquivo dos Nomes Velados", "water_clue": "Cisterna das Duas Fontes", "stars_clue": "Terraço do Farol Partido"}[required_clue]
		hud.show_dialog("Uma lembrança ainda está ausente", "O mecanismo respondeu, mas Senu ainda não reconhece sua inscrição. Procure a memória escrita em: %s.\n\nA orientação fica guardada depois da leitura." % place)
		return false
	store.data["flags"][flag] = true
	store.collect("reward_" + flag, 1)
	refresh_seals()
	_save()
	hud.show_dialog(title, "Uma lembrança retorna ao bronze da guarita. Selos despertos: %d de 3.\n\n+1 Fragmento de Nous. Medite numa torre para ancorar os mecanismos e esta descoberta.\n\n%s" % [seals_found(), "A Porta das Três Lembranças se abriu. O Porteiro espera." if seals_found() == 3 else "As outras marcas apontam para os Sinos ao norte, a Cisterna ao sul e o Observatório a leste."])
	return true

func _activate_puzzle(item: PortInteractable) -> bool:
	var id := item.item_id
	var puzzles: Dictionary = store.data["puzzles"]
	match item.kind:
		"clue":
			store.data["flags"][id] = true
			_save()
			match id:
				"bells_clue":
					hud.show_dialog("A liturgia das três vozes", "A noite escuta primeiro. A aurora responde. Só então a estrela guarda o nome.\n\nNa Praça dos Três Sinos, toque: LUA → AURORA → ESTRELA. Um som fora da ordem desfaz apenas a sequência atual.\n\nA praça fica a leste deste Arquivo, além da passagem estreita.")
				"water_clue":
					hud.show_dialog("As duas fontes", "A fonte menor oferece duas marcas; a maior, três. Cada fonte pode ser aberta uma vez. O dreno retira uma marca.\n\nO Santuário Soterrado, a oeste das Comportas, aceita QUATRO marcas, vindas das DUAS fontes.\n\nSe errar, use RECIRCULAR na válvula leste para zerar o nível e rearmar ambas as fontes. Drenar até zero também permite recomeçar.")
				"stars_clue":
					hud.show_dialog("O céu gravado no farol", "O Sol procura a aurora: LESTE. A Lua descansa no poente: OESTE. O Olho observa a margem inferior: SUL.\n\nNo Observatório ao sul do Farol, cada toque gira um obelisco: Norte → Leste → Sul → Oeste. Depois confira o altar no canto sudeste.")
				"memory_pilgrim":
					hud.show_dialog("A viagem que não acaba", "Entre o Arquivo e os Sinos existe um caminho de volta ao Santuário. Nenhuma ala é uma prisão.\n\nA porta do Porteiro exige três lembranças: Voz, Maré e Céu. As passagens de volta abreviam a viagem depois da descoberta.")
				"memory_copper":
					hud.show_dialog("A rota das ânforas", "As cargas davam a volta pelo Farol e voltavam pelo Reservatório. O velho cais liga este distrito ao Embarcadouro: procure a travessia a oeste.\n\nAs marcas dos obeliscos foram copiadas nas pedras do Farol.")
		"bell":
			if store.data["flags"]["seal_bells"]:
				return false
			var order := ["moon", "sun", "star"]
			var note := id.trim_prefix("bell_")
			var sequence: Array = puzzles["bells"]
			if sequence.size() >= order.size():
				sequence.clear()
			var broken: bool = note != order[sequence.size()]
			# O sino balança e brilha: dourado quando a nota é a certa, avermelhado quando quebra a harmonia.
			item.ring(not broken or note == order[0])
			if broken:
				sequence.clear()
			if note == order[sequence.size()]:
				sequence.append(note)
			if sequence.size() == 3:
				return _award_seal("seal_bells", "A lembrança da Voz")
			refresh_seals()
			_save()
			# Only one toast is visible, so the warning replaces the progress line.
			if broken and sequence.is_empty():
				hud.toast("A harmonia se desfaz. Recomece pela Lua.", Color("d9ad8a"))
			elif broken:
				hud.toast("A harmonia se desfaz. A Lua recomeça a sequência · 1 de 3 notas.", Color("d9ad8a"))
			else:
				hud.toast("Sinos: %d de 3 notas reconhecidas." % sequence.size())
		"valve":
			var sources: Array = puzzles["water_sources"]
			if id == "valve_reset":
				puzzles["water"] = 0
				sources[0] = false
				sources[1] = false
			elif id == "valve_drain":
				puzzles["water"] = maxi(0, int(puzzles["water"]) - 1)
				if int(puzzles["water"]) == 0:
					sources[0] = false
					sources[1] = false
			else:
				var source_index := 0 if id == "valve_two" else 1
				if sources[source_index]:
					hud.toast("Esta fonte já foi aberta. Drene até zero para rearmar as duas.")
					return false
				sources[source_index] = true
				puzzles["water"] = mini(6, int(puzzles["water"]) + (2 if source_index == 0 else 3))
			refresh_seals()
			_save()
			hud.toast("Cisterna: %d marcas · duas fontes %s" % [int(puzzles["water"]), "abertas" if sources[0] and sources[1] else "incompletas"])
		"water_altar":
			if int(puzzles["water"]) == 4 and puzzles["water_sources"][0] and puzzles["water_sources"][1]:
				return _award_seal("seal_water", "A lembrança da Maré")
			hud.show_dialog("A oferenda incompleta", "O altar exige QUATRO marcas e a água das DUAS fontes. Nível atual: %d.\n\nA inscrição junto à Cisterna explica as válvulas. Se necessário, drene até zero para recomeçar." % int(puzzles["water"]))
			return false
		"dial":
			var index := ["star_sun", "star_moon", "star_eye"].find(id)
			puzzles["stars"][index] = (int(puzzles["stars"][index]) + 1) % 4
			refresh_seals()
			_save()
			hud.toast(item.label)
		"stars_altar":
			# A reopened save brings the positions back from JSON as floats.
			if puzzles["stars"].map(func(value): return int(value)) == [1, 3, 2]:
				return _award_seal("seal_stars", "A lembrança do Céu")
			hud.show_dialog("O céu ainda não responde", "Os três obeliscos não formam a orientação gravada no Farol.\n\nCada toque gira apenas um deles. As posições atuais ficam salvas; você pode corrigir qualquer orientação sem recomeçar a exploração.")
			return false
		"boss_lock":
			hud.show_dialog("A Porta das Três Lembranças", "Selos despertos: %d de 3.\n\nVOZ — Arquivo e Praça dos Sinos, ao norte.\nMARÉ — Cisterna e Santuário Soterrado, ao sul.\nCÉU — Farol e Observatório, no distrito leste.\n\n%s" % [seals_found(), "A passagem está aberta." if item.opened else "A porta só cederá quando as três lembranças retornarem."])
	return true

func buy_skill(id: String) -> bool:
	if not can_learn_skills() or not store.purchase(id):
		return false
	_apply_upgrades(false)
	_save()
	return true

func talk_to_resident(id: String) -> bool:
	return Quests.talk(self, id)

func _apply_upgrades(restore_health: bool) -> void:
	var previous_max: int = player.max_health
	var effects := Skills.effects(store.data["skills"])
	player.configure_skills(store.data["skills"])
	player.max_health = 100 + int(effects["health_bonus"]) + Economy.health_bonus(Economy.level(store.data)) + Shop.health_bonus(store.data)
	# O dano das lojas depende da arma salva como equipada (_stats_changed a atualiza).
	player.damage_bonus = int(effects["damage_bonus"]) + Economy.damage_bonus(Economy.level(store.data)) + Shop.damage_bonus(store.data, str(store.data["equipped"])) + Tower.forge_bonus(store.data, str(store.data["equipped"])) + Families.damage_bonus(store.data, str(store.data["equipped"]))
	# Fase 5: dano percentual da árvore sobre o dano base da arma na mão.
	player.damage_bonus += roundi(float(player.equipped_weapon().damage) * float(effects["damage_percent"]))
	player.power_cooldown_scale = float(effects["power_cooldown_scale"])
	_apply_shop_dodge()
	_update_skill_perception()
	if restore_health:
		player.heal_full()
	else:
		player.health = mini(player.max_health, player.health + maxi(0, player.max_health - previous_max))

func _update_skill_perception() -> void:
	var enabled := player.has_skill("olho_escriba")
	for item in get_tree().get_nodes_in_group("interactables"):
		if not item is PortInteractable:
			continue
		var optional: bool = item.kind in ["nous", "daggers", "cache", "memory", "iri_mark", "iri_relic", "quest_object"]
		var unread: bool = not bool(store.data["flags"].get(item.item_id, false))
		var offset: Vector2 = item.global_position - player.global_position
		var nearby := Vector2(offset.x, offset.y / SenuPlayer.ISO_Y).length() <= 220.0
		item.perceived = enabled and optional and item.active and not item.opened and unread and nearby

func _stats_changed() -> void:
	var equipped: String = player.equipped_weapon().id
	if equipped != store.data["equipped"]:
		store.data["equipped"] = equipped
		# As têmperas da Forja valem só para a arma na mão.
		_apply_upgrades(false)
		_save()

func _feedback(message: String, color: Color) -> void:
	if hud != null:
		hud.toast(message, color, 1.4)

func _on_enemy_defeated(id: String, is_boss: bool) -> void:
	if id not in store.data["defeated"]:
		store.data["defeated"].append(id)
	count_kill()
	if is_boss:
		store.data["flags"]["boss"] = true
		if gatekeeper_encounter!=null:gatekeeper_encounter.award_victory()
		exit_gate.open()
		refresh_seals()
		hud.toast("PORTEIRO VENCIDO · O selo das Catacumbas se desfez.", Color("dfc38c"), 5)
		# Fase 4: a sombra de Apep que o Porteiro guardava vira um glifo.
		get_tree().create_timer(5.2).timeout.connect(func():
			if is_instance_valid(hud): hud.toast("Glifo aprendido · Sombra de Apep · grave-o numa arma na Forja de uma torre", Inscriptions.color("apep"), 5))
	_save()

## Fase 5, Visão do véu: a cada 20 inimigos vencidos nesta sessão, Nous a mais.
func count_kill() -> void:
	_tree_kills += 1
	var tree_nous := TreeCombat.nous_for_kill(player.tree, _tree_kills)
	if tree_nous > 0:
		store.data["fragments"] = int(store.data["fragments"]) + tree_nous
		hud.toast("Visão do véu · +%d Nous" % tree_nous, Color("e8d6a0"), 2.5)

func _on_player_died() -> void:
	Sheut.on_death(self)
	respawning = true
	DeathShade.on_death(self)
	hud.toast("A memória persiste. Retorne à última palavra.", Color("dfb5b0"), 2)
	await get_tree().create_timer(1.5).timeout
	player.reset_at(Layout.iso(checkpoints[store.data["checkpoint"]]))
	Sea.respawn(self)
	Catacombs.respawned(self)
	LifeHouse.respawned(self)
	var camera: Camera2D = player.get_node("IsometricCamera")
	camera.reset_smoothing()
	respawning = false

## Existing quest, combat and shop call sites synchronize the current session.
## Persisting those events automatically would bypass the tower-only rule.
func _save() -> bool:
	store.data["equipped"] = player.equipped_weapon().id if player != null else store.data["equipped"]
	return true

func has_unsaved_progress() -> bool:
	return store.data != _last_anchored_data

## Called only by the tower's encounter-cycle transaction.
func _persist_progress() -> bool:
	_save()
	if day_night != null and day_night.running: day_night.write(store.data)
	var success := store.save_progress()
	if success:
		_last_anchored_data = store.data.duplicate(true)
		tower_anchored_this_session = true
	elif hud != null:
		hud.toast(store.last_error, Color("e4aaa0"), 6)
	return success

func objective() -> String:
	if LifeHouse.inside(self): return LifeHouse.objective(self)
	return Catacombs.objective(self) if Catacombs.inside(self) else port_objective()

## O da travessia do Porto, esteja Senu onde estiver.
func port_objective() -> String:
	if store.data["flags"]["complete"]:
		if store.data["flags"].get("echo", false):
			return "Grade do Eco aberta · desça às Catacumbas pela escada do limiar."
		return "Suba pela Galeria do Eco e erga a grade do santuário."
	if store.data["flags"]["boss"]:
		return "Atravesse o limiar das Catacumbas."
	if seals_found() == 3:
		return "Enfrente o Porteiro Sem Nome."
	if not store.data["flags"]["seal_bells"]:
		return "Selos %d/3 · Explore o Arquivo e os Sinos ao norte." % seals_found()
	if not store.data["flags"]["seal_water"]:
		return "Selos %d/3 · Investigue a Cisterna ao sul do jardim." % seals_found()
	return "Selos %d/3 · Procure o Farol e o Observatório a leste." % seals_found()

func start_journey() -> void:
	_save()
	if not bool(store.data["flags"].get("opening_seen", false)):
		_play_opening()
		return
	_resume_journey()

func _resume_journey(after_arrival := false) -> void:
	hud.show_overlay("")
	if after_arrival:
		hud.toast("O caminho dos armazéns segue a leste, depois do mercado · [E] interagir, [Esc] ajuda", Color("d8c9a8"), 6)
		return
	hud.toast("Senu desperta à margem da Inversão · [E] interagir, [Esc] ajuda", Color("d8c9a8"), 5)

func _play_opening() -> void:
	if opening_active: return
	# Rodar o jogo sem o editor depois de uma atualização deixa o cache de classes
	# (.godot) velho, e a abertura pode não compilar: segue sem ela em vez de
	# esconder o mundo e travar numa tela preta. JOGAR.cmd reimporta nesses casos.
	var former: bool = "--abertura-antiga" in OS.get_cmdline_user_args() or get_tree().has_meta("nono_abertura_antiga")
	var opening_script: Script = FormerOpening if former else Opening
	if not opening_script.can_instantiate():
		push_error("A abertura não pôde ser carregada; reimporte o projeto (JOGAR.cmd faz isso).")
		_resume_journey()
		return
	opening_active = true
	player.controls_enabled = false
	hud.set_process_unhandled_input(false)
	hud.hide()
	world_container.hide()
	world_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_opening_layer = CanvasLayer.new()
	_opening_layer.name = "OpeningCinematic"
	_opening_layer.layer = 80
	add_child(_opening_layer)
	_opening_player = opening_script.new()
	_opening_player.connect("finished", _opening_finished)
	_opening_layer.add_child(_opening_player)
	# The arrival is staged on the Cais dos Esquecidos itself; Senu is handed over there.
	if _opening_player.has_method("attach_world"): _opening_player.call("attach_world", self)
	get_tree().paused = true
	_opening_player.call("begin")

func _opening_finished() -> void:
	if not opening_active: return
	opening_active = false
	if is_instance_valid(_opening_layer): _opening_layer.queue_free()
	_opening_player = null
	_opening_layer = null
	world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_container.show()
	var follow := player.get_node_or_null("IsometricCamera") as Camera2D
	if follow != null:
		follow.reset_smoothing()
		# Sem isto, o primeiro quadro do jogo ainda mostra o lugar onde a câmera estava antes.
		follow.force_update_scroll()
	player.controls_enabled = true
	hud.show()
	hud.set_process_unhandled_input(true)
	store.data["flags"]["opening_seen"] = true
	_save()
	_resume_journey(true)

func begin_new_journey() -> void:
	if not store.archive_progress():
		hud.toast("Não foi possível arquivar o progresso. A jornada atual foi preservada.", Color("e4aaa0"), 6)
		return
	get_tree().set_meta("nono_fresh_journey", true)
	get_tree().set_meta("nono_autostart", true)
	_restart_for_new_journey()

func _restart_for_new_journey() -> void:
	hud.open_veil(func(): LoadingVeil.rebuild(get_tree()))

func quit_without_save() -> void:
	# Leaving must not anchor discoveries, purchases, upgrades, or enemy cycles.
	_exit_to_desktop()

## Compatibility for older launch/menu callers; no save occurs on this path.
func save_and_quit() -> void:
	quit_without_save()

func _exit_to_desktop() -> void:
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and store != null:
		quit_without_save()

func _capture(suffix: String = "") -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := "res://qa/porto_demo%s.png" % suffix
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa"))
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE_SAVED ", ProjectSettings.globalize_path(path))
	get_tree().quit()

# Economia de combate (Gustavo, 27/10/2026): inimigos deixam XP e óbolos.
# As regras ficam em scripts/economy/economy.gd e as moedas em loot_drop.gd.
const Economy = preload("res://scripts/economy/economy.gd")
const Loot = preload("res://scripts/world/loot_drop.gd")
var _loot_save_pending := false

func _drop_loot(id: String, is_boss: bool, enemy: VeilEnemy) -> void:
	# Cada vida paga uma vez. Descansar inicia outro ciclo dos inimigos comuns.
	if id in store.data["defeated"] or not is_instance_valid(enemy):
		return
	var reward := Economy.reward_for(id, enemy.archetype, is_boss)
	for piece in Economy.xp_pieces(reward["xp"]):
		_spawn_loot("xp", piece, enemy.position)
	for piece in Economy.coin_pieces(reward["coins"]):
		_spawn_loot("coin", piece, enemy.position)

func _spawn_loot(kind: String, value: int, at: Vector2) -> void:
	var drop := Loot.new()
	drop.kind = kind
	drop.value = value
	drop.target = player
	drop.collector = collect_loot
	drop.position = at
	# O inimigo morre dentro do passo de física do golpe de Senu.
	actors.add_child.call_deferred(drop)

func collect_loot(kind: String, value: int) -> void:
	if kind == "xp":
		var levels := Economy.grant_xp(store.data, value)
		if levels > 0:
			_apply_upgrades(false)
			hud.toast("NÍVEL %d · vida máxima %d · dano +%d" % [Economy.level(store.data), player.max_health, Economy.damage_bonus(Economy.level(store.data))], Color("e2c693"), 4)
	else:
		Economy.add_coins(store.data, value)
	if hud.has_method("loot_gained"):
		hud.loot_gained(kind, value)
	_save_soon()

func _save_soon() -> void:
	# Várias moedas chegam juntas: sincronize a sessão após a última.
	# O arquivo em disco só muda quando Senu medita numa torre.
	if _loot_save_pending:
		return
	_loot_save_pending = true
	# Conectado, e não com await: se a cena for recarregada antes, a ligação cai junto.
	get_tree().create_timer(1.0).timeout.connect(_flush_loot_save)

func _flush_loot_save() -> void:
	_loot_save_pending = false
	_save()

# Casas (Gustavo, 27/10/2026): portas, interiores e baús em scripts/world/houses.gd.
const Houses = preload("res://scripts/world/houses.gd")
## Id da casa onde Senu está, ou "" no Porto.
var inside_house := ""
## Verdadeiro durante o escurecimento de uma porta.
var house_busy := false

## Posição de Senu no mapa do HUD: dentro de uma casa, a porta de fora.
func map_position() -> Vector2:
	if LifeHouse.inside(self): return LifeHouse.map_position()
	return Catacombs.map_position() if Catacombs.inside(self) else Houses.map_position(self)

# Lojas e bálsamo (Gustavo, 27/10/2026): regras em scripts/economy/shop_catalog.gd.
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const BALM_INTERVAL_MS := 600
var _last_balm_ms := -BALM_INTERVAL_MS

func buy_item(id: String) -> bool:
	if not Shop.purchase(store.data, id):
		return false
	_apply_upgrades(false)
	if Shop.ITEMS[id].has("glyph"):
		hud.toast("Glifo aprendido · %s · grave-o numa arma na Forja de uma torre" % Inscriptions.glyph_name(str(Shop.ITEMS[id]["glyph"])), Inscriptions.color(str(Shop.ITEMS[id]["glyph"])), 4)
	Houses.sound(player, "pickup_coin", player.global_position)
	_save()
	return true

## A esquiva das Sandálias parte do valor original de Senu, guardado na primeira vez.
var _base_dodge_cooldown := -1.0
var _base_dodge_invulnerability := -1.0

func _apply_shop_dodge() -> void:
	if _base_dodge_cooldown < 0:
		_base_dodge_cooldown = player.dodge_cooldown
	if _base_dodge_invulnerability < 0:
		_base_dodge_invulnerability = player.dodge_invulnerability
	var effects := Skills.effects(store.data["skills"])
	player.dodge_cooldown = _base_dodge_cooldown * Shop.dodge_scale(store.data) * float(effects["dodge_cooldown_scale"])
	player.dodge_invulnerability = _base_dodge_invulnerability + float(effects["dodge_iframe_bonus"])

func use_balm() -> bool:
	if player.dead or not player.controls_enabled or Time.get_ticks_msec() - _last_balm_ms < BALM_INTERVAL_MS:
		return false
	var capacity := Shop.capacity(store.data, "balsamo")
	if capacity <= 0:
		hud.toast("Sem jarros de bálsamo · o Empório de Merit fica no Armazém das Vozes.", Color("d9ad8a"))
		return false
	if player.health >= player.max_health:
		hud.toast("A vida já está cheia.", Color("d8c9a8"), 1.6)
		return false
	if not Shop.spend_charge(store.data, "balsamo"):
		hud.toast("Bálsamo esgotado · medite num santuário para recarregar.", Color("d9ad8a"))
		return false
	_last_balm_ms = Time.get_ticks_msec()
	var healed := mini(player.max_health - player.health, Shop.balm_heal(store.data))
	player.health += healed
	hud.toast("Bálsamo · +%d de vida · %d/%d" % [healed, Shop.charges(store.data, "balsamo"), capacity], Color("9bc9ae"), 1.8)
	_save_soon()
	return true

# --- Barco de Sabu e Ilha do Bennu (Gustavo, 27/10/2026; docs/MUNDO_BARCO_ILHA.md) ---
const Sea = preload("res://scripts/world/sea.gd")
const Isle = preload("res://scripts/world/isle.gd")
## O barco (sea_boat.gd) e o píer onde ele está amarrado ("sabu" ou "bennu").
var boat: CharacterBody2D
var boat_dock := "sabu"
## Senu está remando; sea_busy cobre o salto entre o píer e o barco.
var at_sea := false
var sea_busy := false

# --- Fase 2 (15/12/2026): menu da torre, Forja, Banho de Maria e sombra de Senu ---
# Regras em scripts/progression/tower_services.gd; menu em scripts/ui/tower_panel.gd;
# sombra em scripts/world/death_shade.gd. Ver docs/SALVAR_NAS_TORRES.md.
const Tower = preload("res://scripts/progression/tower_services.gd")
const Families = preload("res://scripts/progression/weapon_families.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
## A torre onde Senu medita com o menu aberto; null fora dela.
var tower_item: PortInteractable = null
## Alguma torre já gravou nesta sessão (a sombra só mexe no disco da jornada gravada).
var tower_anchored_this_session := false
const TreeCombat = preload("res://scripts/progression/tree_combat.gd")
const NamesGallery = preload("res://scripts/world/names_gallery.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
var _tree_kills := 0
var _tower_closed_until := 0
var _tower_modes: Array = []

## Árvore, Forja e Banho só funcionam com Senu meditando numa torre.
func can_learn_skills() -> bool:
	return is_instance_valid(tower_item)

## Gesto da torre: "tocar_totem" no Senu 3D+2D; o antigo (--senu-antigo) ajoelha como antes.
func _touch_totem_gesture() -> void:
	if Arte3D2D.on("senu"):
		player.play_gesture("tocar_totem", 3600.0 if is_instance_valid(tower_item) else 1.6)
	else:
		player.play_gesture("meditar", 1.6)

## Depois de gravar: Senu põe a mão no totem e o menu abre sobre o mundo (pausado).
func _open_tower(item: PortInteractable) -> void:
	tower_item = item
	player.controls_enabled = false
	player.velocity = Vector2.ZERO
	if item.has_method("stand_points"):
		# O primeiro lugar livre (o corpo de Senu cabe ali) entre os preferidos.
		for spot: Dictionary in item.stand_points(player.global_position):
			# Fora do espaço de física (mundo pausado com o corpo retirado), test_move só avisa: vale o primeiro lugar.
			if PhysicsServer2D.body_get_space(player.get_rid()).is_valid() and player.test_move(Transform2D(0.0, spot["at"]), Vector2(0, -.5)):
				continue
			player.global_position = spot["at"]
			player.facing = spot["facing"]
			break
	# Pausado o mundo, Senu e o totem seguem animando (respiração e veios).
	_tower_modes = [player.process_mode, item.process_mode]
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	item.process_mode = Node.PROCESS_MODE_ALWAYS
	item.set("touching", true)
	item.set_meta("toucher", player)
	# Chegando de viagem, Senu só toca a pedra e se levanta (tower_travel.gd).
	if not tower_travelling: hud.show_overlay("tower")

## O HUD fechou o menu (Levantar, Esc ou "Continuar jornada"): se algo mudou desde a
## gravação da meditação, grava de novo pela mesma transação da torre.
func tower_overlay_closed() -> void:
	if not is_instance_valid(tower_item):
		tower_item = null
		return
	var item := tower_item
	if has_unsaved_progress():
		_save_enemy_cycle()
	tower_item = null
	_tower_closed_until = Time.get_ticks_msec() + 350
	if _tower_modes.size() == 2:
		player.process_mode = _tower_modes[0]
		item.process_mode = _tower_modes[1]
	item.set("touching", false)
	player.gesture = ""
	player.controls_enabled = true

## Viagem entre torres (28/12/2026): o menu Viajar leva Senu a outra torre em que já meditou.
const TowerTravel = preload("res://scripts/world/tower_travel.gd")
var tower_travelling := false

func tower_travel(id: String) -> bool:
	return TowerTravel.travel(self, id)

## Dia e noite (28/12/2026): relógio, luz, luminárias, portas e bancas (docs/DIA_E_NOITE.md).
const DayNight = preload("res://scripts/world/day_night.gd")
var day_night: Node

## Esperar na torre até "amanhecer" ou "anoitecer"; a hora nova é gravada ao levantar.
func tower_wait(id: String) -> bool:
	if day_night == null or not can_learn_skills():
		return false
	return day_night.wait_until(id)

func tower_forge(weapon_id: String) -> bool:
	if not can_learn_skills() or not Tower.forge(store.data, weapon_id):
		return false
	_apply_upgrades(false)
	_save()
	return true

## Fase 4: grava (ou troca) o glifo de uma arma, no menu Inscrição da torre.
func tower_inscribe(weapon_id: String, glyph: String) -> bool:
	if not can_learn_skills() or not Inscriptions.inscribe(store.data, weapon_id, glyph):
		return false
	player.configure_weapons(store.data)
	_apply_upgrades(false)
	_save()
	return true

## Fase 3: sobe a arma de estágio na Forja da torre, com o domínio pleno.
func tower_ascend(weapon_id: String) -> bool:
	if not can_learn_skills() or not Families.ascend(store.data, weapon_id):
		return false
	player.configure_weapons(store.data)
	_apply_upgrades(false)
	_save()
	return true

## Devolve os Nous do Banho de Maria, ou -1.
func tower_bath() -> int:
	if not can_learn_skills():
		return -1
	var refund := Tower.bath(store.data)
	if refund < 0:
		return -1
	_apply_upgrades(false)
	_save()
	return refund
