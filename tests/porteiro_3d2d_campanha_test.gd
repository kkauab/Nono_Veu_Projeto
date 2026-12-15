extends SceneTree
## Porteiro 3D+2D na campanha (nameless_gatekeeper_view.gd): atlas em partes ≤4096 iguais ao original, todo clipe
## do encontro com quadro 3D+2D nas 8 direções, contato do clipe no contato do JSON e a chave --porteiro-antigo.
## Uso: godot --headless --path . -s res://tests/porteiro_3d2d_campanha_test.gd -- --qa

const View := preload("res://scripts/actors/nameless_gatekeeper_view.gd")
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const Arte3D2D := preload("res://scripts/core/arte_3d2d.gd")
const ORIGINAL := "res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.png"
const DIRS := ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	Arte3D2D.set_on("porteiro", true)
	check(View.use_3d2d(), "Atlas do Porteiro 3D+2D carregado")
	var data := View.p3_data()
	for part in data["partes"]:
		check(int(part["altura"]) <= 4096, "Parte %s com até 4096 px" % part["arquivo"])
	_same_pixels(data)
	var clips: Array = (View.live_data()["clips"] as Dictionary).keys()
	clips.append("walk_settle")
	for clip: String in clips:
		for direction: String in DIRS:
			var frame := View.sample_live(clip, direction, .4, 10.0, true)
			check(str(frame.get("arte", "")) == "3d2d", "%s %s desenhado em 3D+2D" % [clip, direction])
	for id: String in Data.load_data()["order"]:
		var def := Data.definition(id)
		var contact := Data.contact_time(def)
		var at := View.sample_live(id, "down_right", contact)
		check(bool(at.get("contact_pose", false)), "%s: no contato do JSON o quadro é o de contato do clipe" % id)
		var before := View.sample_live(id, "down_right", contact * .5)
		check(not bool(before.get("contact_pose", false)) and float(before["tempo_3d2d"]) < float(at["tempo_3d2d"]), "%s: antes do contato ainda é preparação" % id)
		var end := View.sample_live(id, "down_right", Data.duration(def))
		check(is_equal_approx(float(end["tempo_3d2d"]), float(data["clipes"][id]["eventos"]["fim"])), "%s: fim do golpe no fim do clipe" % id)
	check(View.sample_live("kneel", "down_right")["clipe_3d2d"] == "intro", "Ajoelhado usa o início da introdução")
	Arte3D2D.set_on("porteiro", false)
	check(not View.sample_live("charge", "down_right", .5).has("arte"), "--porteiro-antigo volta ao live v9")
	Arte3D2D.set_on("porteiro", true)
	print("PORTEIRO 3D2D CAMPANHA CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(1 if not failures.is_empty() else 0)


## As partes têm exatamente os pixels do atlas original em cada quadro (amostra de todos os clipes).
func _same_pixels(data: Dictionary) -> void:
	var original := Image.load_from_file(ProjectSettings.globalize_path(ORIGINAL))
	var parts: Array[Image] = []
	for part in data["partes"]:
		parts.append(Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/porteiro_3d2d_v1/" + str(part["arquivo"]))))
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.json"))
	var same := true
	for clip: String in source["clipes"]:
		for d in ["1", "5"]:
			var rows_a: Array = source["clipes"][clip]["direcoes"][d]
			var rows_b: Array = data["clipes"][clip]["direcoes"][d]
			for i in [0, rows_a.size() - 1]:
				var a: Array = rows_a[i]
				var b: Array = rows_b[i]
				var img_a := original.get_region(Rect2i(a[0], a[1], a[2], a[3]))
				var img_b := parts[int(b[6])].get_region(Rect2i(b[0], b[1], b[2], b[3]))
				same = same and img_a.get_data() == img_b.get_data() and a[4] == b[4] and a[5] == b[5]
	check(same, "Partes com os mesmos pixels e pivôs do atlas original")
