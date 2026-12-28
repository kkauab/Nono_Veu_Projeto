extends Node
## Música da luta do Porteiro (docs/MUSICAS.md), no bus Musica.
## A fase 1 entra quando a luta começa. No grito da metade ela se cala e toca a virada;
## a fase 2 entra no fim da virada, ou antes, se o jogador voltar à luta mais cedo.
const Gatekeeper = preload("res://scripts/actors/nameless_gatekeeper.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const FIRST: AudioStream = preload("res://assets/audio/music/temas/porteiro_fase1.ogg")
const TURN: AudioStream = preload("res://assets/audio/music/temas/porteiro_virada.ogg")
const SECOND: AudioStream = preload("res://assets/audio/music/temas/porteiro_fase2.ogg")

const FIRST_DB := -7.0
const TURN_DB := -7.0
const SECOND_DB := -7.0
const PAUSE_DB := -8.0
const SILENT_DB := -60.0
## Decibéis por segundo.
const FADE_IN := 400.0
const FADE_OUT := 28.0

var boss: Node
var first: AudioStreamPlayer
var turn: AudioStreamPlayer
var second: AudioStreamPlayer
var _screamed := false
var _turned := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sfx.ensure_buses()
	first = _player("Fase1", FIRST, true)
	turn = _player("Virada", TURN, false)
	second = _player("Fase2", SECOND, true)
	turn.finished.connect(func() -> void: _turned = true)
	if is_instance_valid(boss) and boss.has_signal("vocal_cue"):
		boss.vocal_cue.connect(_on_vocal)


func _player(label: String, stream: AudioStream, loop: bool) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	player.stream = stream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	player.bus = "Musica"
	player.volume_db = SILENT_DB
	add_child(player)
	return player


func _on_vocal(kind: String) -> void:
	if kind == "scream" and int(boss.mode) == Gatekeeper.Mode.TRANSITION:
		_screamed = true
		_turned = false
		turn.volume_db = TURN_DB
		turn.play()


func fighting() -> bool:
	return is_instance_valid(boss) and bool(boss.encounter_active)


func _process(delta: float) -> void:
	if not is_instance_valid(boss):
		return
	var active := fighting()
	var turning: bool = active and int(boss.mode) == Gatekeeper.Mode.TRANSITION
	var late: bool = active and (int(boss.phase) == 2 or (turning and _screamed and _turned))
	if not active:
		_screamed = false
		_turned = false
	var pause := PAUSE_DB if get_tree().paused else 0.0
	_drive(first, active and not turning and not late, FIRST_DB + pause, delta)
	_drive(turn, turning and not late, TURN_DB + pause, delta)
	_drive(second, late, SECOND_DB + pause, delta)


## Sobe ou baixa um tocador; calado, ele para e a próxima luta recomeça do início.
func _drive(player: AudioStreamPlayer, wanted: bool, volume: float, delta: float) -> void:
	if wanted:
		if not player.playing and player != turn:
			player.volume_db = SILENT_DB
			player.play()
		player.volume_db = move_toward(player.volume_db, volume, delta * FADE_IN)
	elif player.playing:
		player.volume_db = move_toward(player.volume_db, SILENT_DB, delta * FADE_OUT)
		if player.volume_db <= SILENT_DB:
			player.stop()
