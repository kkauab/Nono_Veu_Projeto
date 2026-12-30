extends SceneTree
const Hud = preload("res://scripts/ui/game_hud_v6.gd")
const TitleButton = preload("res://scripts/ui/title_menu_button.gd")
const Inputs = preload("res://scripts/core/input_bindings.gd")
const Feedback = preload("res://scripts/ui/ui_button_feedback.gd")
const LoadingVeil = preload("res://scripts/ui/loading_veil.gd")
var checks := 0
var failures: Array[String] = []
var clicks := 0
class Demo extends Node2D:
	var store := DemoSaveStore.new("user://qa/title_menu_progress.json")
	var player: SenuPlayer
	var current_room := "hub"
	var nearest: Node2D
	var boss: Node2D
	var qa_mode := true
	var respawning := false
	var started := 0
	var restarted := 0
	var exited := 0
	func _ready() -> void:
		player = SenuPlayer.new()
		add_child(player)
		player.set_physics_process(false)
	func start_journey() -> void: started += 1
	func begin_new_journey() -> void: restarted += 1
	func save_and_quit() -> void: exited += 1
	func objective() -> String: return "Encontre os três selos."
	func seals_found() -> int: return 0
func _initialize() -> void: _run.call_deferred()
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		push_error(description)
func sound_count(hud: Control) -> int:
	var total := 0
	for node in hud.get_children():
		if node is TitleButton: total += node.animation_snapshot()["sound_count"]
	return total
func move_mouse(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await process_frame
	await process_frame
func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	root.content_scale_size = Vector2i(960,540)
	Inputs.install()
	root.size = Vector2i(960,540)
	var demo := Demo.new()
	root.add_child(demo)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hud := Hud.new()
	hud.game = demo
	layer.add_child(hud)
	await process_frame
	await move_mouse(Vector2(20,20))
	hud.show_overlay("intro")
	await process_frame
	await process_frame
	check(paused, "Title presentation runs while gameplay is paused")
	check(hud._buttons.map(func(b): return b.text) == ["Nova jornada","Configurações","Sair"], "Without a saved journey there is nothing to resume")
	check(hud._title.visible and hud._title.is_visible_in_tree(), "The veil painting is the title background")
	var painted: int = hud._title.frame()
	hud._title._process(hud._title.FRAME_SECONDS * 1.01)
	check(hud._title.frame() == painted + 1, "The painting is animated while gameplay is paused")
	var first: Button = hud._buttons[0]
	var settings: Button = hud._buttons[1]
	var exit: Button = hud._buttons[2]
	check(first is TitleButton and settings is TitleButton, "Only title buttons use the procedural presenter")
	check(sound_count(hud) == 0, "Initial programmatic focus is silent")
	var original_rect := first.get_global_rect()
	var original_text := first.text
	var original_data := JSON.stringify(demo.store.data)
	await move_mouse(first.get_global_rect().get_center())
	check(sound_count(hud) == 1, "Real pointer entry plays one selection sound, without a duplicate focus sound")
	check(first.animation_snapshot()["selected"], "Pointer entry selects its target")
	var audio: Node = root.get_meta(Feedback.POOL_KEY)
	check(audio._voices[0].stream == TitleButton.MOVE[0] and audio._voices[0].bus == "SFX", "Passing over an option plays the title's own note on the effects bus")
	var notes := {}
	for sound: AudioStream in TitleButton.MOVE + [TitleButton.CHOOSE, TitleButton.BACK]:
		notes[sound.resource_path] = true
		check(sound.get_length() > .3 and sound.get_length() < 2.5, sound.resource_path.get_file() + " is a short sound")
	check(notes.size() == 6, "Every line, choosing and going back have different sounds")
	check(audio._voices.any(func(voice): return voice.playing), "The selection voice actually plays while the title pauses gameplay")
	first.set_process(false)
	var before: float = first.animation_snapshot()["amount"]
	first._process(.06)
	check(first.animation_snapshot()["amount"] > before and first.animation_snapshot()["amount"] < 1, "Highlight eases in rather than snapping to its final pose")
	for i in range(16): first._process(.025)
	check(first.get_global_rect() == original_rect and first.text == original_text, "Motion never moves the hit area, changes text or resizes the font")
	var held_count := sound_count(hud)
	for i in range(8): await move_mouse(first.get_global_rect().get_center() + Vector2(i,0))
	check(sound_count(hud) == held_count, "Moving inside the same button does not repeatedly sound")
	await move_mouse(Vector2(20,20))
	var lit: float = first.animation_snapshot()["amount"]
	first._process(.08)
	check(first.has_focus() and first.animation_snapshot()["selected"] and first.animation_snapshot()["amount"] >= lit, "The focused option stays lit for the keyboard when the pointer leaves")
	await move_mouse(first.get_global_rect().get_center())
	check(sound_count(hud) == held_count+1, "Re-entering the same still-focused button plays again")
	await move_mouse(settings.get_global_rect().get_center())
	check(sound_count(hud) == held_count+2 and settings.animation_snapshot()["selected"] and not first.animation_snapshot()["selected"], "Moving to the next enabled option transfers selection and sounds once")
	await move_mouse(Vector2(20,20))
	var before_key := sound_count(hud)
	await key(KEY_TAB)
	check(exit.has_focus() and exit.animation_snapshot()["selected"], "Native Tab navigation still reaches the next menu action")
	check(sound_count(hud) == before_key+1, "Keyboard focus plays one selection sound")
	check(JSON.stringify(demo.store.data) == original_data and demo.started == 0 and demo.exited == 0, "Hover and focus cannot start a journey, exit, or change progress")
	await move_mouse(settings.get_global_rect().get_center())
	var mouse_click := InputEventMouseButton.new()
	mouse_click.button_index = MOUSE_BUTTON_LEFT
	mouse_click.position = settings.get_global_rect().get_center()
	mouse_click.global_position = mouse_click.position
	mouse_click.pressed = true
	Input.parse_input_event(mouse_click)
	mouse_click = mouse_click.duplicate()
	mouse_click.pressed = false
	Input.parse_input_event(mouse_click)
	await process_frame
	check(hud.overlay == "settings", "A real click still opens the production settings notebook")
	check(hud._buttons.is_empty(), "Closing the title destroys its animation and sound players")
	hud._back()
	await process_frame
	await process_frame
	check(hud.overlay == "intro" and sound_count(hud) == 0, "Returning to the title does not replay hover audio under a stationary pointer")
	demo.store.loaded_existing = true
	hud.show_overlay("intro")
	await process_frame
	await process_frame
	var resume: Button = hud._buttons[0]
	check(hud._buttons.size() == 4 and resume.text == "Retomar jornada" and resume.note == "Santuário da Primeira Palavra", "A saved journey comes first, with the place where it was kept")
	var kept: Variant = demo.store.data["checkpoint"]
	demo.store.data["checkpoint"] = "well_rest"
	check(hud._anchored_place() == "Rotunda do Poço", "A tower in the Catacombs is named too")
	demo.store.data["checkpoint"] = kept
	await move_mouse(resume.get_global_rect().get_center())
	check(resume.animation_snapshot()["selected"] and resume.animation_snapshot()["sound_count"] == 1, "Enabled resume receives the same hover presentation")
	resume.pressed.emit()
	check(demo.started == 1, "Resume retains its original start callback")
	# No jogo de verdade o pano se abre antes de a jornada começar.
	set_meta(LoadingVeil.TEST_KEY, true)
	hud.show_overlay("intro")
	await process_frame
	await process_frame
	hud._buttons[0].pressed.emit()
	check(hud._title.opening and demo.started == 1, "Resuming opens the veil first")
	check(audio._voices.any(func(voice): return voice.stream == hud.VEIL_SOUND and voice.playing), "The veil opens with its own sound")
	var heard: int = audio.play_count
	for button in hud._buttons:
		await move_mouse(button.get_global_rect().get_center())
		await move_mouse(Vector2(900, 20))
	check(audio.play_count == heard and not hud._buttons.any(func(button): return button.has_focus()), "After choosing, the fading options no longer answer the pointer")
	hud._buttons[0].pressed.emit()
	await key(KEY_ENTER)
	check(demo.started == 1, "Pressing twice does not start twice")
	hud._title._process(hud._title.length())
	check(demo.started == 2 and not hud._title.opening, "The journey starts when the veil is open")
	hud.show_overlay("")
	check(hud._title.visible, "The night sky dissolves over the world")
	for i in range(20): hud._title._process(.05)
	check(not hud._title.visible and not hud._title._night, "The painting leaves the screen and is ready for next time")
	# A tela de carregamento acende os nove véus e sai sozinha.
	LoadingVeil.step(.5)
	LoadingVeil.finish()
	check(LoadingVeil.current == null, "Without a loading screen its steps do nothing")
	var loading: CanvasLayer = LoadingVeil.open(self)
	await loading.ready
	check(loading._cells.size() == 10 and loading._cells[9].modulate.a < .2, "The ninth veil waits unlit")
	LoadingVeil.step(.5)
	LoadingVeil.step(.2)
	check(is_equal_approx(loading.progress, .5), "Progress never goes back")
	LoadingVeil.finish()
	for i in range(4): await process_frame
	check(is_equal_approx(loading._cells[9].modulate.a, 1.0), "All nine veils are lit before the screen leaves")
	for i in range(14): loading._process(.05)
	await process_frame
	await process_frame
	check(not is_instance_valid(LoadingVeil.current), "The loading screen removes itself")
	# O mesmo vale para "Começar de novo".
	hud.show_overlay("new_journey")
	await process_frame
	await process_frame
	var choices: Array = hud.find_children("*NewJourney", "Button", true, false)
	hud.open_veil(func(): pass)
	heard = audio.play_count
	for button in choices:
		await move_mouse(button.get_global_rect().get_center())
		await move_mouse(Vector2(900, 20))
	check(choices.size() == 2 and audio.play_count == heard, "The new journey choices go quiet too")
	remove_meta(LoadingVeil.TEST_KEY)
	hud.show_overlay("")
	layer.queue_free()
	demo.queue_free()
	await process_frame
	print("TITLE MENU checks=%d failures=%s" % [checks,failures])
	quit(0 if failures.is_empty() else 1)
