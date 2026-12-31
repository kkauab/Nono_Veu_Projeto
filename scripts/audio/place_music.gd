class_name VeilPlaceMusic
extends Node
## Música de cada bairro (docs/MUSICAS.md), no bus Musica, por cima do som ambiente
## de ambient_audio.gd. Ao trocar de bairro, um tema desce enquanto o outro sobe; ao
## voltar, o tema continua de onde parou. Cala na abertura, nas cenas e na luta do Porteiro.

const Sfx = preload("res://scripts/audio/sfx.gd")
const FOLDER := "res://assets/audio/music/temas/"
const SILENCE := ""

## O tema de cada sala de port_layout.gd.
const ROOM_THEME := {
	"p1": "porto_dos_esquecidos", "bridge": "porto_dos_esquecidos", "lower_dock": "porto_dos_esquecidos",
	"market": "mercado_das_cinzas", "caravan": "mercado_das_cinzas", "p2": "mercado_das_cinzas",
	"kilns": "fornos_do_bronze", "copper_dock": "fornos_do_bronze",
	"garden": "jardim_inundado", "cloister": "jardim_inundado",
	"archive": "arquivo_dos_nomes", "scriptorium": "arquivo_dos_nomes", "secret": "arquivo_dos_nomes",
	"bellcourt": "tres_sinos", "pilgrim": "tres_sinos", "hub": "tres_sinos",
	"salt_road": "estrada_do_sal", "beacon": "estrada_do_sal",
	"aqueduct": "aguas_do_aqueduto", "reservoir": "aguas_do_aqueduto", "cistern": "aguas_do_aqueduto", "sluice": "aguas_do_aqueduto",
	"oracle": "observatorio",
	"a02": "catacumbas_do_eco", "echo_descent": "catacumbas_do_eco", "echo_gallery": "catacumbas_do_eco", "buried": "catacumbas_do_eco",
	"p3": "patio_das_memorias", "p4": "patio_das_memorias", "b1": "patio_das_memorias",
	"isle": "ilhas", "ibis": "ilhas", "wreck": "ilhas",
}
const SEA_THEME := "ilhas"
const ARENA := "b1"
const CatacombsPlan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Sisters = preload("res://scripts/world/sisters_link.gd")
const QUIET_VAULTS := ["cata_tumba", "cata_sombra"]

const BASE_DB := -8.0
const HOUSE_DB := -6.0
const PAUSE_DB := -7.0
const TALK_DB := -4.0
## Perto do Mendigo das Cordas quem toca é ele.
const OUD_DB := -16.0
const OUD_NEAR := 170.0
const OUD_FAR := 430.0
const SILENT_DB := -60.0
## Segundos num bairro novo antes de a música mudar: passar pela borda não troca nada.
const SETTLE := 2.0
const FADE_SECONDS := 3.5
const HUSH_SECONDS := 1.2

var game: Node
## Tema pedido pelo lugar e tema que está soando; lidos pelos testes.
var wanted := SILENCE
var current := SILENCE
var _players: Array[AudioStreamPlayer] = []
var _names: Array[String] = [SILENCE, SILENCE]
var _gain: Array[float] = [0.0, 0.0]
var _front := 0
var _settle := 0.0
var _resume := {}
var _streams := {}
var _duck := 0.0
var _oud: Node2D
var _oud_tick := 0.0


static func former(tree: SceneTree) -> bool:
	return "--musicas-antigas" in OS.get_cmdline_user_args() or tree.has_meta("nono_musicas_antigas")


static func build(game_node: Node) -> VeilPlaceMusic:
	if former(game_node.get_tree()):
		return null
	var music := VeilPlaceMusic.new()
	music.name = "VeilPlaceMusic"
	music.game = game_node
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	game_node.add_child(music)
	return music


func _ready() -> void:
	Sfx.ensure_buses()
	# Carrega em segundo plano: ler na hora da travessia travaria um quadro.
	for theme in themes():
		ResourceLoader.load_threaded_request(FOLDER + theme + ".ogg")
	for index in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "Tema%s" % ["A", "B"][index]
		player.bus = "Musica"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)


static func themes() -> Array[String]:
	var list: Array[String] = []
	for room in ROOM_THEME:
		if not ROOM_THEME[room] in list:
			list.append(ROOM_THEME[room])
	return list


## A música que o lugar e o momento pedem, ou SILENCE.
func theme_here() -> String:
	if hushed():
		return SILENCE
	if game.at_sea or game.sea_busy:
		return SEA_THEME
	var room := str(game.current_room)
	# A arena fica muda até o Porteiro cair: o silêncio anuncia a luta.
	if room == ARENA and not bool(game.store.data["flags"]["boss"]):
		return SILENCE
	# Nas Catacumbas, a Tumba e a Câmara da Sombra também calam, pelo mesmo motivo. Com as Irmãs
	# em paz, a Tumba ganha a música da área.
	if room == "a02":
		var vault := CatacombsPlan.room_at(Layout.unproject(game.player.position))
		if vault in QUIET_VAULTS and not (vault == "cata_tumba" and Sisters.won(game)):
			return SILENCE
	return str(ROOM_THEME.get(room, SILENCE))


## Momentos em que a música do bairro sai depressa: abertura, cenas e a luta.
func hushed() -> bool:
	if game.opening_active or game.player == null or game.hud == null:
		return true
	if str(game.hud.overlay) == "cena" or Sisters.active(game):
		return true
	return is_instance_valid(game.boss) and bool(game.boss.get("encounter_active"))


func _process(delta: float) -> void:
	if not is_instance_valid(game) or _players.is_empty():
		return
	var next := theme_here()
	if next != wanted:
		wanted = next
		_settle = 0.0
	_settle += delta
	if wanted != current and (hushed() or current == SILENCE or _settle >= SETTLE):
		_change(wanted)
	var duck := _duck_target(delta)
	_duck = move_toward(_duck, duck, delta * 14.0)
	var seconds := HUSH_SECONDS if current == SILENCE else FADE_SECONDS
	for index in range(2):
		var player := _players[index]
		var on := index == _front and current != SILENCE
		_gain[index] = move_toward(_gain[index], 1.0 if on else 0.0, delta / seconds)
		# Raiz quadrada: na troca, os dois temas somados mantêm o mesmo volume.
		player.volume_db = maxf(SILENT_DB, linear_to_db(sqrt(_gain[index])) + BASE_DB + _duck) if _gain[index] > 0.0 else SILENT_DB
		if not on and player.playing and _gain[index] <= 0.0:
			_resume[_names[index]] = player.get_playback_position()
			player.stop()


func _change(theme: String) -> void:
	if theme != SILENCE:
		var back := 1 - _front
		if _names[_front] == theme:
			back = _front      # voltou antes de o tema se calar de vez
		elif _names[back] != theme or not _players[back].playing:
			var stream := _stream(theme)
			if stream == null:
				return         # ainda carregando: tenta no próximo quadro
			if _players[back].playing:
				_resume[_names[back]] = _players[back].get_playback_position()
			_names[back] = theme
			_gain[back] = 0.0
			_players[back].stream = stream
			_players[back].volume_db = SILENT_DB
			_players[back].play(float(_resume.get(theme, 0.0)))
		if not _players[back].playing:
			_players[back].play(float(_resume.get(theme, 0.0)))
		_front = back
	current = theme


func _stream(theme: String) -> AudioStream:
	if _streams.has(theme):
		return _streams[theme]
	var path := FOLDER + theme + ".ogg"
	var stream: AudioStream
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS: return null
		ResourceLoader.THREAD_LOAD_LOADED: stream = ResourceLoader.load_threaded_get(path) as AudioStream
		_: stream = load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_streams[theme] = stream
	return stream


func _duck_target(delta: float) -> float:
	var duck := 0.0
	if str(game.inside_house) != "":
		duck += HOUSE_DB
	if str(game.hud.overlay) == "dialog":
		duck += TALK_DB
	elif get_tree().paused:
		duck += PAUSE_DB
	_oud_tick -= delta
	if _oud_tick <= 0.0 and not is_instance_valid(_oud):
		_oud_tick = 2.0
		_oud = game.find_child("OudMusic2D", true, false) as Node2D
	if is_instance_valid(_oud) and str(game.inside_house) == "" and is_instance_valid(game.player):
		var distance: float = _oud.global_position.distance_to(game.player.global_position)
		duck += OUD_DB * (1.0 - smoothstep(OUD_NEAR, OUD_FAR, distance))
	return duck
