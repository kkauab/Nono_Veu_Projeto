extends Control
## A animação de esperar na torre (pedido do Kauã, 28/12/2026; docs/DIA_E_NOITE.md): o menu some,
## o sol e a lua cruzam o céu da direita (leste) para a esquerda (oeste) e o Porto muda de luz de
## verdade, porque o relógio corre junto. Senu continua com a mão na pedra, de onde saem ondas de luz.
## Só anda com a hora que aparece; quem chamou acerta a hora final ao ouvir `finished`.
## Espaço, E, Enter, Esc ou clique adiantam a cena.

signal finished

const DayNight = preload("res://scripts/world/day_night.gd")
const SHEET := "res://assets/ui/icones_v1/torre/passagem.png"
const SANS = preload("res://assets/fonts/letra_leitura.tres")
const SANS_BOLD = preload("res://assets/fonts/letra_titulo.tres")
const SKIP_KEYS := [KEY_SPACE, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
const FADE := .55
const HURRY := 7.0
const GOLD := Color("e8c98c")
const IVORY := Color("f2e9d3")
const SILVER := Color("d4def0")
## Céu: centro do arco, raios e a altura em que ele se dissolve no mapa (HUD de 960 × 540).
const HORIZON := Vector2(480, 262)
const REACH := Vector2(392, 176)
const SKY_END := 320.0
const STARS := 70
## [hora, alto do céu, horizonte], com as cores do medalhão.
const SKIES := [
	[0.0, Color("0d1436"), Color("1e2c62")], [4.8, Color("0f173c"), Color("26326a")], [6.0, Color("343a70"), Color("e28458")],
	[7.6, Color("347496"), Color("b2c4b0")], [13.0, Color("26709c"), Color("84babe")], [17.4, Color("34688e"), Color("ceb07c")],
	[19.4, Color("48346a"), Color("f0763e")], [20.4, Color("202254"), Color("8c4862")], [21.6, Color("0d1436"), Color("1e2c62")], [24.0, Color("0d1436"), Color("1e2c62")],
]
const CUES := [[.0, "power_shadow", -10.0, .7], [.98, "pickup_coin_01", -9.0, .6]]

var clock: Node
var hud: Control
var hurried := false
var done := false
## Hora corrida desde o começo da espera, de 0 a `span`.
var passed := 0.0
var span := 0.0
var length := 4.0
var _from_hour := 0.0
var _from_day := 1
var _phase := "in"
var _time := 0.0
var _seen := 0.0
var _speed := 0.0
var _cue := 0
var _sheet: Texture2D
var _stars: Array = []


## Segundos de cena para `hours` horas do Porto: esperar mais demora um pouco mais.
static func seconds(hours: float) -> float:
	return clampf(2.8 + hours * .11, 3.2, 5.4)


func begin(owner_hud: Control, day_night: Node, goal: float) -> void:
	name = "TowerWaitScene"
	hud = owner_hud
	clock = day_night
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_from_hour = clock.hour
	_from_day = clock.day
	span = fposmod(goal - _from_hour, 24.0)
	if span < .01: span = 24.0
	length = seconds(span)
	_sheet = load(SHEET) if ResourceLoader.exists(SHEET) else null
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for index in range(STARS):
		_stars.append([Vector2(random.randf_range(-560, 560), random.randf_range(-300, 40)), random.randf(), random.randf_range(0, TAU)])


func hurry() -> void:
	if _phase != "out": hurried = true


func _process(delta: float) -> void:
	if done: return
	_time += delta
	match _phase:
		"in":
			if _time >= FADE or hurried: _turn("play")
		"play":
			_seen = minf(_seen + delta * (HURRY if hurried else 1.0), length)
			var before := passed
			passed = span * _ease(_seen / length)
			_speed = (passed - before) / maxf(delta, .001)
			_show_hour()
			_sounds()
			if _seen >= length: _turn("out")
		"out":
			_speed = 0.0
			if _time >= FADE:
				close()
				return
	queue_redraw()


## Sai devagar, corre no meio e chega devagar.
static func _ease(part: float) -> float:
	return part * part * part * (part * (part * 6.0 - 15.0) + 10.0)


func _turn(phase: String) -> void:
	_phase = phase
	_time = 0.0


func _show_hour() -> void:
	var total := _from_hour + passed
	clock.day = mini(_from_day + int(total / 24.0), DayNight.LAST_DAY)
	clock.hour = fposmod(total, 24.0)
	clock.announce(true)


## Devolve o relógio à hora de partida e avisa; quem chamou faz a espera de verdade.
func close() -> void:
	if done: return
	done = true
	if is_instance_valid(clock):
		clock.hour = _from_hour
		clock.day = _from_day
	finished.emit()
	queue_free()


## Se o menu fechar no meio, a espera vale do mesmo jeito.
func _exit_tree() -> void:
	close()


func _sounds() -> void:
	while _cue < CUES.size() and _seen / length >= float(CUES[_cue][0]):
		var cue: Array = CUES[_cue]
		_cue += 1
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/sfx/%s.wav" % cue[1])
		player.volume_db = cue[2]
		player.pitch_scale = cue[3]
		player.bus = "Efeitos" if AudioServer.get_bus_index("Efeitos") >= 0 else "Master"
		add_child(player)
		player.play()


func _input(event: InputEvent) -> void:
	if done: return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT: hurry()
	elif event is InputEventKey:
		if event.keycode >= KEY_F1 and event.keycode <= KEY_F12: return
		if event.pressed and not event.echo and event.physical_keycode in SKIP_KEYS: hurry()
	elif event is InputEventJoypadButton:
		if event.pressed: hurry()
	else: return
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- desenho

## Quanto da cena aparece, de 0 a 1.
func shown() -> float:
	return smoothstep(0, FADE, _time) if _phase == "in" else (1.0 - smoothstep(0, FADE, _time) if _phase == "out" else 1.0)


## Lugar no céu, com 0 no nascente (direita), .5 no alto e 1 no poente (esquerda).
static func sky_point(turn: float) -> Vector2:
	return HORIZON + Vector2(cos(PI * turn) * REACH.x, -sin(PI * turn) * REACH.y)


## Quanto o sol já andou (0 a 1 entre 6h e 20h); fora disso é a lua, de 1 a 2.
static func turn_of(hour: float) -> float:
	if hour >= DayNight.DAWN and hour < DayNight.DUSK:
		return (hour - DayNight.DAWN) / (DayNight.DUSK - DayNight.DAWN)
	return 1.0 + fposmod(hour - DayNight.DUSK, 24.0) / (24.0 - DayNight.DUSK + DayNight.DAWN)


static func sky(hour: float) -> Array:
	for index in range(SKIES.size() - 1):
		var from: Array = SKIES[index]
		var to: Array = SKIES[index + 1]
		if hour <= to[0]:
			var part := inverse_lerp(from[0], to[0], hour)
			return [(from[1] as Color).lerp(to[1], part), (from[2] as Color).lerp(to[2], part)]
	return [SKIES[0][1], SKIES[0][2]]


func _draw() -> void:
	if hud == null or not is_instance_valid(clock) or done: return
	var factor: float = hud._factor
	var offset: Vector2 = hud._offset
	var view := shown()
	var night: float = clock.darkness()
	var colors := sky(clock.hour)
	# O céu cobre o alto da tela e se dissolve no mapa em faixas, como o do medalhão.
	var step := 8.0 * factor
	var end := offset.y + SKY_END * factor
	var y := 0.0
	while y < end:
		var part := y / end
		var alpha := .94 * (1.0 - smoothstep(.42, 1.0, part)) * view
		draw_rect(Rect2(0, y, size.x, step), Color((colors[0] as Color).lerp(colors[1], pow(part, 1.25)), alpha))
		y += step
	draw_set_transform(offset, 0, Vector2.ONE * factor)
	_draw_stars(night * view)
	_draw_path(view)
	var turn := turn_of(clock.hour)
	_body(turn, true, view)
	_body(turn - 1.0, false, view)
	if turn > 1.0: _body(turn - 2.0, true, view)
	else: _body(turn + 1.0, false, view)
	_draw_waves(view, night)
	draw_set_transform(Vector2.ZERO)
	var bars := roundf(44 * factor * view)
	draw_rect(Rect2(0, 0, size.x, offset.y + bars), Color.BLACK)
	draw_rect(Rect2(0, size.y - offset.y - bars, size.x, offset.y + bars), Color.BLACK)
	_write(clock.clock_text(), Vector2(480, 436), 44, Color(GOLD.lerp(SILVER, night), view), true)
	_write("Dia %d" % clock.day, Vector2(480, 462), 17, Color(IVORY, view))
	if not hurried and _phase != "out":
		_write("Espaço para adiantar", Vector2(934, 28), 14, Color(IVORY, .75 * view), false, 1.0)


## As estrelas giram com a hora e riscam o céu quando ela corre.
func _draw_stars(strength: float) -> void:
	if strength <= .02: return
	var pole := HORIZON + Vector2(0, -40)
	var angle := -passed * TAU / 24.0
	var streak := clampf(_speed * .012, 0.0, .16)
	for star: Array in _stars:
		var at: Vector2 = (star[0] as Vector2) * Vector2(1.0, .9)
		var radius := at.length()
		var base := at.angle() + angle
		var alpha: float = strength * (.45 + .4 * star[1] + .15 * sin(_time * 3.0 + star[2]))
		var tip := pole + Vector2.from_angle(base) * radius
		if tip.y > 215.0: continue
		if streak > .01:
			var last := tip
			for piece in range(1, 5):
				var next := pole + Vector2.from_angle(base + streak * piece / 4.0) * radius
				draw_line(last, next, Color(SILVER, alpha * .5 * (1.0 - piece / 5.0)), 1.0)
				last = next
		var side := 2.0 if star[1] > .75 else 1.0
		draw_rect(Rect2(tip.round(), Vector2(side, side)), Color(SILVER, alpha))


## O caminho dos astros: pontos de bronze, um maior a cada quarto do arco.
func _draw_path(strength: float) -> void:
	for index in range(57):
		var turn := index / 56.0
		var edge := smoothstep(0.0, .12, turn) * smoothstep(1.0, .88, turn)
		var at := sky_point(turn).round()
		if index % 14 == 0 and index > 0 and index < 56:
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)]), Color(GOLD, .75 * strength))
		else:
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), Color(GOLD, .42 * edge * strength))


func _body(turn: float, sun: bool, strength: float) -> void:
	if turn < -.12 or turn > 1.12 or _sheet == null: return
	var high := sin(PI * turn)
	var alpha := strength * smoothstep(-.3, .12, high)
	if alpha <= 0.0: return
	var tone := Color.WHITE.lerp(Color("ff9a55"), 1.0 - smoothstep(.0, .45, high)) if sun else Color.WHITE
	var glow := (Color("ffd070") if sun else Color("9fb8ff")) * Color(tone, 1.0)
	# Rastro: o astro deixa a luz para trás enquanto a hora corre.
	var tail := clampf(_speed * .006, 0.0, .16)
	for piece in range(1, 15):
		var back := turn - tail * piece / 14.0
		if tail < .004 or back < -.1: break
		if not sun and sky_point(back).distance_to(sky_point(turn)) < 24.0: continue
		var wide := 13.0 * (1.0 - piece / 15.0) + 1.0
		draw_rect(Rect2((sky_point(back) - Vector2(wide, wide) * .5).round(), Vector2(wide, wide).round()), Color(glow, alpha * .2 * (1.0 - piece / 15.0)))
	var at := sky_point(turn)
	for ring in [[46.0, .07], [36.0, .1], [27.0, .15]]:
		draw_circle(at, ring[0] + sin(_time * 2.4) * 1.5, Color(glow, alpha * ring[1]))
	# Desenhado em pixels inteiros da janela: 1 px da arte vale 2 do HUD.
	var factor: float = hud._factor
	var cell := 64.0
	var whole := maxf(1.0, roundf(factor * 1.25))
	var cel := (int(_time * 3.0) % 2 if sun else 2)
	draw_set_transform(Vector2.ZERO)
	var center: Vector2 = hud._offset + at * factor
	draw_texture_rect_region(_sheet, Rect2((center - Vector2(cell, cell) * whole * .5).round(), Vector2(cell, cell) * whole), Rect2(cel * cell, 0, cell, cell), Color(tone, alpha))
	draw_set_transform(hud._offset, 0, Vector2.ONE * factor)


## Ondas de luz que saem da pedra, no chão em volta de Senu.
func _draw_waves(strength: float, night: float) -> void:
	var tone := GOLD.lerp(Color("8fb4ff"), night)
	for wave in range(3):
		var part := fposmod(_time * .45 + wave / 3.0, 1.0)
		var points := PackedVector2Array()
		for index in range(49):
			points.append(Vector2(480, 292) + Vector2.from_angle(TAU * index / 48.0) * Vector2(1.0, .5) * (20.0 + part * 190.0))
		draw_polyline(points, Color(tone, .45 * strength * (1.0 - part) * smoothstep(0.0, .15, part)), 2.0)


func _write(text: String, at: Vector2, points: float, tone: Color, bold := false, align := .5) -> void:
	var font: Font = SANS_BOLD if bold else SANS
	var factor: float = hud._factor
	var point := maxi(1, roundi(points * factor))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	var where: Vector2 = (hud._offset + at * factor - Vector2(wide * align, 0)).round()
	draw_string_outline(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, roundi(6 * factor), Color(.02, .02, .03, .8 * tone.a))
	draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, tone)
