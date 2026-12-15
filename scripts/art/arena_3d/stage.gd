extends Node3D
## One camera projects every mesh and the existing combat plane to the same pixels.
const Geometry = preload("res://scripts/art/arena_3d/geometry.gd")
const VIEW_SIZE := Vector2i(640, 360)
const PIXELS_PER_UNIT := 128.0 / 4.45
const ISO_Y := SenuPlayer.ISO_Y
const GRID_YAW := -PI / 4.0
const RING_SEGMENTS := 28
var collision_plane: Node2D
var camera: Camera3D
var shadows: Node3D
var warning: MeshInstance3D
var warning_fill: StandardMaterial3D
var warning_edge: StandardMaterial3D
var warning_meshes: Dictionary = {}

func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_SIZE.y / PIXELS_PER_UNIT
	camera.position = Vector3(0, ISO_Y, sqrt(1.0 - ISO_Y * ISO_Y)) * 26.0
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	shadows = Node3D.new()
	shadows.name = "ContactShadows"
	add_child(shadows)
	_floor()
	_cargo()
	_ruin()
	_obelisk()
	_practice_post()
	_build_warning()
	for rect: Rect2 in [Rect2(38, 81, 564, 6), Rect2(38, 307, 564, 6),
			Rect2(38, 81, 6, 232), Rect2(596, 81, 6, 232)]:
		_collider(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]))

static func ground(point: Vector2) -> Vector3:
	var offset := (point - Vector2(VIEW_SIZE) * .5) / PIXELS_PER_UNIT
	return Vector3(offset.x, 0, offset.y / ISO_Y)

static func screen(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z * ISO_Y) * PIXELS_PER_UNIT + Vector2(VIEW_SIZE) * .5

func _floor() -> void:
	var grout := Geometry.pigment("5e624e", .17)
	Geometry.box(self, Vector3(0, -.084, 0), Vector3(60, .12, 60), grout)
	var tiles := Geometry.block(Vector3(1.742, .064, .673), .012)
	var tones := ["666d5a", "696f60", "6b7161", "646d54", "6d7266", "646951", "6d6e57"]
	var positions: Array[Array] = [[], [], [], [], [], [], []]
	var grid := Basis(Vector3.UP, GRID_YAW)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6873
	for row in range(-28, 29):
		for col in range(-14, 15):
			var offset := Vector3(col * 1.78 + posmod(row, 3) * .593, -.032, row * .711)
			var at := grid * offset
			if absf(at.x) < 13 and absf(at.z) < 11:
				positions[rng.randi_range(0, tones.size() - 1)].append(Transform3D(grid, at))
	for tone in range(tones.size()):
		var cluster := MultiMesh.new()
		cluster.transform_format = MultiMesh.TRANSFORM_3D
		cluster.mesh = tiles
		cluster.instance_count = positions[tone].size()
		for i in range(cluster.instance_count):
			cluster.set_instance_transform(i, positions[tone][i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = cluster
		batch.material_override = Geometry.pigment(tones[tone], .23)
		add_child(batch)

func _prop(title: String, at: Vector2, footprint: Vector2, angle := GRID_YAW) -> Node3D:
	var prop := Node3D.new()
	prop.name = title
	prop.position = ground(at)
	prop.rotation.y = angle
	add_child(prop)
	var h := footprint * .5
	var outline := PackedVector2Array()
	for point: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]:
		outline.append(screen(prop.to_global(Vector3(point.x, 0, point.y))))
	_collider(outline)
	var contact := make_shadow(Vector2(footprint.x * .74, footprint.y * .78), .44)
	contact.position = prop.position + Vector3(.09, .005, .08)
	contact.rotation.y = angle
	return prop

func _collider(outline: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 6
	var collider := CollisionPolygon2D.new()
	collider.polygon = outline
	body.add_child(collider)
	collision_plane.add_child(body)

func _cargo() -> void:
	var dark_wood := Geometry.pigment("493022")
	var plank := Geometry.pigment("826443", .21)
	var end_grain := Geometry.pigment("967753", .22)
	var rim := Geometry.pigment("405755")
	var nail := Geometry.pigment("c5ae76", .08)
	var box := _prop("Caixa de carga", Vector2(150, 162), Vector2(1.13, .83))
	Geometry.box(box, Vector3(0, .43, 0), Vector3(1.08, .86, .78), dark_wood)
	for i in range(5):
		var x := (i - 2) * .212
		Geometry.box(box, Vector3(x, .48, .398), Vector3(.197, .77, .035), plank if i % 2 == 0 else end_grain)
		Geometry.box(box, Vector3(x, .48, -.398), Vector3(.197, .77, .035), plank)
		Geometry.box(box, Vector3(x, .876, 0), Vector3(.197, .044, .78), end_grain if i % 2 == 0 else plank)
	for i in range(4):
		for side in [-1, 1]:
			Geometry.box(box, Vector3(side * .553, .46, (i - 1.5) * .19), Vector3(.034, .77, .176), plank)
	for side in [-1, 1]:
		Geometry.box(box, Vector3(side * .455, .46, .426), Vector3(.104, .88, .057), rim)
		Geometry.box(box, Vector3(side * .455, .46, -.426), Vector3(.104, .88, .057), rim)
		Geometry.box(box, Vector3(side * .455, .917, 0), Vector3(.104, .047, .91), rim)
		for height in [.115, .812]:
			Geometry.box(box, Vector3(side * .455, height, .458), Vector3(.047, .048, .020), nail)
	for y in [.105, .79]:
		Geometry.box(box, Vector3(0, y, .426), Vector3(1.12, .086, .069), dark_wood)
		for side in [-1, 1]:
			Geometry.box(box, Vector3(side * .562, y, 0), Vector3(.072, .086, .854), end_grain)
	var barrel := _prop("Barril de bronze e madeira", Vector2(172, 172), Vector2(.61, .61), 0)
	Geometry.cylinder(barrel, Vector3(0, .19, 0), .38, .269, .315, dark_wood)
	Geometry.cylinder(barrel, Vector3(0, .54, 0), .34, .315, .263, plank)
	for i in range(10):
		var angle := TAU * i / 10.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		var stave := Geometry.box(barrel, radial * .277 + Vector3(0, .36, 0), Vector3(.133, .62, .058), end_grain if i % 3 == 0 else plank)
		stave.rotation.y = angle
	for y in [.115, .355, .617]:
		Geometry.cylinder(barrel, Vector3(0, y, 0), .071, .318, .318, rim)
	Geometry.cylinder(barrel, Vector3(0, .705, 0), .047, .265, .262, dark_wood)
	for i in range(-2, 3):
		Geometry.box(barrel, Vector3(i * .095, .732, 0), Vector3(.082, .018, sqrt(.25 ** 2 - (i * .095) ** 2) * 2), end_grain)

func _ruin() -> void:
	var ruin := _prop("Ruína de calcário", Vector2(197, 149), Vector2(2.37, .62))
	var sand := Geometry.pigment("a08d67", .25)
	var rubble := Geometry.pigment("7e7659", .28)
	var edge := Geometry.pigment("b5a17b", .26)
	for i in range(4):
		Geometry.slab(ruin, Vector3((i - 1.5) * .572, .18, 0), Vector3(.553, .36, .59), sand if i % 2 == 0 else rubble, .042)
	for i in range(3):
		Geometry.slab(ruin, Vector3((i - 1.15) * .574 - .23, .51, .018), Vector3(.55, .303, .53), edge if i == 1 else sand, .037)
	Geometry.slab(ruin, Vector3(-.81, .87, -.036), Vector3(.49, .423, .49), rubble, .042)
	Geometry.slab(ruin, Vector3(-.79, 1.215, -.036), Vector3(.435, .26, .428), sand, .036, .88)
	for i in range(3):
		var chunk := Geometry.slab(ruin, Vector3(-.89 + i * .35, .08, .33), Vector3(.22, .16, .21), rubble, .03)
		chunk.rotation.y = .28 + i * .48

func _obelisk() -> void:
	var obelisk := _prop("Obelisco dos selos", Vector2(472, 157), Vector2(.91, .91))
	var limestone := Geometry.pigment("a4946f", .24)
	var ash := Geometry.pigment("71664e", .19)
	var teal := Geometry.pigment("4f6962", .15)
	var glint := Geometry.pigment("c8a66d", .11)
	var engraving := Geometry.pigment("60523a", .10)
	Geometry.slab(obelisk, Vector3(0, .092, 0), Vector3(.91, .184, .91), ash, .037)
	Geometry.slab(obelisk, Vector3(0, .222, 0), Vector3(.78, .115, .78), limestone)
	Geometry.slab(obelisk, Vector3(0, .32, 0), Vector3(.58, .086, .58), teal, .019)
	Geometry.slab(obelisk, Vector3(0, 1.34, 0), Vector3(.48, 1.96, .48), limestone, .027, .76)
	Geometry.slab(obelisk, Vector3(0, 2.395, 0), Vector3(.365, .19, .365), glint, .022, .26)
	for face in range(4):
		var marks := Node3D.new()
		marks.rotation.y = face * PI / 2.0
		obelisk.add_child(marks)
		for i in range(5):
			var y := .58 + .274 * i
			var z := lerpf(.231, .185, (y - .36) / 1.96)
			Geometry.box(marks, Vector3(-.059, y, z), Vector3(.03, .125, .026), engraving)
			Geometry.box(marks, Vector3(.015, y + .04, z), Vector3(.095, .027, .027), glint if i == 2 else engraving)
			Geometry.box(marks, Vector3(.04, y - .033, z), Vector3(.033, .052, .031), engraving)

func _practice_post() -> void:
	var stand := _prop("Marco do treino", Vector2(517, 254), Vector2(.65, .57))
	var wood := Geometry.pigment("835e39", .21)
	var dark := Geometry.pigment("493a29")
	var bronze := Geometry.pigment("be9753")
	Geometry.slab(stand, Vector3(0, .064, 0), Vector3(.66, .128, .57), dark)
	Geometry.box(stand, Vector3(0, .49, 0), Vector3(.14, .92, .145), wood)
	Geometry.box(stand, Vector3(0, .76, 0), Vector3(.73, .119, .139), wood)
	var face := Geometry.cylinder(stand, Vector3(0, 1.025, .092), .095, .30, .30, bronze, 12)
	face.rotation.x = PI / 2.0
	var inset := Geometry.cylinder(stand, Vector3(0, 1.025, .147), .04, .216, .216, wood, 12)
	inset.rotation.x = PI / 2.0
	Geometry.oval(stand, Vector3(0, 1.025, .191), Vector3(.156, .156, .077), bronze)

func make_shadow(radius: Vector2, opacity: float) -> MeshInstance3D:
	var material := _flat(Color(.035, .044, .041, opacity))
	var disc := Geometry.cylinder(shadows, Vector3.ZERO, .001, 1, 1, material, 12)
	disc.scale = Vector3(radius.x, 1, radius.y)
	return disc

func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = color
	return mat

func _build_warning() -> void:
	warning = MeshInstance3D.new()
	warning.hide()
	add_child(warning)
	warning_fill = _flat(Color.TRANSPARENT)
	warning_edge = _flat(Color.TRANSPARENT)

func show_warning(origin: Vector2, angle: float, reach: float, half_arc: float, progress: float, striking: bool, sweep: bool) -> void:
	warning.show()
	warning.position = ground(origin) + Vector3(0, .021, 0)
	warning.rotation.y = -angle
	var color := Color("e5a759") if not sweep else Color("ea8353")
	warning_fill.albedo_color = Color(color, .08 + progress * .18)
	warning_edge.albedo_color = Color(color, .53 + progress * .35)
	var key := Vector2i(int(sweep), int(striking))
	if not warning_meshes.has(key):
		warning_meshes[key] = _warning_mesh(reach / PIXELS_PER_UNIT, half_arc, .095 if striking else .045)
	warning.mesh = warning_meshes[key]

func _warning_mesh(radius: float, half_arc: float, ribbon: float) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	for surface in [0, 1]:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, warning_fill if surface == 0 else warning_edge)
		for i in range(RING_SEGMENTS):
			var a := lerpf(-half_arc, half_arc, float(i) / RING_SEGMENTS)
			var b := lerpf(-half_arc, half_arc, float(i + 1) / RING_SEGMENTS)
			var ray_a := Vector3(cos(a), 0, sin(a))
			var ray_b := Vector3(cos(b), 0, sin(b))
			if surface == 0:
				for vertex in [Vector3.ZERO, ray_a * radius, ray_b * radius]:
					mesh.surface_add_vertex(vertex)
			else:
				for vertex in [ray_a * radius, ray_a * (radius - ribbon), ray_b * radius,
						ray_b * radius, ray_a * (radius - ribbon), ray_b * (radius - ribbon)]:
					mesh.surface_add_vertex(vertex)
		mesh.surface_end()
	return mesh
