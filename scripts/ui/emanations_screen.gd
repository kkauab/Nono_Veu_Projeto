extends Control
## Árvore das Emanações em tela própria (15/12/2026, aprovada por Kauã; no espírito da tela de
## evolução do Elden Ring). Fica fora do caderno: o mundo escurecido e desfocado atrás, um véu de
## tinta, o título como o do menu do totem e quatro painéis:
##   esquerda: o grafo dos três caminhos (medalhões v1 e ligações dos requisitos);
##   centro: o nó escolhido (ramo, descrição, custo, requisito, estado) e os Nous antes ▸ depois;
##   direita: os atributos de Senu antes ▸ depois (cálculo real em senu_sheet.gd).
## Aprender: segurar E (ou o botão com o mouse) por 1,5 s, só meditando numa torre. Fora dela,
## T abre a mesma tela só para olhar, com o aviso "Aprenda meditando numa torre".
## Desenho em 1280 × 720, escalado à janela.

const Catalog = preload("res://scripts/progression/skill_catalog.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")
const Typography = preload("res://scripts/ui/ui_typography.gd")
const HOLD_SECONDS := 1.5
const DESIGN := Vector2(1280, 720)
const LEARN_AT_TOWER := "Aprenda meditando numa torre"
const INK := Color("060e12")
const PANEL := Color("0a161a")
const HEADER := Color("283636")
const BAND := Color("263434")
const GOLD := Color("cfac70")
const BRONZE := Color("8a6c3e")
const IVORY := Color("f1e8d3")
const MUTED := Color("a3b6ad")
const GREEN := Color("96dcaa")
const WARN := Color("d9ad8a")
const ICON_TREE := "res://assets/ui/icones_v1/torre/torre_arvore.png"
const MEDAL_PATH := "res://assets/ui/icones_v1/arvore/medalha_%s_%s.png"
const GRAPH := Rect2(30, 100, 570, 540)
const DETAIL := Rect2(620, 100, 320, 300)
const NOUS := Rect2(620, 420, 320, 220)
const STATS := Rect2(960, 100, 290, 540)
const HOLD_RECT := Rect2(620, 652, 320, 34)
const BLUR_SHADER := """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 veil : source_color = vec4(.024, .055, .071, 1.);
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 2.0;
	vec3 sum = vec3(0.);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) sum += texture(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px).rgb;
	}
	vec3 world = sum / 25. * .65;
	COLOR = vec4(mix(world, veil.rgb, .45), 1.);
}
"""
static var _textures := {}

var hud: Control
var game: Node
var selected_id := "vontade"
var nodes: Dictionary = {}
var hold_button: Button
var hold_progress := 0.0
var holding := false
var notice := ""
var _hold_id := ""
var _key_hold := false
var _clock := 0.0
var _font: Font
var _title_font: Font
var _placed_for := Vector2.ZERO

func configure(owner_hud: Control, world: Node) -> void:
	hud = owner_hud
	game = world
	name = "EmanationsScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = Typography.body()
	_title_font = Typography.title()
	var backdrop := ColorRect.new()
	backdrop.name = "MundoVelado"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = BLUR_SHADER
	material.shader = shader
	backdrop.material = material
	backdrop.show_behind_parent = true
	add_child(backdrop)
	var remembered := str(hud.get("_selected_skill")) if hud != null else ""
	selected_id = remembered if Catalog.NODES.has(remembered) else Catalog.ORDER[0]
	for id in Catalog.ORDER:
		var skill_id: String = id
		var node := Button.new()
		node.name = "Skill_" + id
		node.flat = true
		node.focus_mode = Control.FOCUS_ALL
		node.tooltip_text = "%s · %d Nous" % [Catalog.NODES[id]["name"], Catalog.NODES[id]["cost"]]
		for style in ["normal", "hover", "pressed", "focus", "disabled"]:
			node.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		node.pressed.connect(func(): select_skill(skill_id))
		node.focus_entered.connect(func(): select_skill(skill_id))
		node.mouse_entered.connect(func(): select_skill(skill_id))
		add_child(node)
		nodes[id] = node
	hold_button = Button.new()
	hold_button.name = "HoldToLearn"
	hold_button.flat = true
	hold_button.focus_mode = Control.FOCUS_NONE
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		hold_button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	hold_button.button_down.connect(begin_hold)
	hold_button.button_up.connect(cancel_hold)
	hold_button.mouse_exited.connect(cancel_hold)
	add_child(hold_button)
	_place()
	_wire_navigation()
	_refresh_button()
	_focus_selected.call_deferred()

# ---------------------------------------------------------------- regras

## Aprender só meditando numa torre (jogos de teste sem o método aprendem como antes).
func can_learn_here() -> bool:
	return game == null or not game.has_method("can_learn_skills") or bool(game.can_learn_skills())

func select_skill(id: String) -> void:
	if not Catalog.NODES.has(id) or id == selected_id: return
	cancel_hold()
	selected_id = id
	if hud != null: hud.set("_selected_skill", id)
	notice = ""
	_refresh_button()
	queue_redraw()

func state(id: String) -> String:
	var data: Dictionary = game.store.data
	if id in data["skills"]: return "aprendida"
	return "disponivel" if Catalog.blocker(data, id).is_empty() else "bloqueada"

func blocker() -> String:
	var reason := Catalog.blocker(game.store.data, selected_id)
	if reason.is_empty() and not can_learn_here(): return LEARN_AT_TOWER
	return reason

func _refresh_button() -> void:
	if not is_instance_valid(hold_button): return
	var reason := blocker()
	# Fora da torre não há botão de aprender: o aviso ocupa o lugar dele.
	hold_button.visible = can_learn_here()
	hold_button.disabled = not reason.is_empty()
	if selected_id in game.store.data["skills"]: hold_button.text = "Aprendida"
	elif not Catalog.requires_met(game.store.data["skills"], selected_id): hold_button.text = "Pré-requisitos pendentes"
	elif not reason.is_empty(): hold_button.text = "Nous insuficiente" if reason != LEARN_AT_TOWER else LEARN_AT_TOWER
	else: hold_button.text = "Segure E para aprender · 1,5 s"
	hold_button.tooltip_text = reason

func begin_hold() -> void:
	cancel_hold()
	if not is_inside_tree() or not is_visible_in_tree(): return
	if not blocker().is_empty():
		_refresh_button()
		return
	holding = true
	_hold_id = selected_id

func cancel_hold() -> void:
	holding = false
	hold_progress = 0.0
	_hold_id = ""
	_key_hold = false
	if is_instance_valid(hold_button) and game != null: _refresh_button()
	queue_redraw()

func advance_hold(delta: float) -> void:
	if not holding: return
	if not is_inside_tree() or not is_visible_in_tree() or _hold_id != selected_id or not blocker().is_empty():
		cancel_hold()
		return
	hold_progress = minf(1.0, hold_progress + maxf(0.0, delta) / HOLD_SECONDS)
	hold_button.text = "Aprendendo · %d%%" % roundi(hold_progress * 100)
	queue_redraw()
	if hold_progress >= 1.0:
		var completed := _hold_id
		# Limpa antes de comprar: quadros e teclas repetidas não compram duas vezes.
		cancel_hold()
		if Catalog.blocker(game.store.data, completed).is_empty() and can_learn_here() and game.buy_skill(completed):
			notice = "%s aprendida" % Catalog.NODES[completed]["name"]
		_refresh_button()

func back() -> void:
	cancel_hold()
	hud.call("_back")

# ---------------------------------------------------------------- entrada

func _process(delta: float) -> void:
	_clock += delta
	if _placed_for != get_viewport_rect().size: _place()
	if holding:
		var pressed := (_key_hold and Input.is_action_pressed("interact")) or (is_instance_valid(hold_button) and hold_button.is_pressed())
		if not pressed: cancel_hold()
		else: advance_hold(delta)

func _unhandled_input(event: InputEvent) -> void:
	# Esc e T trocam a tela (e este nó sai da árvore): guarda a viewport antes.
	var viewport := get_viewport()
	if event.is_action_pressed("pause_game") or event.is_action_pressed("ui_cancel"):
		back()
	elif event.is_action_pressed("skill_tree") and not (event is InputEventKey and event.echo):
		hud.show_overlay(hud.get("_tree_return") if str(hud.get("_tree_return")) == "tower" else "")
	elif event.is_action_pressed("interact") and not (event is InputEventKey and event.echo):
		begin_hold()
		_key_hold = holding
	elif event.is_action_released("interact"):
		if _key_hold: cancel_hold()
	elif event is InputEventKey and event.pressed:
		var direction := Vector2.ZERO
		if event.is_action("move_up"): direction = Vector2.UP
		elif event.is_action("move_down"): direction = Vector2.DOWN
		elif event.is_action("move_left"): direction = Vector2.LEFT
		elif event.is_action("move_right"): direction = Vector2.RIGHT
		if direction == Vector2.ZERO: return
		move(direction)
	else:
		return
	viewport.set_input_as_handled()

## Teclado/setas: o nó mais próximo naquela direção.
func move(direction: Vector2) -> void:
	var next := neighbor(selected_id, direction)
	if next != "":
		select_skill(next)
		_focus_selected()

static func neighbor(from: String, direction: Vector2) -> String:
	var closest := ""
	var best := INF
	for other in Catalog.ORDER:
		if other == from: continue
		var offset: Vector2 = node_point(other) - node_point(from)
		var dot := offset.normalized().dot(direction)
		if dot < .45: continue
		var score := offset.length() / (dot * dot)
		if score < best:
			best = score
			closest = other
	return closest

func _focus_selected() -> void:
	if nodes.has(selected_id) and is_instance_valid(nodes[selected_id]) and nodes[selected_id].is_inside_tree():
		nodes[selected_id].grab_focus()

func _wire_navigation() -> void:
	for id in Catalog.ORDER:
		for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			var next := neighbor(id, direction)
			if next.is_empty(): continue
			var property: String = {Vector2.UP: "focus_neighbor_top", Vector2.RIGHT: "focus_neighbor_right", Vector2.DOWN: "focus_neighbor_bottom", Vector2.LEFT: "focus_neighbor_left"}[direction]
			nodes[id].set(property, nodes[id].get_path_to(nodes[next]))

# ---------------------------------------------------------------- geometria

func factor() -> float:
	var view := get_viewport_rect().size
	return minf(view.x / DESIGN.x, view.y / DESIGN.y)

func origin() -> Vector2:
	return (get_viewport_rect().size - DESIGN * factor()) * .5

## Centro do nó no desenho de 1280 × 720 (ui_position normalizado no grafo).
static func node_point(id: String) -> Vector2:
	var at: Vector2 = Catalog.NODES[id].get("ui_position", Vector2(.5, .5))
	return Vector2(80 + at.x * 470, 170 + at.y * 390)

func _place() -> void:
	_placed_for = get_viewport_rect().size
	var f := factor()
	var o := origin()
	for id in nodes:
		var point := node_point(id)
		nodes[id].position = o + (point - Vector2(22, 22)) * f
		nodes[id].size = Vector2(44, 44) * f
	if is_instance_valid(hold_button):
		hold_button.position = o + HOLD_RECT.position * f
		hold_button.size = HOLD_RECT.size * f

# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if game == null: return
	var f := factor()
	draw_set_transform(origin(), 0, Vector2.ONE * f)
	_draw_title()
	_panel(GRAPH, "Os três caminhos")
	_draw_graph()
	_panel(DETAIL, "")
	_draw_detail()
	_panel(NOUS, "Nous")
	_draw_nous()
	_panel(STATS, "Atributos")
	_draw_stats()
	_draw_footer()
	draw_set_transform(Vector2.ZERO)

func _draw_title() -> void:
	for index in range(48):
		draw_rect(Rect2(22 + index * 14, 26, 14, 58), Color(BAND, .85 * (1.0 - index / 48.0)))
	_fade_line(Vector2(22, 84), 640, GOLD, .75)
	var frame := Rect2(30, 33, 44, 44)
	draw_rect(frame, Color(INK, .9))
	draw_rect(frame, Color(GOLD, .75), false, 1.0)
	var icon := texture(ICON_TREE)
	if icon != null: _pixel(icon, frame.get_center(), 2.0 * maxf(1.0, floorf(factor() + .001)))
	_text("Árvore das Emanações", Vector2(90, 66), 32, IVORY, true)

func _panel(rect: Rect2, title: String) -> void:
	draw_rect(rect, Color(PANEL, .67))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 30)), Color(HEADER, .9))
	draw_rect(rect, Color(BRONZE, .8), false, 1.0)
	if title != "": _text(title, rect.position + Vector2(12, 22), 18, GOLD, true)

func _draw_graph() -> void:
	var owned: Array = game.store.data["skills"]
	for id in Catalog.ORDER:
		for prerequisite in Catalog.NODES[id]["requires"]:
			var a := node_point(prerequisite)
			var b := node_point(id)
			var direction := (b - a).normalized()
			var learned: bool = id in owned and prerequisite in owned
			draw_line(a + direction * 22, b - direction * 22, GOLD if learned else Color(MUTED, .45), 2.0 if learned else 1.0)
	var whole := maxf(1.0, floorf(factor() + .001))
	for id in Catalog.ORDER:
		var point := node_point(id)
		if id == selected_id:
			var glow := .55 + .25 * sin(_clock * 3.0)
			for ring in range(4):
				draw_circle(point, 30.0 - ring * 3.0, Color(GOLD, .07 * glow * (ring + 1)))
			draw_arc(point, 26, 0, TAU, 48, Color(GOLD, .9), 1.0)
		var medal := medal_texture(str(Catalog.NODES[id]["branch_id"]), state(id))
		if medal != null: _pixel(medal, point, whole)
		else: draw_circle(point, 18, GOLD if id in owned else Color(MUTED, .5))
	for index in range(3):
		var label: String = ["VONTADE", "MATÉRIA", "INTELECTO"][index]
		var x: float = node_point(["vontade", "materia", "intelecto"][index]).x
		var width := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(label, Vector2(x - width * .5, 612), 14, MUTED)

func _draw_detail() -> void:
	var skill: Dictionary = Catalog.NODES[selected_id]
	var x := DETAIL.position.x + 14
	var width := DETAIL.size.x - 28
	_text(str(skill["name"]), Vector2(x, DETAIL.position.y + 22), 18, GOLD, true)
	_text(str(skill["branch"]).to_upper(), Vector2(x, DETAIL.position.y + 52), 12, MUTED)
	var layout := detail_layout()
	var y := DETAIL.position.y + 76
	for line in layout["description"]:
		_text(line, Vector2(x, y), 14, IVORY)
		y += 18
	for row in layout["rows"]:
		_fade_line(Vector2(x, row["y"] - 13), width, GOLD, .35)
		_text(row["label"], Vector2(x, row["y"] + 4), 14, MUTED)
		var color := IVORY
		if row["label"] == "Estado": color = GREEN if state(selected_id) == "disponivel" else (GOLD if state(selected_id) == "aprendida" else WARN)
		var line_y: float = row["y"] + 4
		for line in row["lines"]:
			var tw := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_text(line, Vector2(DETAIL.end.x - 14 - tw, line_y), 14, color)
			line_y += 17

## Posições do texto do painel do centro (o desenho e o teste de layout usam as mesmas contas).
## Valores longos (os três requisitos da Convergência) quebram em linhas alinhadas à direita.
func detail_layout() -> Dictionary:
	var skill: Dictionary = Catalog.NODES[selected_id]
	var width := DETAIL.size.x - 28
	var description := _wrap(str(skill["description"]), width, 14)
	var rows := []
	var height := 0.0
	for pair in [["Custo", "%d Nous" % int(skill["cost"])], ["Requisito", requirement_text(selected_id)], ["Estado", state_text()]]:
		var room: float = width - 12 - _font.get_string_size(pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var lines := _wrap(pair[1], room, 14, ", ")
		rows.append({"label": pair[0], "lines": lines, "room": room})
		height += 30 + (lines.size() - 1) * 17
	var y := maxf(DETAIL.position.y + 76 + description.size() * 18 + 6, DETAIL.end.y - 10 - height)
	for row in rows:
		row["y"] = y
		y += 30 + (row["lines"].size() - 1) * 17
	return {"description": description, "rows": rows, "bottom": y - 30 + 8}

## Verificações de layout (testes): o texto do nó escolhido cabe no painel do centro.
func detail_fits() -> bool:
	var skill: Dictionary = Catalog.NODES[selected_id]
	var width := DETAIL.size.x - 28
	if _title_font.get_string_size(str(skill["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > width: return false
	var layout := detail_layout()
	for line in layout["description"]:
		if _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > width: return false
	if layout["bottom"] > DETAIL.end.y: return false
	for row in layout["rows"]:
		for line in row["lines"]:
			if _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > row["room"]: return false
	return true

## Os atributos e os Nous (antes ▸ depois) cabem nos seus painéis.
func stats_fit() -> bool:
	return _rows_fit(stat_rows(), STATS, 62, 34) and _rows_fit(nous_rows(), NOUS, 66, 40)

func _rows_fit(rows: Array, panel: Rect2, top: float, step: float) -> bool:
	var width := panel.size.x - 28
	if top + rows.size() * step - step + 12 > panel.size.y: return false
	for row in rows:
		var used := _font.get_string_size(str(row["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10
		used += _font.get_string_size(str(row["after"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if row["changed"]: used += 26 + _font.get_string_size(str(row["before"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if used > width: return false
	return true

func requirement_text(id: String) -> String:
	var required: Array = Catalog.NODES[id]["requires"]
	if required.is_empty(): return "nenhum"
	return ", ".join(required.map(func(r): return str(Catalog.NODES[r]["name"])))

func state_text() -> String:
	match state(selected_id):
		"aprendida": return "Aprendida"
		"disponivel": return "Disponível" if can_learn_here() else "Disponível na torre"
	return "Bloqueada"

## Nous antes ▸ depois de aprender o nó escolhido.
func nous_rows() -> Array:
	var data: Dictionary = game.store.data
	var free := int(data["fragments"])
	var spent := Tower.spent_nous(data)
	var count: int = data["skills"].size()
	var learns := state(selected_id) == "disponivel"
	var cost := int(Catalog.NODES[selected_id]["cost"]) if learns else 0
	return [
		{"label": "Nous livres", "before": str(free), "after": str(free - cost), "changed": learns},
		{"label": "Nous gastos", "before": str(spent), "after": str(spent + cost), "changed": learns},
		{"label": "Emanações", "before": "%d/%d" % [count, Catalog.ORDER.size()], "after": "%d/%d" % [count + (1 if learns else 0), Catalog.ORDER.size()], "changed": learns},
	]

## Atributos antes ▸ depois (só o que muda ganha seta).
func stat_rows() -> Array:
	var rows: Array = Sheet.preview(game, selected_id)
	if state(selected_id) == "aprendida":
		for row in rows:
			row["changed"] = false
	return rows

func _draw_nous() -> void:
	_rows(nous_rows(), NOUS.position + Vector2(14, 66), NOUS.size.x - 28, 40)

func _draw_stats() -> void:
	_rows(stat_rows(), STATS.position + Vector2(14, 62), STATS.size.x - 28, 34)

func _rows(rows: Array, at: Vector2, width: float, step: float) -> void:
	var y := at.y
	for row in rows:
		_text(str(row["label"]), Vector2(at.x, y), 14, MUTED)
		var right := at.x + width
		if row["changed"]:
			var after := str(row["after"])
			var aw := _font.get_string_size(after, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_text(after, Vector2(right - aw, y), 16, GREEN)
			var tip := Vector2(right - aw - 14, y - 5)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -5), tip + Vector2(3, 0), tip + Vector2(-4, 5)]), GOLD)
			var before := str(row["before"])
			var bw := _font.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_text(before, Vector2(right - aw - 26 - bw, y), 16, IVORY)
		else:
			var value := str(row["before"])
			var vw := _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_text(value, Vector2(right - vw, y), 16, IVORY)
		_fade_line(Vector2(at.x, y + 10), width, GOLD, .18)
		y += step

func _draw_footer() -> void:
	if can_learn_here():
		var rect := HOLD_RECT
		var enabled := not hold_button.disabled
		draw_rect(rect, Color(HEADER, .92 if enabled else .55))
		if hold_progress > 0.0:
			draw_rect(Rect2(rect.position, Vector2(rect.size.x * hold_progress, rect.size.y)), Color(GOLD, .45))
		draw_rect(rect, Color(GOLD if enabled else BRONZE, .9), false, 1.0)
		var label := hold_button.text
		var w := _title_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(label, Vector2(rect.get_center().x - w * .5, rect.position.y + 23), 16, IVORY if enabled else MUTED, true)
	else:
		var w := _title_font.get_string_size(LEARN_AT_TOWER, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(LEARN_AT_TOWER, Vector2(HOLD_RECT.get_center().x - w * .5, HOLD_RECT.position.y + 23), 16, WARN, true)
	if notice != "":
		var nw := _font.get_string_size(notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(notice, Vector2(STATS.get_center().x - nw * .5, 668), 14, GREEN)
	var x := 960.0
	var keys := [["[E]", "Aprender"], ["[Esc]", "Voltar ao totem" if str(hud.get("_tree_return")) == "tower" else "Fechar"], ["[Mouse]", "Escolher"]]
	if not can_learn_here(): keys.remove_at(0)
	for pair in keys:
		_text(pair[0], Vector2(x, 704), 13, GOLD)
		x += _font.get_string_size(pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 5
		_text(pair[1], Vector2(x, 704), 13, IVORY)
		x += _font.get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16

# ---------------------------------------------------------------- utilidades

static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]

static func medal_texture(branch: String, medal_state: String) -> Texture2D:
	return texture(MEDAL_PATH % [branch, medal_state])

static func node_state(learned: bool, available: bool) -> String:
	return "aprendida" if learned else ("disponivel" if available else "bloqueada")

func _wrap(text: String, width: float, point_size: int, separator := " ") -> Array:
	var lines := []
	var line := ""
	for word in text.split(separator):
		var attempt := word if line == "" else line + separator + word
		if _font.get_string_size(attempt, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > width and line != "":
			lines.append(line)
			line = word
		else:
			line = attempt
	if line != "": lines.append(line)
	return lines

func _fade_line(from: Vector2, length: float, color: Color, strength: float) -> void:
	var steps := 24
	for index in range(steps):
		var a := from + Vector2(length * index / steps, 0)
		draw_line(a, a + Vector2(length / steps, 0), Color(color, strength * (1.0 - float(index) / steps)), 1.0)

func _text(text: String, position: Vector2, point_size: int, color: Color, title := false) -> void:
	draw_string(_title_font if title else _font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, color)

## Textura em escala inteira de tela (nearest), centrada num ponto do desenho.
func _pixel(tex: Texture2D, center: Vector2, whole: float) -> void:
	var f := factor()
	var native := tex.get_size() * whole
	draw_set_transform(Vector2.ZERO)
	var screen := origin() + center * f
	draw_texture_rect(tex, Rect2((screen - native * .5).floor(), native), false)
	draw_set_transform(origin(), 0, Vector2.ONE * f)
