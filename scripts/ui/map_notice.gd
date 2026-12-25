extends Control
## Aviso "Mapa atualizado" no canto direito da tela (22/12/2026, design: artefato do caderno,
## prancha "Aviso no jogo"). Observa o progresso do jogo em vez de ser chamado pelo mundo:
## sala visitada pela primeira vez, passagem escondida, atalho aberto ou lugares ouvidos com o
## mapa de rotas. O estado ao abrir a jornada não gera aviso. Só aparece no jogo, fora do caderno.

const CornerNotice = preload("res://scripts/ui/corner_notice.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const SECRET_ROOMS := ["secret", "echo_descent", "echo_gallery"]
const ROUTES := {"shortcut": "Atalho da Guarita ao santuário", "aqueduct": "O aqueduto liga o jardim ao mercado", "echo": "A grade do Eco leva ao santuário"}
## Só a frase, no canto inferior direito (23/12/2026, pedido de Kauã): um mapinha de papel se
## desdobra em três folhas, uma rota se desenha a tinta e termina num X, e a frase aparece letra a
## letra. Um aviso por vez; os outros esperam na fila.
const SHADE := Color("09181e")
const PAPER := Color("e4d4ae")
const LINE := Color("30291e")
const ROUTE := Color("9a3a26")
const RIGHT := 1856.0
const BOTTOM := 1008.0
const PANEL := 22.0
const ICON_H := 48.0
const UNFOLD := .45
const DRAW_START := .4
const DRAW := .5
const TYPE_START := .3
const TYPE := .6
const HOLD := 3.6
const FADE := .5
const LIFE := HOLD + FADE

var hud: Control
var notices: Array[Dictionary] = []
var _known := {}
var _data: Dictionary = {}
var _drawn := false

func setup(owner_hud: Control) -> void:
	hud = owner_hud
	name = "MapNotice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## Também serve para testes e para outros sistemas que queiram anunciar algo no mapa. A tela
## mostra só o título; `line` fica guardada para quem quiser o detalhe. Títulos iguais na fila
## viram um aviso só.
func push(kind: String, title: String, line: String) -> void:
	for queued in notices:
		if queued["title"] == title and float(queued["time"]) <= UNFOLD: return
	notices.append({"kind": kind, "title": title, "line": line, "time": 0.0})

func _process(delta: float) -> void:
	if hud == null: return
	position = hud._offset
	size = Vector2(960, 540) * hud._factor
	_poll()
	if notices.is_empty():
		if _drawn: queue_redraw()
		return
	queue_redraw()
	if hud.overlay != "": return
	notices[0]["time"] = float(notices[0]["time"]) + delta
	if float(notices[0]["time"]) >= LIFE: notices.remove_at(0)

func _poll() -> void:
	var game: Variant = hud.game
	if game == null or not is_instance_valid(game) or game.get("store") == null: return
	var data: Dictionary = game.store.data
	var now := _snapshot(data)
	# Jornada nova ou carregada: o que já estava no mapa não é novidade.
	if not is_same(data, _data) or now.size() < _known.size():
		_data = data
		_known = now
		notices.clear()
		return
	if now.size() == _known.size(): return
	var heard := 0
	for key: String in now:
		if _known.has(key): continue
		var id := key.substr(2)
		match key.substr(0, 2):
			"v:":
				var room := _room(id)
				if id in SECRET_ROOMS: push("segredo", "Segredo no mapa", "%s · passagem escondida" % room.get("label", id))
				else: push("sala", "Mapa atualizado", "%s entrou no esboço" % room.get("label", id))
			"h:":
				if not now.has("v:" + id): heard += 1
			"f:":
				push("segredo", "Caminho novo no mapa", ROUTES.get(id, id))
	if heard > 0: push("ouvido", "Lugares ouvidos no mapa", "%d %s marcados com ?" % [heard, "lugar" if heard == 1 else "lugares"])
	_known = now

func _snapshot(data: Dictionary) -> Dictionary:
	var result := {}
	for id in data.get("visited", []): result["v:" + str(id)] = true
	if Shop.reveals_map(data):
		for room in Layout.ROOMS:
			if room["id"] not in Shop.MAP_HIDDEN: result["h:" + str(room["id"])] = true
	var flags: Dictionary = data.get("flags", {})
	for flag in ROUTES:
		if flags.get(flag, false): result["f:" + flag] = true
	return result

func _room(id: String) -> Dictionary:
	for room in Layout.ROOMS:
		if room["id"] == id: return room
	return {}

func _draw() -> void:
	_drawn = false
	if hud == null or hud.overlay != "" or notices.is_empty(): return
	_drawn = true
	var ui: float = hud._factor
	Ink.begin(self, ui)
	var notice: Dictionary = notices[0]
	var t := float(notice["time"])
	var appear := _ease(t / .25)
	var alpha := appear * clampf((LIFE - t) / FADE, 0, 1)
	var title := str(notice["title"])
	# Mesma letra e mesma sombra macia dos avisos do canto (corner_notice.gd).
	var to_window := Ink._to_window(self)
	var f := maxf(.01, .5 * ui * to_window.get_scale().x)
	var px := maxi(1, roundi(CornerNotice.TITLE * f))
	var text_w := CornerNotice.SANS_BOLD.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / f
	var lift := (1.0 - appear) * 16.0
	var text_at := Vector2(RIGHT - text_w, BOTTOM - Ink.BODY + lift)
	var icon_at := Vector2(text_at.x - 22 - PANEL * 3, BOTTOM - Ink.BODY * .5 - ICON_H * .5 + lift)
	_map_icon(icon_at, t, alpha)
	# A frase surge letra a letra, presa à esquerda, enquanto o mapa se abre.
	var shown := ceili(title.length() * clampf((t - TYPE_START) / TYPE, 0, 1))
	if shown > 0:
		var part := title.substr(0, shown)
		var base := to_window * (Vector2(text_at.x, BOTTOM - Ink.BODY * .5 + CornerNotice.TITLE * .34 + lift) * .5 * ui)
		draw_set_transform_matrix(to_window.affine_inverse())
		CornerNotice.ink(self, CornerNotice.SANS_BOLD, base.round(), part, px, CornerNotice.LIGHT, alpha, f)
		draw_set_transform(Vector2.ZERO)

## Mapa de três folhas em zigue-zague: começa dobrado (uma folha) e se abre; depois a rota.
func _map_icon(at: Vector2, t: float, alpha: float) -> void:
	var open := lerpf(1.0 / 3.0, 1.0, _ease(t / UNFOLD))
	var fold := 1.0 - open
	var x := at.x + PANEL * 3 * (1.0 - open)
	var w := PANEL * open
	for index in range(3):
		var slant := (8.0 if index % 2 == 0 else -8.0) * fold * 1.5
		var left := x + index * w
		var quad := PackedVector2Array([
			Vector2(left, at.y + maxf(0, slant)), Vector2(left + w, at.y + maxf(0, -slant)),
			Vector2(left + w, at.y + ICON_H - maxf(0, -slant)), Vector2(left, at.y + ICON_H - maxf(0, slant))])
		var shade := (.16 if index % 2 == 1 else 0.0) * (.35 + fold)
		draw_colored_polygon(PackedVector2Array([quad[0] + Vector2(3, 3), quad[1] + Vector2(3, 3), quad[2] + Vector2(3, 3), quad[3] + Vector2(3, 3)]), Color(SHADE, .35 * alpha))
		draw_colored_polygon(quad, Color(PAPER.darkened(shade), alpha))
		var outline := quad.duplicate()
		outline.append(quad[0])
		draw_polyline(outline, Color(LINE, alpha), 2.0)
	# Rota a tinta, tracejada, desenhada da esquerda para a direita, com um X no fim.
	var r := clampf((t - DRAW_START) / DRAW, 0, 1)
	if r <= 0: return
	var route := PackedVector2Array([at + Vector2(9, 37), at + Vector2(24, 20), at + Vector2(40, 33), at + Vector2(55, 13)])
	var total := 0.0
	for index in range(route.size() - 1): total += route[index].distance_to(route[index + 1])
	var budget := total * r
	var walked := 0.0
	for index in range(route.size() - 1):
		var a := route[index]
		var b := route[index + 1]
		var length := a.distance_to(b)
		var step := 0.0
		while step < length and walked + step < budget:
			var end := minf(step + 5.0, minf(length, budget - walked))
			draw_line(a.lerp(b, step / length), a.lerp(b, end / length), Color(ROUTE, alpha), 2.0)
			step += 8.0
		walked += length
	if r >= 1.0:
		var pop := clampf((t - DRAW_START - DRAW) / .2, 0, 1)
		var size := 5.0 * (1.0 + .5 * sin(pop * PI)) * pop
		var mark := route[route.size() - 1]
		draw_line(mark + Vector2(-size, -size), mark + Vector2(size, size), Color(ROUTE, alpha), 3.0)
		draw_line(mark + Vector2(-size, size), mark + Vector2(size, -size), Color(ROUTE, alpha), 3.0)

static func _ease(value: float) -> float:
	var v := clampf(value, 0, 1)
	return 1.0 - pow(1.0 - v, 3)
