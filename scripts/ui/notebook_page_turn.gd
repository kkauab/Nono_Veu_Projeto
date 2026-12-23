extends Control
## Virada de folha do caderno de pausa (22/12/2026, livro do caderno v2).
## Usa uma foto da tela tirada antes da troca de aba. A folha antiga se ergue da lombada,
## encurtando em perspectiva e ganhando curvatura e sombra; passa da vertical e o verso,
## em papel do próprio livro, pousa sobre o outro lado revelando a página nova.
## Só desenha; não recebe cliques, então o caderno novo já responde.

const DURATION := .58
const BOOK_IMAGE := preload("res://assets/ui/caderno_v2/livro_caderno.png")
## Medidas do livro_caderno.png (960 × 540, ocupa a tela lógica inteira).
const SPINE := 477.0
const PAPER_TOP := 25.0
const PAPER_BOTTOM := 456.0
const LEFT_EDGE := 122.0
const RIGHT_EDGE := 832.0
## Fita vermelha de cima com a sombra dela: presa à lombada, não vira junto com a folha.
const RIBBON := Rect2(486, 23, 10, 42)
const STRIPS := 56
## Escurecimento máximo da folha erguida; o verso, sem tinta, fica acinzentado se passar disso.
const SHADE_FRONT := .38
const SHADE_VERSO := .2
const LIFT := .075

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
	# Ângulo da folha: 0 deitada no lado de origem, PI deitada no lado de destino.
	var angle := _ease(t) * PI
	var side := 1.0 if forward else -1.0
	var origin_width := (RIGHT_EDGE - SPINE) if forward else (SPINE - LEFT_EDGE)
	var target_width := (SPINE - LEFT_EDGE) if forward else (RIGHT_EDGE - SPINE)
	if angle < PI * .5:
		# O lado de destino continua sendo a página antiga até a folha pousar sobre ele.
		_old(_target_paper())
		var shadow := .3 * sin(angle)
		var lifted := Rect2(SPINE if forward else LEFT_EDGE, PAPER_TOP, origin_width, PAPER_BOTTOM - PAPER_TOP)
		_sheet(lifted, side, angle, true)
		# Sombra que a folha erguida joga sobre a página nova, junto à lombada.
		_shadow(SPINE, side * origin_width * .35 * sin(angle), shadow)
	else:
		var a := PI - angle
		var reach := target_width * cos(a) * _curl(1.0, a)
		# O que ainda não foi coberto da página antiga do lado de destino.
		var old := _target_paper()
		if forward: old = Rect2(old.position, Vector2(maxf(0, SPINE - reach - old.position.x), old.size.y))
		else: old = Rect2(SPINE + reach, old.position.y, maxf(0, old.end.x - SPINE - reach), old.size.y)
		_old(old)
		_shadow(SPINE - side * reach, -side * 18 * sin(a), .22 * sin(a))
		var verso := Rect2(LEFT_EDGE if forward else SPINE, PAPER_TOP, target_width, PAPER_BOTTOM - PAPER_TOP)
		# Ao pousar, o verso some e deixa ver a página nova que já está desenhada embaixo.
		_sheet(verso, -side, a, false, clampf(a / .45, 0, 1))
	_old(RIBBON)

## Desenha a folha em tiras verticais. side: +1 se a folha está à direita da lombada.
## A borda livre se ergue (fica mais alta) e escurece conforme a folha se levanta.
func _sheet(paper: Rect2, side: float, angle: float, from_snapshot: bool, alpha := 1.0) -> void:
	var width := paper.size.x
	var shown := width * cos(angle)
	if shown < .5: return
	var height := paper.size.y
	for index in range(STRIPS):
		var s0 := float(index) / STRIPS
		var s1 := float(index + 1) / STRIPS
		# Curvatura: a borda livre fica um pouco para trás da projeção reta.
		# Bordas em pixels inteiros da janela: as tiras se encostam sem fresta nem sobreposição.
		var x0 := _snap(SPINE + side * shown * _curl(s0, angle))
		var x1 := _snap(SPINE + side * shown * _curl(s1, angle))
		if is_equal_approx(x0, x1): continue
		var grow := height * LIFT * sin(angle) * (s0 + s1) * .5
		var dest := Rect2(minf(x0, x1), paper.position.y - grow * .5, absf(x1 - x0), height + grow)
		# Faixa correspondente na folha deitada (do lado da lombada para fora).
		var u0 := s0 if side > 0 else 1.0 - s1
		var source := Rect2(paper.position.x + width * u0, paper.position.y, width / STRIPS, height)
		var light := 1.0 - (SHADE_FRONT if from_snapshot else SHADE_VERSO) * sin(angle) * (.35 + .65 * (s0 + s1) * .5)
		# Brilho na dobra perto da lombada quando a folha está quase de pé.
		light += .12 * sin(angle * 2) * maxf(0, 1.0 - (s0 + s1) * 2.5)
		var tint := Color(light, light * .98, light * .94, alpha)
		if source.position.x < RIBBON.end.x and source.end.x > RIBBON.position.x:
			# A fita não faz parte da folha: no lugar dela entra o papel logo abaixo.
			var covered := RIBBON.end.y - source.position.y
			var part := dest.size.y * covered / height
			_strip(Rect2(dest.position, Vector2(dest.size.x, part)), Rect2(source.position + Vector2(0, covered), Vector2(source.size.x, covered)), from_snapshot, tint)
			dest = Rect2(dest.position + Vector2(0, part), Vector2(dest.size.x, dest.size.y - part))
			source = Rect2(source.position + Vector2(0, covered), Vector2(source.size.x, height - covered))
		_strip(dest, source, from_snapshot, tint)
	# Fio escuro na borda livre.
	var edge := SPINE + side * shown * _curl(1.0, angle)
	var grow_edge := height * LIFT * sin(angle)
	draw_line(Vector2(edge, paper.position.y - grow_edge * .5), Vector2(edge, paper.end.y + grow_edge * .5), Color(.24, .17, .1, (.55 * sin(angle) + .15) * alpha), 1.0)

func _strip(dest: Rect2, source: Rect2, from_snapshot: bool, tint: Color) -> void:
	if from_snapshot:
		draw_texture_rect_region(_snapshot, dest, Rect2(source.position * _ui_scale * _pixels + _origin(), source.size * _ui_scale * _pixels), tint)
	else:
		draw_texture_rect_region(BOOK_IMAGE, dest, source, tint)

func _snap(x: float) -> float:
	var unit := _ui_scale * _pixels.x
	return roundf(x * unit) / unit

func _curl(s: float, angle: float) -> float:
	return s - .1 * sin(angle * 2) * s * s

func _target_paper() -> Rect2:
	if forward: return Rect2(LEFT_EDGE - 24, PAPER_TOP - 12, SPINE - LEFT_EDGE + 24, PAPER_BOTTOM - PAPER_TOP + 30)
	return Rect2(SPINE, PAPER_TOP - 12, RIGHT_EDGE - SPINE + 30, PAPER_BOTTOM - PAPER_TOP + 30)

func _old(rect: Rect2) -> void:
	if rect.size.x <= 0: return
	draw_texture_rect_region(_snapshot, rect, Rect2(rect.position * _ui_scale * _pixels + _origin(), rect.size * _ui_scale * _pixels))

## Posição do caderno dentro da foto da tela inteira.
func _origin() -> Vector2:
	return position * _pixels

## Sombra macia que a folha projeta sobre a página de baixo.
func _shadow(x: float, width: float, strength: float) -> void:
	if absf(width) < 1 or strength <= 0: return
	var steps := 24
	for index in range(steps):
		var a := float(index) / steps
		var band := Rect2(x + width * a, PAPER_TOP, width / steps, PAPER_BOTTOM - PAPER_TOP).abs()
		draw_rect(band, Color(.08, .05, .02, strength * (1 - a) * (1 - a)))

func _ease(value: float) -> float:
	# Sai devagar, acelera no meio e pousa macio.
	return value * value * value * (value * (value * 6.0 - 15.0) + 10.0)

## Farfalhar curto de papel, gerado na hora para não depender de arquivo.
func _rustle() -> void:
	var rate := 22050
	var count := int(rate * .3)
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
