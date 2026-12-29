extends Control
## A animação da viagem entre torres: o mapa vira sombra e ouro, o pano se fecha, Senu atravessa
## (shadow_stage_travel.gd) e o pano se abre no lugar de chegada, com a cor voltando.
## Não conhece o save: quem chama ouve `covered` (o mapa está escondido) e `finished`.
## Quem viaja muito não espera: Espaço, E, Enter, Esc ou clique adiantam a cena até a chegada.

signal covered
signal finished

const Theatre = preload("res://scripts/ui/shadow_theatre.gd")
const Stage = preload("res://scripts/ui/shadow_stage_travel.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const MEMORY = preload("res://assets/shaders/shadow_memory.gdshader")
const SANS = preload("res://assets/fonts/letra_leitura.tres")
const SANS_BOLD = preload("res://assets/fonts/letra_titulo.tres")
const FADE_IN := .8
const FADE_OUT := 1.2
const HURRY := 7.0
const GOLD := Color("e8c98c")
const IVORY := Color("f2e9d3")
const SKIP_KEYS := [KEY_SPACE, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
## Som de cada momento: [segundo da travessia, arquivo, volume, altura].
const CUES := [
	[.1, "power_shadow", -9.0, .8], [1.0, "water_plop_01", -15.0, .8], [1.55, "water_plop_02", -16.0, .9],
	[2.1, "water_plop_03", -16.0, .8], [2.65, "water_plop_04", -16.0, .95], [Stage.ARRIVE + .15, "pickup_coin_01", -7.0, .6],
]

var active := false
var title := ""
var subtitle := ""
var hurried := false
var _world: CanvasItem
var _kept_material: Material
var _memory: ShaderMaterial
var _theatre: Theatre
var _overlay: Control
var _phase := "in"
var _clock := 0.0
var _cue := 0
var _factor := 1.0
var _offset := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.ensure_buses()
	_theatre = Theatre.new()
	_theatre.stage_script = Stage
	_theatre.sounds = {"travessia": ["sanctuary_drone_loop", -13.0]}
	_theatre.wind = -30.0
	add_child(_theatre)
	_theatre.leaving = 1.0
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

## `world` é o quadro do mapa, que recebe o tom de sombra e ouro enquanto o pano não fecha.
func begin(from: String, to: String, westward: bool, world: CanvasItem) -> void:
	_world = world
	_kept_material = world.material
	_memory = ShaderMaterial.new()
	_memory.shader = MEMORY
	_memory.set_shader_parameter("colour", 1.0)
	world.material = _memory
	for stage in _theatre._stages:
		stage.from_tower = from
		stage.to_tower = to
		stage.westward = westward
	_theatre.show_scene("travessia", true)
	active = true

## Segundos da travessia já vistos.
func seen() -> float:
	return _theatre.stage().time

func hurry() -> void:
	if active and _phase != "out": hurried = true

func _process(delta: float) -> void:
	if not active: return
	_factor = minf(size.x / 1280.0, size.y / 720.0)
	_offset = (size - Vector2(1280, 720) * _factor) * .5
	_theatre.place(Rect2(_offset, Vector2(1280, 720) * _factor))
	_clock += delta
	match _phase:
		"in":
			_memory.set_shader_parameter("colour", 1.0 - smoothstep(0, .5, _clock))
			_theatre.leaving = 1.0 - smoothstep(.25, FADE_IN, _clock)
			_theatre.tick(0.0)
			if _clock >= FADE_IN: _turn("play")
		"play":
			_theatre.tick(delta * (HURRY if hurried else 1.0))
			_sounds()
			if seen() >= Stage.LENGTH:
				_turn("out")
				covered.emit()
		"out":
			_theatre.leaving = maxf(.001, smoothstep(0, .8, _clock))
			_memory.set_shader_parameter("colour", smoothstep(.3, FADE_OUT, _clock))
			_theatre.tick(delta)
			if _clock >= FADE_OUT:
				close()
				return
	_overlay.queue_redraw()

func _turn(phase: String) -> void:
	_phase = phase
	_clock = 0.0

func _sounds() -> void:
	while _cue < CUES.size() and seen() >= float(CUES[_cue][0]):
		var cue: Array = CUES[_cue]
		_cue += 1
		# Adiantando, só a chegada soa.
		if hurried and _cue < CUES.size(): continue
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/sfx/%s.wav" % cue[1])
		player.volume_db = cue[2]
		player.pitch_scale = cue[3]
		player.bus = "Efeitos" if AudioServer.get_bus_index("Efeitos") >= 0 else "Master"
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()

func _input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT: hurry()
	elif event is InputEventKey:
		if event.keycode >= KEY_F1 and event.keycode <= KEY_F12: return
		if event.pressed and not event.echo and event.physical_keycode in SKIP_KEYS: hurry()
	else: return
	get_viewport().set_input_as_handled()

func close() -> void:
	if not active: return
	active = false
	visible = false
	_restore()
	finished.emit()

func _restore() -> void:
	if is_instance_valid(_world): _world.material = _kept_material

## Saindo da árvore, só devolve o mapa: quem abriu a cena já está cuidando do resto.
func _exit_tree() -> void:
	if active: _restore()
	active = false

func _write(text: String, at: Vector2, points: float, tone: Color, bold := false, align := .5) -> void:
	var font: Font = SANS_BOLD if bold else SANS
	var point := roundi(points * _factor)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	var where := (_offset + at * _factor - Vector2(wide * align, 0)).round()
	_overlay.draw_string_outline(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, roundi(6 * _factor), Color(.02, .02, .03, .8 * tone.a))
	_overlay.draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, tone)

func _draw_overlay() -> void:
	if not active: return
	var bars := smoothstep(0, .4, _clock) if _phase == "in" else (1.0 - smoothstep(.6, FADE_OUT, _clock) if _phase == "out" else 1.0)
	var tall := roundf(62 * _factor * bars)
	_overlay.draw_rect(Rect2(0, 0, size.x, _offset.y + tall), Color.BLACK)
	_overlay.draw_rect(Rect2(0, size.y - _offset.y - tall, size.x, _offset.y + tall), Color.BLACK)
	var shown := smoothstep(1.7, 2.3, seen()) if _phase == "play" else (1.0 - smoothstep(.5, 1.0, _clock) if _phase == "out" else 0.0)
	if shown > 0:
		_write(title, Vector2(640, 606), 46, Color(GOLD, shown), true)
		_write(subtitle, Vector2(640, 642), 24, Color(IVORY, shown))
	if _phase == "play" and not hurried:
		_write("Espaço para adiantar", Vector2(1240, 40), 19, Color(IVORY, .8 * (1.0 - smoothstep(2.6, 3.2, seen()))), false, 1.0)
