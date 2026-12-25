extends "res://scripts/ui/opening_cutscene.gd"
## Abertura em teatro de sombras (escolha de Kauã, 25/12/2026).
##
## Herda da abertura anterior tudo o que o jogo e os testes usam: o relógio, as 31 falas, Enter/E,
## segurar Espaço, a montagem no mapa e a entrega do controle. Muda o que se vê: sombra é o que já
## passou ou é contado; a cor só chega quando Senu pisa no porto e o jogador assume.
##
## Ordem: prólogo (incêndio, travessia, chegada) → conversa no cais → partida pelos armazéns →
## o pano se abre sobre o mapa do jogo, primeiro em sombra e ouro, depois em cor.
## `--abertura-antiga` volta à abertura anterior (port_demo.gd).

const Theatre = preload("res://scripts/ui/shadow_theatre.gd")
const Subtitles = preload("res://scripts/ui/shadow_subtitles.gd")
const Stage = preload("res://scripts/ui/shadow_stage.gd")
const MEMORY = preload("res://assets/shaders/shadow_memory.gdshader")
const SANS = preload("res://assets/fonts/AlegreyaSans-Medium.ttf")
const SANS_BOLD = preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
const Sfx = preload("res://scripts/audio/sfx.gd")
## Segundos do prólogo em que cada cena começa, e quando ele acaba.
const FIRE_AT := 0.0
const NIGHT_AT := 8.6
const ARRIVAL_AT := 14.0
const PROLOGUE := 18.4
## Depois da última fala (elapsed 12): anda pelo cais, some entre os armazéns, o mapa aparece.
const ALLEY_AT := 13.7
const REVEAL_AT := 16.1
const REVEALED_AT := 17.5
const COLOUR_AT := 16.9
const COLOURED_AT := 19.3
const BARS_AT := 19.4
const BARS_GONE := 20.7
const GAME_SHRINK := 2
const GAME_CAMERA := Vector2(0, -20)
const GOLD := Color("e8c98c")
const IVORY := Color("f2e9d3")

var prologue := 0.0
var _theatre: Theatre
var _overlay: Control
var _memory: ShaderMaterial
var _boat_x := -130.0
var _beat := 0.0
var _hint_left := 0.0
var _heard := {}
var _enemies_back := false

func _ready() -> void:
	super()
	Sfx.ensure_buses()
	# O mapa por baixo já fica na escala do jogo: ao entregar o controle, nada muda de tamanho.
	_container.stretch_shrink = GAME_SHRINK
	_grade.visible = false
	_foreground.visible = false
	_memory = ShaderMaterial.new()
	_memory.shader = MEMORY
	_container.material = _memory
	_theatre = Theatre.new()
	_theatre.name = "TeatroDeSombras"
	add_child(_theatre)
	_overlay = Control.new()
	_overlay.name = "Letreiros"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	var portraits := _dialogue_view
	_dialogue_view = Subtitles.new()
	_dialogue_view.name = "Legenda"
	add_child(_dialogue_view)
	_dialogue_view.set_process(false)
	_dialogue_view.advance_requested.connect(advance_dialogue)
	_babble.dialogue = _dialogue_view
	move_child(_babble, -1)
	portraits.queue_free()
	_geometry()

func resources_ready() -> bool:
	return super() and is_instance_valid(_theatre)

func begin() -> void:
	prologue = 0.0
	_boat_x = -130.0
	_hint_left = 8.0
	_heard.clear()
	super()

func in_prologue() -> bool:
	return prologue < PROLOGUE

func seek(seconds: float) -> void:
	prologue = PROLOGUE
	super(seconds)
	_boat_x = _boat_goal()

func _geometry() -> void:
	super()
	if is_instance_valid(_theatre): _theatre.place(Rect2(_offset, Vector2(1280, 720) * _factor))

func _process(delta: float) -> void:
	if not active: return
	_beat += delta
	_hint_left = maxf(0, _hint_left - delta)
	if in_prologue():
		if size != _last_size: _geometry()
		prologue += delta
		_animation_clock += delta
		_hold(delta)
		_update_scene()
		if hold_elapsed >= HOLD_TO_SKIP: _finish()
	else: super(delta)
	if active: _play(delta)

func _hold(delta: float) -> void:
	var held := _space_down or Input.is_physical_key_pressed(KEY_SPACE)
	if _require_release and not held: _require_release = false
	hold_elapsed = hold_elapsed + delta if _has_focus and not _require_release and held else 0.0

func _input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed: _hint_left = maxf(_hint_left, 3.0)
	super(event)

func _begin_dialogue(index: int) -> void:
	super(index)
	_beat = 0.0
	# A legenda perde o nome de Djedi quando ele se esquece, e o ganha de volta quando se lembra.
	(_dialogue_view as Subtitles).known_name = "Djedi" if index in [24, 25, 26] or index >= 29 else ""
	_dialogue_view.queue_redraw()

## O lugar que o pano mostra agora.
func scene_now() -> String:
	if in_prologue():
		if prologue < NIGHT_AT: return "incendio"
		return "noite" if prologue < ARRIVAL_AT else "cais"
	if elapsed >= 12: return "cais" if elapsed < ALLEY_AT else "partida"
	return Stage.scene_for(dialogue_index) if dialogue_active or dialogue_index >= 0 and elapsed > DIALOGUE_CUES[dialogue_index] else "cais"

func _boat_goal() -> float:
	if in_prologue(): return lerpf(-130, 46, smoothstep(ARRIVAL_AT, PROLOGUE + 1.0, prologue))
	if elapsed < DIALOGUE_CUES[0]: return 58.0
	return Stage.BOAT_SPOT

func _play(delta: float) -> void:
	var here := scene_now()
	if in_prologue(): _boat_x = _boat_goal()
	else: _boat_x = move_toward(_boat_x, _boat_goal(), delta * (70.0 if elapsed > DIALOGUE_CUES[0] + .1 else 24.0))
	var stage = _theatre.stage()
	stage.senu_at = _senu_on_pier()
	stage.boat_at = _boat_x
	stage.leaving = clampf((elapsed - 12.0) / .4, 0, 1)
	var progress := clampf(maxf(0, dialogue_index) / float(DIALOGUE_COUNT - 1), 0, 1) if not in_prologue() else 0.0
	stage.sun = lerpf(stage.sun, progress, 1.0 - exp(-delta * .8))
	if stage.scene != here:
		_theatre.show_scene(here)
		stage = _theatre.stage()
		stage.direct(dialogue_index if not in_prologue() else -1)
	elif not in_prologue() and stage.line != dialogue_index: stage.direct(dialogue_index)
	var speaking: bool = dialogue_active and _dialogue_view.is_speaking
	stage.speaker = _dialogue_view.active_speaker if speaking else ""
	stage.talking = 1.0 if speaking else 0.0
	stage.mouth = float(_dialogue_view.portrait_state(stage.speaker)["speech_mouth"]) * .5 if speaking else 0.0
	_theatre.darkness = maxf(1.0 - smoothstep(.2, 1.6, prologue), _dip(prologue, NIGHT_AT))
	_theatre.leaving = smoothstep(REVEAL_AT, REVEALED_AT, elapsed) if elapsed > REVEAL_AT else 0.0
	_theatre.tick(delta)
	# O mapa só é desenhado quando começa a aparecer.
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if elapsed >= REVEAL_AT - .3 else SubViewport.UPDATE_DISABLED
	_memory.set_shader_parameter("colour", smoothstep(COLOUR_AT, COLOURED_AT, elapsed))
	_sounds(here)
	_overlay.queue_redraw()

func _dip(now: float, at: float) -> float:
	return clampf(1.0 - absf(now - at) / .5, 0, 1)

## Do barco à ponta do cais, e na partida, passando por Djedi.
func _senu_on_pier() -> Vector2:
	var aboard := Vector2(_boat_x + 20, 279)
	if in_prologue() or elapsed <= DIALOGUE_CUES[0] + .05: return aboard
	var spot := Vector2(Stage.SENU_SPOT, Stage.DECK)
	if elapsed < 3.8:
		var walk := clampf((elapsed - DIALOGUE_CUES[0]) / 2.0, 0, 1)
		return aboard.lerp(Vector2(Stage.QUAY, 271), walk / .5) if walk < .5 else Vector2(Stage.QUAY, 271).lerp(spot, (walk - .5) / .5)
	return spot + Vector2(maxf(0, elapsed - 12.2) * 88.0, 0)

func _sounds(here: String) -> void:
	var stage_time: float = _theatre.stage().time
	if here == "incendio" and stage_time > 3.1: _once("viga", "hit_heavy", -4.0, .7)
	if here == "ataque" and stage_time > 3.35: _once("viga_dois", "hit_heavy", -5.0, .75)
	if here == "cais" and prologue > ARRIVAL_AT + .5: _once("agua", "water_splash", -4.0, .9)
	if here == "porta" and stage_time > .5: _once("porta", "door_open", -6.0, .55)
	if elapsed > DIALOGUE_CUES[0] + 1.0 and here == "cais": _once("desce", "water_plop", -3.0, .8)

func _once(id: String, bank: String, volume: float, pitch: float) -> void:
	if _heard.has(id): return
	_heard[id] = true
	Sfx.play(self, bank, Vector2.INF, volume, pitch)

func _update_scene() -> void:
	super()
	if not is_instance_valid(_theatre) or elapsed < 12: return
	# A mesma câmera do jogo, já presa em Senu.
	_camera.position = (_hero.position + GAME_CAMERA).round()
	var shade := smoothstep(COLOUR_AT, COLOUR_AT + 1.2, elapsed)
	for actor: CanvasItem in [_hero, _fisherman, _boat, _stage.rim]: actor.modulate = Color(shade, shade, shade)
	if elapsed >= REVEAL_AT - .3 and not _enemies_back:
		# Quem estava escondido em volta volta antes de o pano abrir, não na frente do jogador.
		_enemies_back = true
		for entry: Array in _world_restore:
			if entry[1] == "visible" and is_instance_valid(entry[0]) and (entry[0] as Node).is_in_group("enemies"): entry[0].visible = entry[2]

func _draw() -> void: pass

func _write(text: String, at: Vector2, points: float, tone: Color, bold := false, align := 0.5) -> void:
	var font: Font = SANS_BOLD if bold else SANS
	var point := roundi(points * _factor)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	var where := (_offset + at * _factor - Vector2(wide * align, 0)).round()
	_overlay.draw_string_outline(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, roundi(6 * _factor), Color(.02, .02, .03, .75 * tone.a))
	_overlay.draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, tone)

func _draw_overlay() -> void:
	if not active: return
	# Faixas de cinema: entram com o mapa e se abrem quando o controle volta.
	var bars := smoothstep(REVEAL_AT, REVEAL_AT + .6, elapsed) * (1.0 - smoothstep(BARS_AT, BARS_GONE, elapsed))
	if bars > 0:
		var tall := roundf(62 * _factor * bars)
		_overlay.draw_rect(Rect2(_offset, Vector2(1280 * _factor, tall)), Color.BLACK)
		_overlay.draw_rect(Rect2(_offset + Vector2(0, 720 * _factor - tall), Vector2(1280 * _factor, tall)), Color.BLACK)
	if prologue > ARRIVAL_AT and elapsed < DIALOGUE_CUES[0]:
		var shown := smoothstep(ARRIVAL_AT + 1.0, ARRIVAL_AT + 2.0, prologue) * (1.0 - smoothstep(1.1, 1.7, elapsed))
		if shown > 0: _write("Alexandria", Vector2(640, 118), 46, Color(IVORY, shown), true)
	if dialogue_active and dialogue_index == 4:
		var named := smoothstep(1.4, 2.6, _beat)
		if named > 0: _write("Porto dos Esquecidos", Vector2(640, 118), 58, Color(GOLD, named), true)
	if elapsed >= 17.4:
		var clue := smoothstep(17.4, 18.0, elapsed) * (1.0 - smoothstep(20.0, 20.7, elapsed))
		if clue > 0: _write("Uma pista entre os armazéns", Vector2(640, 634), 30, Color(IVORY, clue))
	var hint := clampf(maxf(_hint_left, hold_elapsed * 9.0), 0, 1)
	if hint > 0 and elapsed < REVEAL_AT:
		_write(SKIP_INSTRUCTION, Vector2(1240, 44), 19, Color(IVORY, .8 * hint), false, 1.0)
		if hold_elapsed > 0:
			var line := Rect2(_offset + Vector2(900, 56) * _factor, Vector2(340, 3) * _factor)
			_overlay.draw_rect(line, Color(1, 1, 1, .16))
			_overlay.draw_rect(Rect2(line.position, line.size * Vector2(clampf(hold_elapsed / HOLD_TO_SKIP, 0, 1), 1)), GOLD)
