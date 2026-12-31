extends Node2D

## Quatro sinais de vida da Casa da Vida (docs/CASA_DA_VIDA.md): folhas soltas que o passo de Senu
## levanta, poeira nas claridades das janelas, um íbis na Sala das Colunas (life_house_ibis.gd) e,
## na Ala dos Nomes, um cálamo que risca longe e se cala quando alguém chega. Só enfeite: sem
## colisão, prêmio nem save. Dorme com Senu fora da Casa.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Paint = preload("res://scripts/world/life_house_paint.gd")
const Ibis = preload("res://scripts/world/life_house_ibis.gd")
const Threat = preload("res://scripts/world/fauna_threat.gd")
const REED := preload("res://assets/audio/ambient/vida_calamo.wav")

## Folhas no chão, longe de portas, trilhos e pontos dos enigmas.
const SHEETS := [Vector2(4.6, 9.3), Vector2(11.4, 9.4), Vector2(7.4, .5), Vector2(12.4, -6.6), Vector2(17.2, -6.3)]
const SHEET_REACH := 24.0
const SHEET_ROAM := 18.0
const MOTES := 9
## O som vem da mesa do escriba. Perto dela, silêncio.
const DESK := Vector2(8.5, 21.6)
const DESK_HUSH := 140.0
const DESK_HEARD := 430.0
const REED_DB := -13.0
const REED_WAIT := Vector2(14, 26)

var game: Node
var ground: Node2D
var hero: Node2D
var air: Node2D
var ibis: Node2D
var reed: AudioStreamPlayer2D
var sheets: Array = []
var _clock := 0.0
var _wait := 5.0
var _hush := 1.0


static func build(world: Node, floor_node: Node2D) -> void:
	var life: Node2D = load("res://scripts/world/life_house_life.gd").new()
	life.game = world
	life.ground = floor_node
	world.world_stage.add_child(life)


func _ready() -> void:
	name = "LifeHouseLife"
	z_index = -12
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	air = Node2D.new()
	air.name = "Poeira"
	# Por cima dos atores (o z soma com o do pai).
	air.z_index = 15
	air.draw.connect(_draw_air)
	add_child(air)
	for index in range(SHEETS.size()):
		var home := Layout.iso(Plan.at(SHEETS[index]))
		sheets.append({"home": home, "at": home, "push": Vector2.ZERO, "lift": 0.0, "turn": index * 1.3})
	ibis = Ibis.new()
	ibis.name = "IbisDaCasa"
	ibis.position = Layout.iso(Plan.at(Ibis.HOME))
	ibis.visible = false
	game.actors.add_child(ibis)
	reed = AudioStreamPlayer2D.new()
	reed.name = "CalamoAoLonge"
	reed.stream = REED
	reed.bus = "Ambiente"
	reed.max_distance = DESK_HEARD * 1.3
	reed.attenuation = 1.4
	reed.position = Layout.iso(Plan.at(DESK))
	add_child(reed)


func _process(delta: float) -> void:
	if not is_instance_valid(hero):
		hero = game.player if is_instance_valid(game.player) else null
		if hero == null:
			return
	var inside := Plan.has_point(Layout.unproject(hero.global_position))
	if inside != visible:
		visible = inside
		ibis.visible = inside
		if inside:
			ibis.wake(game)
		else:
			reed.stop()
	if not inside:
		return
	_clock += delta
	_update_sheets(delta)
	_update_reed(delta)
	ibis.advance(delta, hero)
	air.queue_redraw()


# ---------------------------------------------------------------- folhas

func _update_sheets(delta: float) -> void:
	var moving: bool = Threat.level(hero) != Threat.STILL
	for sheet in sheets:
		var gap: Vector2 = sheet["at"] - hero.global_position
		if moving and sheet["lift"] <= 0.0 and Vector2(gap.x, gap.y * 1.6).length() < SHEET_REACH:
			sheet["lift"] = 1.0
			sheet["push"] = (hero.velocity * .22 + gap.normalized() * 9.0).limit_length(30.0)
		if sheet["lift"] <= 0.0:
			continue
		sheet["lift"] = maxf(0.0, sheet["lift"] - delta * 1.4)
		sheet["turn"] += delta * 3.2 * sheet["lift"]
		sheet["at"] = sheet["home"] + (sheet["at"] + sheet["push"] * delta * sheet["lift"] - sheet["home"]).limit_length(SHEET_ROAM)
		queue_redraw()


func _draw() -> void:
	var flat := Vector2(1, .5)
	for sheet in sheets:
		var lift: float = sin(sheet["lift"] * PI) * 7.0
		var along := Vector2.from_angle(sheet["turn"]) * 7.0
		var across := Vector2.from_angle(sheet["turn"] + PI * .5) * 4.5
		var at: Vector2 = sheet["at"].round()
		var corners := PackedVector2Array([(-along - across) * flat, (along - across) * flat, (along + across) * flat, (-along + across) * flat])
		draw_set_transform(at + Vector2(0, 1))
		draw_colored_polygon(corners, Color(.05, .03, .02, .3))
		draw_set_transform(at - Vector2(0, roundf(lift)))
		draw_colored_polygon(corners, Paint.PALE.darkened(.12))
		for line in [-.45, .05, .5]:
			draw_line((-along * .7 + across * line) * flat, (along * (.6 - absf(line) * .4) + across * line) * flat, Paint.INK.lightened(.2), 1)
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- poeira

## Pontos de um pixel que descem devagar em cada claridade, na cor da hora dela.
func _draw_air() -> void:
	var tone: Color = ground._shafts.modulate
	for window: Vector2i in Plan.WINDOWS:
		var from := Layout.iso(Plan.at(Vector2(window)))
		if absf(from.x - hero.global_position.x) > 760.0 or absf(from.y - hero.global_position.y) > 460.0:
			continue
		var inward := Vector2(1, 0) if window.x == -3 else Vector2(0, 1)
		for index in range(MOTES):
			var offset := fposmod(window.x * 1.7 + window.y * 2.9 + index * .618, 1.0)
			var life := fposmod(offset + _clock * (.035 + offset * .02), 1.0)
			var reach := life * 1.5 - .3 + sin(_clock * .4 + index) * .12
			var side := sin(_clock * .23 + index * 2.1) * .24
			var spot := Layout.iso(Plan.at(Vector2(window) + inward * reach + Vector2(inward.y, inward.x) * side))
			var glint := sin(life * PI) * (.7 + .25 * sin(_clock * 1.3 + index * 1.9))
			air.draw_rect(Rect2((spot - Vector2(0, lerpf(34.0, 3.0, life))).round(), Vector2.ONE), Color(tone.r, tone.g, tone.b, glint))


# ---------------------------------------------------------------- cálamo

func _update_reed(delta: float) -> void:
	var gap := hero.global_position.distance_to(reed.position)
	_hush = move_toward(_hush, 0.0 if gap < DESK_HUSH else 1.0, delta * 4.0)
	if reed.playing:
		reed.volume_db = REED_DB + linear_to_db(maxf(_hush, .001))
		if _hush <= 0.0:
			reed.stop()
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(REED_WAIT.x, REED_WAIT.y)
		if gap > DESK_HUSH and gap < DESK_HEARD:
			reed.volume_db = REED_DB
			reed.play()
