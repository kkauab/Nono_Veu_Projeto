extends CanvasLayer
## Tela de carregamento: os nove véus do símbolo se acendem um a um, e o nono é a letra V.
##
## Montar o porto ocupa o jogo por alguns segundos, sem nenhum quadro no meio. Esta tela se
## redesenha sozinha enquanto o mundo nasce: a cada peça que entra na árvore ela pinta, no
## máximo a cada TICK_USEC. O mundo continua sendo montado de uma vez só, como antes.
##
## Uso: `open(tree)` mostra, `step(0..1)` avança (port_demo.gd), `finish()` sai de cena.
## Sem tela aberta, step e finish não fazem nada; é assim que rodam os testes.

const CELLS := preload("res://assets/ui/titulo_veu/nove_veus.png")
const NIGHT_PATH := "res://assets/ui/titulo_veu/veu_abre.webp"
const COLUMNS := 5
const VEILS := 9
const DARK := Color("0b0a18")
const UNLIT := .10
const TICK_USEC := 60000
const FADE := .55
## Liga a tela e a abertura do véu nos testes, que por padrão vão direto ao ponto.
const TEST_KEY := "nono_com_veu"
static var current: CanvasLayer

var progress := 0.0
var drawn_frames := 0
var _shown := 0.0
var _from := 0.0
var _last_draw := 0
var _leaving := -1.0
var _settle := 0
var _root: Control
var _cells: Array[TextureRect] = []

static func wanted(tree: SceneTree) -> bool:
	return "--qa" not in OS.get_cmdline_user_args() or tree.has_meta(TEST_KEY)

## `night` mantém o céu estrelado em que a tela inicial termina; `from` é onde a conta começa.
static func open(tree: SceneTree, night := false, from := 0.0) -> CanvasLayer:
	if is_instance_valid(current): return current
	current = new()
	current._from = from
	current._build(night)
	tree.root.add_child.call_deferred(current)
	return current

static func step(value: float) -> void:
	if is_instance_valid(current): current._advance(value)

static func finish() -> void:
	if is_instance_valid(current): current._settle = 3

## Refaz a cena atual por trás da tela, para a nova jornada.
static func rebuild(tree: SceneTree) -> void:
	if wanted(tree):
		var veil := open(tree, true, .28)
		await veil.ready
		await tree.process_frame
		await tree.process_frame
	tree.paused = false
	tree.reload_current_scene()

func _build(night: bool) -> void:
	name = "Carregando"
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var back := ColorRect.new()
	back.color = DARK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(back)
	if night:
		var sky := TextureRect.new()
		sky.texture = _region(load(NIGHT_PATH), 9, Vector2(640, 360), COLUMNS)
		sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.add_child(sky)
	var cell := CELLS.get_size() / Vector2(COLUMNS, 2)
	for index in range(VEILS + 1):
		var veil := TextureRect.new()
		veil.texture = _region(CELLS, index, cell, COLUMNS)
		veil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		veil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		veil.modulate = Color(1, 1, 1, UNLIT)
		veil.set_anchors_preset(Control.PRESET_CENTER)
		veil.offset_left = -80
		veil.offset_right = 80
		veil.offset_top = -80
		veil.offset_bottom = 80
		_root.add_child(veil)
		_cells.append(veil)
	_paint()

static func _region(sheet: Texture2D, index: int, cell: Vector2, columns: int) -> AtlasTexture:
	var region := AtlasTexture.new()
	region.atlas = sheet
	region.region = Rect2(Vector2(index % columns, index / columns) * cell, cell)
	return region

func _enter_tree() -> void:
	get_tree().node_added.connect(_world_grew)

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_world_grew)
	if current == self: current = null

func _advance(value: float) -> void:
	progress = maxf(progress, clampf((value - _from) / (1.0 - _from), 0, 1))
	_draw_now()

func _world_grew(_node: Node) -> void:
	if Time.get_ticks_usec() - _last_draw >= TICK_USEC: _draw_now()

## Desenha no meio da montagem, quando o jogo ainda não chegou ao próximo quadro.
func _draw_now() -> void:
	if not is_node_ready() or _leaving >= 0: return
	var now := Time.get_ticks_usec()
	_shown = lerpf(_shown, progress, 1.0 - exp(-minf(.2, (now - _last_draw) / 1000000.0) * 5.0))
	_paint()
	RenderingServer.force_draw(true, .001)
	drawn_frames += 1
	_last_draw = Time.get_ticks_usec()

## Só muda `modulate`: vale na hora, sem esperar o quadro seguinte.
func _paint() -> void:
	_cells[0].modulate.a = lerpf(.35, 1.0, _shown)
	for index in range(VEILS):
		_cells[index + 1].modulate.a = lerpf(UNLIT, 1.0, smoothstep(0, 1, clampf(_shown * VEILS - index, 0, 1)))

func _process(delta: float) -> void:
	# O quadro que vem depois da montagem é longo; contá-lo inteiro pularia a saída.
	delta = minf(delta, .05)
	if _settle > 0:
		_settle -= 1
		progress = 1.0
		_shown = 1.0
		if _settle == 0: _leaving = 0.0
	_last_draw = Time.get_ticks_usec()
	_shown = lerpf(_shown, progress, 1.0 - exp(-delta * 5.0))
	_paint()
	if _leaving >= 0:
		_leaving += delta / FADE
		_root.modulate.a = 1.0 - smoothstep(0, 1, _leaving)
		if _leaving >= 1: queue_free()
