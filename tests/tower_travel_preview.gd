extends SceneTree
## Prévia filmada da viagem entre torres (--write-movie), no save de QA.
const Layout = preload("res://scripts/world/port_layout.gd")
class ProbeWorld extends "res://scripts/world/port_demo.gd":
	func _exit_to_desktop() -> void: pass
	func _play_opening() -> void: pass
func _init() -> void: _run.call_deferred()
func _wait(seconds: float) -> void:
	for step in range(int(seconds * 30)): await process_frame
func _pick(world: Node, id: String) -> void:
	var panel: Control = world.hud.find_child("TowerPanel", true, false)
	var goal: int = panel.rows().map(func(row): return row[0]).find(id)
	while panel.selected != goal:
		panel.move(1)
		await _wait(.3 if panel.mode == "menu" else .85)
	await _wait(.4)
	panel.choose()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var world := ProbeWorld.new()
	world.qa_save_path = "user://qa/travel_preview_%d/progress.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	for room in Layout.ROOMS:
		if room["id"] not in ["secret", "echo_descent", "echo_gallery", "a02", "b1", "ibis", "wreck"]: world.store.data["visited"].append(room["id"])
	world.store.data["towers"] = ["hub", "market_rest", "caravan_rest", "oracle_rest", "cistern_rest", "s1", "isle_rest"]
	world.hud.show_overlay("")
	var shrine: PortInteractable = get_nodes_in_group("interactables").filter(func(item): return item.kind == "shrine" and item.item_id == "hub")[0]
	world.player.position = shrine.position + Vector2(34, 24)
	world.player.get_node("IsometricCamera").reset_smoothing()
	await _wait(4.0)
	if world.activate(shrine): world._senu_gesture("shrine")
	await _wait(1.6)
	await _pick(world, "viajar")
	await _wait(1.0)
	await _pick(world, "torre:oracle_rest")
	await _wait(8.5)
	quit()
