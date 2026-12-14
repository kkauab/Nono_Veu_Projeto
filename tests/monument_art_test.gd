extends SceneTree
## Monumentos 3D+2D maiores que a célula de 192 px (fase 1 da ampliação do Porto).
## Confirma o manifesto instalado, a colisão medida no Blender e a volta ao atlas v7 sem ele.
const Art = preload("res://scripts/world/port_art.gd")
var checks := 0
var failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	var installed := Art.big_manifest
	Art.big_manifest = "res://__sem_monumentos__.json"
	Art.reset_monuments()
	var before := Art.footprint("pillar")
	var before_light := Art.prop_extent("lighthouse")
	_check(before.size() >= 3 and Art.pivot_x("lighthouse") == 96, "Without a monument manifest the v7 atlas is used")
	Art.big_manifest = installed
	Art.reset_monuments()
	_check(FileAccess.file_exists(installed), "The monument manifest is installed")
	var extent := Art.prop_extent("lighthouse")
	_check(extent.y > before_light.y * 2.5, "The 3D+2D lighthouse is far taller than the v7 one (%s vs %s)" % [extent, before_light])
	_check(Art.pivot_x("lighthouse") == 224, "Large monuments keep their own pivot column")
	var line := Art.ground_line("lighthouse")
	var bottom := Art.art_bottom("lighthouse")
	_check(line.size() == 448 and bottom.size() == 448, "Ground lines are measured over the whole large canvas")
	var foot := Art.footprint("lighthouse")
	var box := Rect2(foot[0], Vector2.ZERO)
	for point in foot: box = box.expand(point)
	_check(foot.size() >= 3 and box.size.x > 120 and absf(box.get_center().x) < 40, "The large footprint is centred under the monument (%s)" % box)
	_check(Art.prop_extent("grand_obelisk").y > 150 and Art.footprint("grand_obelisk").size() >= 3, "The grand obelisk is its own kind")
	_check(Art.footprint("pillar") == before and Art.pivot_x("pillar") == 96, "Small pillars keep the v7 art")
	_check(Art.footprint("arch").size() >= 3 and Art.pivot_x("arch") == 96, "Props without a monument keep the v7 atlas")
	for kind in ["grand_temple", "grand_warehouse", "grand_arch", "lighthouse", "grand_obelisk"]:
		var feet := Art.big_foundations(kind)
		_check(not feet.is_empty() and Art.prop_extent(kind).y > 150, "%s has its art and a measured footprint" % kind)
		for polygon in feet:
			_check(polygon.size() >= 3 and Geometry2D.triangulate_polygon(polygon).size() > 0, "%s footprint is a valid polygon" % kind)
	_check(Art.big_foundations("grand_arch").size() == 2, "The grand arch keeps its passage open (one footprint per pier)")
	_check(Art.big_foundations("temple").is_empty() and Art.big_foundations("warehouse").is_empty(), "Generic temples and warehouses stay on v7")
	Art.big_manifest = "res://__sem_monumentos__.json"
	Art.reset_monuments()
	_check(Art.pivot_x("lighthouse") == 96 and Art.footprint("pillar") == before, "Without the manifest everything returns to the v7 art")
	Art.big_manifest = installed
	Art.reset_monuments()
	print("MONUMENT ART checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
