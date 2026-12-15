extends SceneTree
const Catalog = preload("res://scripts/economy/inventory_catalog.gd")
const Page = preload("res://scripts/ui/inventory_book_page.gd")
const Weapons := [preload("res://resources/weapons/khopesh.tres"), preload("res://resources/weapons/daggers.tres")]
var checks := 0
var failures: Array[String] = []

func _init() -> void: _run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var data := {"weapons": ["e01_khopesh_discipulo"], "equipped": "e01_khopesh_discipulo", "purchases": {}, "items": {}, "collected": [], "fragments": 0, "skills": [], "xp": 0, "coins": 0, "flags": {}}
	var initial := Catalog.entries(data, Weapons)
	_check(initial.size() == 1 and initial[0]["id"] == "e01_khopesh_discipulo", "A new inventory contains only the actually discovered weapon")
	_check(initial[0]["damage"] == 22 and is_equal_approx(initial[0]["interval"], .43) and initial[0]["range"] == 42, "Preview uses the real Khopesh tuning")
	_check(initial[0]["stats"].size() == 3, "Damage, interval and range each have a readable stat row")
	_check(initial[0]["equipped"], "Equipped state comes from the player's saved choice")
	data["purchases"] = {"pedra_amolar": 1, "tempera_khopesh": 1, "jarro_balsamo": 2, "mirra": 1}
	data["items"] = {"balsamo": 1}
	data["skills"] = ["vontade"]
	data["xp"] = 40
	var improved := Catalog.entries(data, Weapons)
	var upgraded := _entry(improved, "e01_khopesh_discipulo")
	var expected := 22 + int(preload("res://scripts/progression/skill_catalog.gd").effects(data["skills"])["damage_bonus"]) + 5
	_check(upgraded["damage"] == expected, "Weapon damage includes the actual skill and purchased sharpening bonuses")
	_check(_entry(improved, "jarro_balsamo")["stats"][0] == "Cargas: 1 / 2", "Balm preview reflects current charges, not purchased quantity alone")
	_check(_entry(improved, "jarro_balsamo")["stats"][1] == "Cura por carga: 55 de vida", "Myrrh healing is included in the actual balm stats")
	data["weapons"].append("l01_adagas_reverso")
	data["equipped"] = "l01_adagas_reverso"
	var both := Catalog.entries(data, Weapons)
	_check(Catalog.filtered(both, "Armas").size() == 2 and _entry(both, "l01_adagas_reverso")["equipped"], "Discovered daggers occupy a slot and can be the equipped preview")
	_check(_entry(both, "l01_adagas_reverso")["damage"] == 10 + int(preload("res://scripts/progression/skill_catalog.gd").effects(data["skills"])["damage_bonus"]) + 2, "Khopesh tempering is not incorrectly added to dagger damage")
	data["fragments"] = 3
	data["collected"] = ["quest_mirra", "quest_tenaz", "fisher_knot"]
	data["flags"] = {"seal_bells": true}
	var discoveries := Catalog.entries(data, Weapons)
	_check(Catalog.filtered(discoveries, "Fragmentos").size() == 1 and _entry(discoveries, "nous")["count"] == 3, "Only currently available Nous is shown as a counted resource")
	_check(Catalog.filtered(discoveries, "Chaves").size() == 4, "Only found quest objects and awakened seals become key slots")
	data["collected"].append_array(["quest_done_merit", "fisher_knot_shown"])
	var delivered := Catalog.entries(data, Weapons)
	_check(_entry(delivered, "quest_mirra").is_empty() and _entry(delivered, "fisher_knot").is_empty(), "Delivered quest objects no longer pretend to be carried")
	var before := JSON.stringify(data)
	Catalog.filtered(Catalog.entries(data, Weapons), "Itens")
	_check(JSON.stringify(data) == before, "Reading and filtering inventory never mutates progress or grants items")
	for icon in ["khopesh", "daggers", "jar", "tool", "chest", "map", "scroll", "cord", "fragment", "seal"]:
		var texture := Page.icon_texture(icon)
		_check(texture != null and texture.get_width() > 0, icon + " has a real game sprite or an existing HUD symbol")
	# Ícones v1: cada objeto tem o seu, em 32 px; as armas também têm 64 px na prévia.
	for icon in ["khopesh", "daggers", "balsamo", "mirra", "jarro_mirra", "pedra_amolar", "tempera", "tempera_khopesh", "tempera_adagas", "tenaz", "amuleto", "sandalias", "mapa", "pena", "escala", "cordao", "rede", "fragmento", "selo_voz", "selo_mare", "selo_ceu"]:
		var v1 := Page.icon_texture(icon)
		_check(v1 != null and v1.resource_path.begins_with(Page.ICONS_V1) and v1.get_width() == 32 and v1.get_height() == 32, icon + " uses its own 32 px v1 icon")
	for icon in ["khopesh", "daggers"]:
		var large := Page.icon_texture(icon, true)
		_check(large != null and large.resource_path.begins_with(Page.ICONS_V1) and large.get_width() == 64, icon + " has a 64 px preview")
	_check(Page.icon_texture("key_spear").resource_path == "res://assets/ui/icones_v1/armas/chave_lanca_32.png" and Page.icon_texture("key_spear", true).resource_path == "res://assets/ui/icones_v1/armas/chave_lanca.png", "The key-spear uses its v1 pixel icon, larger in the preview")
	var shown: Array[String] = []
	for entry in Catalog.entries({"weapons": ["e01_khopesh_discipulo"], "equipped": "e01_khopesh_discipulo", "purchases": {"jarro_balsamo": 1, "mirra": 1, "pedra_amolar": 1, "tempera_khopesh": 1, "mapa_rotas": 1, "amuleto_cornalina": 1, "sandalias_caravana": 1, "pena_bennu": 1}, "items": {}, "collected": ["quest_mirra", "quest_tenaz", "quest_escala", "fisher_knot", "isle_net"], "fragments": 2, "skills": [], "xp": 0, "coins": 0, "flags": {"seal_bells": true, "seal_water": true, "seal_stars": true}}, Weapons):
		shown.append(str(entry["icon"]))
		_check(Page.icon_texture(str(entry["icon"])) != null, str(entry["id"]) + " resolves its catalog icon")
	for icon in ["balsamo", "mirra", "pedra_amolar", "tempera_khopesh", "mapa", "amuleto", "sandalias", "pena", "jarro_mirra", "tenaz", "escala", "cordao", "rede", "selo_voz", "selo_mare", "selo_ceu", "fragmento"]:
		_check(icon in shown, "The catalog assigns the " + icon + " icon")
	var holder := Control.new()
	var slot_icon := Page._icon(holder, "balsamo", Rect2(5, 4, 42, 42), 4.0 / 3.0)
	_check(slot_icon.size == Vector2(32, 32) and slot_icon.position == Vector2(18, 17), "At 1280x720 a slot shows the 32 px icon at 1x, centred")
	var slot_weapon := Page._icon(holder, "khopesh", Rect2(5, 4, 42, 42), 4.0 / 3.0)
	_check(slot_weapon.texture.resource_path.ends_with("khopesh_discipulo_48.png") and slot_weapon.size == Vector2(48, 48), "At 1280x720 a weapon slot shows the centred 48 px weapon at 1x")
	for icon in ["khopesh", "daggers", "key_spear"]:
		var medium := Page.icon_for_side(icon, 56)
		_check(medium != null and medium.get_width() == 48 and medium.get_height() == 48, icon + " has a centred 48 px slot icon")
	var wide_icon := Page._icon(holder, "balsamo", Rect2(5, 4, 42, 42), 2.0)
	_check(wide_icon.size == Vector2(64, 64), "At 1920x1080 the same slot doubles the icon by whole pixels")
	var preview := Page._icon(holder, "khopesh", Rect2(593, 151, 174, 131), 4.0 / 3.0)
	_check(preview.texture.get_width() == 64 and preview.size == Vector2(128, 128), "The detail preview shows the 64 px weapon at 2x")
	var item_preview := Page._icon(holder, "balsamo", Rect2(593, 151, 174, 131), 4.0 / 3.0)
	_check(item_preview.size == preview.size, "Item and weapon previews have the same displayed size")
	holder.free()
	print("INVENTORY BOOK checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _entry(items: Array[Dictionary], id: String) -> Dictionary:
	for item in items:
		if item["id"] == id: return item
	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)
