extends SceneTree
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 30: await process_frame
	for spot in [["observatorio", Vector2(81, 34)], ["arquivo", Vector2(5, -29)], ["hub", Vector2(-5, -4)]]:
		world.player.global_position = Layout.iso(spot[1])
		for i in 60: await process_frame
		var total := 0.0
		var proc := 0.0
		var t0 := Time.get_ticks_usec()
		for i in 600:
			await process_frame
			proc += Performance.get_monitor(Performance.TIME_PROCESS)
		total = (Time.get_ticks_usec() - t0) / 600000.0
		print("PERF %s quadro=%.2fms process=%.2fms" % [spot[0], total, proc / 600.0 * 1000.0])
	quit()
