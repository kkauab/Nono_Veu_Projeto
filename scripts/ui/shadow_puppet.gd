extends RefCounted
## Boneco articulado do teatro de sombras. Quem dirige a cena só diz onde a mão, a cabeça e o
## corpo devem chegar; o boneco vai até lá aos poucos e dobra o cotovelo sozinho.

const Shapes = preload("res://scripts/ui/shadow_shapes.gd")
const HIP := Vector2(0, -96)
const NECK := Vector2(6, -246)
const HANGING := Vector2(34, -118)
## ombro, comprimento de cada metade do braço e grossura no ombro, cotovelo e punho.
const ARMS := {
	"senu": [Vector2(14, -210), 48.0, 13.0, 9.0, 6.0],
	"djedi": [Vector2(8, -210), 50.0, 19.0, 15.0, 9.0],
	"irmao": [Vector2(8, -210), 50.0, 19.0, 14.0, 8.0],
	"iri": [Vector2(6, -186), 44.0, 16.0, 14.0, 9.0],
	"soldado": [Vector2(6, -216), 48.0, 14.0, 11.0, 8.0],
	"mulher": [Vector2(2, -200), 44.0, 11.0, 8.0, 6.0],
	"homem": [Vector2(2, -204), 44.0, 13.0, 10.0, 7.0],
	"porteiro": [Vector2(12, -214), 54.0, 15.0, 11.0, 7.0],
	"porteiro_jovem": [Vector2(10, -214), 52.0, 15.0, 11.0, 7.0],
}

var kind := "senu"
var at := Vector2.ZERO
var size := .48
var facing := 1.0
var hand := HANGING
var back_hand := Vector2(-6, -118)
var lean := 0.0
var nod := 0.0
var crouch := 0.0
var walking := 0.0
var step := 0.0
var mouth := 0.0
var wind := 1.0
var pointing := false
## O que a mão da frente segura: "", "rede", "jarra", "lanca", "tocha", "bolsa", "papiro", "chave", "placa".
var held := ""
var burden := ""
var pace := 5.0
var to_hand := HANGING
var to_back := Vector2(-6, -118)
var to_lean := 0.0
var to_nod := 0.0
var to_crouch := 0.0
## Inclinação da chave-lança na mão do Porteiro.
var tilt := 0.0
var to_tilt := 0.0
var clock := 0.0
var _last_x := INF

func _init(which: String = "senu", where := Vector2.ZERO, look := 1.0, scale := .48) -> void:
	kind = which
	at = where
	facing = look
	size = scale

## Volta à postura de descanso; a direção de cada fala parte daqui.
func rest() -> void:
	to_hand = HANGING
	to_back = Vector2(-6, -118)
	to_lean = 0.0
	to_nod = 0.0
	to_crouch = 0.0
	to_tilt = 0.0
	pointing = false

func settle() -> void:
	hand = to_hand
	back_hand = to_back
	lean = to_lean
	nod = to_nod
	crouch = to_crouch
	tilt = to_tilt
	_last_x = at.x

func tick(delta: float) -> void:
	clock += delta
	var ease_in := 1.0 - exp(-delta * pace)
	hand = hand.lerp(to_hand, ease_in)
	back_hand = back_hand.lerp(to_back, ease_in)
	lean = lerpf(lean, to_lean, ease_in)
	nod = lerpf(nod, to_nod, ease_in)
	crouch = lerpf(crouch, to_crouch, ease_in)
	tilt = lerpf(tilt, to_tilt, ease_in)
	if _last_x == INF: _last_x = at.x
	var moved := absf(at.x - _last_x) / maxf(.05, size)
	_last_x = at.x
	step += moved * .034
	walking = lerpf(walking, 1.0 if moved > .02 else 0.0, 1.0 - exp(-delta * 9.0))

func draw(canvas: CanvasItem, view: Transform2D, tone: Color) -> void:
	var bob := absf(sin(step)) * 5.0 * walking
	var place := view * Transform2D(0, Vector2(size * facing, size), 0, at)
	var upper := place * Transform2D(0, Vector2(0, crouch * 62.0 - bob)) * _turn(HIP, lean + sin(clock * 1.3) * .006)
	var head := upper * _turn(NECK, nod)
	match kind:
		"senu":
			_arm(canvas, upper, back_hand, tone, "")
			_leg(canvas, place, "senu_leg_back", -1.0, tone)
			_leg(canvas, place, "senu_leg_front", 1.0, tone)
			_cloth(canvas, upper, "senu_cape", -200.0, 9.0 + walking * 9.0, tone)
			_part(canvas, upper, "senu_neck", tone)
			_part(canvas, head, "senu_head", tone)
			_part(canvas, head * _turn(Vector2(2, -266), mouth * .24), "senu_jaw", tone)
			_ribbon(canvas, head, "senu_band", tone)
			_part(canvas, head, "senu_hair", tone)
			_arm(canvas, upper, hand, tone, held)
		"djedi", "irmao":
			_arm(canvas, upper, back_hand, tone, "")
			_cloth(canvas, upper * _turn(HIP, sin(step) * .03 * walking), "djedi_robe", -90.0, 2.0 + walking * 6.0, tone)
			_part(canvas, upper, "djedi_neck", tone)
			if kind == "djedi":
				_part(canvas, head, "djedi_head", tone)
				_part(canvas, head * _turn(Vector2(0, -262), mouth * .2), "djedi_beard", tone)
				_part(canvas, head, "djedi_cloth", tone)
			else:
				_part(canvas, head, "irmao_head", tone)
				_part(canvas, head, "irmao_cap", tone)
			_arm(canvas, upper, hand, tone, held)
		"iri":
			_cloth(canvas, upper * _turn(HIP, sin(step) * .03 * walking), "iri_robe", -80.0, 2.0 + walking * 6.0, tone)
			_part(canvas, upper, "iri_hood", tone)
			var low := upper * _turn(Vector2(0, -214), nod)
			_part(canvas, low, "iri_head", tone)
			_part(canvas, low * _turn(Vector2(4, -224), mouth * .2), "iri_beard", tone)
			if burden == "embrulho":
				_part(canvas, upper, "iri_bundle", tone)
				_arm(canvas, upper, Vector2(56, -144), tone, "")
			_arm(canvas, upper, hand, tone, held)
		"soldado":
			_arm(canvas, upper, back_hand, tone, "")
			_leg(canvas, place, "soldier_leg_back", -1.0, tone)
			_leg(canvas, place, "soldier_leg_front", 1.0, tone)
			_cloth(canvas, upper, "soldier_cape", -210.0, 6.0 + walking * 8.0, tone)
			_part(canvas, upper, "soldier_body", tone)
			_part(canvas, head, "soldier_head", tone)
			_part(canvas, head, "soldier_crest", tone)
			if burden == "escudo": _disc(canvas, upper, Vector2(30, -158), 46.0, tone)
			_arm(canvas, upper, hand, tone, held)
		"porteiro", "porteiro_jovem":
			var old := kind == "porteiro"
			_arm(canvas, upper, back_hand, tone, "")
			if crouch > .7: _part(canvas, place, "porteiro_joelhos", tone)
			else:
				_leg(canvas, place, "senu_leg_back", -1.0, tone)
				_leg(canvas, place, "senu_leg_front", 1.0, tone)
			_cloth(canvas, upper, "porteiro_manto" if old else "jovem_manto", -210.0, 7.0 + walking * 8.0, tone)
			_cloth(canvas, upper, "porteiro_tunica" if old else "jovem_tunica", -110.0, 3.0 + walking * 4.0, tone)
			_part(canvas, upper, "porteiro_gola", tone)
			_belt(canvas, upper, tone)
			_part(canvas, head, "porteiro_cabeca", tone)
			_part(canvas, head * _turn(Vector2(2, -262), mouth * .22), "porteiro_barba" if old else "senu_jaw", tone)
			if old: _cloth(canvas, head, "porteiro_cabelo", -290.0, 4.0, tone)
			else: _part(canvas, head, "jovem_cabelo", tone)
			_arm(canvas, upper, hand, tone, held)
		"irma": _cloth(canvas, upper * _turn(Vector2(0, -236), nod), "irma", -210.0, 5.0, tone)
		"guarda":
			for id in ["guarda_corpo", "guarda_saia"]: _part(canvas, upper, id, tone)
			_part(canvas, upper * _turn(Vector2(0, -258), nod), "guarda_cabeca", tone)
			_part(canvas, place * Transform2D(0, Vector2(.78, .78), 0, Vector2(26, 0)), "lanca_chave", tone)
		_:
			_arm(canvas, upper, back_hand, tone, "")
			_part(canvas, upper * _turn(HIP, sin(step) * .03 * walking), kind, tone)
			if burden != "": _part(canvas, upper, burden, tone)
			_arm(canvas, upper, hand, tone, held)

static func _turn(pivot: Vector2, angle: float) -> Transform2D:
	return Transform2D(0, pivot) * Transform2D(angle, Vector2.ZERO) * Transform2D(0, -pivot)

static func _part(canvas: CanvasItem, where: Transform2D, id: String, tone: Color) -> void:
	for outline: PackedVector2Array in Shapes.piece(id): canvas.draw_colored_polygon(where * outline, tone)

static func _disc(canvas: CanvasItem, where: Transform2D, centre: Vector2, radius: float, tone: Color) -> void:
	canvas.draw_circle(where * centre, radius * absf(where.get_scale().y), tone)

func _leg(canvas: CanvasItem, place: Transform2D, id: String, side: float, tone: Color) -> void:
	var swing := sin(step) * .42 * side * walking
	var squash := Transform2D(0, Vector2(1, 1.0 - crouch * .5), 0, Vector2.ZERO)
	_part(canvas, place * squash * _turn(Vector2(side * 6.0, -92), swing), id, tone)

## Pano: quanto mais longe do ponto preso, mais o vento e o passo empurram.
func _cloth(canvas: CanvasItem, where: Transform2D, id: String, held_at: float, amount: float, tone: Color) -> void:
	for outline: PackedVector2Array in Shapes.piece(id):
		var moved := PackedVector2Array()
		for point in outline:
			var loose := clampf((point.y - held_at) / 150.0, 0, 1)
			var back := clampf((20.0 - point.x) / 80.0, .15, 1)
			var push := (sin(clock * 2.3 + point.y * .021) + sin(clock * 3.7 + point.x * .05) * .4) * amount * wind
			moved.append(point + Vector2(push * loose * back - walking * loose * back * 12.0, 0))
		canvas.draw_colored_polygon(where * moved, tone)

func _ribbon(canvas: CanvasItem, where: Transform2D, id: String, tone: Color) -> void:
	for outline: PackedVector2Array in Shapes.piece(id):
		var moved := PackedVector2Array()
		for point in outline:
			var loose := clampf((-14.0 - point.x) / 58.0, 0, 1)
			moved.append(point + Vector2(0, sin(clock * 5.0 + point.x * .06) * 7.0 * loose * wind))
		canvas.draw_colored_polygon(where * moved, tone)

func _arm(canvas: CanvasItem, where: Transform2D, reach: Vector2, tone: Color, thing: String) -> void:
	var build: Array = ARMS.get(kind, ARMS["homem"])
	var shoulder: Vector2 = build[0]
	var half: float = build[1]
	var span := (reach - shoulder).limit_length(half * 1.98)
	var wrist := shoulder + span
	var distance := maxf(1.0, span.length())
	var bend := sqrt(maxf(0.0, half * half - distance * distance * .25))
	var side := Vector2(-span.y, span.x) / distance
	# O cotovelo cai para baixo e para trás, como num braço de verdade.
	if side.y < 0 or (absf(side.y) < .2 and side.x > 0): side = -side
	var elbow := shoulder + span * .5 + side * bend
	_limb(canvas, where, shoulder, elbow, build[2], build[3], tone)
	_limb(canvas, where, elbow, wrist, build[3], build[4], tone)
	var angle := (wrist - elbow).angle()
	var palm := where * Transform2D(angle, wrist)
	_part(canvas, palm, "mao_aponta" if pointing and thing == held else "mao", tone)
	if thing != "": _held(canvas, where, wrist, thing, tone)

static func _limb(canvas: CanvasItem, where: Transform2D, a: Vector2, b: Vector2, wide: float, narrow: float, tone: Color) -> void:
	var along := (b - a).normalized()
	var across := Vector2(-along.y, along.x)
	canvas.draw_colored_polygon(where * PackedVector2Array([a + across * wide, a - along * wide * .5, a - across * wide,
		b - across * narrow, b + along * narrow * .6, b + across * narrow]), tone)

func _held(canvas: CanvasItem, where: Transform2D, wrist: Vector2, thing: String, tone: Color) -> void:
	match thing:
		"jarra": _part(canvas, where * Transform2D(0, Vector2(.62, .62), 0, wrist + Vector2(12, 12)), "jarra", tone)
		"bolsa":
			_disc(canvas, where, wrist + Vector2(14, 22), 15.0, tone)
			_limb(canvas, where, wrist + Vector2(10, 0), wrist + Vector2(14, 16), 5, 7, tone)
		"papiro": _limb(canvas, where, wrist + Vector2(12, -34), wrist + Vector2(12, 30), 8, 8, tone)
		"lanca":
			_limb(canvas, where, wrist + Vector2(8, 118), wrist + Vector2(8, -190), 3.4, 3.4, tone)
			canvas.draw_colored_polygon(where * PackedVector2Array([wrist + Vector2(8, -246), wrist + Vector2(20, -204), wrist + Vector2(8, -186), wrist + Vector2(-4, -204)]), tone)
		"tocha": _limb(canvas, where, wrist + Vector2(0, 26), wrist + Vector2(14, -52), 4.5, 8, tone)
		"placa":
			_limb(canvas, where, wrist + Vector2(12, 2), wrist + Vector2(12, 14), 1.5, 1.5, tone)
			_part(canvas, where * Transform2D(0, wrist + Vector2(12, 12)), "placa", tone)
		"chave": _key_spear(canvas, where * Transform2D(tilt, wrist), tone)
		"rede": _net(canvas, where, wrist, tone)

## Rede pendurada na mão até o chão, como na cena que Kauã escolheu.
func _net(canvas: CanvasItem, where: Transform2D, wrist: Vector2, tone: Color) -> void:
	var drop := -wrist.y
	var feet := [-42.0, -8.0, 28.0]
	var strands: Array[PackedVector2Array] = []
	for foot: float in feet:
		var strand := PackedVector2Array()
		for index in range(9):
			var down := index / 8.0
			strand.append(wrist + Vector2(foot * pow(down, .62) + sin(clock * 1.4 + down * 3.0) * 3.0 * down, drop * down))
		strands.append(strand)
	for strand in strands: canvas.draw_polyline(where * strand, tone, 1.2)
	for row in [2, 4, 6]:
		var sag := Vector2(0, 7)
		canvas.draw_polyline(where * PackedVector2Array([strands[0][row], (strands[0][row] + strands[1][row]) * .5 + sag, strands[1][row],
			(strands[1][row] + strands[2][row]) * .5 + sag, strands[2][row]]), tone, 1.0)

## Sinos e placas de nomes no cinto. Balançam com o passo e com a respiração.
func _belt(canvas: CanvasItem, where: Transform2D, tone: Color) -> void:
	for index in range(4):
		var swing := sin(clock * 2.1 + index * 1.4) * (.07 + .25 * walking) - lean
		var place := where * Transform2D(swing, Vector2(-24 + index * 17, -114))
		_limb(canvas, place, Vector2.ZERO, Vector2(0, 14 + index % 2 * 8), 1.4, 1.4, tone)
		_part(canvas, place * Transform2D(0, Vector2(.62, .62), 0, Vector2(0, 13 + index % 2 * 8)), "sino" if index % 2 == 0 else "placa", tone)

## Haste, aro aberto com três dentes de chave e os sinos que pendem dele.
func _key_spear(canvas: CanvasItem, place: Transform2D, tone: Color) -> void:
	var thick := absf(place.get_scale().y)
	_limb(canvas, place, Vector2(0, 170), Vector2(0, -170), 4.5, 4.5, tone)
	var ring := PackedVector2Array()
	for index in range(23): ring.append(place * (Vector2(16, -206) + Vector2.from_angle(lerpf(2.2, 2.2 + TAU * .86, index / 22.0)) * 34.0))
	canvas.draw_polyline(ring, tone, maxf(1.5, 9.0 * thick))
	for tooth in range(3): canvas.draw_colored_polygon(place * PackedVector2Array([Vector2(-42, -238 + tooth * 17), Vector2(2, -238 + tooth * 17), Vector2(2, -229 + tooth * 17), Vector2(-42, -229 + tooth * 17)]), tone)
	_limb(canvas, place, Vector2(0, -168), Vector2(-4, -240), 5, 5, tone)
	for index in range(2):
		var hung := place * Transform2D(-tilt + sin(clock * 2.6 + index * 2.0) * .16, Vector2(20 + index * 24, -176 - index * 10))
		_limb(canvas, hung, Vector2.ZERO, Vector2(0, 16 + index * 10), 1.4, 1.4, tone)
		_part(canvas, hung * Transform2D(0, Vector2(.8, .8), 0, Vector2(0, 15 + index * 10)), "sino", tone)
