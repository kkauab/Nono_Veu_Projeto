extends Node2D
## O eco: a outra irmã, tinta transparente que a verdadeira arrasta consigo. Não tem corpo, não
## entra em `enemies` e nada a fere; `echo_sisters.gd` decide onde ela está e o que faz.
##
## Aqui mora também a figura das duas. TODO o desenho passa por `paint`, que lê a folha de
## assets/sprites/irmas_eco_v2/. Durações, passada e instantes de contato saem do manifesto dela.

const Sheet = preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const View3D2D = preload("res://scripts/actors/enemy_3d2d_view.gd")
const Data = preload("res://scripts/actors/gatekeeper_attack_data.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Defense = preload("res://scripts/core/defense_tones.gd")
const TABLE := "res://resources/bosses/echo_sisters_attacks.json"
const FOLDER := "res://assets/sprites/irmas_eco_v2/irmas_eco_v2"
## Uma classe de dentro não enxerga as funções estáticas de fora: passa pelo próprio arquivo.
const SCRIPT_PATH := "res://scripts/actors/sister_echo.gd"
const TONES := {"tabes": Color("e2a63a"), "sebat": Color("a47cf0")}
const ROWS := {"tabes": 0, "sebat": 1}
const SHADER := "shader_type canvas_item;
// A paleta escolhe a irmã; `solid` diz quem é real: 1 opaca, 0 tinta a 45% com um fio de contorno.
// `gone` desfaz a figura em tinta que escorre, pixel a pixel, de cima para baixo (1: sumiu).
uniform sampler2D paleta : filter_nearest, repeat_disable;
uniform int linha = 0;
uniform float solid = 1.0;
uniform float flash = 0.0;
uniform float gone = 0.0;
// Meio eco: a verdadeira enquanto prepara o golpe, com o contorno do tom dela e o corpo ralo.
uniform float veil = 0.0;
uniform vec4 rim : source_color = vec4(1.0);
uniform vec4 cel;
// Senu por trás: quadro dele na folha dele, em UV, e onde está desenhado. Ali ela fica rala.
uniform sampler2D under : filter_nearest;
uniform vec4 under_cel;
uniform vec4 under_box;
uniform float under_on = 0.0;
varying float strength;
varying vec2 spot;
void vertex() { strength = COLOR.a; spot = VERTEX; }
float own(float a, vec2 uv) {
	bool inside = all(greaterThanEqual(uv, cel.xy)) && all(lessThan(uv, cel.zw));
	return inside ? step(.5, a) : 0.0;
}
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = vec4(texture(TEXTURE, UV).rgb, own(texture(TEXTURE, UV).a, UV));
	if (c.a > .5) {
		if (linha > 0) {
			int n = textureSize(paleta, 0).x;
			for (int i = 0; i < n; i++) {
				vec3 d = abs(texelFetch(paleta, ivec2(i, 0), 0).rgb - c.rgb);
				if (max(d.r, max(d.g, d.b)) < .0019) {
					c.rgb = texelFetch(paleta, ivec2(i, linha), 0).rgb;
					break;
				}
			}
		}
		c.rgb = mix(mix(c.rgb, rim.rgb * .55, .45 * (1.0 - solid)), vec3(1.0, .97, .86), flash);
		c.rgb = mix(c.rgb, rim.rgb * .8, .14 * veil * solid);
		c.a = mix(.45, 1.0 - .14 * veil, solid);
	} else {
		float near = max(max(own(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, UV + vec2(px.x, 0.0)), own(texture(TEXTURE, UV - vec2(px.x, 0.0)).a, UV - vec2(px.x, 0.0))), max(own(texture(TEXTURE, UV + vec2(0.0, px.y)).a, UV + vec2(0.0, px.y)), own(texture(TEXTURE, UV - vec2(0.0, px.y)).a, UV - vec2(0.0, px.y))));
		c = vec4(rim.rgb, near * max(1.0 - solid, veil));
	}
	if (under_on > .5) {
		vec2 at = (spot - under_box.xy) / under_box.zw;
		if (all(greaterThanEqual(at, vec2(0.0))) && all(lessThan(at, vec2(1.0))) && texture(under, mix(under_cel.xy, under_cel.zw, at)).a > .5) c.a = min(c.a, .3);
	}
	if (gone > 0.0) {
		vec2 dot_at = floor(UV / px);
		float grain = fract(sin(dot(dot_at, vec2(12.9898, 78.233))) * 43758.5453);
		float down = (UV.y - cel.y) / (cel.w - cel.y);
		if (gone >= .5 * grain + .5 * down) c.a = 0.0;
	}
	COLOR = vec4(c.rgb, c.a * strength);
}"

## O fio que mostra Senu por trás de uma delas: o contorno de fora dele, só onde ela o cobre.
const COVER_SHADER := "shader_type canvas_item;
uniform vec4 rim : source_color = vec4(1.0);
uniform vec4 cel;
uniform sampler2D over : filter_nearest;
// Quadro dela na folha, em UV (início, fim), e onde ele está desenhado (canto, tamanho).
uniform vec4 over_cel;
uniform vec4 over_box;
varying vec2 spot;
void vertex() { spot = VERTEX; }
float own(float a, vec2 uv) {
	bool inside = all(greaterThanEqual(uv, cel.xy)) && all(lessThan(uv, cel.zw));
	return inside ? step(.5, a) : 0.0;
}
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float near = max(max(own(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, UV + vec2(px.x, 0.0)), own(texture(TEXTURE, UV - vec2(px.x, 0.0)).a, UV - vec2(px.x, 0.0))), max(own(texture(TEXTURE, UV + vec2(0.0, px.y)).a, UV + vec2(0.0, px.y)), own(texture(TEXTURE, UV - vec2(0.0, px.y)).a, UV - vec2(0.0, px.y))));
	vec2 at = (spot - over_box.xy) / over_box.zw;
	bool under = all(greaterThanEqual(at, vec2(0.0))) && all(lessThan(at, vec2(1.0))) && texture(over, mix(over_cel.xy, over_cel.zw, at)).a > .5;
	COLOR = under && near > .5 && own(texture(TEXTURE, UV).a, UV) < .5 ? rim : vec4(0.0);
}"
const COVER_TONE := Color("fff3cf")

static var _sheet: Variant = null
static var _palette: Texture2D
static var _shader: Shader
static var _cover_shader: Shader
## Por clipe: pares [segundo na tabela de golpes, segundo na folha] de cada contato.
static var _marks := {}

var who := "sebat"
var figure: Figure
var glint: Glint


func _ready() -> void:
	add_to_group("sister_echo")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	figure = Figure.new()
	figure.who = who
	figure.solid = 0.0
	add_child(figure)
	add_child(Cover.new())
	glint = Glint.new()
	add_child(glint)


## Aparar o eco só anula o golpe dele.
func on_parried(_precise: bool) -> void:
	pass


# ---------------------------------------------------------------- figura

static func _load_sheet() -> void:
	if _sheet != null:
		return
	_sheet = Sheet.new(FOLDER + ".png", FOLDER + ".json")
	_palette = load(FOLDER + "_paleta.png")


static func new_look() -> ShaderMaterial:
	_load_sheet()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var look := ShaderMaterial.new()
	look.shader = _shader
	look.set_shader_parameter("paleta", _palette)
	return look


static func new_cover() -> ShaderMaterial:
	if _cover_shader == null:
		_cover_shader = Shader.new()
		_cover_shader.code = COVER_SHADER
	var look := ShaderMaterial.new()
	look.shader = _cover_shader
	look.set_shader_parameter("rim", COVER_TONE)
	return look


static func sheet() -> Sheet:
	_load_sheet()
	return _sheet


static func length(clip: String) -> float:
	return sheet().duration(clip)


## Quanto o corpo avança num ciclo do andar (px métricos).
static func stride() -> float:
	return float(sheet().clips["walk"]["passada_px"])


## Segundo da folha para um segundo do golpe: o desenho de cada contato começa no contato da tabela.
static func sheet_time(clip: String, time: float) -> float:
	if not _marks.has(clip):
		var list := [[0.0, 0.0]]
		var def := Data.definition(clip, TABLE)
		if not def.is_empty():
			var beats: Array = def.get("beats", [0.0])
			for index in beats.size():
				var event := sheet().event_time(clip, "contato" if index == 0 else "contato_%d" % (index + 1))
				if event > 0.0:
					list.append([Data.contact_time(def) + float(beats[index]), snappedf(event, Sheet.TICK)])
		_marks[clip] = list
	var from: Array = _marks[clip][0]
	for mark: Array in _marks[clip].slice(1):
		if time < mark[0] - .0001:
			return remap(time, from[0], mark[0], from[1], mark[1])
		from = mark
	return maxf(from[1], from[1] + time - from[0])


static func frame_at(clip: String, time: float) -> int:
	return sheet().frame_index(clip, sheet_time(clip, time))


## A função única do desenho. `dir`: 0 direita, 2 baixo, 4 esquerda, 6 cima; `time` em segundos do
## clipe; `solid`: 1 a verdadeira, 0 o eco. O material de `canvas` é o de Figure.
static func paint(canvas: CanvasItem, who_is: String, clip: String, dir: int, time: float, solid: float) -> void:
	# Um clipe pode vir com as oito direções ou com uma só.
	var views: Dictionary = sheet().clips[clip]["direcoes"]
	if not views.has(str(dir)):
		dir = int(views.keys()[0])
	var pick: Array = _sheet.cel(clip, dir, frame_at(clip, time))
	var texture: Texture2D = _sheet.atlas
	var cel: Rect2 = pick[0]
	var at: Vector2 = pick[1]
	var look := canvas.material as ShaderMaterial
	var size := texture.get_size()
	look.set_shader_parameter("cel", Vector4(cel.position.x / size.x, cel.position.y / size.y, cel.end.x / size.x, cel.end.y / size.y))
	look.set_shader_parameter("linha", ROWS[who_is])
	look.set_shader_parameter("rim", TONES[who_is])
	look.set_shader_parameter("solid", solid)
	var region := cel.grow(1)
	canvas.draw_texture_rect_region(texture, Rect2(at - Vector2.ONE, region.size), region)


## Filho de uma das duas, por cima da figura dela: onde ela cobre Senu, a figura fica rala e um fio
## claro o contorna.
class Cover extends Node2D:
	var hero: Node2D

	func _ready() -> void:
		name = "SenuPorTras"
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		material = load(SCRIPT_PATH).new_cover()

	func _process(_delta: float) -> void:
		var figure: Figure = get_parent().figure
		var on := false
		if get_parent().visible and figure.visible:
			if not is_instance_valid(hero):
				hero = get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(hero) and not hero.get("dead"):
				# Só quem está à frente dele na profundidade, e perto o bastante para o cobrir.
				var off := global_position - hero.global_position
				on = off.y >= 0.0 and off.y < 80.0 and absf(off.x) < 60.0 and figure.modulate.a > .5
		visible = on
		if on:
			queue_redraw()
		else:
			figure.set_under(false)

	func _draw() -> void:
		if not is_instance_valid(hero) or not Arte3D2D.on("senu"):
			return
		var view = hero.get("_view_3d2d")
		var s = view.sheet(view.current_sheet) if view != null and view.current_sheet != "" else null
		if s == null:
			return
		var body: Array = s.cel(view.current_clip, view.current_direction, s.frame_index(view.current_clip, view.current_time))
		var her: Array = get_parent().figure.cel_now()
		var hers: Texture2D = load(SCRIPT_PATH).sheet().atlas
		var look := material as ShaderMaterial
		look.set_shader_parameter("cel", uv_of(body[0], s.atlas))
		look.set_shader_parameter("over", hers)
		look.set_shader_parameter("over_cel", uv_of(her[0], hers))
		look.set_shader_parameter("over_box", Vector4(her[1].x, her[1].y, her[0].size.x, her[0].size.y))
		# O Godot encaixa a origem de cada nó no pixel; a distância entre os dois segue a mesma conta.
		var apart := (hero.global_position + Vector2(.5, .5)).floor() - (global_position + Vector2(.5, .5)).floor()
		get_parent().figure.set_under(true, s.atlas, uv_of(body[0], s.atlas), Rect2(body[1] + apart, body[0].size))
		var region: Rect2 = (body[0] as Rect2).grow(1)
		draw_texture_rect_region(s.atlas, Rect2(body[1] + apart - Vector2.ONE, region.size), region)

	static func uv_of(cel: Rect2, atlas: Texture2D) -> Vector4:
		var size := atlas.get_size()
		return Vector4(cel.position.x / size.x, cel.position.y / size.y, cel.end.x / size.x, cel.end.y / size.y)


## O brilho no começo de cada preparo, acima da cabeça de quem vai golpear, na cor da defesa. Uma vez
## por golpe, poucos pixels; o que só se desvia tem um losango em volta, como o traço duplo do chão.
class Glint extends Node2D:
	const SECONDS := .28
	const AT := Vector2(0, -56)
	const CORE := Color("fffbe8")
	const SHADE := Color(.04, .03, .07, .7)
	var _size := 0
	var _parry := ""

	func _ready() -> void:
		name = "Brilho"
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	## `since`: segundos desde o começo do preparo; negativo ou velho, apagado.
	func light(since: float, parry: String) -> void:
		var size := 0
		if since >= 0.0 and since < SECONDS:
			size = 5 if absf(since / SECONDS - .5) < .28 else 3
		if size != _size or parry != _parry:
			_size = size
			_parry = parry
			queue_redraw()

	func lit() -> bool:
		return _size > 0

	func tone() -> Color:
		return Defense.of(_parry)

	func _draw() -> void:
		if _size == 0:
			return
		for coat: Array in [[Vector2(0, 1), SHADE], [Vector2.ZERO, tone()]]:
			var at: Vector2 = AT + coat[0]
			draw_rect(Rect2(at - Vector2(_size, 0), Vector2(_size * 2 + 1, 1)), coat[1])
			draw_rect(Rect2(at - Vector2(0, _size), Vector2(1, _size * 2 + 1)), coat[1])
			draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), coat[1])
			if not Defense.can_parry(_parry):
				var far := _size + 3
				for step in far:
					for corner: Vector2 in [Vector2(step, step - far), Vector2(far - step, step), Vector2(-step, far - step), Vector2(step - far, -step)]:
						draw_rect(Rect2(at + corner, Vector2.ONE), coat[1])
		draw_rect(Rect2(AT, Vector2.ONE), CORE)


class Figure extends Node2D:
	var who := "tabes"
	var clip := "idle"
	var time := 0.0
	var aim := Vector2.DOWN
	var solid := 1.0
	var flash := 0.0
	## Quanto dela já escorreu (0 inteira, 1 sumiu).
	var gone := 0.0
	## Meio eco (0 inteira, 1 só metade ali): echo_sisters.half_there.
	var veil := 0.0
	## Senu está atrás dela agora.
	var under := false

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		material = load(SCRIPT_PATH).new_look()

	## Mostra o clipe no instante pedido; `facing` já no espaço métrico.
	func show_clip(name_of: String, at: float, facing: Vector2) -> void:
		clip = name_of
		time = at
		aim = facing
		queue_redraw()

	func set_flash(value: float) -> void:
		if value != flash:
			flash = value
			(material as ShaderMaterial).set_shader_parameter("flash", flash)

	func set_veil(value: float) -> void:
		if value != veil:
			veil = value
			(material as ShaderMaterial).set_shader_parameter("veil", veil)

	func set_under(value: bool, atlas: Texture2D = null, cel := Vector4.ZERO, box := Rect2()) -> void:
		var look := material as ShaderMaterial
		if value != under:
			under = value
			look.set_shader_parameter("under_on", 1.0 if under else 0.0)
		if under:
			look.set_shader_parameter("under", atlas)
			look.set_shader_parameter("under_cel", cel)
			look.set_shader_parameter("under_box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))

	func set_gone(value: float) -> void:
		if value != gone:
			gone = value
			visible = gone < 1.0
			(material as ShaderMaterial).set_shader_parameter("gone", gone)

	## [recorte na folha, canto do desenho] do quadro de agora.
	func cel_now() -> Array:
		var sheet: Variant = load(SCRIPT_PATH).sheet()
		var views: Dictionary = sheet.clips[clip]["direcoes"]
		var dir := View3D2D.direction_of(aim)
		if not views.has(str(dir)):
			dir = int(views.keys()[0])
		return sheet.cel(clip, dir, load(SCRIPT_PATH).frame_at(clip, time))

	func _draw() -> void:
		load(SCRIPT_PATH).paint(self, who, clip, View3D2D.direction_of(aim), time, solid)
