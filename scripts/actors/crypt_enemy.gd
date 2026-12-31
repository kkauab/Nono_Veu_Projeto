extends VeilEnemy
## Inimigo das Catacumbas do Eco (docs/CATACUMBAS.md): os tipos de sempre, num chão que não está
## na navegação dos tiles do Porto. Duas diferenças:
## - anda por uma grade própria, montada uma vez com as peças sólidas daqui;
## - só acorda se enxergar Senu: numa cripta, parede é parede.

const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Defense = preload("res://scripts/core/defense_tones.gd")
const SIGHT := 155.0
const SIGHT_GAP := .2
## Peças de Kauã que barram o passo e não o olhar: vasos, jarros, entulho e oferendas.
const LOW_PIECES := ["cata_canopos", "geral_jarros_a", "geral_jarros_b", "arq_entulho", "arq_entulho_b", "sinos_oferenda"]
## Até quantos tiles do centro uma peça sólida ainda pode barrar um passo.
const OBSTACLE_REACH := 2
## Os mortos daqui são um pouco mais duros que os do Porto.
const HEALTH_SCALE := 1.2
const WATER := Color(.13, .29, .33, .82)
const FOAM := Color(.66, .86, .86, .42)

## "O eco vem antes": na preparação, a silhueta da pose de contato já aparece onde o golpe vai cair
## e some quando ele sai. Só desenho: não fere e não mexe em tempo nenhum.
## Miolo escuro e translúcido (lê no piso claro do Banquete) com um fio de pixel dourado: todo golpe
## daqui se apara, e a cor do aviso diz a defesa, não quem ataca (defense_tones.gd). Sem detalhe nem sombra: uma mancha, nunca um segundo inimigo.
const ECHO_FILL := Color(.03, .02, .06, .48)
const ECHO_RIM := Color(Defense.PARRY, .9)
## Desenhado num filho abaixo dos atores (como as sombras): nunca risca Senu nem quem está à frente.
const ECHO_Z := -1
## A leitura de TEXTURE fica em fragment(): passada a uma função como sampler2D, o renderizador de
## compatibilidade acusa `custom_samplers.has(...)` ao compilar.
const ECHO_SHADER := "shader_type canvas_item;
uniform vec4 fill : source_color;
uniform vec4 rim : source_color;
uniform bool lined = true;
// Região do quadro na folha, em UV (início, fim). Os quadros ficam a 1 pixel uns dos outros: fora
// dela é o vizinho, e lê-lo deixava riscos soltos em volta do eco.
uniform vec4 cel;
varying float strength;
void vertex() { strength = COLOR.a; }
float own(float a, vec2 uv) {
	bool inside = all(greaterThanEqual(uv, cel.xy)) && all(lessThan(uv, cel.zw));
	return inside ? a : 0.0;
}
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float inside = own(texture(TEXTURE, UV).a, UV);
	float near = max(max(own(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, UV + vec2(px.x, 0.0)), own(texture(TEXTURE, UV - vec2(px.x, 0.0)).a, UV - vec2(px.x, 0.0))), max(own(texture(TEXTURE, UV + vec2(0.0, px.y)).a, UV + vec2(0.0, px.y)), own(texture(TEXTURE, UV - vec2(0.0, px.y)).a, UV - vec2(0.0, px.y))));
	vec4 c = inside > .5 ? fill : (near > .5 && lined ? rim : vec4(0.0));
	COLOR = vec4(c.rgb, c.a * strength);
}"
## O contorno do eco nos pixels de Senu e só neles: o resto já aparece no eco de baixo.
const OVER_SHADER := "shader_type canvas_item;
uniform vec4 rim : source_color;
uniform vec4 cel;
uniform sampler2D hero : filter_nearest;
// Quadro de Senu na folha dele, em UV (início, fim), e onde ele está desenhado (canto, tamanho).
uniform vec4 hero_cel;
uniform vec4 hero_box;
varying vec2 spot;
varying float strength;
void vertex() { spot = VERTEX; strength = COLOR.a; }
float own(float a, vec2 uv) {
	bool inside = all(greaterThanEqual(uv, cel.xy)) && all(lessThan(uv, cel.zw));
	return inside ? a : 0.0;
}
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float near = max(max(own(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, UV + vec2(px.x, 0.0)), own(texture(TEXTURE, UV - vec2(px.x, 0.0)).a, UV - vec2(px.x, 0.0))), max(own(texture(TEXTURE, UV + vec2(0.0, px.y)).a, UV + vec2(0.0, px.y)), own(texture(TEXTURE, UV - vec2(0.0, px.y)).a, UV - vec2(0.0, px.y))));
	vec2 at = (spot - hero_box.xy) / hero_box.zw;
	bool on_hero = all(greaterThanEqual(at, vec2(0.0))) && all(lessThan(at, vec2(1.0))) && texture(hero, mix(hero_cel.xy, hero_cel.zw, at)).a > .5;
	bool edge = on_hero && near > .5 && own(texture(TEXTURE, UV).a, UV) <= .5;
	// Só o contorno de fora: vão de perna, de braço ou de capa vê o lado de fora por menos de três
	// das oito direções, e ali o fio riscaria a figura.
	int open = 0;
	for (int side = 0; edge && side < 8; side++) {
		vec2 way = round(vec2(cos(float(side) * .7853982), sin(float(side) * .7853982))) * px;
		bool free = true;
		for (int far = 1; free && far <= 24; far++) {
			free = own(texture(TEXTURE, UV + way * float(far)).a, UV + way * float(far)) <= .5;
		}
		open += free ? 1 : 0;
	}
	COLOR = open >= 3 ? vec4(rim.rgb, rim.a * strength) : vec4(0.0);
}"
## A quantos pixels de chão dos pés de Senu o eco ainda cai "em cima" dele (espaço métrico).
const ECHO_TOUCH := 28.0
## Até onde o eco se adianta, em fração do alcance do golpe (espaço métrico de enemy.gd).
const ECHO_REACH := .75
## Parte da preparação em que o eco sai do corpo e chega ao ponto do golpe.
const ECHO_RISE := .45

## Quem foi cada morto: a cor da figura e um sinal pequeno, do prefixo do ID. Os do Porto não têm.
const ROLES := {
	# Convivas do banquete fúnebre: à luz das lamparinas, com o cone de perfume que derrete.
	"conviva": Color(1.0, .76, .56),
	# Afogados do Nível Alagado: verde de água parada, pingando.
	"afogado": Color(.56, .84, .84),
	# As Duas Vozes: o que foi em ouro velho, o que seria em violeta; a fala ondula no chão.
	"voz_que_foi": Color(1.0, .80, .40),
	"voz_que_seria": Color(.78, .70, 1.0),
	# Guardas dos nichos: pó de cripta, frio, que cai deles.
	"guarda_nichos": Color(.74, .82, 1.0),
}
## A cor só multiplicada escurece e fica a um tom do Porto. Por cima dela, a figura é repintada
## pela própria luz: do escuro ao claro de cada papel, misturada ao original, sem mexer no volume.
## [sombra, meio, luz, quanto, croma]. Três tons: o meio-tom (a roupa) fica na cor do papel e só o
## claro (o linho) vai à luz; com dois, o meio virava uma mistura rosada. "croma" devolve a cor
## própria de cada pixel por cima da escala: a pele, mais saturada, continua separada do pano e do
## couro. A barra de vida, a sombra e os avisos (sem textura) não passam por isso.
const GRADES := {
	# Túnica cor de vinho e linho claro: o banquete, longe do pardo do guarda do Porto.
	"conviva": [Color(.12, .04, .10), Color(.34, .12, .24), Color(1.0, .95, .86), .7, .85],
	# Afogado e guarda: meio-tom acima do piso azul das salas deles, senão somem no chão.
	"afogado": [Color(.08, .27, .25), Color(.54, .84, .70), Color(.84, 1.0, .94), .75, .8],
	# Ouro velho, como estátua; o capuz verde do lanceiro do Porto vira metal.
	"voz_que_foi": [Color(.24, .11, .02), Color(.60, .40, .12), Color(1.0, .84, .42), .75, .7],
	"voz_que_seria": [Color(.10, .05, .24), Color(.38, .28, .60), Color(.86, .78, 1.0), .6, .8],
	"guarda_nichos": [Color(.14, .18, .30), Color(.62, .70, .88), Color(.94, .96, 1.0), .75, .55],
}
const GRADE_SHADER := "shader_type canvas_item;
uniform vec4 dark : source_color;
uniform vec4 mid : source_color;
uniform vec4 light : source_color;
uniform float amount;
uniform float chroma;
// A cor do papel (modulate): a escala parte do pixel da folha, sem ela, para não puxar tudo para um tom só.
uniform vec4 role : source_color;
// O clarão de dano de enemy.gd é um tom no desenho; a escala o apagaria, então volta no fim.
uniform bool hurt;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 base = texture(TEXTURE, UV) * tint;
	// Só a folha de sprites; o resto do desenho usa a textura branca de 1 pixel.
	if (TEXTURE_PIXEL_SIZE.x < .5) {
		vec3 own = base.rgb / max(role.rgb, vec3(.01));
		float y = dot(own, vec3(.299, .587, .114));
		float l = clamp(y * 1.5, 0.0, 1.0);
		vec3 ramp = mix(mix(dark.rgb, mid.rgb, smoothstep(0.0, .55, l)), light.rgb, smoothstep(.62, .95, l));
		vec3 graded = clamp(ramp + (own - y) * chroma, 0.0, 1.0);
		base.rgb = mix(base.rgb, graded, amount);
		if (hurt) {
			base.rgb *= vec3(1.0, .94, .80);
		}
	}
	COLOR = base;
}"

static var _grid: AStar2D
static var _grid_ids := {}
static var _grid_world := 0

var _sight_clock := 0.0
## Ponto do mundo onde o golpe vai cair; INF fora da preparação.
var _echo_at := Vector2.INF
var _echo_mark: Node2D


func _ready() -> void:
	super._ready()
	add_to_group("crypt_enemies")
	max_health = roundi(max_health * HEALTH_SCALE)
	health = max_health
	detection_radius = 0.0
	_sight_clock = fposmod(position.x * .01, SIGHT_GAP)
	modulate = ROLES.get(_role(), Color(.86, .90, 1.0))
	if GRADES.has(_role()):
		_grade()
	_echo_mark = EchoMark.new()
	_echo_mark.name = "Eco"
	add_child(_echo_mark)


func _physics_process(delta: float) -> void:
	_sight_clock -= delta
	if state != State.WAIT:
		detection_radius = SIGHT
	elif _sight_clock <= 0.0:
		_sight_clock = SIGHT_GAP
		detection_radius = SIGHT if _sees_target() else 0.0
	super._physics_process(delta)
	_grade_hurt()
	_follow_echo()
	if state == State.WAIT and _role() != "" and not dead:
		# O sinal do papel se mexe devagar: dez quadros por segundo bastam.
		if int(_time * 10.0) != int((_time - delta) * 10.0):
			queue_redraw()


func _draw() -> void:
	if not dead:
		_draw_role_ground()
	super._draw()
	if not dead:
		_draw_role_mark()
	if not dead and Plan.is_shallow(PortLayout.unproject(global_position)):
		wade(self)


## O leque e o traço de enemy.gd, na mesma forma e no mesmo tempo, em dourado: todo golpe daqui se apara.
func _draw_warning() -> void:
	var progress := 1.0 if state == State.STRIKE else 1.0 - state_timer / _windup_length
	var tone := warning_tone()
	var points := PackedVector2Array()
	for step in 29:
		var way := Vector2.from_angle(_attack_direction.angle() + 2.40 * (step / 28.0 - .5)) * 42.0
		points.append(Vector2(way.x, way.y * .70))
	var line := Color(tone, .20 + progress * .45)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO]) + points, Color(tone, line.a * .18))
	draw_polyline(points, line, 2.0 if state == State.STRIKE else 1.0, false)
	if state == State.WINDUP:
		draw_line(Vector2(-2, -57), Vector2(-2, -63 - progress * 6.0), tone, 2.0)


## O dourado do aviso, descontada a cor do corpo, que o `modulate` multiplica em tudo o que se desenha aqui.
func warning_tone() -> Color:
	return Color(Defense.PARRY.r / modulate.r, Defense.PARRY.g / modulate.g, Defense.PARRY.b / modulate.b)


static var _grade_shader: Shader


## Repinta a figura com a luz do papel (GRADES).
func _grade() -> void:
	if _grade_shader == null:
		_grade_shader = Shader.new()
		_grade_shader.code = GRADE_SHADER
	var grade: Array = GRADES[_role()]
	var look := ShaderMaterial.new()
	look.shader = _grade_shader
	look.set_shader_parameter("dark", grade[0])
	look.set_shader_parameter("mid", grade[1])
	look.set_shader_parameter("light", grade[2])
	look.set_shader_parameter("amount", grade[3])
	look.set_shader_parameter("chroma", grade[4])
	look.set_shader_parameter("role", modulate)
	look.set_shader_parameter("hurt", false)
	material = look


## Liga e desliga o tom do clarão de dano por cima da repintura.
func _grade_hurt() -> void:
	var look := material as ShaderMaterial
	if look != null and look.get_shader_parameter("hurt") != (_hurt_visual > 0.0):
		look.set_shader_parameter("hurt", _hurt_visual > 0.0)


## Prefixo do ID que dá o papel; "" para quem não tem (o Apagado, ou um ID sem papel).
func _role() -> String:
	for role: String in ROLES:
		if enemy_id.begins_with(role):
			return role
	return ""


## Enquanto ainda vira para Senu, o eco acompanha; depois fica preso no chão, e o corredor que
## investe alcança a própria figura.
func _follow_echo() -> void:
	if dead or state != State.WINDUP:
		if _echo_at != Vector2.INF:
			_echo_at = Vector2.INF
			_echo_mark.queue_redraw()
		return
	_echo_mark.queue_redraw()
	if is_instance_valid(target) and target.get("_view_3d2d") != null and not target.has_node(OverSenu.NAME):
		target.add_child(OverSenu.new())
	var tracking := state_timer > _windup_length * (1.0 - float(_tempo.get("track", 0.0)))
	if tracking or _echo_at == Vector2.INF:
		var ahead := _attack_direction * _normal_reach * ECHO_REACH
		_echo_at = global_position + Vector2(ahead.x, ahead.y * .70)


## Força do eco de 0 a 1: aparece e se adianta na primeira parte da preparação.
func echo_strength() -> float:
	if _echo_at == Vector2.INF or state != State.WINDUP:
		return 0.0
	return smoothstep(0.0, ECHO_RISE, _animation_progress())


func echo_point() -> Vector2:
	return _echo_at


## O golpe vai cair em cima de `hero`?
func echo_covers(hero: Node2D) -> bool:
	return echo_strength() > 0.0 and _metric(_echo_at - hero.global_position).length() < ECHO_TOUCH


## A silhueta da pose do contato, sem sombra nem barra de vida, desenhada pelo filho EchoMark.
func _draw_echo(canvas: CanvasItem) -> void:
	var cel := _echo_cel()
	if cel.is_empty():
		return
	# Dois ecos em cima de Senu: só o primeiro a bater tem contorno, senão viram um emaranhado.
	var lined := not is_instance_valid(target) or not echo_covers(target) or OverSenu.first(target) == self
	(canvas.material as ShaderMaterial).set_shader_parameter("lined", lined)
	draw_echo_cel(canvas, cel[0], cel[1], cel[2], echo_strength())


## [folha, região, canto de cima no espaço deste nó] do eco agora; vazio sem eco.
## Sem a folha 3D+2D (arte antiga) não há eco.
func _echo_cel() -> Array:
	var strength := echo_strength()
	if strength <= 0.0 or not Arte3D2D.on("inimigos"):
		return []
	var s = View3D2D.sheet(archetype)
	if s == null:
		return []
	var pick := View3D2D.clip_for(s, State.STRIKE, _distance_walked, false, 0.0, 0.0, _time, _art_variant())
	var cel: Array = s.cel(pick[0], View3D2D.direction_of(_attack_direction), s.frame_index(pick[0], pick[1]))
	# Sai do corpo e chega ao ponto do golpe; sempre em pixel inteiro.
	var at: Vector2 = (to_local(_echo_at) * strength).round() + cel[1] - Vector2(0, View3D2D.SOLE_LIFT)
	return [s.atlas, cel[0], at]


## Um quadro da folha como eco, com o canto de cima em `at`. O shader só lê a região do próprio quadro.
static func draw_echo_cel(canvas: CanvasItem, atlas: Texture2D, cel: Rect2, at: Vector2, strength: float) -> void:
	var size := Vector2(atlas.get_size())
	(canvas.material as ShaderMaterial).set_shader_parameter("cel", Vector4(cel.position.x / size.x, cel.position.y / size.y, cel.end.x / size.x, cel.end.y / size.y))
	# Um pixel de folga em volta, para o fio do contorno caber.
	var region := cel.grow(1)
	canvas.draw_texture_rect_region(atlas, Rect2(at - Vector2.ONE, region.size), region, Color(1, 1, 1, strength))


## O eco num filho abaixo dos atores: o miolo e o contorno saem do shader numa passada só.
class EchoMark extends Node2D:
	static var _shader: Shader

	func _ready() -> void:
		z_index = ECHO_Z
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _shader == null:
			_shader = Shader.new()
			_shader.code = ECHO_SHADER
		var look := ShaderMaterial.new()
		look.shader = _shader
		# O shader não lê a cor herdada do papel: o miolo fica escuro e o fio, dourado, em todos.
		look.set_shader_parameter("fill", ECHO_FILL)
		look.set_shader_parameter("rim", ECHO_RIM)
		material = look

	func _draw() -> void:
		get_parent()._draw_echo(self)


## O eco que cai em cima de Senu, num filho dele: só o fio do contorno, só o do primeiro golpe a
## sair. Como filho, segue a profundidade de Senu: o que está na frente dele também cobre o fio.
class OverSenu extends Node2D:
	const NAME := "EcoSobreSenu"
	static var _shader: Shader
	var lead: Node2D

	func _ready() -> void:
		name = NAME
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _shader == null:
			_shader = Shader.new()
			_shader.code = OVER_SHADER
		var look := ShaderMaterial.new()
		look.shader = _shader
		material = look

	## Dos ecos que caem em cima de `hero`, o do golpe mais perto de sair; null sem nenhum.
	static func first(hero: Node2D) -> Node2D:
		var lead_echo: Node2D = null
		for enemy in hero.get_tree().get_nodes_in_group("crypt_enemies"):
			if enemy.has_method("echo_covers") and enemy.echo_covers(hero) and (lead_echo == null or enemy.state_timer < lead_echo.state_timer):
				lead_echo = enemy
		return lead_echo

	func _process(_delta: float) -> void:
		var before := lead
		var hero := get_parent() as Node2D
		lead = null if hero.get("dead") else first(hero)
		if lead != null or before != null:
			queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(lead) or not Arte3D2D.on("senu"):
			return
		var cel: Array = lead._echo_cel()
		var hero := get_parent() as Node2D
		var view = hero.get("_view_3d2d")
		var s = view.sheet(view.current_sheet) if view.current_sheet != "" else null
		if cel.is_empty() or s == null:
			return
		var body: Array = s.cel(view.current_clip, view.current_direction, s.frame_index(view.current_clip, view.current_time))
		var region: Rect2 = body[0]
		var size := Vector2(s.atlas.get_size())
		var look := material as ShaderMaterial
		look.set_shader_parameter("rim", ECHO_RIM)
		look.set_shader_parameter("hero", s.atlas)
		look.set_shader_parameter("hero_cel", Vector4(region.position.x / size.x, region.position.y / size.y, region.end.x / size.x, region.end.y / size.y))
		look.set_shader_parameter("hero_box", Vector4(body[1].x, body[1].y, region.size.x, region.size.y))
		# O Godot encaixa a origem de cada nó no pixel; a distância entre os dois segue a mesma conta.
		var apart := (lead.global_position + Vector2(.5, .5)).floor() - (hero.global_position + Vector2(.5, .5)).floor()
		lead.draw_echo_cel(self, cel[0], cel[1], cel[2] + apart, lead.echo_strength())


## Sinais no chão, por baixo da figura.
func _draw_role_ground() -> void:
	var role := _role()
	# No golpe a fala se cala: um anel violeta no chão se leria como aviso de esquiva.
	if not role.begins_with("voz") or state == State.WINDUP or state == State.STRIKE:
		return
	# A fala das Duas Vozes: um anel que se abre no chão a cada dois segundos.
	var phase := fposmod(_time + _breath_phase, 2.0) / 2.0
	var ring := PackedVector2Array()
	for step in range(25):
		ring.append((Vector2.from_angle(step * TAU / 24.0) * Vector2(9.0 + 13.0 * phase, (9.0 + 13.0 * phase) * .45)).round())
	draw_polyline(ring, Color(1, 1, 1, .5 * (1.0 - phase)), 1.0)


## Sinais sobre a figura: perfume, água ou pó, sempre poucos pixels.
func _draw_role_mark() -> void:
	match _role():
		"conviva":
			# O cone de perfume dos banquetes egípcios derrete: um fio que sobe e some.
			for puff in range(3):
				var age := fposmod(_time * .6 + _breath_phase + puff / 3.0, 1.0)
				draw_rect(Rect2(Vector2(roundf(sin(age * 5.0 + puff) * 2.0), -47.0 - roundf(age * 12.0)), Vector2(1, 2)), Color(1.0, 1.0, 1.0, .95 * (1.0 - age * age)))
		"afogado":
			# Duas gotas caem da roupa até o chão.
			for drop in range(2):
				var age := fposmod(_time * 1.3 + _breath_phase + drop * .5, 1.0)
				var x := -5.0 + drop * 9.0
				if age < .8:
					draw_rect(Rect2(Vector2(x, roundf(-26.0 + age / .8 * 26.0)), Vector2(1, 2)), Color(.74, .94, .96, .75))
				else:
					draw_line(Vector2(x - 2, 1), Vector2(x + 2, 1), Color(.74, .94, .96, .5), 1)
		"guarda_nichos":
			# Pó de cripta que escorre dos ombros.
			for grain in range(3):
				var age := fposmod(_time * .45 + _breath_phase + grain / 3.0, 1.0)
				draw_rect(Rect2(Vector2(-7.0 + grain * 7.0, roundf(-40.0 + age * 38.0)), Vector2.ONE), Color(.86, .84, .78, .6 * (1.0 - age)))


## Os pés dentro da água rasa: a lâmina cobre a sola e a sombra e deixa uma linha de espuma.
static func wade(canvas: CanvasItem) -> void:
	var pool := PackedVector2Array()
	for step in range(16):
		pool.append(Vector2(0, 3) + Vector2.from_angle(step * TAU / 16.0) * Vector2(12, 4.5))
	# O tom frio da figura não vale para a água em volta dela.
	var own := canvas.modulate
	canvas.draw_colored_polygon(pool, Color(WATER.r / own.r, WATER.g / own.g, WATER.b / own.b, WATER.a))
	for side in [-1, 1]:
		canvas.draw_line(Vector2(side * 9, 0), Vector2(side * 4, -1), FOAM, 1)
		canvas.draw_line(Vector2(side * 14, 4), Vector2(side * 11, 6), Color(FOAM, .25), 1)


func reset_enemy() -> void:
	super.reset_enemy()
	detection_radius = 0.0


## Senu saiu das Catacumbas: volta ao posto, com a vida que tinha. Curar é papel das torres.
func go_home() -> void:
	if dead:
		return
	global_position = _spawn_position
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	state = State.WAIT
	state_timer = 0.0
	_combo_left = 0
	detection_radius = 0.0
	_echo_at = Vector2.INF
	_echo_mark.queue_redraw()
	_path.clear()
	queue_redraw()


## O olhar passa por cima da água funda, do poço e das peças baixas; o caminho reto (`walking`), não.
func _sees_target(walking := false) -> bool:
	if not is_instance_valid(target) or _metric(target.global_position - global_position).length() > SIGHT:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	var space := get_world_2d().direct_space_state
	if walking:
		return space.intersect_ray(query).is_empty()
	var over: Array[RID] = []
	for brink: StaticBody2D in get_tree().get_nodes_in_group("crypt_brinks"):
		over.append(brink.get_rid())
	query.exclude = over
	var hit := space.intersect_ray(query)
	# Cada peça baixa no caminho sai do raio, até sobrar uma alta ou nada.
	while not hit.is_empty() and _is_low(hit["collider"]):
		over.append(hit["rid"])
		query.exclude = over
		hit = space.intersect_ray(query)
	return hit.is_empty()


## O corpo sólido é de uma peça que não passa da cintura?
static func _is_low(body: Node) -> bool:
	var art: Variant = body.get_parent().get("art")
	return art is Dictionary and str(art.get("name", "")) in LOW_PIECES


func _route_direction() -> Vector2:
	_ensure_grid(self)
	if _path_refresh <= 0:
		_path_refresh = .35 + float(get_instance_id() % 7) * .035
		var from := _grid_point(global_position)
		var to := _grid_point(target.global_position)
		_path = _grid.get_point_path(from, to) if from >= 0 and to >= 0 else PackedVector2Array()
		# O primeiro ponto é o tile onde ele já está.
		if _path.size() > 1:
			_path.remove_at(0)
	while _path.size() > 1 and global_position.distance_to(_path[0]) < 9:
		_path.remove_at(0)
	var goal := _path[0] if not _path.is_empty() else target.global_position
	if _metric(target.global_position - global_position).length() < 65 and _sees_target(true):
		goal = target.global_position
	return _metric(goal - global_position).normalized()


static func _ensure_grid(owner: Node2D) -> void:
	var world := owner.get_world_2d().get_instance_id()
	if _grid != null and _grid_world == world:
		return
	_grid = AStar2D.new()
	_grid_world = world
	_grid_ids = {}
	# Cada peça sólida entra na lista dos tiles à volta dela: ninguém compara com o mapa todo.
	var obstacles := {}
	for prop in owner.get_tree().get_nodes_in_group("world_obstacles"):
		if not prop is Node2D or not prop.has_method("blocks_ground_point"):
			continue
		var at := PortLayout.unproject(prop.global_position)
		if not Plan.has_point(at):
			continue
		var center := Vector2i(at.round())
		for y in range(-OBSTACLE_REACH, OBSTACLE_REACH + 1):
			for x in range(-OBSTACLE_REACH, OBSTACLE_REACH + 1):
				var near := center + Vector2i(x, y)
				if not obstacles.has(near):
					obstacles[near] = []
				obstacles[near].append(prop)
	var ground := Plan.tiles()
	for tile: Vector2i in ground:
		if not Plan.walkable(ground[tile]):
			continue
		var point := PortLayout.iso(Vector2(tile))
		if not _clear(point, obstacles):
			continue
		_grid_ids[tile] = _grid_ids.size()
		_grid.add_point(_grid_ids[tile], point)
	for tile: Vector2i in _grid_ids:
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if not _grid_ids.has(tile + direction):
				continue
			var a := _grid.get_point_position(_grid_ids[tile])
			var b := _grid.get_point_position(_grid_ids[tile + direction])
			if _clear(a.lerp(b, .25), obstacles) and _clear(a.lerp(b, .5), obstacles) and _clear(a.lerp(b, .75), obstacles):
				_grid.connect_points(_grid_ids[tile], _grid_ids[tile + direction])


static func _clear(point: Vector2, obstacles: Dictionary) -> bool:
	for prop: Node2D in obstacles.get(Vector2i(PortLayout.unproject(point).round()), []):
		if prop.blocks_ground_point(point, 8.5):
			return false
	return true


## O nó mais perto do pé; -1 fora do chão.
static func _grid_point(at: Vector2) -> int:
	var tile := Vector2i(PortLayout.unproject(at).round())
	var closest := -1
	var reach := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			var near := tile + Vector2i(x, y)
			if _grid_ids.has(near):
				var distance := at.distance_squared_to(PortLayout.iso(Vector2(near)))
				if distance < reach:
					reach = distance
					closest = _grid_ids[near]
	return closest
