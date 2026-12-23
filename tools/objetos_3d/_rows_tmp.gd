extends SceneTree
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 4:
		await process_frame
	for node in world.actors.get_children():
		if node is PortProp and node.kind in ["temple", "grand_temple", "lighthouse", "grand_obelisk", "grand_arch", "grand_warehouse"]:
			var cols: Array = []
			for c in node.get_children(): cols.append(c.get_class())
			print("MARCO %s (%.2f; %.2f) blocks=%s height=%s width=%s mirror=%s filhos=%s" % [node.kind, Layout.unproject(node.position).x, Layout.unproject(node.position).y, node._blocks, node._height, node._width, node.mirror, cols])
	quit()
