extends Node2D
## Um palco do teatro de sombras: a luz atrás do pano, os cenários em camadas e os bonecos.
## `open_scene` monta um lugar; `direct` diz o que cada fala pede; o resto é desenhado a cada quadro
## na grade de 640 × 360. O teatro (shadow_theatre.gd) tem dois palcos e troca um pelo outro.

const Puppet = preload("res://scripts/ui/shadow_puppet.gd")
const Shapes = preload("res://scripts/ui/shadow_shapes.gd")
const LIGHT_SHADER = preload("res://assets/shaders/shadow_light.gdshader")
const MIDDLE := Vector2(320, 180)
const DECK := 273.0
const HORIZON := 213.0
## O barco para aqui; Senu desce por QUAY e conversa em SENU_SPOT. Djedi não sai do lugar.
const BOAT_SPOT := 118.0
const SENU_SPOT := 262.0
const DJEDI_SPOT := 392.0
const QUAY := 208.0
const STOPS := [0.0, .13, .36, .67, 1.0]
## Cinco tons do clarão para fora; depois: longe, meio, primeiro plano, água e reflexo.
const LIGHTS := {
	"madrugada": ["efc08c", "b9755a", "6a4854", "2b2c40", "0b1019", "5d4350", "3f3344", "08090d", "25222f", "b9755a"],
	"ouro": ["ffe9b0", "f3c777", "c88a4a", "5a4a42", "141b20", "a0713f", "7a583c", "0b0908", "3c3431", "d39a56"],
	"manha": ["fff6d6", "ffe0a0", "e9ab63", "94735a", "2c343a", "c08a55", "94694a", "0d0a08", "5b4a40", "ffd58c"],
	"incendio": ["fff0b0", "ffb24a", "d9501f", "571c17", "140b10", "a5371c", "7a2616", "0d0709", "2a0f10", "ffb347"],
	"noite": ["e4ecd9", "9fbdba", "3b6170", "152c3d", "060c14", "244656", "1a3444", "04080c", "12283a", "a9c9b4"],
	"lembranca": ["e6d5c4", "b39a98", "66566c", "2c283b", "0d0c15", "6f5d70", "4f4358", "09080d", "2b2838", "b39a98"],
	"paz": ["fff5cf", "f6d389", "c08a48", "5c4024", "17100b", "9a7040", "70502d", "0b0906", "2f2614", "f4d485"],
	"porta": ["e8f0d8", "a9c9b4", "4f8583", "1b3a42", "081217", "2f5f61", "2a5558", "050a0c", "0c1c21", "b9d6bd"],
	"inversao": ["ffdcb4", "db8a6c", "824258", "33213d", "0e0a16", "6d3a50", "4d2b43", "09060d", "2a1a30", "db8a6c"],
	"armazens": ["ffe2a4", "dda35a", "8a5a37", "3a2a26", "100d0e", "6b4830", "49332a", "090707", "1d1614", "dda35a"],
}

var scene := ""
var line := -1
var time := 0.0
var beat := 0.0
var clock := 0.0
## 0 = antes de clarear, .5 = o sol nascendo, 1 = manhã. Sobe ao longo da conversa.
var sun := 0.0
var lamp := 1.0
var boat_at := -120.0
var senu_at := Vector2(-100, 279)
var leaving := 0.0
var speaker := ""
var mouth := 0.0
var talking := 0.0
var heart := Vector2(320, 200)
var cam := MIDDLE
var zoom := 1.0
var cam_to := MIDDLE
var zoom_to := 1.0
var cast := {}
## Quem, no elenco, mexe a boca quando cada nome fala, e em que cenas as mãos acompanham.
var voices := {"senu": "SENU", "djedi": "PESCADOR"}
var lively := ["cais", "copo", "irmao"]
var _tones: Array[Color] = []
var _radius := 380.0
var _light: ColorRect
var _light_material: ShaderMaterial
var _font: Font

func _ready() -> void:
	_font = preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
	_light_material = ShaderMaterial.new()
	_light_material.shader = LIGHT_SHADER
	_light = ColorRect.new()
	_light.size = Vector2(640, 360)
	_light.show_behind_parent = true
	_light.material = _light_material
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_light)
	_blend("madrugada", "madrugada", 0)

func open_scene(which: String) -> void:
	scene = which
	time = 0.0
	beat = 0.0
	cast.clear()
	cam = MIDDLE
	zoom = 1.0
	cam_to = MIDDLE
	zoom_to = 1.0
	heart = Vector2(320, 200)
	match which:
		"incendio":
			_add("senu", "senu", Vector2(352, 278), 1, .42)
			_add("iri", "iri", Vector2(292, 278), -1, .44).burden = "embrulho"
			for index in range(4): _add("soldado%d" % index, "soldado", Vector2(700 + index * 46, 278), -1, .42).held = ["tocha", "lanca", "tocha", "lanca"][index]
			heart = Vector2(320, 213)
		"noite":
			_add("senu", "senu", Vector2(352, 262), 1, .36)
			heart = Vector2(452, 104)
		"cais":
			_add("djedi", "djedi", Vector2(DJEDI_SPOT, DECK), -1).held = "rede"
			_add("senu", "senu", senu_at, 1)
		"copo":
			_add("djedi", "djedi", Vector2(DJEDI_SPOT, DECK), -1)
			_add("iri", "iri", Vector2(282, DECK), 1, .52).burden = "embrulho"
			heart = Vector2(210, 214)
		"ordem":
			_add("iri", "iri", Vector2(272, 276), 1, .5)
			_add("senu", "senu", Vector2(392, 276), -1, .4).held = "papiro"
			heart = Vector2(330, 150)
		"ataque":
			_add("iri", "iri", Vector2(330, 278), 1, .46).burden = "embrulho"
			_add("senu", "senu", Vector2(392, 278), 1, .44)
			for index in range(5): _add("soldado%d" % index, "soldado", Vector2(-40 - index * 44, 278), 1, .45).held = ["tocha", "lanca", "tocha", "lanca", "tocha"][index]
			heart = Vector2(250, 190)
		"armazens":
			_add("iri", "iri", Vector2(214, 280), 1, .34).burden = "embrulho"
			heart = Vector2(332, 206)
		"partida":
			_add("senu", "senu", Vector2(196, 282), 1, .44)
			heart = Vector2(332, 206)
		"ronda":
			for index in range(3):
				var guard = _add("soldado%d" % index, "soldado", Vector2(690 + index * 58, 276), -1, .46)
				guard.held = "lanca"
				guard.burden = "escudo"
			_add("perdida", "mulher", Vector2(236, 276), 1, .42)
			_add("perdido", "homem", Vector2(300, 276), -1, .42)
			heart = Vector2(332, 196)
		"inversao":
			_add("mulher", "mulher", Vector2(236, 184), 1, .32).burden = "jarro_cabeca"
			_add("homem", "homem", Vector2(396, 184), -1, .32).burden = "caixa_ombro"
			_add("senu", "senu", Vector2(314, 184), 1, .33)
			heart = Vector2(320, 186)
		"irmao":
			_add("djedi", "djedi", Vector2(DJEDI_SPOT, DECK), -1).held = "rede"
			_add("irmao", "irmao", Vector2(254, DECK), 1).held = "bolsa"
			heart = Vector2(330, 190)
		"meninos":
			_add("irmao", "irmao", Vector2(276, DECK), 1, .4)
			_add("djedi", "irmao", Vector2(372, DECK), -1, .31)
			heart = Vector2(324, 200)
		"licao":
			_add("iri", "iri", Vector2(176, 278), 1, .5)
			_add("senu", "senu", Vector2(100, 278), 1, .38)
			_add("pessoa", "homem", Vector2(416, 254), -1, .38)
			heart = Vector2(416, 160)
		"porta":
			_add("guarda", "guarda", Vector2(332, 282), 1, .43)
			_add("senu", "senu", Vector2(66, 282), 1, .27)
			heart = Vector2(334, 160)
		"torre":
			_add("senu", "senu", Vector2(330, 100), 1, .2)
			heart = Vector2(330, 84)
		"no": heart = Vector2(320, 170)
	for puppet in cast.values(): puppet.settle()
	tick(0.0)

func _add(id: String, kind: String, where: Vector2, look := 1.0, scale := .48):
	var puppet = Puppet.new(kind, where, look, scale)
	puppet.clock = cast.size() * 1.7
	cast[id] = puppet
	return puppet

## A cena de cada fala. As lembranças e o que Djedi conta têm lugar próprio; o resto é o cais.
static func scene_for(index: int) -> String:
	match index:
		6, 7: return "copo"
		9: return "ordem"
		10: return "ataque"
		13: return "armazens"
		15: return "ronda"
		16: return "inversao"
		17, 18: return "irmao"
		19: return "meninos"
		20: return "licao"
		21: return "porta"
		22: return "torre"
		26: return "no"
	return "cais"

func direct(index: int) -> void:
	line = index
	beat = 0.0
	if scene == "cais": _direct_pier()

func _look(where: Vector2, closer: float) -> void:
	cam_to = where
	zoom_to = closer

func _direct_pier() -> void:
	var senu = cast["senu"]
	var djedi = cast["djedi"]
	senu.rest()
	djedi.rest()
	djedi.to_hand = Vector2(66, -146)
	djedi.held = "rede"
	senu.facing = 1.0
	djedi.facing = -1.0
	_look(Vector2(322, 186), 1.12)
	match line:
		-1:
			djedi.to_hand = Vector2(40, -120)
			_look(MIDDLE, 1.0)
		0:
			djedi.held = ""
			djedi.to_hand = Vector2(84, -236)
			djedi.pointing = true
			_look(MIDDLE, 1.0)
		1:
			senu.to_hand = Vector2(74, -176)
			_look(Vector2(318, 182), 1.06)
		2:
			djedi.to_back = Vector2(-52, -190)
			_look(Vector2(326, 180), 1.0)
		3:
			senu.to_nod = .06
			senu.to_lean = .05
			_look(Vector2(316, 186), 1.3)
		4:
			djedi.to_nod = .14
			_look(Vector2(322, 176), 1.0)
		5:
			senu.to_hand = Vector2(40, -250)
			_look(Vector2(326, 180), 1.0)
		8:
			djedi.to_nod = .02
			djedi.to_lean = .05
			_look(Vector2(352, 180), 1.42)
		11:
			djedi.to_nod = .3
			djedi.to_lean = .05
			_look(Vector2(356, 184), 1.5)
		12:
			senu.to_hand = Vector2(88, -186)
			senu.to_lean = .05
			_look(Vector2(322, 184), 1.3)
		14:
			senu.to_hand = Vector2(32, -196)
			senu.to_nod = -.07
			_look(Vector2(286, 176), 1.62)
		23:
			senu.to_hand = Vector2(74, -170)
			_look(Vector2(318, 184), 1.24)
		24:
			djedi.to_back = Vector2(30, -200)
			djedi.to_nod = .1
			_look(Vector2(372, 178), 1.62)
		25:
			senu.to_hand = Vector2(100, -192)
			djedi.held = ""
			djedi.to_hand = Vector2(98, -188)
			senu.to_lean = .07
			djedi.to_lean = .06
			_look(Vector2(326, 182), 1.4)
		27:
			djedi.to_hand = Vector2(62, -262)
			djedi.held = ""
			_look(Vector2(332, 182), 1.1)
		28:
			senu.to_hand = Vector2(96, -128)
			senu.pointing = true
			senu.to_nod = .1
			_look(Vector2(330, 194), 1.36)
		29:
			djedi.to_back = Vector2(36, -270)
			djedi.to_nod = .16
			_look(Vector2(368, 178), 1.6)
		30:
			senu.to_hand = Vector2(30, -198)
			senu.to_nod = -.05
			_look(Vector2(318, 180), 1.12)

func tick(delta: float) -> void:
	time += delta
	beat += delta
	clock += delta
	match scene:
		"cais": _play_pier()
		"incendio": _play_fire()
		"noite":
			cast["senu"].at.y = 262 + sin(clock * 1.3) * 1.5
			cast["senu"].to_hand = Vector2(40, -176)
			cast["senu"].to_nod = .06 if fmod(time, 5.0) < 2.4 else -.05
			_look(Vector2(326 + time * 3.0, 176), 1.0)
		"copo": _play_cup()
		"ordem":
			cast["iri"].to_hand = Vector2(70 + sin(clock * 3.0) * 5, -150 + sin(clock * 4.3) * 5)
			cast["iri"].to_nod = .12
			cast["senu"].to_hand = Vector2(60, -168)
			cast["senu"].to_nod = .12 if time < 3.2 else -.02
			_look(Vector2(326, 176), 1.0 + minf(time, 7) * .02)
		"ataque": _play_attack()
		"armazens":
			var gone := clampf(time / 5.4, 0, 1)
			cast["iri"].at = Vector2(214, 280).lerp(Vector2(330, 246), gone)
			cast["iri"].size = lerpf(.34, .13, gone)
			cast["iri"].to_lean = .08
			cast["iri"].to_hand = Vector2(52, -138)
			_look(Vector2(326, 184), 1.0 + minf(time, 6) * .025)
		"partida":
			# O mesmo caminho que Iri fez. Termina no meio da tela, do tamanho do Senu do jogo.
			var gone := smoothstep(0, 2.7, time)
			cast["senu"].at = Vector2(196, 282).lerp(Vector2(320, 248), gone)
			cast["senu"].size = lerpf(.44, .14, gone)
			cam_to = Vector2(320, 180 + 48 * gone)
			cam = cam_to
			if time > 2.2: heart = Vector2(320, 190)
		"ronda": _play_patrol()
		"inversao":
			cast["mulher"].at.x = 236 + 9 * time
			cast["homem"].at.x = 396 - 9 * time
			_look(Vector2(320, 188), 1.0 + minf(time, 5) * .03)
		"irmao":
			var stranger = cast["irmao"]
			stranger.to_hand = Vector2(82, -170) if line == 17 or beat < .8 else Vector2(52, -140)
			stranger.to_nod = .05 if line == 17 else -.08
			cast["djedi"].to_hand = Vector2(66, -146)
			cast["djedi"].to_nod = .02 if line == 17 else .2
			_look(Vector2(324, 184), 1.12 if line == 17 else 1.4)
		"meninos":
			var tying := sin(clock * 2.0)
			cast["irmao"].to_hand = Vector2(78 + tying * 6, -150 + tying * 5)
			cast["irmao"].to_nod = .16
			cast["djedi"].to_hand = Vector2(82 - tying * 7, -172)
			cast["djedi"].to_nod = .2
			_look(Vector2(326, 194), 1.35 + minf(time, 5) * .02)
		"licao": _play_lesson()
		"porta":
			cast["senu"].at.x = 66 + 26 * smoothstep(.4, 3.4, time)
			cast["guarda"].to_nod = .09 if fmod(time, 4.6) > 2.2 else 0.0
			_look(Vector2(320, 180).lerp(Vector2(332, 170), smoothstep(1.0, 6.5, time)), 1.0 + .16 * smoothstep(.6, 6.5, time))
		"torre":
			cast["senu"].to_nod = -.1
			_look(Vector2(324, 150 + 24 * (1.0 - smoothstep(0, 4.5, time))), 1.0 + .1 * smoothstep(0, 5, time))
	var pull := 1.0 - exp(-delta * 1.7)
	cam = cam.lerp(cam_to, pull)
	zoom = lerpf(zoom, zoom_to, pull)
	_act(delta)
	_set_light()
	queue_redraw()

## Quem fala mexe a boca, a cabeça e a mão; quem ouve só respira.
func _act(delta: float) -> void:
	for id: String in cast:
		var puppet = cast[id]
		var voice: bool = speaker != "" and voices.get(id, "") == speaker
		puppet.mouth = lerpf(puppet.mouth, mouth if voice else 0.0, 1.0 - exp(-delta * 22.0))
		var kept_hand: Vector2 = puppet.to_hand
		var kept_nod: float = puppet.to_nod
		if voice and talking > 0 and scene in lively:
			puppet.to_hand += Vector2(sin(clock * 2.1) * 8, sin(clock * 3.4) * 7)
			puppet.to_nod += sin(clock * 2.7) * .05
		puppet.tick(delta)
		puppet.to_hand = kept_hand
		puppet.to_nod = kept_nod

func _play_pier() -> void:
	var senu = cast["senu"]
	var djedi = cast["djedi"]
	senu.at = senu_at
	# Passa abaixado por baixo do poste, enquanto Djedi ainda está falando.
	if line <= 0: senu.to_crouch = smoothstep(18, 46, boat_at) * (1.0 - smoothstep(112, 118, boat_at)) * .62
	if line <= 0: senu.to_lean = senu.to_crouch * .5
	if line == 27:
		# A luz falha, ele olha para o mar e volta como se fosse a primeira vez.
		djedi.facing = 1.0 if beat > .15 and beat < 1.3 else -1.0
		djedi.to_hand = Vector2(40, -118) if beat < 1.5 else Vector2(62, -262)
	if line == 5 and beat > 2.0: senu.to_hand = Vector2(64, -168)
	if line == 2 and beat > 4.2: djedi.to_nod = .16
	if line == 25 and beat > 2.4: _look(Vector2(326, 182), 1.5)
	if leaving > 0:
		senu.rest()
		djedi.rest()
		djedi.facing = 1.0 if senu_at.x > DJEDI_SPOT else -1.0
		djedi.held = "rede"
		djedi.to_hand = Vector2(56, -150)
		djedi.to_back = Vector2(-70, -250) if senu_at.x < DJEDI_SPOT else Vector2(60, -250)
		_look(Vector2(350, 180), 1.0)

func _play_fire() -> void:
	var senu = cast["senu"]
	var iri = cast["iri"]
	var part := smoothstep(3.0, 6.6, time)
	senu.to_hand = Vector2(82, -182) if time < 3.4 else Vector2(44, -150)
	senu.facing = -1.0 if time < 3.1 or time > 7.0 else 1.0
	iri.facing = 1.0 if time < 2.9 else -1.0
	iri.to_hand = Vector2(80, -170) if time < 2.4 else Vector2(56, -140)
	iri.to_lean = .04 + .06 * part
	senu.at.x = 352 + 116 * part
	iri.at.x = 292 - 122 * part
	for index in range(4):
		var hunter = cast["soldado%d" % index]
		hunter.at.x = 700 + index * 40 - 128 * smoothstep(1.4 + index * .2, 5.4 + index * .2, time)
		hunter.to_hand = Vector2(62, -206)
	_look(Vector2(322, 184), 1.32 - .3 * smoothstep(.8, 5.2, time))

func _play_cup() -> void:
	var djedi = cast["djedi"]
	var iri = cast["iri"]
	iri.to_lean = .07
	if line != 7:
		iri.facing = 1.0
		iri.at.x = 282
		djedi.held = "jarra"
		djedi.to_hand = Vector2(92, -186)
		djedi.to_lean = .06
		iri.to_hand = Vector2(52, -140) if beat < 2.4 else Vector2(74, -180)
		iri.to_nod = .16 if beat < 2.4 else -.05
		_look(Vector2(334, 184), 1.3)
	else:
		djedi.held = ""
		djedi.to_hand = Vector2(40, -120)
		iri.to_hand = Vector2(54, -134)
		iri.to_nod = .22
		iri.at.x = 282 - 40 * smoothstep(.2, 3.4, beat)
		iri.facing = -1.0
		_look(Vector2(292, 184), 1.5)

func _play_attack() -> void:
	var flight := smoothstep(.6, 5.6, time)
	cast["senu"].at.x = 392 + 170 * flight
	cast["senu"].to_lean = .16
	cast["senu"].to_hand = Vector2(76, -170)
	cast["iri"].at.x = 330 + 34 * smoothstep(.6, 2.6, time)
	cast["iri"].facing = 1.0 if time < 3.4 else -1.0
	cast["iri"].at.x -= 56 * smoothstep(3.5, 6.4, time)
	cast["iri"].to_lean = .1
	for index in range(5):
		var hunter = cast["soldado%d" % index]
		hunter.at.x = -40 - index * 44 + 196 * smoothstep(.1, 5.4, time)
		hunter.to_hand = Vector2(64, -208 + sin(clock * 3 + index) * 6)
		hunter.to_lean = .06
	_look(Vector2(330, 182), 1.06)

func _play_patrol() -> void:
	for index in range(3):
		cast["soldado%d" % index].at.x = 690 + index * 58 - 36.0 * time
		cast["soldado%d" % index].to_hand = Vector2(54, -150)
	cast["perdida"].to_nod = .2
	cast["perdida"].at.x = 236 - 5 * time
	cast["perdido"].facing = -1.0 if fmod(time, 3.0) < 1.5 else 1.0
	cast["perdido"].to_hand = Vector2(40, -240) if fmod(time, 3.0) < 1.5 else Vector2(34, -120)
	_look(Vector2(322, 182), 1.08)

func _play_lesson() -> void:
	cast["iri"].to_hand = Vector2(88, -206)
	cast["iri"].to_nod = -.1
	cast["senu"].to_hand = Vector2(40, -140)
	cast["senu"].to_nod = -.12
	var person = cast["pessoa"]
	var lost := smoothstep(2.9, 4.6, time)
	person.to_nod = .3 * lost
	person.to_lean = .1 * lost
	if time > 4.4: person.facing = -1.0 if fmod(time, 1.8) < .9 else 1.0
	_look(Vector2(300, 176), 1.05)

# ---- Luz ----

func _blend(first: String, second: String, amount: float) -> void:
	_tones.clear()
	for index in range(10): _tones.append(Color(LIGHTS[first][index]).lerp(Color(LIGHTS[second][index]), amount))

func _set_light() -> void:
	_radius = 380.0
	var where := heart
	var flicker := 1.0 + sin(clock * 5.3) * .006 + sin(clock * 11.7) * .004
	match scene:
		"cais", "copo":
			if scene == "copo": _blend("lembranca", "madrugada", .18)
			elif sun < .5: _blend("madrugada", "ouro", smoothstep(0, .5, sun))
			else: _blend("ouro", "manha", smoothstep(.5, 1, sun))
			if scene == "cais":
				heart = Vector2(330, lerpf(226, 158, smoothstep(0, 1, sun)))
				where = heart
				_radius = lerpf(300, 430, sun)
				# Quando Djedi esquece, a chama falha por um instante.
				if line == 27: flicker *= 1.0 - .3 * _pulse(beat, .1, 1.35)
		"incendio", "ataque":
			_blend("incendio", "incendio", 0)
			flicker = 1.0 + sin(clock * 9.0) * .022 + sin(clock * 15.1) * .016
			_radius = 350.0
		"noite", "torre": _blend("noite", "noite", 0)
		"ordem", "licao": _blend("paz", "paz", 0)
		"armazens": _blend("armazens", "armazens", 0)
		"partida": _blend("armazens", "ouro", .6)
		"ronda": _blend("armazens", "lembranca", .3)
		"inversao": _blend("inversao", "inversao", 0)
		"irmao", "meninos": _blend("lembranca", "ouro", .0 if scene == "irmao" else .55)
		"porta": _blend("porta", "porta", 0)
		"no": _blend("ouro", "manha", .35)
	where = _layer(.12) * where
	_radius *= flicker * lerpf(1.0, zoom, .5)
	var colours := PackedColorArray()
	for index in range(5): colours.append(_tones[index])
	var vectors: Array[Vector3] = []
	for tone in colours: vectors.append(Vector3(tone.r, tone.g, tone.b))
	_light_material.set_shader_parameter("tones", vectors)
	_light_material.set_shader_parameter("stops", PackedFloat32Array(STOPS))
	_light_material.set_shader_parameter("centre", where)
	_light_material.set_shader_parameter("radius", _radius)
	_light_material.set_shader_parameter("lamp", lamp)

func _pulse(value: float, from: float, to: float) -> float:
	return smoothstep(from, from + .3, value) * (1.0 - smoothstep(to - .3, to, value))

func ink() -> Color: return _tones[7]
func far() -> Color: return _tones[5]
func mid() -> Color: return _tones[6]
func sea() -> Color: return _tones[8]
func glint() -> Color: return _tones[9]

## Uma figura que aparece ou some: da cor do clarão atrás dela até a sombra.
func _ghost(where: Vector2, amount: float, tone: Color) -> Color:
	var reach := clampf(where.distance_to(heart) / _radius, 0, 1)
	var behind := _tones[0]
	for index in range(1, 5): behind = behind.lerp(_tones[index], clampf((reach - STOPS[index - 1]) / (STOPS[index] - STOPS[index - 1]), 0, 1))
	return behind.lerp(tone, amount)

# ---- Desenho ----

## Quanto maior a profundidade, mais a camada acompanha a câmera (0 = céu, 1 = bonecos).
func _layer(depth: float) -> Transform2D:
	var grown := 1.0 + (zoom - 1.0) * depth
	return Transform2D(0, Vector2(grown, grown), 0, MIDDLE) * Transform2D(0, -MIDDLE - (cam - MIDDLE) * depth)

func _shape(view: Transform2D, id: String, where: Vector2, scale: float, tone: Color, flip := false) -> void:
	var place := view * Transform2D(0, Vector2(-scale if flip else scale, scale), 0, where)
	for outline: PackedVector2Array in Shapes.piece(id): draw_colored_polygon(place * outline, tone)

func _box(view: Transform2D, x: float, y: float, w: float, h: float, tone: Color) -> void:
	draw_colored_polygon(view * PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), tone)

func _actor(id: String, view: Transform2D, tone: Color = ink()) -> void:
	if cast.has(id): cast[id].draw(self, view, tone)

func _palm(view: Transform2D, x: float, y: float, scale: float, tone: Color, seed_value := 0.0) -> void:
	_shape(view, "palma_tronco", Vector2(x, y), scale, tone)
	var crown := Vector2(x + 27 * scale, y - 248 * scale)
	for index in range(Shapes.piece("palma_folhas").size()):
		var sway := sin(clock * .9 + index * 1.3 + seed_value) * .035
		var place := view * Transform2D(0, crown) * Transform2D(sway, Vector2.ZERO) * Transform2D(0, Vector2(scale, scale), 0, Vector2(-27 * scale, 248 * scale))
		draw_colored_polygon(place * (Shapes.piece("palma_folhas")[index] as PackedVector2Array), tone)

func _temple(view: Transform2D, x: float, y: float, w: float, h: float, columns: int, tone: Color) -> void:
	_box(view, x - w * .5 - 7, y - h - 10, w + 14, 12, tone)
	draw_colored_polygon(view * PackedVector2Array([Vector2(x - w * .5 - 7, y - h - 10), Vector2(x - w * .5 - 11, y - h - 15), Vector2(x + w * .5 + 11, y - h - 15), Vector2(x + w * .5 + 7, y - h - 10)]), tone)
	_box(view, x - w * .5 - 10, y - 5, w + 20, 6, tone)
	for index in range(columns):
		var at := x - w * .5 + 10 + index * (w - 20) / maxf(1, columns - 1)
		draw_colored_polygon(view * PackedVector2Array([Vector2(at - 6.3, y), Vector2(at - 5, y - h + 15), Vector2(at - 10.5, y - h + 4), Vector2(at - 10.5, y - h), Vector2(at + 10.5, y - h),
			Vector2(at + 10.5, y - h + 4), Vector2(at + 5, y - h + 15), Vector2(at + 6.3, y)]), tone)

func _flames(view: Transform2D, x: float, y: float, w: float, h: float, count: int, tone: Color, salt := 0.0) -> void:
	for index in range(count):
		var chance := fposmod(sin(index * 12.99 + salt * 7.1) * 437.58, 1.0)
		var at := x + w * (index + chance * .8) / count
		var tall := h * (.5 + .5 * chance) * (.82 + .18 * sin(clock * (5.0 + chance * 4.0) + index * 2.1)) 
		var wide := maxf(3.0, tall * .24)
		var tip := at + sin(clock * 4.0 + index * 1.7) * wide * .5
		draw_colored_polygon(view * PackedVector2Array([Vector2(at - wide, y), Vector2(at - wide * 1.1, y - tall * .3), Vector2(at - wide * .5, y - tall * .58), Vector2(tip, y - tall),
			Vector2(at + wide * .35, y - tall * .6), Vector2(at + wide * 1.1, y - tall * .28), Vector2(at + wide, y)]), tone)

func _sparks(view: Transform2D, count: int, area: Rect2, tone: Color, speed := 26.0) -> void:
	for index in range(count):
		var chance := fposmod(sin(index * 78.23) * 1437.5, 1.0)
		var other := fposmod(sin(index * 31.7) * 911.3, 1.0)
		var rise := fposmod(chance * area.size.y + clock * speed * (.5 + other), area.size.y)
		var where := view * (area.position + Vector2(other * area.size.x + sin(clock * 1.5 + index) * 7, area.size.y - rise))
		if rise / area.size.y < .5 + chance * .5: draw_rect(Rect2(where.round(), Vector2(2, 2) if index % 4 == 0 else Vector2.ONE), tone)

func _torch(id: String, view: Transform2D) -> void:
	var puppet = cast[id]
	if puppet.held != "tocha": return
	var at: Vector2 = puppet.at + Vector2((puppet.hand.x + 14) * puppet.facing, puppet.hand.y - 54) * puppet.size
	_flames(view, at.x - 4, at.y + 3, 8, 15, 2, _tones[1], puppet.clock)
	_flames(view, at.x - 2, at.y + 3, 4, 8, 1, _tones[0], puppet.clock)

func _water(view: Transform2D, y: float) -> void:
	_box(view, -300, y, 1300, 400, sea())
	for row in range(9):
		var wide := (128.0 - row * 9.0) * (.72 + .28 * sin(clock * 1.1 + row * 2.2))
		var at := heart.x + sin(clock * .7 + row * 1.9) * (5 + row * 2.0)
		_box(view, at - wide * .5, y + 4 + row * 8, wide, 1.6, sea().lerp(glint(), .62 - row * .05))
		_box(view, at + 60 + row * 13, y + 7 + row * 8, wide * .22, 1.2, sea().lerp(glint(), .3))
		_box(view, at - 100 - row * 15, y + 9 + row * 8, wide * .26, 1.2, sea().lerp(glint(), .26))

func _gulls(view: Transform2D, tone: Color) -> void:
	for index in range(4):
		var x := fposmod(clock * (7.0 + index) + index * 171.0, 760.0) - 60.0
		var y := 74.0 + index * 15 + sin(clock * .8 + index) * 5
		var flap := sin(clock * 6.0 + index * 2.0) * 3.0
		draw_polyline(view * PackedVector2Array([Vector2(x - 7, y - flap), Vector2(x - 2, y), Vector2(x, y + 1), Vector2(x + 2, y), Vector2(x + 7, y - flap)]), tone, 1.4)

func _boat(view: Transform2D, x: float, y: float, scale: float, tone: Color, sail := 0.0, mast := 0.0) -> void:
	_shape(view, "barco", Vector2(x, y), scale, tone)
	_shape(view, "mastro", Vector2(x + mast, y), scale, tone)
	if sail > 0:
		var place := view * Transform2D(0, Vector2(scale * .82, scale), 0, Vector2(x + mast, y))
		for outline: PackedVector2Array in Shapes.piece("vela"):
			var full := PackedVector2Array()
			for point in outline: full.append(point + Vector2((point.y + 320) * .04 * sin(clock * 1.1), 0))
			draw_colored_polygon(place * full, tone)
	else:
		# Vela recolhida na verga.
		draw_colored_polygon(view * PackedVector2Array([Vector2(x - 34, y - 300 * scale), Vector2(x, y - 312 * scale), Vector2(x + 36, y - 304 * scale), Vector2(x + 30, y - 286 * scale), Vector2(x, y - 288 * scale), Vector2(x - 30, y - 284 * scale)]), tone)

func _draw() -> void:
	if _tones.is_empty(): return
	match scene:
		"cais": _draw_pier()
		"copo": _draw_cup()
		"incendio": _draw_fire()
		"noite": _draw_night()
		"ordem": _draw_order()
		"ataque": _draw_attack()
		"armazens", "ronda", "partida": _draw_warehouses()
		"inversao": _draw_inversion()
		"irmao", "meninos": _draw_brother()
		"licao": _draw_lesson()
		"porta": _draw_gate()
		"torre": _draw_tower()
		"no": _draw_knot()

func _city(depth := .2) -> void:
	var back := _layer(depth)
	var tone := far()
	_shape(back, "farol", Vector2(58, HORIZON + 2), .36, tone)
	_flames(back, 55, HORIZON - 119, 6, 11, 2, _tones[1])
	_box(back, -80, HORIZON - 5, 900, 6, tone)
	_temple(back, 532, HORIZON, 176, 60, 7, tone)
	_shape(back, "obelisco", Vector2(420, HORIZON), .2, tone)
	_shape(back, "obelisco", Vector2(650, HORIZON), .24, tone)
	for block: Array in [[96, 34, 20], [134, 22, 30], [160, 40, 16], [208, 26, 24], [444, 26, 18]]: _box(back, block[0], HORIZON - block[2], block[1], block[2], tone)
	var nearer := _layer(depth + .12)
	_palm(nearer, 238, HORIZON + 2, .2, mid(), 1)
	_palm(nearer, 466, HORIZON + 2, .26, mid(), 2)
	_palm(nearer, 604, HORIZON + 2, .3, mid(), 3)
	_boat(_layer(depth + .2), 176, HORIZON + 5, .13, mid(), 1)

func _pier(view: Transform2D, with_boom := true) -> void:
	var tone := ink()
	_box(view, QUAY - 4, DECK, 700, 9, tone)
	for index in range(9): _box(view, QUAY + 4 + index * 57, DECK - (11 if index else 2), 9, 160, tone)
	if with_boom:
		# O poste de atracação: a lança passa por cima da água, com uma rede e uma lanterna.
		_box(view, QUAY + 2, 146, 7, DECK - 146, tone)
		_box(view, 60, 147, 152, 5, tone)
		draw_line(view * Vector2(170, 150), view * Vector2(QUAY + 4, 186), tone, 2.5 * zoom)
		var lamp_at := view * Vector2(66 + sin(clock * 1.1) * 1.5, 162)
		draw_line(view * Vector2(66, 150), lamp_at, tone, 1)
		draw_rect(Rect2(lamp_at - Vector2(3, 0) * zoom, Vector2(6, 9) * zoom), tone)
		draw_rect(Rect2(lamp_at + Vector2(-1, 2) * zoom, Vector2(3, 5) * zoom), _tones[1])
	for jar: Array in [[470, .34], [486, .28], [560, .38]]: _shape(view, "jarra", Vector2(jar[0], DECK), jar[1], tone)
	_box(view, 512, DECK - 17, 26, 17, tone)
	_box(view, 519, DECK - 30, 20, 13, tone)

func _draw_pier() -> void:
	_gulls(_layer(.08), far())
	_city()
	if line == 5: _giant_master()
	_water(_layer(.4), HORIZON)
	var view := _layer(1)
	if line == 2: _crowd(view, smoothstep(.2, 1.5, beat) * (1.0 - smoothstep(4.0, 5.4, beat)), 0)
	if line == 4: _crowd(view, smoothstep(.1, 1.2, beat) * (1.0 - smoothstep(4.6, 6.4, beat)), 1)
	# A água na frente do casco e a corda, depois que Djedi amarra.
	if line > 0 or leaving > 0:
		var knot := Vector2(QUAY + 6, DECK - 6)
		var bow := Vector2(boat_at + 78, 262)
		draw_polyline(view * PackedVector2Array([bow, (bow + knot) * .5 + Vector2(0, 7), knot]), ink(), 1.5)
	var aboard := senu_at.x < QUAY - 14
	if aboard: _actor("senu", view)
	_boat(view, boat_at, 294 + sin(clock * 1.4) * 1.2, .36, ink())
	if line > 0 or senu_at.x > 150: draw_line(view * Vector2(boat_at + 34, 279), view * Vector2(QUAY, DECK + 2), ink(), 4 * zoom)
	_pier(view)
	_actor("djedi", view)
	if not aboard: _actor("senu", view)
	if line == 28: _tied_mark(view)
	_box(view, boat_at - 90, 291, 170, 2, sea().lerp(glint(), .25))
	# Um poste bem perto do pano passa mais rápido que o resto.
	var close := _layer(1.5)
	_box(close, 604, 120, 17, 300, ink())
	_box(close, 600, 114, 25, 9, ink())

## O nó que Senu ganhou: um ponto de luz na rede de Djedi.
func _tied_mark(view: Transform2D) -> void:
	var djedi = cast["djedi"]
	var at: Vector2 = view * (djedi.at + Vector2(djedi.hand.x * djedi.facing, djedi.hand.y + 46) * djedi.size)
	var size := (2.0 + sin(clock * 3.0) * .5) * zoom
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size), at + Vector2(size, 0), at + Vector2(0, size), at + Vector2(-size, 0)]), _tones[0])

## Gente do porto que já não está lá. Na fala do nome, o nome de cada um sobe e se desfaz.
func _crowd(view: Transform2D, amount: float, mode: int) -> void:
	if amount < .04: return
	var people := [["homem", 232, 1.0, "caixa_ombro"], ["mulher", 300, -1.0, "jarro_cabeca"], ["homem", 340, 1.0, ""], ["mulher", 442, -1.0, "cesto"], ["homem", 478, -1.0, "caixa_ombro"], ["homem", 548, 1.0, ""], ["mulher", 588, -1.0, "jarro_cabeca"]]
	for index in range(people.size()):
		var who: Array = people[index]
		var id := "povo%d" % index
		if not cast.has(id):
			var made = _add(id, who[0], Vector2(who[1], DECK), who[2], .4 + .02 * (index % 3))
			made.burden = who[3]
			made.settle()
		var puppet = cast[id]
		if mode == 0:
			puppet.at.x = float(who[1]) + sin(clock * .5 + index * 2.0) * 12.0
			puppet.facing = 1.0 if cos(clock * .5 + index * 2.0) > 0 else -1.0
			puppet.to_hand = Vector2(74, -190 + sin(clock * 5 + index) * 18) if index % 3 == 2 else Vector2(44, -140)
		else:
			puppet.to_nod = .22 * smoothstep(2.0, 4.0, beat)
			puppet.to_hand = Vector2(34, -118)
		var tone := _ghost(puppet.at - Vector2(0, 70), amount * .85, mid().lerp(ink(), .35))
		puppet.draw(self, view, tone)
		if mode == 1:
			var gone := clampf((beat - 1.0 - index * .28) / 3.0, 0, 1)
			if beat > .5 + index * .15 and gone < 1: _name(view, puppet.at + Vector2(0, -140 * puppet.size / .42 - 6 - gone * 34), index, gone)

## Um nome: três sinais de luz numa fita, que perdem pedaços enquanto sobem.
func _name(view: Transform2D, at: Vector2, salt: int, gone: float, big := 1.0) -> void:
	var tone := _tones[0]
	for glyph in range(3):
		for row in range(4):
			for column in range(4):
				var code := hash(salt * 31 + glyph * 7 + row * 13 + column * 3)
				if code % 5 < 2: continue
				var chance := float(code / 7 % 100) / 100.0
				if chance < gone * 1.05: continue
				var drift := Vector2((chance - .5) * 30 * gone, -chance * 22 * gone)
				var where := view * (at + (Vector2(column * 1.6 - 3 + (glyph - 1) * 9, row * 1.6) + drift) * big)
				draw_rect(Rect2(where, Vector2(1.6, 1.6) * big * zoom), tone)

## Iri como Senu o descreve: enorme, contra o sol, com o embrulho no braço.
func _giant_master() -> void:
	var amount := smoothstep(.7, 2.4, beat)
	if amount < .03: return
	if not cast.has("vulto"):
		var made = _add("vulto", "iri", Vector2(296, 432), 1, 1.46)
		made.burden = "embrulho"
		made.to_hand = Vector2(58, -136)
		made.to_lean = .05
		made.settle()
	var vulto = cast["vulto"]
	vulto.at.x = 288 + 4 * minf(beat, 7)
	vulto.draw(self, _layer(.3), _ghost(Vector2(330, 130), amount * .8, mid().lerp(ink(), .42)))

func _draw_cup() -> void:
	_city()
	_water(_layer(.4), HORIZON)
	var view := _layer(1)
	_pier(view)
	_actor("iri", view)
	_actor("djedi", view)

func _draw_fire() -> void:
	_flames(_layer(.25), 130, 266, 380, 150, 24, _tones[2].lerp(_tones[1], .5), 3)
	_temple(_layer(.4), 320, 274, 366, 132, 8, mid())
	_flames(_layer(.45), 148, 273, 340, 76, 20, _tones[1], 5)
	_flames(_layer(.5), 170, 274, 300, 40, 18, _tones[0], 8)
	var view := _layer(1)
	_box(view, -200, 276, 1100, 200, ink())
	_shape(_layer(1.25), "obelisco", Vector2(604, 284), .62, ink())
	_temple(_layer(1.25), 24, 284, 140, 206, 3, ink())
	for index in range(4):
		_actor("soldado%d" % index, view)
		_torch("soldado%d" % index, view)
	_actor("iri", view)
	_actor("senu", view)
	# A viga que cai entre os dois.
	var fall := clampf((time - 2.6) / .55, 0, 1)
	if fall > 0:
		var beam := view * Transform2D(lerpf(-.5, .13, fall * fall), Vector2(332, lerpf(60, 268, fall * fall)))
		draw_colored_polygon(beam * PackedVector2Array([Vector2(-46, -6), Vector2(44, -7), Vector2(47, 6), Vector2(-44, 7)]), ink())
		if fall >= 1: _flames(view, 296, 266, 74, 34 * smoothstep(3.1, 3.7, time), 7, _tones[1], 11)
	_sparks(_layer(.9), 90, Rect2(90, 10, 470, 260), _tones[1])

func _draw_night() -> void:
	var sky := _layer(.05)
	for index in range(60):
		var where := sky * Vector2(fposmod(index * 97.3, 660.0) - 10, fposmod(index * 41.7, 170.0))
		if fposmod(sin(index * 3.1 + clock * .7) * 7.0, 1.0) > .18: draw_rect(Rect2(where.round(), Vector2.ONE), _tones[2].lerp(_tones[0], fposmod(index * .37, 1.0)))
	draw_circle(sky * Vector2(452, 104), 25, _tones[0])
	var back := _layer(.2)
	_box(back, -60, 206, 800, 8, far())
	_shape(back, "farol", Vector2(560 - time * 5, 210), .3, far())
	_flames(back, 556 - time * 5, 103, 8, 15, 2, Color("ffca70"))
	for block: Array in [[430, 40, 12], [474, 30, 20], [600, 44, 16]]: _box(back, block[0] - time * 5, 208 - block[2], block[1], block[2], far())
	# O santuário ainda queima atrás dele.
	_flames(back, 26 - time * 6, 208, 70, 34, 9, Color("8a3a26"), 4)
	_flames(back, 38 - time * 6, 208, 44, 20, 6, Color("d9713a"), 9)
	_water(_layer(.4), 212)
	var view := _layer(1)
	_actor("senu", view)
	_boat(view, 290, 280 + sin(clock * 1.3) * 1.5, .5, ink(), 1, -52)
	for index in range(12):
		var x := fposmod(index * 71.0 - time * 22, 760) - 60
		_box(view, x, 280 + (index % 4) * 5, 34 + index % 3 * 14, 1.6, sea().lerp(glint(), .35))
	for reed in range(16):
		var x := reed * 14.0 - 30 + (30 if reed > 9 else 0) + (420 if reed > 9 else 0) - time * 30
		draw_line(_layer(1.3) * Vector2(x, 330), _layer(1.3) * Vector2(x + 10 + sin(clock + reed) * 3, 226 + reed * 13 % 40), ink(), 2)

func _draw_order() -> void:
	var back := _layer(.25)
	_temple(back, 330, 268, 430, 190, 9, far())
	_shape(_layer(.4), "thoth", Vector2(330, 268), .56, mid())
	var view := _layer(1)
	_box(view, -200, 275, 1100, 200, ink())
	_shelf(_layer(.8), 70, 276, 118, 150, 0)
	_shelf(_layer(.8), 470, 276, 118, 150, 0)
	# Lamparinas penduradas.
	for lamp_x: float in [214.0, 446.0]:
		var swing := sin(clock * .9 + lamp_x) * 2.0
		draw_line(view * Vector2(lamp_x, -40), view * Vector2(lamp_x + swing, 92), ink(), 1)
		_box(view, lamp_x - 7 + swing, 92, 14, 4, ink())
		_flames(view, lamp_x - 3 + swing, 92, 6, 11, 2, _tones[0], lamp_x)
	_actor("iri", view)
	_actor("senu", view)
	# A mesa de escrita, com o rolo aberto.
	_box(view, 296, 222, 54, 5, ink())
	_box(view, 301, 224, 5, 54, ink())
	_box(view, 341, 224, 5, 54, ink())
	_box(view, 300, 217, 38, 5, ink())
	for edge: float in [60.0, 552.0]:
		_box(_layer(1.3), edge - 16, -60, 44, 400, ink())

## Estante de cópias: rolos em nichos. `burned` acende os nichos um a um.
func _shelf(view: Transform2D, x: float, y: float, w: float, h: float, burned: float) -> void:
	var wood := mid().lerp(ink(), .62)
	_box(view, x, y - h, w, h, wood)
	for row in range(5):
		for column in range(5):
			var hole := Vector2(x + 7 + column * (w - 10) / 5.0, y - h + 8 + row * (h - 14) / 5.0)
			var lit := burned * 1.4 > fposmod(sin(row * 9.1 + column * 5.3) * 97.0, 1.0)
			var tone := _tones[1] if lit else mid()
			_box(view, hole.x, hole.y, (w - 10) / 5.0 - 5, (h - 14) / 5.0 - 6, tone)
			if not lit or fposmod(row * 3.7 + column * 1.9, 1.0) < .5:
				for roll in range(3): draw_circle(view * (hole + Vector2(4 + roll * 6, 13)), 3.2 * zoom, wood)

func _draw_attack() -> void:
	_flames(_layer(.25), -20, 272, 700, 170, 34, _tones[2].lerp(_tones[1], .35), 2)
	_box(_layer(.4), -100, 20, 900, 26, mid())
	for column in range(7): _box(_layer(.4), column * 108 - 18, 40, 24, 240, mid())
	var burned := smoothstep(.2, 4.0, time)
	for shelf in range(3):
		var x := 116.0 + shelf * 168
		_shelf(_layer(.7), x, 277, 112, 146, burned)
		_flames(_layer(.7), x + 2, 134, 108, 50 * burned, 9, _tones[1], shelf * 3.0)
	var view := _layer(1)
	_box(view, -200, 276, 1100, 200, ink())
	_flames(view, 130, 277, 330, 26 * burned, 22, _tones[1], 6)
	for index in range(5):
		_actor("soldado%d" % index, view)
		_torch("soldado%d" % index, view)
	_actor("iri", view)
	_actor("senu", view)
	var fall := clampf((time - 2.9) / .5, 0, 1)
	if fall > 0:
		var beam := view * Transform2D(lerpf(.7, -.16, fall * fall), Vector2(434, lerpf(40, 266, fall * fall)))
		draw_colored_polygon(beam * PackedVector2Array([Vector2(-50, -7), Vector2(48, -7), Vector2(50, 7), Vector2(-48, 7)]), ink())
		if fall >= 1: _flames(view, 394, 264, 82, 60 * smoothstep(3.3, 4.2, time), 8, _tones[1], 21)
	_sparks(_layer(.9), 110, Rect2(20, 0, 600, 270), _tones[0], 34)

func _draw_warehouses() -> void:
	var back := _layer(.3)
	_temple(back, 332, 246, 120, 84, 4, far())
	_shape(back, "obelisco", Vector2(286, 246), .3, far())
	_box(back, 180, 244, 320, 40, far())
	var middle := _layer(.6)
	for house: Array in [[150, 104, 112], [392, 98, 126]]:
		_box(middle, house[0], 262 - house[2], house[1], house[2] + 20, mid())
		_box(middle, house[0] - 4, 262 - house[2] - 5, house[1] + 8, 6, mid())
		_box(middle, house[0] + 18, 262 - house[2] + 22, 9, 13, _tones[1])
		_box(middle, house[0] + house[1] - 34, 262 - house[2] + 22, 9, 13, mid().lerp(ink(), .5))
	var view := _layer(1)
	_box(view, -200, 275, 1100, 200, ink())
	_actor("iri", view)
	_actor("senu", view)
	var close := _layer(1.12)
	for house: Array in [[-120, 226, 214], [536, 260, 226]]:
		_box(close, house[0], 280 - house[2], house[1], house[2] + 60, ink())
		_box(close, house[0] - 6, 280 - house[2] - 7, house[1] + 12, 8, ink())
	# Uma viga com roldana e um saco pendurado, e um toldo do outro lado.
	_box(close, 100, 104, 44, 5, ink())
	draw_line(close * Vector2(136, 108), close * Vector2(136 + sin(clock) * 2, 150), ink(), 1)
	draw_circle(close * Vector2(136 + sin(clock) * 2, 160), 11, ink())
	draw_colored_polygon(close * PackedVector2Array([Vector2(540, 170), Vector2(488, 192), Vector2(488, 198), Vector2(540, 184)]), ink())
	_box(close, 489, 194, 3, 90, ink())
	if scene == "ronda":
		for id: String in ["perdida", "perdido"]: _actor(id, view)
		# Alguém sentado no chão, sem saber para onde ir.
		var seat := view * Transform2D(0, Vector2(404, 276))
		draw_circle(seat * Vector2(0, -36), 7 * zoom, ink())
		draw_colored_polygon(seat * PackedVector2Array([Vector2(-10, 0), Vector2(-11, -22), Vector2(-5, -31), Vector2(4, -30), Vector2(12, -19), Vector2(21, -20), Vector2(25, 0)]), ink())
		for index in range(3): _actor("soldado%d" % index, view)
	for jar: Array in [[156, .36], [172, .28], [452, .34]]: _shape(view, "jarra", Vector2(jar[0], 277), jar[1], ink())

## O mundo de cabeça para baixo: na água, cada reflexo anda para o lado contrário.
func _draw_inversion() -> void:
	var line_y := 184.0
	var view := _layer(1)
	var back := _layer(.3)
	var turned := smoothstep(.3, 1.8, time)
	_temple(back, 170, line_y, 150, 62, 6, far())
	_shape(back, "obelisco", Vector2(470, line_y), .3, far())
	_palm(back, 540, line_y, .34, far())
	for id: String in ["mulher", "homem", "senu"]:
		var puppet = cast[id]
		var side := -1.0 if id == "homem" else 1.0
		puppet.facing = side
		_actor(id, view)
	_box(view, -200, line_y, 1100, 300, sea())
	var below := Transform2D(0, Vector2(1, -1), 0, Vector2(0, line_y * 2 + 5))
	_temple(back * below, 470, line_y, 150, 62, 6, sea().lerp(glint(), .24))
	_shape(back * below, "obelisco", Vector2(170, line_y), .3, sea().lerp(glint(), .24))
	var light_tone := sea().lerp(glint(), .5 + .3 * turned)
	for id: String in ["mulher", "homem", "senu"]:
		var puppet = cast[id]
		var kept: Vector2 = puppet.at
		puppet.facing *= lerpf(1.0, -1.0, turned) if absf(turned - .5) > .02 else .05
		if id != "senu": puppet.at.x = 624 - kept.x
		puppet.draw(self, view * below, light_tone)
		puppet.at = kept
	for row in range(8):
		var wave := sin(clock * 1.2 + row * 1.7)
		_box(view, 60 + row * 61 + wave * 18, line_y + 8 + row * 9, 120 + wave * 30, 1.4, sea())
	_box(view, -200, line_y - 1, 1100, 3, ink())

func _draw_brother() -> void:
	_gulls(_layer(.08), far())
	_city()
	_water(_layer(.4), HORIZON)
	var view := _layer(1)
	_pier(view, scene == "irmao")
	_actor("irmao", view)
	_actor("djedi", view)
	if scene == "meninos":
		# A corda entre as mãos dos dois, com o nó no meio.
		var a: Vector2 = cast["irmao"].at + Vector2(cast["irmao"].hand.x, cast["irmao"].hand.y) * cast["irmao"].size
		var b: Vector2 = cast["djedi"].at + Vector2(-cast["djedi"].hand.x, cast["djedi"].hand.y) * cast["djedi"].size
		var knot := (a + b) * .5 + Vector2(0, 9 + sin(clock * 2) * 2)
		draw_polyline(view * PackedVector2Array([a, a.lerp(knot, .5) + Vector2(0, 5), knot, b.lerp(knot, .5) + Vector2(0, 5), b]), ink(), 2)
		draw_circle(view * knot, 3.4 * zoom, ink())
		for tail in range(5):
			var from := a.lerp(b, .1 + tail * .2) + Vector2(0, 9)
			draw_line(view * from, view * Vector2(lerpf(296, 354, tail / 4.0), DECK), ink(), 1)
			draw_line(view * Vector2(300 + tail * 2, 236 + tail * 8), view * Vector2(348 - tail * 1, 236 + tail * 8), ink(), 1)

## O nome dentro do cartucho. Quando ele se apaga, a pessoa embaixo não sabe para que lado ir.
func _draw_lesson() -> void:
	_temple(_layer(.25), 320, 276, 600, 214, 9, far())
	var view := _layer(1)
	var lost := smoothstep(2.9, 4.8, time)
	var ring := PackedVector2Array()
	for index in range(41):
		var turn := TAU * index / 40.0
		ring.append(Vector2(416 + cos(turn) * 66, 112 + signf(sin(turn)) * pow(absf(sin(turn)), .7) * 30))
	draw_colored_polygon(view * ring, ink())
	var inner := PackedVector2Array()
	for point in ring: inner.append(Vector2(416, 112) + (point - Vector2(416, 112)) * Vector2(.93, .86))
	draw_polyline(view * inner, _ghost(Vector2(416, 160), lost * .8, ink()), 2)
	_box(view, 482, 84, 6, 56, ink())
	_cartouche_signs(view, Vector2(416, 112), lost)
	_box(view, -200, 277, 1100, 200, ink())
	_box(view, 356, 254, 122, 30, ink())
	_box(view, 344, 265, 146, 20, ink())
	_actor("pessoa", view)
	_actor("senu", view)
	_actor("iri", view)
	for edge: float in [20.0, 606.0]: _box(_layer(1.3), edge - 22, -60, 44, 400, ink())

## Sol, junco, água e pássaro: os sinais se apagam um por um, com pontos que sobem.
func _cartouche_signs(view: Transform2D, centre: Vector2, lost: float) -> void:
	for sign_index in range(4):
		var gone := clampf(lost * 2.2 - sign_index * .4, 0, 1)
		var place := view * Transform2D(0, centre + Vector2(sign_index * 25 - 38, 0))
		var tone := _tones[0].lerp(ink(), gone)
		if gone >= 1: continue
		match sign_index:
			0:
				draw_circle(place * Vector2.ZERO, 9 * zoom, tone)
				draw_circle(place * Vector2.ZERO, 3 * zoom, ink())
			1:
				draw_colored_polygon(place * PackedVector2Array([Vector2(-1.5, 14), Vector2(-1.5, 0), Vector2(-6, -5), Vector2(-4, -15), Vector2(2, -12), Vector2(5, -5), Vector2(1.5, 0), Vector2(1.5, 14)]), tone)
			2:
				for row in range(3):
					var wave := PackedVector2Array()
					for index in range(7): wave.append(place * Vector2(-9 + index * 3, -8 + row * 8 + (3 if index % 2 else 0)))
					draw_polyline(wave, tone, 2 * zoom)
			3:
				draw_colored_polygon(place * PackedVector2Array([Vector2(-9, 6), Vector2(-3, -3), Vector2(1, -5), Vector2(2, -11), Vector2(6, -13), Vector2(11, -10), Vector2(7, -9), Vector2(7, -2), Vector2(4, 4), Vector2(-2, 6)]), tone)
				_box(place, 0, 5, 1.6, 8, tone)
				_box(place, 3, 5, 1.6, 8, tone)
		if gone > 0:
			for spark in range(9):
				var chance := fposmod(sin(spark * 17.3 + sign_index * 5) * 91.7, 1.0)
				draw_rect(Rect2(place * Vector2((chance - .5) * 20, -gone * (12 + 34 * chance)), Vector2(1.5, 1.5)), _tones[0].lerp(_tones[1], chance))

func _draw_gate() -> void:
	var back := _layer(.35)
	_shape(back, "obelisco", Vector2(100, 283), .53, far())
	_shape(back, "obelisco", Vector2(540, 283), .53, far())
	_palm(back, 590, 283, .53, far(), 4)
	_palm(back, 44, 283, .5, far(), 6)
	var view := _layer(1)
	_box(view, 262, 116, 116, 168, _tones[1])
	_box(view, 286, 116, 68, 168, _tones[0].lerp(_tones[1], .4))
	_shape(view, "portal", Vector2(320, 283), .333, ink())
	_box(view, -200, 281, 1100, 200, ink())
	_actor("guarda", view)
	# O rosto que ninguém lembra: um vazio de luz que pisca com a pergunta.
	var asking := .55 + .45 * sin(clock * 1.6)
	var face: Vector2 = view * (cast["guarda"].at + Vector2(0, -286) * .43)
	for eye: float in [-3.4, 3.4]: draw_rect(Rect2(face + Vector2(eye * zoom - 1, 0), Vector2(2, 1) * zoom), ink().lerp(_tones[0], asking))
	_actor("senu", view)
	for index in range(5):
		var gone := fposmod(time * .16 + index * .2, 1.0)
		_name(view, Vector2(150 + index * 22 + gone * 90, 214 - gone * 74 - index * 6), index + 3, gone)

func _draw_tower() -> void:
	var sky := _layer(.05)
	for index in range(90):
		var where := sky * Vector2(fposmod(index * 97.3, 680.0) - 20, fposmod(index * 41.7, 230.0) - 10)
		if fposmod(sin(index * 3.1 + clock * .5) * 7.0, 1.0) > .14: draw_rect(Rect2(where.round(), Vector2.ONE), _tones[2].lerp(_tones[0], fposmod(index * .37, 1.0)))
	var back := _layer(.25)
	_box(back, -80, 262, 900, 60, far())
	for block: Array in [[20, 60, 24], [92, 40, 38], [150, 70, 18], [440, 50, 30], [500, 80, 20], [590, 60, 40]]: _box(back, block[0], 264 - block[2], block[1], block[2], far())
	_shape(back, "farol", Vector2(560, 264), .3, far())
	_flames(back, 556, 157, 8, 13, 2, Color("ffca70"))
	var view := _layer(1)
	draw_colored_polygon(view * PackedVector2Array([Vector2(288, 400), Vector2(302, 112), Vector2(358, 112), Vector2(372, 400)]), ink())
	_box(view, 292, 100, 76, 14, ink())
	for tooth in range(5): _box(view, 292 + tooth * 16.5, 94, 9, 8, ink())
	# As janelas acendem de baixo para cima: a memória assentando.
	for window in range(5):
		var lit := smoothstep(.5 + window * .55, 1.1 + window * .55, time)
		_box(view, 326, 254 - window * 29, 8, 13, ink().lerp(_tones[0], lit))
	_actor("senu", view)
	for index in range(7):
		var settle := clampf((time - .8 - index * .3) / 3.4, 0, 1)
		var from := Vector2(170 + index * 52, 10 + (index * 37) % 40)
		_name(view, from.lerp(Vector2(330, 84), settle), index + 9, .5 * (1.0 - settle), 1.0 - settle * .6)
	_gulls(_layer(.2), mid())

## De perto: as mãos de Djedi e a rede. O nó aperta enquanto ele fala.
func _draw_knot() -> void:
	var view := _layer(1)
	var tight := smoothstep(.5, 3.0, time)
	var pull := sin(clock * 1.8) * 4.0 * (1.0 - tight)
	var centre := Vector2(320, 164)
	for strand in range(-7, 8):
		var x := strand * 58.0
		for side: float in [-1.0, 1.0]:
			var path := PackedVector2Array()
			for index in range(15):
				var down := index / 14.0
				var where := Vector2(320 + x + side * 58 * (absf(fposmod(down * 3.0, 2.0) - 1.0) - .5) * 1.4, -20 + down * 330)
				var draw_in := exp(-where.distance_squared_to(centre) / 5200.0) * .5 * tight
				path.append(view * (where.lerp(centre, draw_in) + Vector2(0, sin(clock * 1.2 + strand + down * 4) * 1.5)))
			draw_polyline(path, ink(), 2.6)
	# O nó: três voltas de corda que se fecham.
	for turn in range(3):
		var loop := PackedVector2Array()
		var wide := lerpf(46.0 - turn * 8, 13.0 - turn * 2, tight)
		var tall := lerpf(34.0 - turn * 5, 9.0, tight)
		for index in range(25):
			var angle := TAU * index / 24.0
			loop.append(view * (centre + Vector2(cos(angle + turn * .9) * wide + sin(angle * 2) * wide * .25, sin(angle) * tall)))
		draw_polyline(loop, ink(), 6.5)
	draw_polyline(view * PackedVector2Array([centre + Vector2(-150, 34 + pull), centre + Vector2(-70, 20 + pull), centre, centre + Vector2(70, 12 - pull), centre + Vector2(150, 30 - pull)]), ink(), 6)
	var apart := lerpf(64, 92, tight)
	for side: float in [-1.0, 1.0]:
		var place := view * Transform2D(0, Vector2(-side * 1.05, 1.05), 0, Vector2(320 + side * (apart + 84 + pull * side), 184 - pull * side)) * Transform2D(-.12, Vector2.ZERO)
		for outline: PackedVector2Array in Shapes.piece("mao_grande"): draw_colored_polygon(place * outline, ink())
		draw_colored_polygon(place * PackedVector2Array([Vector2(-104, -44), Vector2(-420, -110), Vector2(-420, 190), Vector2(-104, 46)]), ink())
	if tight > .9:
		var glow := (time - 3.0) * 1.2
		var size := 4.0 * clampf(glow, 0, 1)
		var at := view * centre
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size - 1), at + Vector2(size + 1, 0), at + Vector2(0, size + 1), at + Vector2(-size - 1, 0)]), _tones[0])
