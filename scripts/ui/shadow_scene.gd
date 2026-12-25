extends Control
## Uma cena curta em teatro de sombras no meio do jogo. O mapa perde a cor e vira sombra e ouro,
## o pano se fecha, a cena acontece e tudo volta na ordem contrária, com o mapa já no lugar certo.
## Não conhece a luta: quem chama ouve `covered` (o mapa está escondido) e `finished`.

signal covered
signal finished(skipped: bool)

const Theatre = preload("res://scripts/ui/shadow_theatre.gd")
const Stage = preload("res://scripts/ui/shadow_stage_gatekeeper.gd")
const Subtitles = preload("res://scripts/ui/shadow_subtitles.gd")
const Babble = preload("res://scripts/audio/dialogue_babble.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const MEMORY = preload("res://assets/shaders/shadow_memory.gdshader")
const SANS = preload("res://assets/fonts/AlegreyaSans-Medium.ttf")
const SANS_BOLD = preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
const HOLD_TO_SKIP := 3.0
const FADE_IN := 1.5
const FADE_OUT := 2.2
const GOLD := Color("e8c98c")
const IVORY := Color("f2e9d3")
const SOUNDS := {
	"guarita": ["place_crypt_loop", -14.0], "placas": ["place_chimes_loop", -16.0], "chegadas": ["place_crowd_loop", -20.0],
	"filha": ["sanctuary_drone_loop", -17.0], "no_placa": ["sanctuary_drone_loop", -15.0],
	"descida": ["place_crypt_loop", -11.0], "eco": ["place_crypt_loop", -11.0], "mao": ["sanctuary_drone_loop", -11.0],
}
## Som de cada marcação: [segundos depois do começo, arquivo, volume, altura].
const CUES := {
	"guarita/entra": [.4, "gatekeeper_chain", -10.0, .9], "guarita/ergue": [.1, "gatekeeper_bell", -9.0, .8],
	"placas/ouve": [.6, "gatekeeper_chain", -12.0, 1.2], "guarita/cresce": [.5, "gatekeeper_bell", -4.0, .6],
	"guarita/golpe": [.05, "swing_heavy_01", -3.0, .7], "guarita/cai": [.7, "gatekeeper_step", -2.0, .7],
	"no_placa/": [3.0, "gatekeeper_bell", -14.0, 1.4], "guarita/descansa": [.6, "gatekeeper_chain", -5.0, .7],
	"eco/irmas": [.6, "gatekeeper_bell", -8.0, .45], "mao/": [4.4, "gatekeeper_chain", -14.0, .5],
}

var active := false
var steps: Array = []
var index := -1
## Letreiro grande no fim: título e linha menor.
var title := ""
var subtitle := ""
var hold := 0.0
var _world: CanvasItem
var _kept_material: Material
var _memory: ShaderMaterial
var _theatre: Theatre
var _subtitles: Subtitles
var _overlay: Control
var _clock := 0.0
var _phase := "in"
var _step_clock := 0.0
var _hint := 7.0
var _sounded := false
var _spoken := false
var _focused := true
var _need_release := true
var _factor := 1.0
var _offset := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.ensure_buses()
	_theatre = Theatre.new()
	_theatre.stage_script = Stage
	_theatre.sounds = SOUNDS
	_theatre.wind = -34.0
	add_child(_theatre)
	_theatre.leaving = 1.0
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_subtitles = Subtitles.new()
	add_child(_subtitles)
	_subtitles.set_process(false)
	_subtitles.advance_requested.connect(advance)
	var babble := Babble.new()
	babble.dialogue = _subtitles
	add_child(babble)

## `world` é o quadro do mapa, que recebe o tom de sombra e ouro enquanto o pano não fecha.
func begin(plan: Array, world: CanvasItem) -> void:
	steps = plan
	_world = world
	_kept_material = world.material
	_memory = ShaderMaterial.new()
	_memory.shader = MEMORY
	_memory.set_shader_parameter("colour", 1.0)
	world.material = _memory
	active = true
	_open(0)

func _open(next: int) -> void:
	index = next
	_step_clock = 0.0
	_sounded = false
	_spoken = false
	var step: Dictionary = steps[index]
	var stage = _theatre.stage()
	if stage.scene != step["scene"]:
		_theatre.show_scene(step["scene"], next == 0)
		stage = _theatre.stage()
		stage.set_cue(step["cue"])
		stage.setup_cast()
	else: stage.set_cue(step["cue"])
	_subtitles.clear()

func speaking() -> bool:
	return active and _phase == "play" and steps[index]["text"] != ""

func advance() -> void:
	if not speaking() or not _subtitles.visible: return
	if not _subtitles.is_revealed(): _subtitles.reveal_all()
	else: _next()

func _next() -> void:
	if index + 1 < steps.size(): _open(index + 1)
	else:
		_subtitles.clear()
		_phase = "out"
		_clock = 0.0
		covered.emit()

func _process(delta: float) -> void:
	if not active: return
	_clock += delta
	_hint = maxf(0, _hint - delta)
	_geometry()
	_hold(delta)
	if not active: return
	match _phase:
		"in":
			_memory.set_shader_parameter("colour", 1.0 - smoothstep(0, .8, _clock))
			_theatre.leaving = 1.0 - smoothstep(.6, FADE_IN, _clock)
			if _clock >= FADE_IN:
				_phase = "play"
				_step_clock = 0.0
				_theatre.stage().time = 0.0
				_theatre.stage().beat = 0.0
		"play": _play(delta)
		"out":
			_theatre.leaving = maxf(.001, smoothstep(.1, 1.3, _clock))
			_memory.set_shader_parameter("colour", smoothstep(.7, FADE_OUT, _clock))
			if _clock >= FADE_OUT:
				close(false)
				return
	if _phase != "in" or _clock > .5: _theatre.tick(delta if _phase != "in" else 0.0)
	_overlay.queue_redraw()

func _play(delta: float) -> void:
	var step: Dictionary = steps[index]
	_step_clock += delta
	if step["text"] == "":
		if _step_clock >= float(step["seconds"]):
			_next()
			return
	elif not _spoken and _step_clock > .35:
		_spoken = true
		_subtitles.begin_line(step["speaker"], step["text"], step["expression"], "neutral", step["seconds"])
	_subtitles.tick(delta)
	var stage = _theatre.stage()
	var voice: bool = _subtitles.visible and _subtitles.is_speaking
	stage.speaker = _subtitles.active_speaker if voice else ""
	stage.talking = 1.0 if voice else 0.0
	stage.mouth = float(_subtitles.portrait_state(stage.speaker)["speech_mouth"]) * .5 if voice else 0.0
	var cue: Array = CUES.get("%s/%s" % [step["scene"], step["cue"]], [])
	if not _sounded and not cue.is_empty() and _step_clock > float(cue[0]):
		_sounded = true
		_sound(cue)

func _sound(cue: Array) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/audio/sfx/%s.wav" % cue[1])
	player.volume_db = cue[2]
	player.pitch_scale = cue[3]
	player.bus = "Efeitos" if AudioServer.get_bus_index("Efeitos") >= 0 else "Master"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _hold(delta: float) -> void:
	var held := Input.is_physical_key_pressed(KEY_SPACE)
	# Quem entra na cena esquivando ainda está com o Espaço apertado: só conta depois de soltar.
	if _need_release and not held: _need_release = false
	hold = hold + delta if held and _focused and not _need_release else 0.0
	if hold >= HOLD_TO_SKIP: close(true)

func _input(event: InputEvent) -> void:
	if not active or not event is InputEventKey: return
	if event.keycode >= KEY_F1 and event.keycode <= KEY_F12: return
	if event.pressed and not event.echo:
		_hint = maxf(_hint, 3.0)
		if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_E]: advance()
	get_viewport().set_input_as_handled()

## Fecha já, de qualquer ponto. O mapa recupera a cor e o material que tinha.
func close(skipped: bool) -> void:
	if not active: return
	active = false
	visible = false
	if is_instance_valid(_world): _world.material = _kept_material
	if _phase != "out" and is_inside_tree(): covered.emit()
	finished.emit(skipped)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _focused = true

## Saindo da árvore, só devolve o mapa: quem abriu a cena já está cuidando do resto.
func _exit_tree() -> void:
	if active and is_instance_valid(_world): _world.material = _kept_material
	active = false

func _geometry() -> void:
	_factor = minf(size.x / 1280.0, size.y / 720.0)
	_offset = (size - Vector2(1280, 720) * _factor) * .5
	_theatre.place(Rect2(_offset, Vector2(1280, 720) * _factor))

func _write(text: String, at: Vector2, points: float, tone: Color, bold := false, align := .5) -> void:
	var font: Font = SANS_BOLD if bold else SANS
	var point := roundi(points * _factor)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	var where := (_offset + at * _factor - Vector2(wide * align, 0)).round()
	_overlay.draw_string_outline(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, roundi(6 * _factor), Color(.02, .02, .03, .8 * tone.a))
	_overlay.draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, tone)

func _draw_overlay() -> void:
	if not active: return
	var bars := smoothstep(0, .6, _clock) if _phase == "in" else (1.0 - smoothstep(1.4, FADE_OUT, _clock) if _phase == "out" else 0.0)
	if bars > 0:
		var tall := roundf(62 * _factor * bars)
		_overlay.draw_rect(Rect2(0, 0, size.x, _offset.y + tall), Color.BLACK)
		_overlay.draw_rect(Rect2(0, size.y - _offset.y - tall, size.x, _offset.y + tall), Color.BLACK)
	if title != "":
		# O título nasce no último passo e acompanha o mapa voltando.
		var shown := 0.0
		if _phase == "play" and index == steps.size() - 1: shown = smoothstep(.1, .6, _step_clock - maxf(0, float(steps[index]["seconds"]) - 1.6))
		elif _phase == "out": shown = 1.0 - smoothstep(1.3, 2.0, _clock)
		if shown > 0:
			_write(title, Vector2(640, 610), 50, Color(GOLD, shown), true)
			if subtitle != "": _write(subtitle, Vector2(640, 650), 25, Color(IVORY, shown))
	var hint := clampf(maxf(_hint, hold * 9.0), 0, 1)
	if hint > 0 and _phase == "play":
		_write("Segure Espaço por 3 s para pular", Vector2(1240, 44), 19, Color(IVORY, .8 * hint), false, 1.0)
		if hold > 0:
			var line := Rect2(_offset + Vector2(900, 56) * _factor, Vector2(340, 3) * _factor)
			_overlay.draw_rect(line, Color(1, 1, 1, .16))
			_overlay.draw_rect(Rect2(line.position, line.size * Vector2(clampf(hold / HOLD_TO_SKIP, 0, 1), 1)), GOLD)
