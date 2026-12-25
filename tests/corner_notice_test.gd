extends SceneTree
## Aviso do canto (scripts/ui/corner_notice.gd) no HUD de verdade. Rode com -- --qa.
## Sem --headless, também grava as imagens em qa/aviso_canto/.
const Hud = preload("res://scripts/ui/game_hud_v6.gd")
const Notice = preload("res://scripts/ui/corner_notice.gd")
const MESSAGES := [
	"+1 Fragmento de Nous · [T] Árvore das Emanações",
	"Baú aberto · +5 óbolos",
	"Memória ancorada · vida restaurada · inimigos renovados · progresso salvo",
	"Mergulho · WASD nada, Shift dá braçadas, E pega o que brilha, Espaço volta à tona",
	"A chama não pega. Talvez não seja por aqui que o Bennu desperta.",
	"Pão De Cevada · +12 de vida · −3 óbolos\nQuentinho, acabou de sair do forno."
]
var checks := 0
var failures := 0

class Demo extends Node2D:
	var store := DemoSaveStore.new("user://qa/corner_notice_progress.json")
	var player: SenuPlayer
	var current_room := "hub"
	var nearest: Node2D
	var boss: Node2D
	var respawning := false
	var qa_mode := true
	func _ready() -> void:
		player = SenuPlayer.new()
		add_child(player)
		player.set_physics_process(false)

func _initialize() -> void: call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var parts := Notice.parse(MESSAGES[0])
	check(parts["title"] == "Fragmento de Nous" and parts["amount"] == "+1", "Leading amount moves after the title")
	check(parts["details"] == PackedStringArray(["[T] Árvore das Emanações"]) and parts["icon"] == "itens/fragmento", "Detail line and Nous icon")
	check(Notice.parse("Faltam óbolos: pão custa 3.")["icon"] == "", "Only gains carry an icon")
	check(Notice.parse("")["title"] == "", "Empty text is harmless")
	var demo := Demo.new()
	root.add_child(demo)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hud := Hud.new()
	hud.game = demo
	layer.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	await process_frame
	hud.show_overlay("")
	var notice: Control = hud._corner_notice
	var shots := DisplayServer.get_name() != "headless"
	if shots: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/aviso_canto"))
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		for frame in range(4): await process_frame
		for index in range(MESSAGES.size()):
			hud.toast(MESSAGES[index])
			for frame in range(25): await process_frame
			check(notice._showing(), "Notice is visible: %s" % MESSAGES[index])
			var plan: Dictionary = notice.layout()
			var limit := Rect2(Vector2.ZERO, Vector2(1920, 1080) * float(plan["f"]))
			check(limit.encloses(plan["rect"]), "Notice fits the screen: %s" % MESSAGES[index])
			check(plan["rect"].position.x > limit.size.x * .4, "Notice stays in the right side: %s" % MESSAGES[index])
			if shots:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://qa/aviso_canto/%d_%d.png" % [resolution.y, index])
	var low: Rect2 = notice.layout()["rect"]
	hud._map_notice.push("sala", "Mapa atualizado", "")
	check(notice.layout()["rect"].end.y < low.end.y, "Leaves room for the map notice")
	hud.show_overlay("pause")
	check(not notice._showing(), "Hidden while the notebook is open")
	hud.show_overlay("")
	check(is_instance_valid(notice) and notice.get_parent() == hud, "Survives closing the notebook")
	hud.toast("Teste", hud.GOLD, .05)
	for frame in range(20): await process_frame
	check(not notice._showing() or hud.message_time > 0, "Ends with the message time")
	print("corner_notice_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
