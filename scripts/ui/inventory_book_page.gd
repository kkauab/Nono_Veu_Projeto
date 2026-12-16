extends RefCounted
const Catalog = preload("res://scripts/economy/inventory_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Style = preload("res://scripts/ui/notebook_style.gd")
static var _icons := {}
## Ícones v1: pixel art feita para o inventário (gerador em tools/icones_v1).
## Itens têm 32 px; armas têm 32 px na casa e 64 px na prévia ampliada.
const ICONS_V1 := "res://assets/ui/icones_v1/"
const ICON_FILES := {
	"khopesh": "armas/khopesh_discipulo_32", "daggers": "armas/adagas_discipulo_32",
	"balsamo": "itens/balsamo", "mirra": "itens/mirra", "jarro_mirra": "itens/jarro_mirra",
	"pedra_amolar": "itens/pedra_amolar", "tempera": "itens/tempera", "tenaz": "itens/tenaz",
	"tempera_khopesh": "itens/tempera_khopesh", "tempera_adagas": "itens/tempera_adagas",
	"amuleto": "itens/amuleto", "sandalias": "itens/sandalias", "mapa": "itens/mapa", "pena": "itens/pena",
	"escala": "itens/escala", "cordao": "itens/cordao", "rede": "itens/rede", "fragmento": "itens/fragmento",
	"selo_voz": "itens/selo_voz", "selo_mare": "itens/selo_mare", "selo_ceu": "itens/selo_ceu",
	"key_spear": "armas/chave_lanca_32",
	# Estágios II e III das famílias de armas (fase 3; tools/icones_v1/gerar_estagios_armas.py).
	"khopesh_bronze": "armas/khopesh_bronze_32", "khopesh_lendaria": "armas/khopesh_lendaria_32",
	"adagas_lapis": "armas/adagas_lapis_32", "adagas_nono_veu": "armas/adagas_nono_veu_32",
	# Glifos de inscrição (fase 4; tools/icones_v1/gerar_glifos.py), 16 px ampliados para 32.
	"glifo_sekhmet": "glifos/glifo_sekhmet_32", "glifo_hapi": "glifos/glifo_hapi_32",
	"glifo_thoth": "glifos/glifo_thoth_32", "glifo_apep": "glifos/glifo_apep_32",
	# Nomes anteriores continuam válidos para quem ainda os usa.
	"jar": "itens/jarro_mirra", "tool": "itens/tempera", "amulet": "itens/amuleto", "sandals": "itens/sandalias",
	"map": "itens/mapa", "feather": "itens/pena", "scroll": "itens/escala", "cord": "itens/cordao",
	"fragment": "itens/fragmento", "seal": "itens/selo_voz"
}
const LARGE_ICON_FILES := {"khopesh": "armas/khopesh_discipulo", "daggers": "armas/adagas_discipulo", "key_spear": "armas/chave_lanca",
	"khopesh_bronze": "armas/khopesh_bronze", "khopesh_lendaria": "armas/khopesh_lendaria", "adagas_lapis": "armas/adagas_lapis", "adagas_nono_veu": "armas/adagas_nono_veu"}
## Armas em 48 px, centradas pelo contorno: enchem a casa do inventário sem ficar num canto.
const MEDIUM_ICON_FILES := {"khopesh": "armas/khopesh_discipulo_48", "daggers": "armas/adagas_discipulo_48", "key_spear": "armas/chave_lanca_48",
	"khopesh_bronze": "armas/khopesh_bronze_48", "khopesh_lendaria": "armas/khopesh_lendaria_48", "adagas_lapis": "armas/adagas_lapis_48", "adagas_nono_veu": "armas/adagas_nono_veu_48"}

static func build(book: Control) -> void:
	var game = book.game
	var data: Dictionary = game.store.data
	var items := Catalog.entries(data, game.player.weapons)
	var filter := str(book.hud.get("_book_inventory_filter"))
	if filter not in Catalog.FILTERS: filter = "Todos"
	book.hud.set("_book_inventory_filter", filter)
	var visible := Catalog.filtered(items, filter)
	book.set_meta("inventory_entries", visible)
	book.set_meta("inventory_slots", {})
	book._label(book, "Inventário da travessia", Rect2(155, 82, 292, 42), 21, book.INK)
	book._label(book, "O que foi encontrado permanece na memória.", Rect2(155, 124, 292, 30), 11, book.FADED)
	for i in range(Catalog.FILTERS.size()):
		var category: String = Catalog.FILTERS[i]
		var action: Button = book._button(book, category, Rect2(155 + i * 59, 159, 56, 25), func(): _filter(book, category))
		action.name = "InventoryFilter_" + category
		action.add_theme_font_size_override("font_size", roundi(10 * book._ui_scale))
		Style.skin_button(action, "quiet" if category == filter else "ink")
	var scroll := ScrollContainer.new()
	scroll.name = "InventorySlotsScroll"
	scroll.position = Vector2(155, 195) * book._ui_scale
	scroll.size = Vector2(292, 229) * book._ui_scale
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	book._theme_scroll(scroll)
	book.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", roundi(6 * book._ui_scale))
	grid.add_theme_constant_override("v_separation", roundi(6 * book._ui_scale))
	scroll.add_child(grid)
	var slots: Dictionary = book.get_meta("inventory_slots")
	for i in range(maxi(20, ceili(visible.size() / 5.0) * 5)):
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(52, 52) * book._ui_scale
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		grid.add_child(slot)
		if i >= visible.size():
			slot.disabled = true
			_skin(slot, false, book, true)
			continue
		var entry: Dictionary = visible[i]
		var id: String = entry["id"]
		slot.name = "InventorySlot_" + id
		slot.tooltip_text = str(entry["name"])
		slot.pressed.connect(func(): select_item(book, id))
		slot.focus_entered.connect(func(): select_item(book, id))
		_icon(slot, str(entry["icon"]), Rect2(5, 4, 42, 42), book._ui_scale)
		if int(entry["count"]) > 1:
			var number: Label = book._label(slot, str(entry["count"]), Rect2(25, 32, 24, 17), 11, Style.INK)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if bool(entry.get("equipped", false)):
			book._label(slot, "◆", Rect2(3, 1, 14, 20), 9, Style.SEAL)
		slots[id] = slot
		_skin(slot, false, book)
	book._label(book, "%d óbolos" % Economy.coins(data), Rect2(155, 435, 154, 20), 12, book.FADED)
	book._label(book, "%d registros" % visible.size(), Rect2(336, 435, 111, 20), 11, book.FADED)
	var detail := Control.new()
	detail.name = "InventoryDetail"
	book.add_child(detail)
	var chosen := str(book.hud.get("_book_inventory_selected"))
	if not slots.has(chosen): chosen = "" if visible.is_empty() else str(visible[0]["id"])
	if chosen.is_empty():
		book._label(detail, "Ainda em branco", Rect2(523, 90, 314, 55), 24, book.INK)
		book._label(detail, "Nenhum objeto desta categoria foi encontrado. As descobertas da jornada ocuparão estes espaços.", Rect2(523, 191, 311, 166), 18, book.FADED)
	else:
		select_item(book, chosen)

static func _filter(book: Control, category: String) -> void:
	book.hud.set("_book_inventory_filter", category)
	book.hud._build_controls()

static func select_item(book: Control, id: String) -> void:
	var entries: Array = book.get_meta("inventory_entries", [])
	var selected := {}
	for entry in entries:
		if str(entry["id"]) == id: selected = entry; break
	if selected.is_empty(): return
	book.hud.set("_book_inventory_selected", id)
	book.set_meta("inventory_selected", selected)
	var slots: Dictionary = book.get_meta("inventory_slots", {})
	for key in slots: _skin(slots[key], key == id, book)
	var detail: Control = book.get_node("InventoryDetail")
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	book._label(detail, str(selected["category"]).to_upper(), Rect2(523, 77, 314, 18), 11, book.FADED)
	book._label(detail, selected["name"], Rect2(523, 100, 314, 51), 22, book.INK).name = "InventoryItemName"
	var heirloom: bool=selected.get("icon")=="key_spear"
	_icon(detail, str(selected["icon"]), Rect2(609,151,142,96) if heirloom else Rect2(593,151,174,131), book._ui_scale).name = "InventoryItemPreview"
	book._label(detail, selected["description"], Rect2(523,255,314,95) if heirloom else Rect2(523,289,314,61), 13 if heirloom else 14, book.INK).name = "InventoryItemDescription"
	var stats: Array = selected.get("stats", [])
	for i in range(mini(3, stats.size())):
		book._label(detail, str(stats[i]), Rect2(523, 355 + i * 19, 315, 20), 13, book.INK).name = "InventoryStat_%d" % i
	if selected["kind"] == "weapon":
		book._label(detail, selected["power"], Rect2(523, 415, 314, 20), 11, book.FADED)
		var equipped := bool(selected.get("equipped", false))
		var equip: Button = book._button(detail, "Equipada" if equipped else "Equipar", Rect2(523, 433, 309, 28), func(): _equip(book, selected))
		equip.name = "InventoryEquip"
		equip.disabled = equipped
		equip.add_theme_font_size_override("font_size", roundi(13 * book._ui_scale))
		Style.skin_button(equip, "ink" if equipped else "seal")
	else:
		book._label(detail, selected.get("note", ""), Rect2(523, 433, 309, 27), 12, book.FADED)

static func _equip(book: Control, selected: Dictionary) -> void:
	var game = book.game
	if game.player.equip_weapon(int(selected["weapon_index"])):
		game.store.data["equipped"] = str(selected["id"])
		if game.has_method("_stats_changed"): game.call("_stats_changed")
		elif game.has_method("_apply_upgrades"): game.call("_apply_upgrades", false)
		if game.has_method("_save"): game.call("_save")
		book.hud._build_controls()

static func _skin(button: Button, selected: bool, book: Control, empty: bool = false) -> void:
	# Casas do inventário: papel mais fundo com moldura de tinta; a escolhida ganha borda de lacre.
	var normal := Style.box(Color(.31, .24, .14, .06) if empty else Color(.42, .30, .15, .16), Color(.34, .26, .16, .22) if empty else Style.RULE, 1, 1 if empty else 2)
	if selected:
		normal.border_color = Style.SEAL
		normal.set_border_width_all(2)
		normal.bg_color = Color(.42, .30, .15, .26)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("disabled", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = Style.SEAL if selected else Color("5e4423")
	hover.bg_color = Color(.48, .32, .13, .28)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_font_override("font", book.hud.title_font)
	button.add_theme_color_override("font_color", Style.INK)

static func _icon(parent: Node, id: String, rect: Rect2, factor: float) -> TextureRect:
	var view := TextureRect.new()
	view.position = rect.position * factor
	view.size = rect.size * factor
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A prévia grande usa a arma em 64 px quando ela cabe inteira; a casa, a de 48 px.
	view.texture = icon_for_side(id, minf(rect.size.x, rect.size.y) * factor)
	if view.texture != null and view.texture.resource_path.ends_with(".svg"):
		view.self_modulate = Color(.42, .30, .18)
	# Na prévia, itens (32 px) e armas (64 px) chegam ao mesmo tamanho: 96 unidades.
	fit_pixel_icon(view, Rect2(rect.position * factor, rect.size * factor), 96.0 * factor)
	parent.add_child(view)
	return view

## Ícones v1 só crescem em múltiplos inteiros, centrados na área: os pixels
## ficam todos do mesmo tamanho. Outras texturas mantêm o ajuste proporcional.
static func fit_pixel_icon(view: TextureRect, area: Rect2, max_side: float = INF) -> void:
	var texture := view.texture
	if texture == null or not texture.resource_path.begins_with(ICONS_V1): return
	var native := Vector2(texture.get_width(), texture.get_height())
	var room := Vector2(minf(area.size.x, max_side), minf(area.size.y, max_side))
	var scale := floorf(minf(room.x / native.x, room.y / native.y))
	if scale < 1.0: return
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.size = native * scale
	view.position = (area.position + (area.size - view.size) * .5).floor()

## Versão do ícone que melhor preenche um lado de `side` pixels de tela.
static func icon_for_side(id: String, side: float) -> Texture2D:
	if side >= 64.0: return icon_texture(id, true)
	if side >= 48.0 and MEDIUM_ICON_FILES.has(id):
		var path: String = ICONS_V1 + MEDIUM_ICON_FILES[id] + ".png"
		if not _icons.has(path) and ResourceLoader.exists(path): _icons[path] = load(path) as Texture2D
		if _icons.has(path): return _icons[path]
	return icon_texture(id)

static func icon_texture(id: String, large: bool = false) -> Texture2D:
	var file: String = str(LARGE_ICON_FILES.get(id, "")) if large else ""
	if file.is_empty(): file = str(ICON_FILES.get(id, ""))
	if not file.is_empty():
		var key := "v1:" + file
		if _icons.has(key): return _icons[key]
		var v1_path := ICONS_V1 + file + ".png"
		if ResourceLoader.exists(v1_path):
			_icons[key] = load(v1_path) as Texture2D
			return _icons[key]
	if _icons.has(id): return _icons[id]
	if id=="key_spear":
		_icons[id]=load("res://assets/ui/gatekeeper_key_spear.png") as Texture2D
		return _icons[id]
	if id in ["khopesh", "daggers"]:
		# These isolated equipment cels are the blades actually drawn in Senu's
		# hands. Cropping alpha keeps the game pixels, rather than enlarging SVG UI art.
		var equipment_plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/senu_shared_v6_manifest.json"))
		var category := "espada" if id == "khopesh" else "leve"
		var equipment: Dictionary = equipment_plan["equipment"][category]
		var values: Array = equipment_plan["frame_regions"][int(equipment["frame"])]
		var frame_region := Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3]))
		var equipment_atlas: Texture2D = load(str(equipment_plan["texture"])) as Texture2D
		var equipment_image := equipment_atlas.get_image()
		if equipment_image.is_compressed(): equipment_image.decompress()
		var blade_bounds := equipment_image.get_region(frame_region).get_used_rect()
		var blade := AtlasTexture.new()
		blade.atlas = equipment_atlas
		blade.region = Rect2(frame_region.position + blade_bounds.position, blade_bounds.size)
		blade.filter_clip = true
		_icons[id] = blade
		return blade
	# Reuse the same sprite frames that appear in the port and its interiors.
	var atlas_names := {"jar": "amphora", "tool": "anvil", "chest": "chest_closed", "map": "easel", "scroll": "easel", "cord": "cords"}
	if atlas_names.has(id):
		var manifest_path := "res://assets/world/interiors_v4_manifest.json"
		if FileAccess.file_exists(manifest_path):
			var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
			var entry: Dictionary = plan["sprites"].get(atlas_names[id], {})
			if not entry.is_empty():
				var atlas: Texture2D = load(str(plan["texture"])) as Texture2D
				var frame := int(entry["frames"][0])
				var columns := int(plan["columns"])
				var cell := Vector2i(int(plan["canvas"][0]), int(plan["canvas"][1]))
				var origin := Vector2i(frame % columns, frame / columns) * cell
				var image := atlas.get_image()
				if image.is_compressed(): image.decompress()
				var used := image.get_region(Rect2i(origin, cell)).get_used_rect()
				var result := AtlasTexture.new()
				result.atlas = atlas
				result.region = Rect2(origin + used.position, used.size)
				_icons[id] = result
				return result
	# These UI symbols already belong to the game; no new illustrated item style.
	var symbol := "hud_diamond.svg" if id in ["fragment", "seal", "amulet"] else "hud_inventory.svg"
	_icons[id] = load("res://assets/ui/" + symbol) as Texture2D
	return _icons[id]
