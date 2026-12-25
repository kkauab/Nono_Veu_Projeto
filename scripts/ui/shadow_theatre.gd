extends Control
## O teatro de sombras da abertura: dois palcos de 640 × 360, a cortina que troca um pelo outro a
## partir da luz e o som de cada lugar. Não conhece o jogo; quem o dirige é opening_shadow.gd.

const Stage = preload("res://scripts/ui/shadow_stage.gd")
const CURTAIN = preload("res://assets/shaders/shadow_curtain.gdshader")
const CHANGE_TIME := .7
const SOUND_FOLDER := "res://assets/audio/ambient/"
## Som de cada lugar: leito e volume em dB. O vento do porto toca sempre, baixo.
const SOUNDS := {
	"incendio": ["place_forge_loop", -9.0], "ataque": ["place_forge_loop", -9.0],
	"noite": ["place_night_loop", -13.0], "torre": ["place_night_loop", -15.0],
	"cais": ["place_surf_loop", -17.0], "irmao": ["place_surf_loop", -19.0], "meninos": ["place_surf_loop", -19.0],
	"copo": ["place_surf_loop", -21.0], "no": ["place_surf_loop", -21.0],
	"ordem": ["sanctuary_drone_loop", -15.0], "licao": ["sanctuary_drone_loop", -15.0], "inversao": ["sanctuary_drone_loop", -13.0],
	"porta": ["place_crypt_loop", -13.0], "armazens": ["place_crowd_loop", -25.0], "ronda": ["place_crypt_loop", -18.0], "partida": ["place_surf_loop", -20.0],
}
const SILENT := -60.0

## Outra peça troca o palco e os sons antes de o teatro entrar na árvore (shadow_scene.gd).
var stage_script: Script = Stage
var sounds := SOUNDS
var wind := -24.0
var leaving := 0.0
var darkness := 0.0
var _views: Array[SubViewport] = []
var _stages: Array = []
var _front := 0
var _opening := 1.0
var _picture: ColorRect
var _curtain: ShaderMaterial
var _players := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(2):
		var view := SubViewport.new()
		view.name = "Palco%d" % index
		view.size = Vector2i(640, 360)
		view.disable_3d = true
		view.world_2d = World2D.new()
		view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if index == 0 else SubViewport.UPDATE_DISABLED
		add_child(view)
		var stage = stage_script.new()
		view.add_child(stage)
		_views.append(view)
		_stages.append(stage)
	_curtain = ShaderMaterial.new()
	_curtain.shader = CURTAIN
	_picture = ColorRect.new()
	_picture.name = "Pano"
	_picture.material = _curtain
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)

func stage(): return _stages[_front]

func place(rect: Rect2) -> void:
	_picture.position = rect.position
	_picture.size = rect.size

## Abre outro lugar. O palco anterior fica atrás até a luz do novo tomar o pano.
func show_scene(which: String, at_once := false) -> void:
	var old = stage()
	if old.scene == which: return
	_front = 1 - _front
	var fresh = stage()
	for shared in ["sun", "boat_at", "senu_at", "leaving", "clock", "line", "speaker", "talking"]: fresh.set(shared, old.get(shared))
	fresh.open_scene(which)
	_views[_front].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_opening = 1.0 if at_once or old.scene == "" else 0.0
	_apply()

func tick(delta: float) -> void:
	_opening = minf(1.0, _opening + delta / CHANGE_TIME)
	stage().tick(delta)
	if _opening < 1.0 and _stages[1 - _front].scene != "": _stages[1 - _front].tick(delta)
	elif _views[1 - _front].render_target_update_mode == SubViewport.UPDATE_ALWAYS: _views[1 - _front].render_target_update_mode = SubViewport.UPDATE_DISABLED
	_apply()
	_mix(delta)

func _apply() -> void:
	_curtain.set_shader_parameter("before", _views[1 - _front].get_texture())
	_curtain.set_shader_parameter("after", _views[_front].get_texture())
	_curtain.set_shader_parameter("heart", stage().heart)
	_curtain.set_shader_parameter("opening", _opening)
	_curtain.set_shader_parameter("leaving", leaving)
	_curtain.set_shader_parameter("darkness", darkness)
	_picture.visible = leaving < 1.0

func _mix(delta: float) -> void:
	var wanted: Array = sounds.get(stage().scene, ["", SILENT])
	var loudness := {wanted[0]: float(wanted[1]), "harbor_wind_loop": wind}
	for id: String in loudness:
		if id != "" and not _players.has(id): _players[id] = _loop(id)
	for id: String in _players:
		var player: AudioStreamPlayer = _players[id]
		if player == null: continue
		var target := lerpf(float(loudness.get(id, SILENT)), SILENT, maxf(leaving, darkness * .6))
		player.volume_db = lerpf(player.volume_db, target, 1.0 - exp(-delta * 3.2))

func _loop(id: String) -> AudioStreamPlayer:
	var path := SOUND_FOLDER + id + ".wav"
	if not ResourceLoader.exists(path): return null
	var stream := (load(path) as AudioStream).duplicate() as AudioStream
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -40.0
	player.bus = "Ambiente" if AudioServer.get_bus_index("Ambiente") >= 0 else "Master"
	add_child(player)
	player.play()
	return player
