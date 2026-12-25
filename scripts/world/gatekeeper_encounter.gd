extends Node
## Coordinates the existing HUD/dialogue, gates, tower-only save and boss actor.
const Boss=preload("res://scripts/actors/nameless_gatekeeper.gd")
const Dialogue=preload("res://resources/dialogue/gatekeeper_dialogue.gd")
const Layout=preload("res://scripts/world/port_layout.gd")
const Film=preload("res://scripts/ui/shadow_scene.gd")
const FilmPlan=preload("res://resources/dialogue/gatekeeper_shadow.gd")
const MEMORY=preload("res://assets/shaders/shadow_memory.gdshader")
const Record=preload("res://scripts/world/gatekeeper_record.gd")
var game: Node2D
var gate_locked:=false
var sequence:=""
var _pending:=""
var _camera_state: Dictionary={}
var _previous_controls:=true
var _hold:=0.0
var _focused:=true
var _skip_label: Label
var _sequence_time:=0.0
var _narrative_stage:=""
var _reveal_left:=0.0
var _reveal_from:=Vector2.ZERO
## Cena em teatro de sombras (docs/CENAS_PORTEIRO.md) e o tom de sombra e ouro da metade da luta.
var _film: Control
var _film_layer: CanvasLayer
var _shade:=0.0
var _shade_material: ShaderMaterial

func setup(owner_game: Node2D) -> void:
	game=owner_game
	process_mode=Node.PROCESS_MODE_ALWAYS
	preload("res://scripts/world/gatekeeper_dressing.gd").build(game)
	if "porteiro" in game.store.data["defeated"]:game.store.data["flags"]["boss"]=true
	if game.store.data["flags"]["boss"]:
		game.exit_gate.open()
		game.boss_entry_gate.open()
		if not is_instance_valid(game.boss):
			var corpse:=Boss.new()
			corpse.enemy_id="porteiro"
			corpse.target=game.player
			corpse.position=Layout.iso(Vector2(-6,23))
			game.actors.add_child(corpse)
			corpse.set_loaded_defeat()
			game.boss=corpse
	if game.boss is Boss:game.boss.sequence_requested.connect(_request)
	var score:="res://scripts/audio/gatekeeper_music%s.gd"%("_antiga" if preload("res://scripts/audio/place_music.gd").former(get_tree()) else "")
	var music: Node=load(score).new()
	music.name="GatekeeperMusic"
	music.boss=game.boss
	add_child(music)
	game.player.died.connect(_on_player_died)
	for record in Dialogue.RECORDS:
		var item:=Record.new()
		item.item_id=record["id"]
		item.kind="gatekeeper_record"
		item.label="Ler registro do porto"
		item.position=Layout.iso(record["tile"])
		game.actors.add_child(item)
	var remains:=Record.new()
	remains.item_id="gatekeeper_remains"
	remains.kind="gatekeeper_remains"
	remains.label="Examinar os pertences do Porteiro"
	remains.position=Layout.iso(Vector2(-6,23))+Vector2(15,0)
	remains.active=bool(game.store.data["flags"]["boss"])
	game.actors.add_child(remains)

func _process(delta: float) -> void:
	if not is_instance_valid(game):return
	_tint(delta)
	if not is_instance_valid(game.boss) or not (game.boss is Boss):return
	var boss: Boss=game.boss
	if _reveal_left>0:
		_reveal_left=maxf(0,_reveal_left-delta)
		var camera: Camera2D=game.player.get_node("IsometricCamera")
		var fraction:=1-_reveal_left/1.2
		camera.global_position=_reveal_from.lerp(game.exit_gate.global_position+Vector2(65,-36),smoothstep(0,1,fraction))
		camera.force_update_scroll()
		if _reveal_left<=0:finish_reveal()
		return
	if boss.mode==Boss.Mode.DORMANT and gate_locked:_unlock_gate()
	if is_instance_valid(_film):
		if sequence!="limiar":boss.advance_narrative(delta)
		# Fechar por fora (outra tela, teste) solta o jogo pelo mesmo caminho.
		if game.hud.overlay!="cena":finish_sequence(false)
		return
	if not sequence.is_empty():
		_sequence_time+=delta
		var bubble=game.hud.get_node_or_null("NpcSpeechBubble")
		var page:=int(bubble.page_index) if bubble!=null else 0
		var stage:=sequence
		if sequence=="intro":stage="kneel" if page==0 and _sequence_time<.7 else ("rise" if page<7 else "idle_desperate")
		elif sequence=="phase":stage="despair" if page<2 else "rise"
		elif sequence=="defeat":stage="defeat"
		if stage!=_narrative_stage:
			if sequence=="phase" and stage=="rise":boss.play_vocal("scream")
			if sequence=="intro" and stage=="idle_desperate":boss.play_vocal("nervous_laugh")
			_narrative_stage=stage
			boss.narrative_clip=stage
			boss.narrative_elapsed=0
		boss.advance_narrative(delta)
		if sequence=="phase" and page<2:boss.narrative_elapsed=minf(boss.narrative_elapsed,1.7)
		if sequence=="defeat" and page==0:boss.narrative_elapsed=minf(boss.narrative_elapsed,1.9)
		if _focused and Input.is_key_pressed(KEY_SPACE):_hold+=delta
		else:_hold=0
		if is_instance_valid(_skip_label):_skip_label.text="Segure Espaço por 3 s para pular"+(" · %d%%"%mini(100,roundi(_hold/3*100)) if _hold>0 else "")
		if game.hud.overlay!="dialog" or _hold>=3:finish_sequence(_hold>=3)
		return
	if not _pending.is_empty() and game.hud.overlay=="":
		_start_sequence(_pending)
		return
	if boss.mode==Boss.Mode.DORMANT and not game.respawning and not game.opening_active and game.hud.overlay=="" and not game.player.dead:
		if Layout.room_at(game.player.position)=="b1" and game.seals_found()==3:
			if "gatekeeper_intro_seen" in game.store.data["collected"]:
				boss.start_fight()
				_lock_gate()
			else:boss.begin_intro()

func _request(kind: String) -> void:
	_pending=kind

static func former_scenes(tree: SceneTree) -> bool:
	return "--cenas-porteiro-antigas" in OS.get_cmdline_user_args() or tree.has_meta("nono_cenas_porteiro_antigas")

## Primeiro passo nas Catacumbas. Devolve falso se a apresentação antiga estiver pedida.
func open_threshold() -> bool:
	if former_scenes(get_tree()):return false
	_pending="limiar"
	return true

func _start_sequence(kind: String) -> void:
	_pending=""
	if kind!="phase" and not former_scenes(get_tree()):
		_start_film(kind)
		return
	sequence=kind
	_sequence_time=0
	_narrative_stage=""
	_hold=0
	_quiet_player()
	var camera: Camera2D=game.player.get_node("IsometricCamera")
	_free_camera(camera)
	camera.global_position=game.boss.global_position+Vector2(0,-22)
	camera.reset_smoothing()
	camera.force_update_scroll()
	var text: String={"intro":Dialogue.INTRO,"phase":Dialogue.PHASE,"defeat":Dialogue.DEFEAT}[kind]
	game.hud.show_conversation("O Porteiro Sem Nome",text,"porteiro")
	var floor_names=game.layout.get_node_or_null("GatekeeperFloorNames")
	if floor_names!=null:floor_names.queue_redraw()
	_skip_label=Label.new()
	_skip_label.name="GatekeeperSkip"
	_skip_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_skip_label.offset_top=-28
	_skip_label.offset_bottom=-6
	_skip_label.offset_right=0
	_skip_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_skip_label.add_theme_font_override("font",game.hud.font)
	_skip_label.add_theme_font_size_override("font_size",14)
	_skip_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	game.hud.add_child(_skip_label)

func _quiet_player() -> void:
	_previous_controls=game.player.controls_enabled
	game.player.cancel_actions()
	for projectile in get_tree().get_nodes_in_group("mercury_projectiles"):
		if projectile.get_parent()==game.actors:
			projectile.set_physics_process(false)
			projectile.queue_free()
	game.player.controls_enabled=false

## A câmera fica onde o jogo a deixou: quando o pano abre, o quadro já é o da partida.
func _start_film(kind: String) -> void:
	sequence=kind
	_quiet_player()
	game.hud.show_overlay("cena")
	game.hud.visible=false
	game.hud.set_process_unhandled_input(false)
	get_tree().paused=true
	_film_layer=CanvasLayer.new()
	_film_layer.layer=60
	add_child(_film_layer)
	_film=Film.new()
	_film.name="CenaDoPorteiro"
	_film.title={"intro":"O Porteiro Sem Nome","defeat":"","limiar":"Catacumbas do Eco"}[kind]
	_film.subtitle="Onde as vozes chegam antes" if kind=="limiar" else ""
	_film_layer.add_child(_film)
	_film.covered.connect(_on_film_covered)
	_film.finished.connect(finish_sequence)
	_film.begin(FilmPlan.steps(kind),game.world_container)

## Com o mapa escondido, o chefe assume a pose em que o jogador vai reencontrá-lo.
func _on_film_covered() -> void:
	if sequence=="limiar" or not is_instance_valid(game.boss):return
	game.boss.narrative_clip="idle_desperate" if sequence=="intro" else "dead"
	game.boss.narrative_elapsed=0.0 if sequence=="intro" else 10.0
	game.boss.queue_redraw()

func _drop_film() -> void:
	if not is_instance_valid(_film):return
	var film:=_film
	_film=null
	film.covered.disconnect(_on_film_covered)
	film.finished.disconnect(finish_sequence)
	film.close(true)
	_film_layer.queue_free()

## Na metade da luta o mapa vira sombra e ouro enquanto ele grita; a cor volta com a fase 2.
func _tint(delta: float) -> void:
	var wanted:=1.0 if sequence=="phase" and not former_scenes(get_tree()) else 0.0
	if _shade==0 and wanted==0:return
	if is_instance_valid(_film):
		_shade=0
		return
	_shade=move_toward(_shade,wanted,delta/.7)
	if _shade_material==null:
		_shade_material=ShaderMaterial.new()
		_shade_material.shader=MEMORY
	_shade_material.set_shader_parameter("colour",1.0-_shade)
	game.world_container.material=_shade_material if _shade>0 else null

func finish_sequence(skip_reveal: bool=false) -> void:
	if sequence.is_empty():return
	var finished:=sequence
	var filmed:=is_instance_valid(_film)
	sequence=""
	_drop_film()
	if finished=="intro":
		game.store.collect("gatekeeper_intro_seen",0)
		game.boss.start_fight()
		_lock_gate()
		if not filmed or skip_reveal:game.hud.toast("O PORTEIRO SEM NOME",Color("dfc38c"),4)
	elif finished=="phase":game.boss.resume_phase_two()
	elif finished=="defeat":
		game.boss.confirm_defeat()
		if not skip_reveal:
			game.hud.visible=true
			game.hud.show_overlay("")
			game.hud.set_process_unhandled_input(false)
			get_tree().paused=true
			_reveal_left=1.2
			var camera: Camera2D=game.player.get_node("IsometricCamera")
			if _camera_state.is_empty():_free_camera(camera)
			_reveal_from=camera.global_position
			return
	_restore()
	if finished=="limiar":game.hud.toast("Limiar das Catacumbas · Ao norte, a galeria sobe até o santuário",Color("d8c9a8"),6)

func _free_camera(camera: Camera2D) -> void:
	_camera_state={"position":camera.position,"global":camera.global_position,"top_level":camera.top_level,"zoom":camera.zoom}
	var at:=camera.global_position
	camera.top_level=true
	camera.global_position=at

func finish_reveal() -> void:
	_reveal_left=0
	_restore()
	if is_instance_valid(game) and is_instance_valid(game.hud):
		game.hud.set_process_unhandled_input(true)
		get_tree().paused=game.hud.overlay!=""

func _restore() -> void:
	if not is_instance_valid(game):return
	_drop_film()
	if is_instance_valid(_skip_label):_skip_label.queue_free()
	if is_instance_valid(game.hud) and not game.hud.visible:
		game.hud.visible=true
		game.hud.set_process_unhandled_input(true)
	if is_instance_valid(game.player):
		game.player.controls_enabled=_previous_controls
		var camera: Camera2D=game.player.get_node_or_null("IsometricCamera")
		if camera!=null and not _camera_state.is_empty():
			camera.top_level=bool(_camera_state["top_level"])
			camera.zoom=_camera_state["zoom"]
			camera.position=_camera_state["position"]
			if camera.top_level:camera.global_position=_camera_state["global"]
			camera.reset_smoothing()
			camera.force_update_scroll()
	_camera_state.clear()
	if not game.is_queued_for_deletion() and is_instance_valid(game.hud) and game.hud.overlay in ["dialog","cena"]:game.hud.show_overlay("")

func _lock_gate() -> void:
	gate_locked=true
	game.boss_entry_gate.close()

func _unlock_gate() -> void:
	gate_locked=false
	if game.seals_found()==3 or game.store.data["flags"]["boss"]:game.boss_entry_gate.open()

func _on_player_died() -> void:
	_pending=""
	sequence=""
	_reveal_left=0
	_restore()
	_unlock_gate()
	if is_instance_valid(game.boss) and game.boss is Boss and not game.store.data["flags"]["boss"]:game.boss.reset_enemy()

func award_victory() -> void:
	game.store.collect("gatekeeper_reward",2)
	game.store.collect("gatekeeper_key_spear",0)
	preload("res://scripts/data/weapon_catalog.gd").normalize_owned(game.store.data)
	game.player.configure_weapons(game.store.data)
	_unlock_gate()
	for item in get_tree().get_nodes_in_group("interactables"):
		if item.item_id=="gatekeeper_remains":
			item.active=true
			item.global_position=game.boss.global_position+Vector2(15,0)

func activate(item: PortInteractable) -> bool:
	if item.kind=="gatekeeper_record":
		for record in Dialogue.RECORDS:
			if item.item_id==record["id"]:
				game.store.collect(item.item_id,0)
				game.hud.show_dialog(record["title"],record["text"])
				return true
	if item.kind=="gatekeeper_remains" and game.store.data["flags"]["boss"]:
		award_victory() # Explicit recovery for a legacy victory, once per marker.
		game.hud.show_dialog("A Chave-Lança do Porteiro","Uma antiga arma cerimonial utilizada por um guarda de Alexandria. Pequenos sinos pendem de sua haste. Seus registros foram apagados, mas os golpes ainda conservam a memória de quem os executava.\n\nA chave-lança foi guardada no inventário.")
		return true
	return false

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:_focused=false;_hold=0
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:_focused=true

func _exit_tree() -> void:
	if is_instance_valid(game) and is_instance_valid(game.world_container) and _shade>0:game.world_container.material=null
	if not sequence.is_empty() or _reveal_left>0:
		_restore()
		if get_tree()!=null:get_tree().paused=false
