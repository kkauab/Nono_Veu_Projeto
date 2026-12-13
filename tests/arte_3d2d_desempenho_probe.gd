extends SceneTree
## Medição: 45 inimigos do porto na tela ao mesmo tempo (perseguindo Senu), arte antiga × 3D+2D.
## Não abre o mundo nem o save. Rode com janela (não headless) para medir o desenho:
##   godot --path . -s res://tests/arte_3d2d_desempenho_probe.gd -- --qa [--arte-antiga]
const KINDS := ["guard", "runner", "lancer", "keeper"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var stage := Node2D.new()
	stage.y_sort_enabled = true
	root.add_child(stage)
	var hero := SenuPlayer.new()
	hero.controls_enabled = false
	hero.position = PortLayout.iso(Vector2(20, 35))
	stage.add_child(hero)
	var camera := Camera2D.new()
	camera.position = hero.position
	stage.add_child(camera)
	var enemies: Array = []
	for i in 45:
		var e := VeilEnemy.new()
		e.archetype = KINDS[i % 4]
		e.target = hero
		e.position = hero.position + Vector2((i % 9 - 4) * 34, (i / 9 - 2) * 30 - 10)
		stage.add_child(e)
		enemies.append(e)
	await process_frame
	for e in enemies:
		e.state = VeilEnemy.State.CHASE
	for i in 60:
		await process_frame
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 600:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	print("ARTE_3D2D_DESEMPENHO arte=%s inimigos=45 media_ms=%.2f mediana_ms=%.2f p95_ms=%.2f fps_medio=%.0f textura_mb=%.1f" % [
		"antiga" if "--arte-antiga" in OS.get_cmdline_user_args() else "3d2d", total / times.size(), times[300], times[570],
		1000.0 * times.size() / total, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	stage.queue_free()
	await process_frame
	quit()
