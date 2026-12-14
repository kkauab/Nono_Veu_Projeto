extends Control
## Virada de folha do caderno de pausa (13/12/2026).
## Usa uma foto da tela tirada antes da troca de aba: a folha antiga dobra
## sobre a lombada e o verso, em papel liso, pousa revelando a página nova.
## Só desenha; não recebe cliques, então o caderno novo já responde.

const DURATION := .46
const BOOK_RECT := Rect2(65, 25, 850, 480)
const BOOK_IMAGE := preload("res://assets/ui/quest_journal_v1.png")
const SPINE := 491.0
const PAPER_TOP := 44.0
const PAPER_BOTTOM := 482.0
const LEFT_EDGE := 103.0
const RIGHT_EDGE := 878.0

var forward := true
var _snapshot: Texture2D
var _pixels := Vector2.ONE
var _ui_scale := 1.0
var _time := 0.0

## Fotografa a tela atual. Sem imagem (modo sem janela), não há animação.
static func capture(viewport: Viewport) -> Dictionary:
	if viewport == null or DisplayServer.get_name() == "headless": return {}
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty(): return {}
	return {"texture": ImageTexture.create_from_image(image), "pixels": Vector2(image.get_size()) / viewport.get_visible_rect().size}

func configure(hud: Control, shot: Dictionary, turn_forward: bool) -> void:
	name = "NotebookPageTurn"
	forward = turn_forward
	_snapshot = shot["texture"]
	_pixels = shot["pixels"]
	_ui_scale = hud._factor
	position = hud._offset
	size = Vector2(960, 540) * _ui_scale
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rustle()

func _process(delta: float) -> void:
	_time += delta
	if _time >= DURATION:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _ui_scale)
	var t := clampf(_time / DURATION, 0, 1)
	var height := PAPER_BOTTOM - PAPER_TOP
	# Lado que fica parado até a folha pousar sobre ele.
	var still_from := 70.0 if forward else SPINE
	var still_to := SPINE if forward else 910.0
	var lifted_from := SPINE if forward else LEFT_EDGE
	var lifted_to := RIGHT_EDGE if forward else SPINE
	if t < .5:
		var p := _ease(t / .5)
		_old(Rect2(still_from, 28, still_to - still_from, 474))
		# Página antiga se dobrando sobre a lombada.
		var width := (lifted_to - lifted_from) * cos(p * PI * .5)
		var sheet := Rect2(SPINE if forward else SPINE - width, PAPER_TOP - 6 * p, width, height + 12 * p)
		var source := Rect2(lifted_from, PAPER_TOP, lifted_to - lifted_from, height)
		draw_texture_rect_region(_snapshot, sheet, Rect2(source.position * _ui_scale * _pixels + _origin(), source.size * _ui_scale * _pixels))
		draw_rect(sheet, Color(.12, .08, .04, .38 * p))
		_shadow(sheet.end.x if forward else sheet.position.x, 26 * sin(p * PI), .26 * (1 - p))
	else:
		var q := _ease((t - .5) / .5)
		var reach := (SPINE - LEFT_EDGE if forward else RIGHT_EDGE - SPINE) * sin(q * PI * .5)
		# O que ainda não foi coberto da página antiga do outro lado.
		if forward: _old(Rect2(still_from, 28, maxf(0, SPINE - reach - still_from), 474))
		else:
			var start := SPINE + reach
			_old(Rect2(start, 28, maxf(0, still_to - start), 474))
		var sheet := Rect2(SPINE - reach if forward else SPINE, PAPER_TOP - 6 * (1 - q), reach, height + 12 * (1 - q))
		var paper := Rect2(LEFT_EDGE if forward else SPINE, PAPER_TOP, (SPINE - LEFT_EDGE) if forward else (RIGHT_EDGE - SPINE), height)
		var fade := 1.0 - smoothstep(.62, 1.0, q)
		draw_texture_rect_region(BOOK_IMAGE, sheet, _book_region(paper), Color(1, 1, 1, fade))
		draw_rect(sheet, Color(.12, .08, .04, .3 * (1 - q) * fade))
		_shadow(sheet.position.x if forward else sheet.end.x, -22 * (1 - q) if forward else 22 * (1 - q), .22 * (1 - q))

func _old(rect: Rect2) -> void:
	if rect.size.x <= 0: return
	draw_texture_rect_region(_snapshot, rect, Rect2(rect.position * _ui_scale * _pixels + _origin(), rect.size * _ui_scale * _pixels))

## Posição do caderno dentro da foto da tela inteira.
func _origin() -> Vector2:
	return position * _pixels

func _book_region(rect: Rect2) -> Rect2:
	var ratio := Vector2(BOOK_IMAGE.get_size()) / BOOK_RECT.size
	return Rect2((rect.position - BOOK_RECT.position) * ratio, rect.size * ratio)

## Sombra macia que a folha projeta sobre a página de baixo.
func _shadow(x: float, width: float, strength: float) -> void:
	if absf(width) < 1 or strength <= 0: return
	var steps := 8
	for index in range(steps):
		var a := float(index) / steps
		var band := Rect2(x + width * a, PAPER_TOP, width / steps, PAPER_BOTTOM - PAPER_TOP).abs()
		draw_rect(band, Color(.08, .05, .02, strength * (1 - a)))

func _ease(value: float) -> float:
	return value * value * (3.0 - 2.0 * value)

## Farfalhar curto de papel, gerado na hora para não depender de arquivo.
func _rustle() -> void:
	var rate := 22050
	var count := int(rate * .26)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec()
	var low := 0.0
	for index in range(count):
		var x := float(index) / count
		var envelope := sin(minf(1.0, x * 3.2) * PI * .5) * pow(1.0 - x, 1.6)
		var noise := rng.randf_range(-1, 1)
		low = lerpf(low, noise, .35)
		var grain := (noise - low) * (.6 + .4 * sin(x * 70.0 + rng.randf() * .3))
		data.encode_s16(index * 2, int(clampf(grain * envelope * .55, -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	voice.volume_db = -15.0
	voice.pitch_scale = 1.0 if forward else .9
	add_child(voice)
	voice.play()
