extends SceneTree
## Base de colisão de cada tipo de peça de cena (world_prop.gd foundation_polygons), em metros do
## referencial do Blender (pivô = canto da frente; x = Blender +x, y = Blender +y), para os modelos novos
## dos bairros caberem na mesma base. Grava qa/objetos_3d/bairros_v1/bases.json. Só leitura do jogo.
const MainScene = preload("res://scenes/boot/main.tscn")
const KINDS := ["warehouse", "stall", "arch", "crate", "barrel", "torch", "pillar", "wall", "rubble", "kit_bigorna", "kit_anforas", "kit_lenha", "kit_forno", "kit_cestos"]

func _init() -> void:
	_run.call_deferred()

static func to_m(p: Vector2) -> Vector2:
	var a := p.x / 20.09
	var b := -p.y / 10.045
	return Vector2((a + b) / 2.0, (b - a) / 2.0)

func _run() -> void:
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3:
		await process_frame
	var out := {}
	for node in world.actors.get_children():
		if not node is PortProp or not node.kind in KINDS or out.has(node.kind):
			continue
		if node.mirror:
			continue
		var polys := []
		var lo := Vector2(INF, INF)
		var hi := -lo
		for poly in node.foundation_polygons():
			var pts := []
			for p in poly:
				var m := to_m(p)
				pts.append([snappedf(m.x, .01), snappedf(m.y, .01)])
				lo = lo.min(m)
				hi = hi.max(m)
			polys.append(pts)
		out[node.kind] = {"poligonos_m": polys, "min": [snappedf(lo.x, .01), snappedf(lo.y, .01)], "max": [snappedf(hi.x, .01), snappedf(hi.y, .01)]}
		print("BASE ", node.kind, " min ", out[node.kind]["min"], " max ", out[node.kind]["max"])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/objetos_3d/bairros_v1"))
	var f := FileAccess.open("res://qa/objetos_3d/bairros_v1/bases.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	quit()
