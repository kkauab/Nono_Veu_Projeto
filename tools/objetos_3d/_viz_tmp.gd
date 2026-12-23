extends SceneTree
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
func _initialize(): call_deferred("_r")
func _r():
	var w = MainScene.instantiate(); root.add_child(w)
	for i in 3: await process_frame
	var r := Rect2(12, 20, 11, 10).grow(1.0)
	for n in w.actors.get_children():
		if not n is Node2D: continue
		var t := Layout.unproject(n.position)
		if not r.has_point(t): continue
		if n is PortProp:
			print("PROP ", n.kind, " ", t, " mirror=", n.mirror, " solid=", n._blocks, " feet=", n._foundations)
		elif n.get("kind") != null:
			print("ITEM ", n.get("kind"), " ", n.name, " ", t)
	quit()
