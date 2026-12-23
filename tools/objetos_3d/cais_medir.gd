extends SceneTree
## Mede, no referencial do navio "ne" do embarcadouro atracado, onde começa o piso do cais (bombordo, +y)
## para cada x do casco, e quantos metros de piso há em volta de cada ponto. Só leitura, em --qa.
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const CAL := "res://qa/objetos_3d/cais_v2/calibracao.json"
var cal: Dictionary
var base := Vector2.ZERO

func _init() -> void:
	_run.call_deferred()

func to_world(p: Vector3) -> Vector2:
	var o: Array = cal["origem"]
	return base + Vector2(o[0], o[1]) + Vector2(cal["x"][0], cal["x"][1]) * p.x + Vector2(cal["y"][0], cal["y"][1]) * p.y + Vector2(cal["z"][0], cal["z"][1]) * p.z - Vector2(308, 546)

func top(w: Vector2) -> bool:
	var tile := Vector2i((Layout.unproject(w) + Vector2(.5, .5)).floor())
	return Objetos3D.floor_tiles().has(tile)

func _run() -> void:
	cal = JSON.parse_string(FileAccess.get_file_as_string(CAL))
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3:
		await process_frame
	var ship: Node2D
	for s in get_nodes_in_group("trade_ships"):
		if s.ship_id == "embarcadouro":
			ship = s
	base = ship.arrive[ship.arrive.size() - 1]
	var zp := -(546.0 - float(cal["origem"][1])) / -float(cal["z"][1])
	print("MEDIR base ", base, " heading ", ship.berth_heading, " zp ", zp)
	for xi in range(-12, 13):
		var x := xi * .5
		var edge := -1.0
		for yi in range(0, 200):
			var y := 1.0 + yi * .05
			if top(to_world(Vector3(x, y, zp))):
				edge = y
				break
		print("MEDIR x=%.1f borda_y=%.2f" % [x, edge])
	# Piso firme (todos os pontos num raio de 1 tile = 2,39 m) numa grade em volta.
	var rows := PackedStringArray()
	for yi in range(0, 30):
		var y := 2.0 + yi * .5
		var line := "y=%4.1f " % y
		for xi in range(-16, 41):
			var x := xi * .5
			var ok := top(to_world(Vector3(x, y, zp)))
			var firm := ok
			if ok:
				for k in 16:
					var d := Vector2.RIGHT.rotated(k * TAU / 16.0) * 2.39
					if not top(to_world(Vector3(x + d.x, y + d.y, zp))):
						firm = false
						break
			line += "#" if firm else ("+" if ok else ".")
		rows.append(line)
	print("MEDIR grade x de -8 a 20 (passo .5):\n", "\n".join(rows))
	quit()
