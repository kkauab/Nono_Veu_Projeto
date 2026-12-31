extends Node2D

## Luz do dia e da noite sobre o mundo (docs/DIA_E_NOITE.md). Um retângulo do tamanho da
## tela, por cima de tudo no mundo, multiplica as cores pela hora; o shader devolve a cor
## em volta das luminárias. A luz de cada setor (ambient_audio.gd) continua por baixo.
## Casas, galeria e Catacumbas não têm céu: lá o retângulo some.

const SHADER = preload("res://assets/shaders/night_light.gdshader")
const Houses = preload("res://scripts/world/houses.gd")
const NamesGallery = preload("res://scripts/world/names_gallery.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const LifeHouse = preload("res://scripts/world/life_house.gd")
## Igual a MAX_LAMPS no shader.
const MAX_LAMPS := 48
const VIEW := Vector2(760, 480)

var game: Node
var clock: Node
## Todas as luminárias do mapa: {"at": chão, "height", "radius", "strength", "phase", "house"}.
var lamps: Array = []
var _time := 0.0
## Luzes da tela neste quadro: [chama, força].
var flames: Array = []
var _material: ShaderMaterial


static func build(world: Node, day_night: Node) -> void:
	var light: Node2D = load("res://scripts/world/night_light.gd").new()
	light.name = "NightLight"
	light.game = world
	light.clock = day_night
	light.lamps = day_night.StreetLamps.sources(world)
	world.world_stage.add_child(light)


func _ready() -> void:
	# Atrás do menu da torre o céu muda quando Senu espera.
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material
	visible = false
	var halos := Halos.new()
	halos.light = self
	add_child(halos)


## Sob o céu? Dentro de casa, na galeria, nas Catacumbas e na Casa da Vida a hora não muda a luz.
func outdoors() -> bool:
	return not (Houses.inside(game) or NamesGallery.inside(game) or Catacombs.inside(game) or LifeHouse.inside(game))


func _process(delta: float) -> void:
	if not get_tree().paused:
		_time += delta
	var tint: Color = clock.tint()
	var dark: float = clock.darkness()
	visible = outdoors() and (tint != Color.WHITE or dark > 0.0)
	if not visible or not is_instance_valid(game.player):
		return
	queue_redraw()
	var center := _center()
	_material.set_shader_parameter("tint", tint)
	_material.set_shader_parameter("hero", game.player.global_position)
	_material.set_shader_parameter("hero_light", dark)
	var near := []
	if dark > 0.0:
		for lamp: Dictionary in lamps:
			var gap: Vector2 = (lamp["at"] - center).abs()
			if gap.x < VIEW.x * .5 + lamp["radius"] and gap.y < VIEW.y * .5 + lamp["radius"]:
				near.append(lamp)
		if near.size() > MAX_LAMPS:
			near.sort_custom(func(a, b): return a["at"].distance_squared_to(center) < b["at"].distance_squared_to(center))
			near.resize(MAX_LAMPS)
	var data := PackedVector4Array()
	var heights := PackedFloat32Array()
	data.resize(MAX_LAMPS)
	heights.resize(MAX_LAMPS)
	flames.clear()
	for index in range(near.size()):
		var lamp: Dictionary = near[index]
		var power: float = lamp["strength"] * dark
		if lamp["house"] != "" and clock.closed(lamp["house"]):
			power = 0.0
		# Chama viva: duas ondas fora de fase, em degraus, sem piscar.
		var flicker := 1.0 + .05 * sin(_time * 5.3 + lamp["phase"]) + .035 * sin(_time * 11.9 + lamp["phase"] * 2.3)
		data[index] = Vector4(lamp["at"].x, lamp["at"].y, lamp["radius"] * (1.0 + (flicker - 1.0) * .4), power * flicker)
		heights[index] = lamp["height"]
		if power > 0.0 and lamp.get("halo", true):
			flames.append([lamp["at"] - Vector2(0, lamp["height"]), power * flicker])
	_material.set_shader_parameter("lamps", data)
	_material.set_shader_parameter("heights", heights)
	_material.set_shader_parameter("lamp_count", near.size())


func _center() -> Vector2:
	var view: SubViewport = game.world_view
	return view.get_canvas_transform().affine_inverse() * (Vector2(view.size) * .5)


func _draw() -> void:
	var size: Vector2 = Vector2(game.world_view.size) + Vector2(240, 240)
	draw_rect(Rect2((_center() - size * .5).floor(), size), Color.WHITE)


## Brilho suave em volta de cada chama, somado por cima da noite.
class Halos extends Node2D:
	const REACH := 30.0
	var light: Node2D
	var _texture: GradientTexture2D

	func _ready() -> void:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = add
		var gradient := Gradient.new()
		gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		gradient.offsets = PackedFloat32Array([0.0, .16, .34, .56, .8])
		gradient.colors = PackedColorArray([Color(1, .68, .3, .34), Color(1, .6, .25, .2), Color(1, .55, .22, .11), Color(1, .5, .2, .05), Color(0, 0, 0, 0)])
		_texture = GradientTexture2D.new()
		_texture.gradient = gradient
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(.5, .5)
		_texture.fill_to = Vector2(1, .5)
		_texture.width = int(REACH * 2)
		_texture.height = int(REACH * 2)

	func _process(_delta: float) -> void:
		if light.visible:
			queue_redraw()

	func _draw() -> void:
		for flame: Array in light.flames:
			draw_texture(_texture, (flame[0] - Vector2(REACH, REACH)).round(), Color(1, 1, 1, minf(1.0, flame[1])))
		# Olhos e brasas das criaturas da noite (night_enemy.gd).
		for creature in get_tree().get_nodes_in_group("night_glow"):
			creature.draw_glow(self, light.clock.darkness())
