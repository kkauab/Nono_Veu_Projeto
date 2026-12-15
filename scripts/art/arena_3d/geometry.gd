extends RefCounted
## Shared mesh primitives for the arena masonry and the lanceiro's equipment.
const SURFACE = preload("res://scripts/art/arena_3d/surface.gdshader")

static func pigment(hex: String, grain := .18) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("pigment", Color(hex))
	material.set_shader_parameter("grain", grain)
	return material

static func add(parent: Node3D, mesh: Mesh, center: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = center
	parent.add_child(piece)
	return piece

static func box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, center, material)

static func cylinder(parent: Node3D, center: Vector3, height: float, lower: float, upper: float, material: Material, sides := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.bottom_radius = lower
	mesh.top_radius = upper
	mesh.radial_segments = sides
	mesh.rings = 0
	return add(parent, mesh, center, material)

static func oval(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.radius = .5
	mesh.height = 1.0
	var result := add(parent, mesh, center, material)
	result.scale = size
	return result

static func block(size: Vector3, bevel: float, taper := 1.0) -> ArrayMesh:
	# Four rings give the stone a narrow chipped lip and a broad planar face.
	var rings: Array[PackedVector3Array] = []
	var half := size * .5
	for info: Vector3 in [Vector3(half.x - bevel, -half.y, half.z - bevel),
			Vector3(half.x, -half.y + bevel, half.z),
			Vector3(half.x * taper, half.y - bevel, half.z * taper),
			Vector3(half.x * taper - bevel, half.y, half.z * taper - bevel)]:
		rings.append(PackedVector3Array([
			Vector3(-info.x, info.y, -info.z), Vector3(info.x, info.y, -info.z),
			Vector3(info.x, info.y, info.z), Vector3(-info.x, info.y, info.z)]))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in range(3):
		var low := rings[i]
		var high := rings[i + 1]
		for side in range(4):
			var next := (side + 1) % 4
			for point in [low[side], high[next], high[side], low[side], low[next], high[next]]:
				surface.add_vertex(point)
	var top := rings[3]
	for point in [top[0], top[1], top[2], top[0], top[2], top[3]]:
		surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()

static func slab(parent: Node3D, center: Vector3, size: Vector3, material: Material, bevel := .027, taper := 1.0) -> MeshInstance3D:
	return add(parent, block(size, bevel, taper), center, material)
