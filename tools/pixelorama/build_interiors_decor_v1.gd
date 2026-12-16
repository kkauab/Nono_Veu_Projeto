extends SceneTree

## Gera as peças de detalhe dos interiores (Gustavo, 14/12/2026): móveis de chão e
## peças de parede já inclinadas para a parede esquerda (_l) ou direita (_r).
## Saída: projeto nativo do Pixelorama 1.2.3 (formato 7) em
## art/pixelorama/interiors_decor_v1/, o atlas assets/world/interiors_decor_v1.png e o
## manifesto com o mesmo contrato de interiors_v4 (ground_base, painted_columns).
## Um pixel da fonte é um pixel do mundo; contorno escuro e paleta do Porto v7.
##
## Rodar: Godot --headless --path . --script res://tools/pixelorama/build_interiors_decor_v1.gd
## Opcional: -- --preview grava qa/interiors_decor_v1_preview.png ampliado 3×.
## Reconstruir substitui os cels do .pxo: preserve antes as edições manuais.

const CELL := Vector2i(128, 144)
const PIVOT := Vector2i(64, 112)
const COLUMNS := 8
const OUT_DIR := "res://art/pixelorama/interiors_decor_v1"
const PXO := OUT_DIR + "/interiors_decor_v1.pxo"
const PLAN := OUT_DIR + "/export_plan.json"
const TEXTURE := "res://assets/world/interiors_decor_v1.png"
const MANIFEST := "res://assets/world/interiors_decor_v1_manifest.json"
const PAL := {
	"ink": "14252c", "night": "1e343a", "slate": "2b4449", "sea": "3c5659", "moss": "526765",
	"sage": "6d7b70", "lichen": "8c9380", "bone": "b4b298", "linen": "dbcfaa", "cream": "eee0ba",
	"charcoal": "343b38", "stone_dark": "4b5553", "stone": "646b60", "stone_light": "81816e",
	"sand_dark": "a09a7e", "sand": "bdad89", "umber": "332e28", "wood_dark": "4b3b2d",
	"wood": "674d34", "wood_light": "846443", "tan": "a27d50", "gold_dark": "c39e65",
	"gold": "e0bd7e", "teal_dark": "1f444b", "teal": "2c5b61", "teal_light": "3e7373",
	"jade": "609087", "olive_dark": "5a623e", "olive": "7d8051", "olive_light": "a49e66",
	"rust": "be733a", "flame": "e69d4a", "glow": "f5cc76",
	# Bronze, couro, barro, carvão e minério de cobre da forja.
	"bronze_dark": "6e4a2c", "bronze": "9c6a3a", "bronze_light": "c99256", "bronze_shine": "e8c08a",
	"leather_dark": "45301f", "leather": "6b4630", "leather_light": "8d6243",
	"clay_dark": "6a3f27", "clay": "8a5332", "clay_light": "a96d45",
	"soot": "1b1d1c", "coal_light": "4a4d4a", "malachite": "3f7f66", "malachite_light": "6fa889",
	"lapis": "2d4f7c", "sky": "f3e7c4"
}

## Peças de chão: tamanho da base em tiles (x, y). As de parede não têm base.
const FLOOR := {
	"bellows": Vector2(.9, .5), "ingots": Vector2(.85, .6), "crucible": Vector2(.5, .5),
	"workbench": Vector2(1.8, .55), "ore_basket": Vector2(.5, .5), "charcoal_sacks": Vector2(.9, .6),
	# Casa da Guarda.
	"spear_rack": Vector2(1.1, .3), "water_jar": Vector2(.5, .5), "senet": Vector2(.8, .5), "mats": Vector2(.9, .45),
	# Empório de Merit.
	"incense": Vector2(.4, .4), "mortar": Vector2(.5, .5), "spice_baskets": Vector2(1.0, .5), "lotus_basin": Vector2(.7, .5),
	# Tenda de Adiam.
	"waterskins": Vector2(.7, .45), "cushions": Vector2(1.0, .6), "bales": Vector2(.9, .6), "salt_slabs": Vector2(.8, .4),
	# Mercado das Cinzas: Depósito das Cargas Sem Dono e Casa de Pesagem (15/12/2026).
	"amphora_rack": Vector2(2.0, .5), "crate_stack": Vector2(.9, .7), "sealed_jars": Vector2(.9, .55), "rope_coils": Vector2(.8, .5),
	"grain_sacks": Vector2(1.0, .6), "great_balance": Vector2(.7, .7), "weights_table": Vector2(1.3, .55), "scribe_desk": Vector2(1.0, .55),
	# Sacristia das Oferendas, Salgadeira e Armazém do Cobre (15/12/2026). A naos tem
	# frente decorada: as costas usam a mesma base.
	"offering_table": Vector2(.82, .52), "naos": Vector2(.8, .5), "naos_back": Vector2(.8, .5), "lamp_stand": Vector2(.35, .35),
	"salting_vat": Vector2(1.4, .7), "fish_rack": Vector2(1.2, .35), "salt_heap": Vector2(.9, .7), "fish_baskets": Vector2(.8, .5),
	"anchor_stones": Vector2(.9, .55), "oars_rack": Vector2(1.2, .3), "copper_vessels": Vector2(.8, .6)
}
## Peças sem o contorno escuro: riscos na própria parede.
const NO_OUTLINE := ["tally_r"]
## Costas das peças v4 com frente decorada, para a sala girada (house_view.gd):
## mesma base da peça original, copiada do manifesto v4.
const V4_MANIFEST := "res://assets/world/interiors_v4_manifest.json"
const BACKS := {"shelf_a_back": "shelf_a", "shelf_b_back": "shelf_b", "furnace_back": "furnace", "rack_back": "rack", "counter_back": "counter", "easel_back": "easel"}

var _img: Image
var _frames: Array[Image] = []
var _sprites := {}
var _v4: Dictionary = {}


func _init() -> void:
	_v4 = JSON.parse_string(FileAccess.get_file_as_string(V4_MANIFEST))
	_build_all()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_finish_sprites()
	_write_pxo()
	_write_plan()
	_write_atlas()
	if "--preview" in OS.get_cmdline_user_args():
		_write_preview()
	print("INTERIORS_DECOR_V1 frames=%d sprites=%d pxo=%s" % [_frames.size(), _sprites.size(), ProjectSettings.globalize_path(PXO)])
	quit()


func _build_all() -> void:
	for pumped in [false, true]:
		_begin()
		_bellows(pumped)
		_outline()
		_end("bellows")
	_sprites["bellows"]["fps"] = 2.5
	_sprites["bellows"]["sequence"] = [0, 1]
	for bright in [false, true]:
		_begin()
		_crucible(bright)
		_outline()
		_end("crucible")
	_sprites["crucible"]["fps"] = 3.0
	_sprites["crucible"]["sequence"] = [0, 1, 0, 0, 1]
	for piece in ["ingots", "workbench", "ore_basket", "charcoal_sacks", "tools_board_l", "shelf_molds_r", "window_l", "window_r", "djed_relief_r"]:
		_begin()
		call("_" + piece)
		_outline()
		_end(piece)
	# Casa da Guarda, Empório de Merit e Tenda de Adiam vêm depois: os quadros da
	# Forja mantêm os mesmos índices.
	for phase in range(3):
		_begin()
		_incense(phase)
		_outline()
		_incense_smoke(phase)
		_end("incense")
	_sprites["incense"]["fps"] = 4.0
	_sprites["incense"]["sequence"] = [0, 1, 2]
	for piece in ["spear_rack", "water_jar", "senet", "mats", "cloak_pegs_l", "tally_r", "patrol_map_r",
			"mortar", "spice_baskets", "lotus_basin", "herbs_l", "nefertem_r",
			"waterskins", "cushions", "bales", "salt_slabs", "kilim_r", "tack_l", "flap_l",
			# Sala girada: costas das peças v4 e as paredes que ficavam na frente.
			"shelf_a_back", "shelf_b_back", "furnace_back", "rack_back", "counter_back", "easel_back",
			"khopesh_pair_r", "bow_quiver_l", "blades_board_r", "perfume_niche_r", "recipe_scrolls_l", "route_hide_r", "amulet_strings_l",
			# Mercado das Cinzas (15/12/2026): os dois armazéns que passaram a abrir.
			"amphora_rack", "crate_stack", "sealed_jars", "rope_coils", "grain_sacks", "seal_tags_l", "manifest_board_r",
			"great_balance", "weights_table", "scribe_desk", "thoth_relief_l", "weighing_scene_r", "tariff_tablet_l", "cubit_rods_r"]:
		_begin()
		call("_" + piece)
		if piece not in NO_OUTLINE:
			_outline()
		_end(piece)
	# Os três armazéns restantes (15/12/2026). O lampadário pisca em dois quadros; a
	# chama vem depois do contorno, como a fumaça do incenso.
	for phase in range(2):
		_begin()
		_lamp_stand()
		_outline()
		_lamp_flame(phase)
		_end("lamp_stand")
	_sprites["lamp_stand"]["fps"] = 3.0
	_sprites["lamp_stand"]["sequence"] = [0, 1, 0, 1, 1]
	for piece in ["offering_table", "naos", "naos_back", "ptah_relief_r", "vestment_pegs_l",
			"salting_vat", "fish_rack", "salt_heap", "fish_baskets", "dried_fish_l", "salt_tools_r",
			"anchor_stones", "oars_rack", "copper_vessels", "ship_relief_r", "net_hooks_l"]:
		_begin()
		call("_" + piece)
		_outline()
		_end(piece)


# --- Peças de chão ------------------------------------------------------------

## Fole de potes egípcio: dois potes de barro com couro por cima, pisados em
## alternância; os cordões sobem até a mão do ferreiro e os canos de junco
## levam o ar ao fogo (para a direita, onde fica a boca do forno).
func _bellows(pumped: bool) -> void:
	for pot in [[Vector2(-9, -1), pumped], [Vector2(7, 3), not pumped]]:
		var base: Vector2 = pot[0]
		var raised: bool = pot[1]
		# Cano de junco sai da barriga do pote em direção ao bocal.
		_thick_line(base + Vector2(5, -4), Vector2(21, -9), "tan", "wood_dark")
		_lathe(base, [[0, 5], [-3, 8], [-6, 8], [-8, 7]], ["clay_light", "clay", "clay_dark"], 11)
		var rim := base + Vector2(0, -8)
		_ellipse(rim, 7, 3, "leather_dark")
		if raised:
			_ellipse(rim + Vector2(0, -2), 6, 3, "leather")
			_ellipse(rim + Vector2(-1, -3), 3, 1, "leather_light")
		else:
			_ellipse(rim + Vector2(0, 0), 5, 2, "leather")
			_ellipse(rim + Vector2(0, 1), 3, 1, "leather_dark")
		# Cordão até a mão; mais curto quando puxado.
		var top := rim + Vector2(0, -13 if raised else -10)
		_line(rim + Vector2(0, -3 if raised else -1), top, "tan")
		_px(roundi(top.x) - 1, roundi(top.y) - 1, "tan")
		_px(roundi(top.x) + 1, roundi(top.y) - 1, "tan")
		_px(roundi(top.x), roundi(top.y) - 2, "tan")
	# Bocal de barro onde os canos se juntam.
	_lathe(Vector2(23, -6), [[0, 2], [-4, 3], [-6, 2]], ["clay_light", "clay", "clay_dark"], 3)
	_px(25, -10, "soot")


## Lingotes de cobre em "pele de boi" (quatro pontas), empilhados num estrado.
func _ingots() -> void:
	var lid := _box(.85, .6, 3, "wood_light", "wood", "wood_dark")
	for row in range(1, 3):
		_line(lid[3].lerp(lid[0], row / 3.0), lid[2].lerp(lid[1], row / 3.0), "wood")
	# Duas pilhas lado a lado, quatro camadas cruzadas cada.
	for stack in [Vector2(-.18, 0), Vector2(.2, .02)]:
		var height := 3.0
		for layer in range(4 if stack.x < 0 else 3):
			_oxhide(stack, height, layer % 2 == 1, layer + int(stack.x * 10))
			height += 3.0


func _oxhide(center: Vector2, height: float, turned: bool, seed: int) -> void:
	var shape := [Vector2(-.2, -.13), Vector2(0, -.09), Vector2(.2, -.13), Vector2(.16, 0), Vector2(.2, .13), Vector2(0, .09), Vector2(-.2, .13), Vector2(-.16, 0)]
	var top := []
	var bottom := []
	for point: Vector2 in shape:
		var local := Vector2(point.y, point.x) if turned else point
		top.append(_iso(center.x + local.x, center.y + local.y) + Vector2(0, -height - 2))
		bottom.append(_iso(center.x + local.x, center.y + local.y) + Vector2(0, -height))
	# Espessura do lingote: a lateral mais escura separa as camadas.
	for index in range(top.size()):
		var next := (index + 1) % top.size()
		_poly([bottom[index], bottom[next], top[next], top[index]], "bronze_dark")
	_tex_poly(top, ["bronze", "bronze", "bronze_light"], seed)
	# Bordas de trás mais claras (luz de cima) e um ponto de pátina verde.
	for index in [7, 0, 1]:
		_line(top[index], top[(index + 1) % top.size()], "bronze_shine")
	var middle: Vector2 = (top[1] + top[5]) * .5
	_pxv(middle + Vector2(2 if turned else -2, 0), "malachite")


## Cadinho de barro sobre um pedestal de pedra com brasas; o metal pisca.
func _crucible(bright: bool) -> void:
	var lid := _box(.45, .45, 7, "stone_light", "stone", "stone_dark")
	_tex_poly([lid[0], lid[1], lid[2], lid[3]], ["charcoal", "soot", "coal_light"], 3)
	for ember in [Vector2(-5, -8), Vector2(2, -9), Vector2(5, -7), Vector2(-1, -6)]:
		_pxv(ember, "rust" if bright else "flame")
	# Abertura das brasas na face da frente.
	var front := _iso(0, .225)
	_rect(roundi(front.x) - 9, roundi(front.y) - 5, 4, 3, "soot")
	_px(roundi(front.x) - 8, roundi(front.y) - 4, "flame" if bright else "rust")
	_lathe(Vector2(0, -7), [[0, 3], [-4, 5], [-8, 6], [-10, 6]], ["clay_light", "clay", "clay_dark"], 5)
	_ellipse(Vector2(0, -17), 6, 3, "clay_dark")
	_ellipse(Vector2(0, -17), 5, 2, "glow" if bright else "flame")
	_ellipse(Vector2(-1, -17), 2, 1, "sky" if bright else "glow")
	if bright:
		_px(2, -22, "glow")
		_px(-3, -24, "flame")
	# Tenaz encostada no pedestal.
	_line(Vector2(10, 2), Vector2(4, -15), "bronze_dark")
	_line(Vector2(11, 2), Vector2(6, -15), "bronze")
	_px(3, -16, "bronze_dark")
	_px(7, -16, "bronze_dark")


## Bancada longa com molde de pedra, machado fundido, martelo, cinzel, tenaz e jarra.
func _workbench() -> void:
	var lid := _box(1.8, .55, 15, "wood_light", "wood", "wood_dark")
	# Tábuas do tampo, ao longo do comprimento.
	for row in range(1, 3):
		_line(lid[3].lerp(lid[0], row / 3.0), lid[2].lerp(lid[1], row / 3.0), "wood")
	_line(lid[3], lid[2], "tan")
	# Vão entre as pernas na face longa, com uma prateleira baixa.
	var d := _iso(-.9, .275)
	var c := _iso(.9, .275)
	_poly([_face(d, c, .1, 3), _face(d, c, .9, 3), _face(d, c, .9, 12), _face(d, c, .1, 12)], "umber")
	_line(_face(d, c, .1, 6), _face(d, c, .9, 6), "wood_dark")
	_lathe(_face(d, c, .3, 6), [[0, 2], [-3, 3], [-5, 2]], ["clay_light", "clay", "clay_dark"], 2)
	_lathe(_face(d, c, .38, 6), [[0, 2], [-4, 3], [-6, 2]], ["clay_light", "clay", "clay_dark"], 4)
	# Molde de pedra com a cavidade de um machado.
	var mold := _top_box(Vector2(-.5, 0), Vector2(.42, .3), 15, 3, ["stone_light", "stone", "stone_dark"])
	var cavity: Vector2 = (mold[0] + mold[2]) * .5
	_poly([cavity + Vector2(-4, 0), cavity + Vector2(-1, -2), cavity + Vector2(4, -1), cavity + Vector2(4, 1), cavity + Vector2(-1, 2)], "soot")
	_px(roundi(cavity.x) + 3, roundi(cavity.y), "charcoal")
	# Machado recém-fundido, ainda com rebarba.
	var axe := _iso(-.08, .05) + Vector2(0, -16)
	_poly([axe + Vector2(-4, 0), axe + Vector2(0, -3), axe + Vector2(5, -2), axe + Vector2(5, 1), axe + Vector2(0, 2)], "bronze")
	_line(axe + Vector2(0, -3), axe + Vector2(5, -2), "bronze_shine")
	_px(roundi(axe.x) + 5, roundi(axe.y), "bronze_light")
	# Martelo de pedra com cabo de madeira.
	var grip := _iso(.25, .12) + Vector2(0, -16)
	var head := _iso(.55, -.08) + Vector2(0, -16)
	_line(grip, head, "wood_light")
	_line(grip + Vector2(0, 1), head + Vector2(0, 1), "wood_dark")
	_rect(roundi(head.x) - 1, roundi(head.y) - 3, 5, 4, "stone_dark")
	_rect(roundi(head.x) - 1, roundi(head.y) - 3, 5, 1, "stone_light")
	# Cinzel e tenaz.
	var chisel := _iso(.15, -.15) + Vector2(0, -16)
	_line(chisel, chisel + Vector2(7, 3), "bronze_light")
	_line(chisel + Vector2(-2, -1), chisel, "wood")
	var tongs := _iso(.72, .1) + Vector2(0, -16)
	_line(tongs, tongs + Vector2(10, -4), "bronze_dark")
	_line(tongs + Vector2(1, 1), tongs + Vector2(11, -2), "bronze")
	# Jarra de água para a têmpera.
	_lathe(_iso(.78, -.14) + Vector2(0, -15), [[0, 2], [-3, 3], [-7, 2], [-8, 2]], ["clay_light", "clay", "clay_dark"], 6)


## Cesto de vime com minério de cobre: malaquita verde e pedras avermelhadas.
func _ore_basket() -> void:
	for row in range(14):
		var y := -row
		var half := roundi(lerpf(8, 11, row / 13.0))
		for x in range(-half, half + 1):
			var weave := posmod(x + (row / 2) * 2, 4) < 2
			var tone := "wood_light" if weave else "tan"
			if x > half - 4: tone = "wood" if weave else "wood_light"
			if x < -half + 3: tone = "tan" if weave else "gold_dark"
			if row % 2 == 1 and weave: tone = "wood"
			if row == 0: tone = "wood_dark"
			_px(x, y, tone)
	_ellipse(Vector2(0, -13), 11, 5, "wood_dark")
	var heap := [[Vector2(-6, -15), "malachite"], [Vector2(-1, -16), "malachite_light"], [Vector2(4, -14), "rust"], [Vector2(-2, -13), "clay_dark"],
		[Vector2(7, -15), "malachite"], [Vector2(-7, -12), "rust"], [Vector2(1, -19), "malachite"], [Vector2(-3, -18), "jade"], [Vector2(4, -18), "clay"],
		[Vector2(2, -13), "malachite"], [Vector2(-5, -16), "clay"], [Vector2(6, -12), "jade"]]
	for chunk in heap:
		var at: Vector2 = chunk[0]
		_rect(roundi(at.x) - 2, roundi(at.y) - 1, 4, 3, chunk[1])
		_px(roundi(at.x) - 2, roundi(at.y) - 1, "malachite_light" if chunk[1] in ["malachite", "jade"] else "flame")
		_px(roundi(at.x) + 1, roundi(at.y) + 1, "teal_dark" if chunk[1] in ["malachite", "jade"] else "clay_dark")
	_ellipse(Vector2(0, -13), 11, 5, "wood_light", true, true)
	# Pedras que caíram do cesto.
	_rect(13, -1, 4, 3, "malachite")
	_px(13, -1, "malachite_light")
	_rect(17, 2, 3, 2, "rust")


## Dois sacos de carvão; o da frente tombou e derrama pelo chão.
func _charcoal_sacks() -> void:
	# Saco em pé, de pano grosso, amarrado na boca.
	var back := Vector2(-6, -1)
	var body := [back + Vector2(-10, 0), back + Vector2(-11, -8), back + Vector2(-8, -16), back + Vector2(-3, -19), back + Vector2(3, -19), back + Vector2(8, -16), back + Vector2(10, -8), back + Vector2(9, 0), back + Vector2(0, 2)]
	_tex_poly(body, ["tan", "tan", "gold_dark", "wood_light"], 11)
	_poly([back + Vector2(3, 1), back + Vector2(5, -18), back + Vector2(8, -16), back + Vector2(10, -8), back + Vector2(9, 0)], "wood_light")
	_line(back + Vector2(-8, -15), back + Vector2(-9, -6), "gold_dark")
	_line(back + Vector2(-5, -10), back + Vector2(-1, -14), "wood_light")
	_line(back + Vector2(-3, -6), back + Vector2(2, -9), "wood_light")
	# Gola franzida e cordão.
	_poly([back + Vector2(-4, -19), back + Vector2(-2, -23), back + Vector2(2, -23), back + Vector2(4, -19)], "tan")
	_line(back + Vector2(-4, -20), back + Vector2(4, -20), "wood_dark")
	_px(roundi(back.x) + 5, roundi(back.y) - 19, "wood_dark")
	_px(roundi(back.x) + 6, roundi(back.y) - 18, "wood_dark")
	# Saco tombado, boca aberta para a esquerda, derramando carvão.
	var front := Vector2(8, 4)
	var lying := [front + Vector2(-7, 0), front + Vector2(-9, -6), front + Vector2(-5, -11), front + Vector2(6, -10), front + Vector2(11, -5), front + Vector2(9, 0), front + Vector2(0, 2)]
	_tex_poly(lying, ["tan", "tan", "gold_dark", "wood_light"], 17)
	_poly([front + Vector2(3, 1), front + Vector2(6, -10), front + Vector2(11, -5), front + Vector2(9, 0)], "wood_light")
	_ellipse(front + Vector2(-7, -5), 3, 5, "soot")
	_px(roundi(front.x) - 8, roundi(front.y) - 7, "coal_light")
	var spill := [Vector2(-12, 1), Vector2(-15, 3), Vector2(-11, 4), Vector2(-18, 2), Vector2(-14, 6), Vector2(-21, 5), Vector2(-9, 2), Vector2(-17, 7)]
	for lump in spill:
		var at: Vector2 = front + lump
		_rect(roundi(at.x), roundi(at.y), 3, 2, "soot")
		_px(roundi(at.x), roundi(at.y), "coal_light")


# --- Peças de parede ----------------------------------------------------------
# w(s, h): s em tiles ao longo da parede (para a frente da sala), h em pixels acima
# do chão. Parede esquerda desce para a esquerda; parede direita, para a direita.

func _wl(s: float, h: float) -> Vector2:
	return Vector2(-32.0 * s, 16.0 * s - h)


func _wr(s: float, h: float) -> Vector2:
	return Vector2(32.0 * s, 16.0 * s - h)


## Quadro de ferramentas da parede esquerda: tenaz, martelo, cinzel, serra e lima.
func _tools_board_l() -> void:
	# Tábua escura, para o bronze e a pedra das ferramentas aparecerem.
	var board := [_wl(-.62, 16), _wl(.62, 16), _wl(.62, 42), _wl(-.62, 42)]
	_tex_poly(board, ["wood_dark", "wood_dark", "umber", "wood"], 21)
	for h in [24, 33]:
		_line(_wl(-.62, h), _wl(.62, h), "umber")
	_line(_wl(-.62, 42), _wl(.62, 42), "wood_light")
	_line(_wl(-.62, 16), _wl(.62, 16), "wood")
	var pegs := [-.46, -.22, .02, .26, .48]
	for s in pegs:
		var peg := _wl(s, 39)
		_rect(roundi(peg.x) - 1, roundi(peg.y), 2, 2, "tan")
		_px(roundi(peg.x) - 1, roundi(peg.y), "gold_dark")
	# Tenaz de bronze, as duas hastes abertas embaixo.
	var a := _wl(-.46, 38)
	_line(a + Vector2(-1, 1), a + Vector2(-3, 20), "bronze_light")
	_line(a + Vector2(1, 1), a + Vector2(3, 20), "bronze_shine")
	_line(a + Vector2(-3, 20), a + Vector2(-1, 22), "bronze_light")
	_line(a + Vector2(3, 20), a + Vector2(1, 22), "bronze_shine")
	_rect(roundi(a.x) - 1, roundi(a.y) + 4, 3, 2, "bronze")
	# Martelo de pedra pendurado pelo cabo.
	var b := _wl(-.22, 38)
	_line(b + Vector2(0, 1), b + Vector2(0, 14), "tan")
	_line(b + Vector2(1, 2), b + Vector2(1, 14), "wood_light")
	_poly([b + Vector2(-4, 14), b + Vector2(5, 14), b + Vector2(5, 20), b + Vector2(-4, 20)], "stone")
	_line(b + Vector2(-4, 14), b + Vector2(5, 14), "stone_light")
	_line(b + Vector2(-4, 15), b + Vector2(-4, 20), "stone_light")
	_line(b + Vector2(5, 15), b + Vector2(5, 20), "stone_dark")
	# Cinzel com cabo de madeira.
	var c := _wl(.02, 38)
	_rect(roundi(c.x) - 1, roundi(c.y) + 1, 3, 5, "wood_light")
	_line(c + Vector2(0, 6), c + Vector2(0, 16), "bronze_shine")
	_line(c + Vector2(1, 6), c + Vector2(1, 15), "bronze")
	# Serra de bronze com dentes.
	var d := _wl(.26, 38)
	_rect(roundi(d.x) - 1, roundi(d.y) + 1, 4, 5, "wood_light")
	_poly([d + Vector2(-2, 6), d + Vector2(3, 6), d + Vector2(4, 22), d + Vector2(-1, 22)], "bronze_light")
	_line(d + Vector2(3, 6), d + Vector2(4, 22), "bronze_shine")
	for tooth in range(7, 22, 2):
		_px(roundi(d.x) - 2, roundi(d.y) + tooth, "bronze")
	# Lima de pedra.
	var e := _wl(.48, 38)
	_line(e + Vector2(0, 1), e + Vector2(0, 13), "stone_light")
	_line(e + Vector2(1, 2), e + Vector2(1, 13), "stone")


## Prateleira na parede direita com moldes de barro, estatueta de Ptah e potes.
func _shelf_molds_r() -> void:
	var depth := Vector2(-32, 16) * .16
	var h := 30.0
	# Mãos-francesas sob a tábua.
	for s in [-.45, .45]:
		_poly([_wr(s, h), _wr(s, h - 7), _wr(s, h) + depth * .7], "wood_dark")
	var top := [_wr(-.6, h), _wr(.6, h), _wr(.6, h) + depth, _wr(-.6, h) + depth]
	_poly(top, "wood")
	_poly([_wr(-.6, h) + depth, _wr(.6, h) + depth, _wr(.6, h) + depth + Vector2(0, 2), _wr(-.6, h) + depth + Vector2(0, 2)], "wood_light")
	var spot := func(s: float) -> Vector2: return _wr(s, h) + depth * .5
	# Dois moldes de barro em pé, com a cavidade da peça à mostra.
	for s in [-.44, -.28]:
		var at: Vector2 = spot.call(s)
		_poly([at + Vector2(-4, 0), at + Vector2(3, 3), at + Vector2(3, -6), at + Vector2(-4, -9)], "clay_light")
		_line(at + Vector2(3, 3), at + Vector2(3, -6), "clay")
		_poly([at + Vector2(-2, -2), at + Vector2(1, -1), at + Vector2(1, -5), at + Vector2(-2, -6)], "clay_dark")
		_px(roundi(at.x) - 1, roundi(at.y) - 3, "soot")
	# Ptah: corpo envolto, pele verde, capuz azul e cetro dourado.
	var p: Vector2 = spot.call(-.05)
	_rect(roundi(p.x) - 3, roundi(p.y) - 1, 7, 2, "gold_dark")
	_rect(roundi(p.x) - 2, roundi(p.y) - 12, 5, 11, "cream")
	_rect(roundi(p.x) + 2, roundi(p.y) - 12, 1, 11, "linen")
	_rect(roundi(p.x) - 1, roundi(p.y) - 15, 4, 3, "jade")
	_px(roundi(p.x), roundi(p.y) - 14, "ink")
	_rect(roundi(p.x) - 2, roundi(p.y) - 17, 5, 2, "lapis")
	_rect(roundi(p.x) - 2, roundi(p.y) - 9, 5, 1, "gold_dark")
	_line(p + Vector2(-4, -13), p + Vector2(-4, -2), "gold")
	_px(roundi(p.x) - 5, roundi(p.y) - 13, "gold")
	_px(roundi(p.x) - 3, roundi(p.y) - 13, "gold")
	# Potes, um deles com faixa dourada.
	_lathe(spot.call(.2), [[0, 2], [-3, 3], [-6, 2], [-7, 2]], ["clay_light", "clay", "clay_dark"], 7)
	var jar: Vector2 = spot.call(.4)
	_lathe(jar, [[0, 2], [-2, 3], [-5, 3], [-7, 2]], ["teal_light", "teal", "teal_dark"], 9)
	_line(jar + Vector2(-3, -4), jar + Vector2(3, -4), "gold_dark")


## Janela alta com treliça de madeira e luz do dia.
func _window(wall: Callable) -> void:
	var outer := [wall.call(-.24, 32), wall.call(.24, 32), wall.call(.24, 54), wall.call(-.24, 54)]
	_poly(outer, "sand_dark")
	_line(outer[3], outer[2], "sand")
	var inner := [wall.call(-.17, 35), wall.call(.17, 35), wall.call(.17, 51), wall.call(-.17, 51)]
	_poly(inner, "sky")
	_poly([wall.call(-.17, 46), wall.call(.17, 46), wall.call(.17, 51), wall.call(-.17, 51)], "cream")
	for s in [-.06, .06]:
		_line(wall.call(s, 35), wall.call(s, 51), "wood_dark")
	for h in [40, 45]:
		_line(wall.call(-.17, h), wall.call(.17, h), "wood_dark")
	# Peitoril de pedra.
	_line(wall.call(-.27, 32), wall.call(.27, 32), "bone")
	_line(wall.call(-.27, 31), wall.call(.27, 31), "sand_dark")


func _window_l() -> void:
	_window(_wl)


func _window_r() -> void:
	_window(_wr)


## Relevo pintado do pilar djed, símbolo de Ptah e da estabilidade.
func _djed_relief_r() -> void:
	var panel := [_wr(-.3, 14), _wr(.3, 14), _wr(.3, 48), _wr(-.3, 48)]
	_poly(panel, "slate")
	for index in range(4):
		_line(panel[index], panel[(index + 1) % 4], "wood_light")
	var inset := [_wr(-.25, 17), _wr(.25, 17), _wr(.25, 45), _wr(-.25, 45)]
	_poly(inset, "teal_dark")
	# Fuste do djed.
	_poly([_wr(-.05, 19), _wr(.05, 19), _wr(.05, 34), _wr(-.05, 34)], "gold_dark")
	_line(_wr(-.05, 19), _wr(-.05, 34), "gold")
	# Quatro barras no capitel.
	for bar in range(4):
		var h := 35.0 + bar * 2.6
		_poly([_wr(-.13, h), _wr(.13, h), _wr(.13, h + 1.4), _wr(-.13, h + 1.4)], "gold")
	_poly([_wr(-.07, 45), _wr(.07, 45), _wr(.07, 43.5), _wr(-.07, 43.5)], "gold_dark")
	# Base e dois cetros was nas laterais.
	_poly([_wr(-.1, 18), _wr(.1, 18), _wr(.1, 19.6), _wr(-.1, 19.6)], "gold")
	for s in [-.19, .19]:
		_line(_wr(s, 19), _wr(s, 39), "gold_dark")
		_px(roundi(_wr(s, 40).x) + (1 if s > 0 else -1), roundi(_wr(s, 40).y), "gold_dark")


# --- Casa da Guarda -------------------------------------------------------------

## Cavalete de lanças da guarda, com dois escudos de couro de vaca encostados.
func _spear_rack() -> void:
	_box(1.1, .3, 4, "wood_light", "wood", "wood_dark")
	var back_left := _iso(-.5, 0)
	var back_right := _iso(.5, 0)
	for t in [0.0, 1.0]:
		var post: Vector2 = back_left.lerp(back_right, t)
		_rect(roundi(post.x) - 1, roundi(post.y) - 34, 3, 31, "wood")
		_line(post + Vector2(-1, -34), post + Vector2(-1, -4), "wood_light")
	# Quatro lanças de pé, com a ponta de bronze em forma de folha.
	for t in [.16, .39, .62, .85]:
		var foot: Vector2 = back_left.lerp(back_right, t) + Vector2(0, -4)
		_line(foot, foot + Vector2(0, -42), "tan")
		_line(foot + Vector2(1, 0), foot + Vector2(1, -42), "wood")
		var tip := foot + Vector2(0, -42)
		_poly([tip + Vector2(0, 1), tip + Vector2(3, -3), tip + Vector2(1, -10), tip + Vector2(-2, -3)], "bronze_light")
		_line(tip + Vector2(1, -9), tip + Vector2(1, -1), "bronze_shine")
		_rect(roundi(tip.x) - 1, roundi(tip.y), 3, 2, "bronze_dark")
	# Travessa diante das lanças.
	_thick_line(back_left + Vector2(0, -28), back_right + Vector2(0, -28), "wood_light", "wood_dark")
	var front_left := _iso(-.55, .15)
	var front_right := _iso(.55, .15)
	_shield(front_left.lerp(front_right, .3) + Vector2(0, 1), false)
	_shield(front_left.lerp(front_right, .72) + Vector2(0, 1), true)


## Escudo egípcio de couro de vaca: topo arredondado, borda de madeira, manchas.
func _shield(foot: Vector2, mirrored: bool) -> void:
	var lean := Vector2(2, 0)
	var shape := [Vector2(-6, 0), Vector2(6, 0), Vector2(6, -15), Vector2(5, -20), Vector2(2, -23), Vector2(-2, -23), Vector2(-5, -20), Vector2(-6, -15)]
	var rim := []
	var face := []
	for point: Vector2 in shape:
		var tilt := lean * (-point.y / 23.0)
		rim.append(foot + point + tilt)
		face.append(foot + point * Vector2(.8, .9) + Vector2(0, -1) + tilt)
	_poly(rim, "tan")
	_tex_poly(face, ["cream", "cream", "linen"], 5 if mirrored else 9)
	var flip := -1.0 if mirrored else 1.0
	for spot in [[Vector2(-2, -5), 3], [Vector2(2, -11), 3], [Vector2(-2, -17), 3], [Vector2(3, -4), 2]]:
		var offset: Vector2 = spot[0]
		var at: Vector2 = foot + Vector2(offset.x * flip, offset.y) + lean * (-offset.y / 23.0)
		_rect(roundi(at.x) - 1, roundi(at.y) - 1, spot[1], 2, "leather_dark")
		_px(roundi(at.x) - 1, roundi(at.y) - 2, "leather")
	_pxv(foot + Vector2(0, -19) + lean * (19.0 / 23.0), "gold_dark")


## Zir: jarra grande de barro claro num tripé; a água que transpira pela argila
## pinga numa tigela no chão e mantém a jarra fresca.
func _water_jar() -> void:
	_ellipse(Vector2(0, 1), 6, 2, "clay_dark")
	_ellipse(Vector2(0, 0), 5, 2, "clay")
	_ellipse(Vector2(0, 0), 3, 1, "teal")
	_px(-1, 0, "teal_light")
	_thick_line(Vector2(7, -1), Vector2(5, -15), "wood_dark", "umber")
	_lathe(Vector2(0, -5), [[0, 1], [-3, 4], [-7, 7], [-13, 9], [-19, 8], [-23, 5], [-25, 4], [-27, 5]], ["clay_light", "clay", "clay_dark"], 13)
	for x in range(-8, 9, 2):
		_px(x, -18, "cream")
	_line(Vector2(-8, -16), Vector2(8, -16), "teal_dark")
	_ellipse(Vector2(0, -32), 5, 2, "clay_dark")
	_ellipse(Vector2(0, -33), 4, 1, "tan")
	_px(0, -34, "wood_dark")
	# Pernas da frente e o aro do tripé passando diante da jarra.
	_ellipse(Vector2(0, -14), 9, 3, "wood_light", true, true)
	_thick_line(Vector2(-8, 0), Vector2(-7, -14), "wood_light", "wood")
	_thick_line(Vector2(1, 3), Vector2(1, -11), "wood_light", "wood")
	_px(0, -3, "teal_light")
	# Caneca de barro ao lado.
	_lathe(Vector2(10, 4), [[0, 2], [-3, 3], [-4, 3]], ["clay_light", "clay", "clay_dark"], 3)


## Mesa baixa com um tabuleiro de senet largado no meio da partida: ninguém
## lembra de quem era a vez.
func _senet() -> void:
	_box(.8, .5, 7, "wood", "wood_dark", "umber")
	var board := _top_box(Vector2(-.02, -.02), Vector2(.72, .36), 7, 2, ["umber", "wood_light", "wood"])
	_poly(board, "umber")
	# 3 × 10 casas de marfim e ébano.
	for row in range(3):
		for column in range(10):
			if (row + column) % 2 == 0:
				continue
			_poly([_bilerp(board, column / 10.0, row / 3.0), _bilerp(board, (column + 1) / 10.0, row / 3.0),
				_bilerp(board, (column + 1) / 10.0, (row + 1) / 3.0), _bilerp(board, column / 10.0, (row + 1) / 3.0)], "bone")
	# Cones dourados e carretéis azuis, de pé sobre as casas.
	for piece in [[1, 0, "gold"], [4, 1, "gold"], [7, 0, "gold"], [2, 2, "lapis"], [5, 1, "lapis"], [9, 2, "lapis"]]:
		var spot := _bilerp(board, (piece[0] + .5) / 10.0, (piece[1] + .5) / 3.0)
		_pxv(spot, piece[2])
		_pxv(spot + Vector2(0, -1), piece[2])
		_pxv(spot + Vector2(0, -2), "ink")
	# Varetas de arremesso sobre a mesa.
	var sticks := _iso(.22, .18) + Vector2(0, -7)
	_line(sticks, sticks + Vector2(6, -2), "cream")
	_line(sticks + Vector2(1, 2), sticks + Vector2(7, 0), "linen")


## Esteira de junco estendida, outra enrolada no pé dela e um apoio de cabeça de
## madeira: a cama da tropa.
func _mats() -> void:
	var mat := [_iso(-.45, -.2), _iso(.45, -.2), _iso(.45, .2), _iso(-.45, .2)]
	for index in range(4):
		mat[index] += Vector2(0, -1)
	_poly(mat, "tan")
	# Juncos ao longo da largura, com duas fiadas de amarração.
	var inner := PackedVector2Array()
	for corner: Vector2 in mat:
		inner.append(corner.lerp((mat[0] + mat[2]) * .5, .12))
	_poly(inner, "sand")
	for step in range(1, 18):
		var t := step / 18.0
		_line(_bilerp(inner, t, 0), _bilerp(inner, t, 1), "gold_dark" if step % 2 == 0 else "sand")
	for v in [.33, .66]:
		_line(_bilerp(inner, 0, v), _bilerp(inner, 1, v), "wood_light")
	# Rolo de outra esteira atravessado no pé da cama.
	var from := _iso(-.42, -.22) + Vector2(0, -3)
	var to := _iso(-.42, .22) + Vector2(0, -3)
	for offset in range(-3, 4):
		var tone := "gold_dark"
		if offset < -1: tone = "sand"
		elif offset > 1: tone = "tan"
		_line(from + Vector2(0, offset), to + Vector2(0, offset), tone)
	for t in [.3, .7]:
		var tie := from.lerp(to, t)
		_line(tie + Vector2(0, -3), tie + Vector2(0, 3), "wood_dark")
	_ellipse(to, 3, 3, "gold_dark")
	_ellipse(to, 3, 3, "tan", true)
	_pxv(to, "wood_dark")
	var rest := _iso(.3, -.02)
	_rect(roundi(rest.x) - 4, roundi(rest.y) - 1, 9, 2, "wood")
	_rect(roundi(rest.x) - 1, roundi(rest.y) - 7, 3, 6, "wood_light")
	_line(rest + Vector2(-5, -11), rest + Vector2(-3, -8), "wood_light")
	_line(rest + Vector2(-3, -8), rest + Vector2(3, -8), "wood_light")
	_line(rest + Vector2(3, -8), rest + Vector2(5, -11), "wood_light")
	_line(rest + Vector2(-2, -9), rest + Vector2(2, -9), "wood")


## Cabideiro da guarda: lenço de cabeça listrado, corselete de escamas de bronze e
## o odre de quem sai para a ronda.
func _cloak_pegs_l() -> void:
	_thick_line(_wl(-.56, 45), _wl(.56, 45), "wood_light", "wood_dark")
	for spot in [-.36, 0.0, .36]:
		var peg := _wl(spot, 44)
		_rect(roundi(peg.x) - 1, roundi(peg.y), 3, 2, "umber")
	var cloth := func(s: float, h: float) -> String:
		if absf(s + .36) > .14 or h < 21.0 + absf(s + .36) * 40.0:
			return ""
		if absf(s + .36) > .11:
			return "bone"
		return "teal" if posmod(floori(h), 5) < 2 else "linen"
	_wall_paint("l", -.52, -.2, 20, 44, cloth)
	var corselet := func(s: float, h: float) -> String:
		var half := .13 if h < 36.0 else .13 - (h - 36.0) * .012
		if absf(s) > half or (h > 39.0 and absf(s) < .05):
			return ""
		if absf(s) > half - .03 or h < 22.0:
			return "leather_dark"
		var row := floori(h / 3.0)
		if fposmod(s * 32.0 + float(row % 2) * 2.0, 4.0) < 1.0 or fposmod(h, 3.0) < 1.0:
			return "bronze_dark"
		return "bronze_light" if fposmod(h, 3.0) > 2.2 else "bronze"
	_wall_paint("l", -.14, .14, 20, 43, corselet)
	var skin := func(s: float, h: float) -> String:
		var d := pow((s - .36) / .12, 2) + pow((h - 28.0) / 8.0, 2)
		if d > 1.0:
			return ""
		if s < .31 and d < .6:
			return "leather_light"
		return "leather" if s < .41 else "leather_dark"
	_wall_paint("l", .22, .5, 19, 37, skin)
	_line(_wl(.29, 33), _wl(.36, 44), "leather_dark")
	_line(_wl(.43, 33), _wl(.36, 44), "leather_dark")
	var stopper := _wl(.36, 20)
	_rect(roundi(stopper.x) - 1, roundi(stopper.y), 3, 3, "tan")


## Riscos de turnos na parede: grupos de cinco; a fileira do meio foi riscada
## inteira e recomeçada embaixo, porque alguém perdeu a conta.
func _tally_r() -> void:
	for row in [[40.0, 3, 2], [31.0, 3, 0], [22.0, 1, 3]]:
		var h: float = row[0]
		var s := -.42
		for group in range(int(row[1]) + 1):
			var marks := 4 if group < int(row[1]) else int(row[2])
			for mark in range(marks):
				_scratch(_wr(s + mark * .065, h - 6), _wr(s + mark * .065, h))
			if group < int(row[1]):
				_scratch(_wr(s - .03, h - 5), _wr(s + .23, h - 1))
			s += .27
	_scratch(_wr(-.46, 26), _wr(.42, 33))
	_scratch(_wr(-.46, 33), _wr(.42, 26))


func _scratch(a: Vector2, b: Vector2) -> void:
	_line(a + Vector2(0, 1), b + Vector2(0, 1), "stone_dark")
	_line(a, b, "bone")


## Mapa da ronda pregado na parede: a costa, o casario e a rota com quatro postos;
## um deles foi circulado de novo e de novo.
func _patrol_map_r() -> void:
	var sheet := func(s: float, h: float) -> String:
		if h < 19.5 or s < -.385:
			return "sand_dark"
		if posmod(floori(h * 1.7 + s * 23.0), 9) == 0:
			return "cream"
		return "linen"
	_wall_paint("r", -.4, .4, 18, 47, sheet)
	var coast := [Vector2(-.38, 27), Vector2(-.22, 25), Vector2(-.08, 28), Vector2(.08, 25), Vector2(.22, 23), Vector2(.38, 25)]
	for index in range(coast.size() - 1):
		_line(_wr(coast[index].x, coast[index].y), _wr(coast[index + 1].x, coast[index + 1].y), "teal")
	for step in range(-34, 36, 9):
		for h in [21.0, 23.0]:
			_pxv(_wr(step / 100.0 + (h - 21.0) * .02, h), "teal_light")
	for block in [Vector2(-.3, 32), Vector2(-.12, 35), Vector2(.05, 31), Vector2(.2, 35), Vector2(.3, 29)]:
		var at := _wr(block.x, block.y)
		_rect(roundi(at.x), roundi(at.y), 3, 2, "stone_light")
	var route := [Vector2(-.3, 41), Vector2(-.05, 44), Vector2(.22, 40), Vector2(.3, 33), Vector2(-.05, 37), Vector2(-.3, 41)]
	for index in range(route.size() - 1):
		_dotted(_wr(route[index].x, route[index].y), _wr(route[index + 1].x, route[index + 1].y), "rust")
	for post in route.slice(0, 5):
		var at := _wr(post.x, post.y)
		_rect(roundi(at.x) - 1, roundi(at.y) - 1, 2, 2, "wood_dark")
	_ellipse(_wr(.22, 40), 4, 3, "rust", true)
	_ellipse(_wr(.22, 40), 6, 4, "rust", true)
	for corner in [Vector2(-.36, 45), Vector2(.36, 45), Vector2(-.36, 21), Vector2(.36, 21)]:
		_pxv(_wr(corner.x, corner.y), "bronze_dark")


# --- Empório de Merit -------------------------------------------------------------

## Queimador de kyphi: suporte alto de bronze com uma tigela de brasas.
func _incense(phase: int) -> void:
	_ellipse(Vector2(0, 0), 6, 3, "bronze_dark")
	_ellipse(Vector2(0, -1), 5, 2, "bronze")
	_lathe(Vector2(0, -1), [[0, 3], [-3, 2], [-5, 1], [-19, 1], [-21, 2], [-23, 1]], ["bronze_light", "bronze", "bronze_dark"], 4)
	_rect(-1, -13, 3, 2, "teal")
	_lathe(Vector2(0, -24), [[0, 2], [-2, 5], [-3, 6]], ["bronze_light", "bronze", "bronze_dark"], 6)
	_ellipse(Vector2(0, -27), 6, 2, "bronze_dark")
	_ellipse(Vector2(0, -27), 4, 1, "soot")
	_px(-2, -27, "rust" if phase == 1 else "flame")
	_px(1, -27, "flame" if phase == 1 else "rust")
	_px(3, -27, "glow" if phase == 2 else "rust")


## Fumaça do kyphi, pintada depois do contorno para ficar leve.
func _incense_smoke(phase: int) -> void:
	for wisp in range(2):
		for step in range(18):
			if (step + phase + wisp) % 3 == 0:
				continue
			var y := -31 - step * 2 - wisp * 3
			var x := roundi(sin(step * .42 + phase * 2.1 + wisp * 2.6) * (1.0 + step * .22)) + wisp
			var tone := "bone" if step < 6 else ("lichen" if step < 12 else "sage")
			_px(x, y, tone)
			if step < 9:
				_px(x, y + 1, tone)


## Almofariz de pedra com pilão, ramos de ervas e um cestinho de lótus secos.
func _mortar() -> void:
	var basket := Vector2(12, -5)
	_lathe(basket, [[0, 4], [-5, 5]], ["wood_light", "tan", "wood"], 2)
	_ellipse(basket + Vector2(0, -5), 5, 2, "wood_dark")
	for petal in [Vector2(-3, -6), Vector2(0, -7), Vector2(3, -6), Vector2(-1, -5), Vector2(2, -8)]:
		_pxv(basket + petal, "lapis")
		_pxv(basket + petal + Vector2(1, 0), "sky")
	var bowl := Vector2(-3, 2)
	_lathe(bowl, [[0, 4], [-2, 5], [-4, 8], [-7, 10]], ["stone_light", "stone", "stone_dark"], 9)
	_ellipse(bowl + Vector2(0, -7), 10, 3, "stone_dark")
	_ellipse(bowl + Vector2(0, -7), 8, 2, "olive_dark")
	_pxv(bowl + Vector2(-3, -7), "olive")
	_pxv(bowl + Vector2(2, -6), "jade")
	_ellipse(bowl + Vector2(0, -7), 10, 3, "stone_light", true, true)
	_thick_line(bowl + Vector2(1, -8), bowl + Vector2(9, -22), "stone_light", "stone")
	_rect(roundi(bowl.x) + 8, roundi(bowl.y) - 25, 3, 4, "stone_light")
	for sprig in [[Vector2(-16, 4), Vector2(-10, 1)], [Vector2(-15, 6), Vector2(-9, 4)]]:
		_line(sprig[0], sprig[1], "olive")
		_pxv(sprig[1], "olive_light")
		_pxv(sprig[0] + Vector2(2, -1), "jade")


## Três cestos rasos à venda: resina de mirra, natrão e pétalas de lótus azul.
func _spice_baskets() -> void:
	var goods := [["clay_light", "rust", "flame"], ["cream", "linen", "bone"], ["lapis", "sky", "teal_light"]]
	for index in range(3):
		var at := _iso(-.32 + index * .32, 0)
		_lathe(at + Vector2(0, 1), [[0, 6], [-4, 8], [-5, 8]], ["wood_light", "tan", "wood"], index)
		var rim := at + Vector2(0, -4)
		_ellipse(rim, 8, 3, "wood_dark")
		for x in range(-6, 7):
			var tall := roundi(3.0 * (1.0 - pow(x / 7.0, 2)))
			for y in range(-tall, 2):
				_px(roundi(rim.x) + x, roundi(rim.y) + y, goods[index][_pick(x, y, index + 3, 3)])
		_ellipse(rim, 8, 3, "wood_light", true, true)
	var scoop := _iso(0, 0) + Vector2(3, -8)
	_line(scoop, scoop + Vector2(5, -4), "bronze")
	_rect(roundi(scoop.x) - 1, roundi(scoop.y) - 1, 3, 2, "bronze_light")


## Tanque de pedra com lótus azuis: a flor que Merit destila nos perfumes.
func _lotus_basin() -> void:
	var lid := _box(.7, .5, 8, "stone_light", "stone", "stone_dark")
	var center := (lid[0] + lid[2]) * .5
	var water := []
	for corner in lid:
		water.append(corner.lerp(center, .22))
	_tex_poly(water, ["teal", "teal", "teal_light"], 7)
	_line(lid[3], lid[0], "bone")
	_line(lid[0], lid[1], "bone")
	for pad in [Vector2(-.18, -.06), Vector2(.1, .08), Vector2(.2, -.1), Vector2(-.05, .12)]:
		var at := _iso(pad.x, pad.y) + Vector2(0, -8)
		_ellipse(at, 3, 1.5, "jade")
		_pxv(at + Vector2(1, 0), "teal_dark")
	for flower in [Vector2(-.14, -.02), Vector2(.16, .02)]:
		var at := _iso(flower.x, flower.y) + Vector2(0, -9)
		_poly([at + Vector2(-3, 1), at + Vector2(-1, -2), at + Vector2(0, -4), at + Vector2(1, -2), at + Vector2(3, 1)], "lapis")
		_pxv(at + Vector2(0, -3), "sky")
		_pxv(at + Vector2(-2, 0), "sky")
		_pxv(at + Vector2(2, 0), "sky")
		_pxv(at, "gold")
	var bud := _iso(.02, -.08) + Vector2(0, -8)
	_line(bud, bud + Vector2(0, -6), "olive")
	_poly([bud + Vector2(-1, -6), bud + Vector2(0, -9), bud + Vector2(1, -6)], "lapis")


## Vara de ervas secando: cada maço tem um cheiro que Merit reconhece sem lembrar
## o nome.
func _herbs_l() -> void:
	_thick_line(_wl(-.58, 48), _wl(.58, 48), "wood_light", "wood_dark")
	var bundles := [[-.44, "olive", "olive_light"], [-.22, "gold_dark", "gold"], [0.0, "jade", "malachite_light"], [.22, "lapis", "sky"], [.44, "sage", "lichen"]]
	for index in range(bundles.size()):
		var bundle: Array = bundles[index]
		var top := _wl(bundle[0], 47)
		var length := 13 + (index % 2) * 4
		_line(top, top + Vector2(0, 3), "tan")
		for stem in range(-2, 3):
			var tip := top + Vector2(stem * 2, length)
			_line(top + Vector2(0, 4), tip, bundle[1])
			_pxv(tip, bundle[2])
			_pxv(tip + Vector2(0, -2), bundle[2])
		_rect(roundi(top.x) - 1, roundi(top.y) + 3, 3, 2, "tan")


## Nicho com Nefertem, o deus do perfume, com a flor de lótus azul na cabeça.
func _nefertem_r() -> void:
	var niche := func(s: float, h: float) -> String:
		if absf(s) > .25 or h < 16.0 or h > 44.0:
			return "stone_light" if h > 44.0 or absf(s) > .27 else "sand_dark"
		return "night" if s > -.17 else "ink"
	_wall_paint("r", -.3, .3, 13, 47, niche)
	var cornice := func(s: float, h: float) -> String:
		if h > 50.0:
			return "gold"
		return ["teal_light", "gold_dark", "rust", "gold_dark"][posmod(floori(s * 16.0), 4)]
	_wall_paint("r", -.34, .34, 47, 51, cornice)
	# Estatueta dourada sobre um pedestal.
	var p := Vector2i(_wr(-.02, 17).round())
	_rect(p.x - 3, p.y - 2, 7, 2, "stone_light")
	_rect(p.x - 2, p.y - 10, 4, 8, "gold_dark")
	_rect(p.x - 2, p.y - 10, 5, 3, "cream")
	_rect(p.x - 2, p.y - 15, 5, 5, "gold")
	_px(p.x + 2, p.y - 14, "gold_dark")
	_rect(p.x - 1, p.y - 18, 3, 3, "gold")
	_px(p.x + 1, p.y - 17, "ink")
	_rect(p.x - 2, p.y - 20, 5, 2, "jade")
	_rect(p.x - 3, p.y - 22, 7, 2, "lapis")
	for x in [-3, 0, 3]:
		_px(p.x + x, p.y - 23, "sky")
	_line(Vector2(p.x - 1, p.y - 24), Vector2(p.x - 1, p.y - 26), "linen")
	_line(Vector2(p.x + 1, p.y - 24), Vector2(p.x + 1, p.y - 26), "linen")
	# Oferenda: um copinho com um lótus.
	var cup := _wr(.17, 17)
	_lathe(cup, [[0, 1], [-2, 2], [-3, 2]], ["clay_light", "clay", "clay_dark"], 2)
	_line(cup + Vector2(0, -3), cup + Vector2(0, -7), "olive")
	_pxv(cup + Vector2(-1, -8), "lapis")
	_pxv(cup + Vector2(0, -9), "sky")
	_pxv(cup + Vector2(1, -8), "lapis")


# --- Tenda de Adiam ---------------------------------------------------------------

## Cavalete com odres de pele de cabra pendurados pelo gargalo, cheios d'água para
## a próxima travessia; o couro sua e pinga.
func _waterskins() -> void:
	var left := _iso(-.32, 0)
	var right := _iso(.32, 0)
	for post in [left, right]:
		_rect(roundi(post.x) - 1, roundi(post.y) - 31, 2, 32, "wood")
		_line(post + Vector2(-1, -31), post + Vector2(-1, 0), "wood_light")
		_rect(roundi(post.x) - 3, roundi(post.y), 6, 2, "wood_dark")
	_thick_line(left + Vector2(0, -30), right + Vector2(0, -30), "wood_light", "wood_dark")
	_skin(left.lerp(right, .24) + Vector2(0, -29), 6, 0)
	_skin(left.lerp(right, .74) + Vector2(0, -29), 7, 1)
	for drop in [.24, .74]:
		_ellipse(left.lerp(right, drop) + Vector2(0, 2), 3, 1, "teal_dark")


## Odre pendurado: gargalo amarrado em cima, barriga cheia, as patas presas para
## cima e a pele mais escura onde está molhada.
func _skin(hook: Vector2, size: int, seed: int) -> void:
	_line(hook, hook + Vector2(0, 3), "tan")
	_rect(roundi(hook.x) - 1, roundi(hook.y) + 3, 3, 3, "leather")
	_px(roundi(hook.x) - 1, roundi(hook.y) + 4, "tan")
	var belly := hook + Vector2(0, 7 + size)
	_ellipse(belly, size, size + 2, "leather")
	_ellipse(belly + Vector2(-1, -1), size - 1.5, size, "leather_light")
	_ellipse(belly + Vector2(-2, -3), size * .4, size * .5, "tan")
	_ellipse(belly + Vector2(0, size - 1), size - 1, 3, "leather_dark", false, true)
	# Patas amarradas, apontando para os lados.
	for side in [-1, 1]:
		var leg := belly + Vector2(side * (size + 1), -size * .4)
		_line(leg, leg + Vector2(side * 2, -2), "leather")
		_pxv(leg + Vector2(side * 2, -3), "tan")
	_line(belly + Vector2(-size * .5, 1), belly + Vector2(size * .3, -size * .6), "leather")
	_pxv(belly + Vector2(seed, size + 4), "teal_light")


## Duas almofadas redondas e listradas em volta de uma bandeja baixa de bronze com
## tâmaras, pão e copos.
func _cushions() -> void:
	_cushion(_iso(-.3, -.1))
	var tray := _iso(.03, .02)
	for leg in [Vector2(-5, 0), Vector2(5, 0), Vector2(0, 2)]:
		_line(tray + leg, tray + leg + Vector2(0, -3), "wood_dark")
	_ellipse(tray + Vector2(0, -4), 9, 4, "bronze_dark")
	_ellipse(tray + Vector2(0, -5), 8, 3, "bronze_light")
	_ellipse(tray + Vector2(0, -5), 8, 3, "bronze_shine", true)
	for date in [Vector2(-5, -6), Vector2(-3, -5), Vector2(-4, -4), Vector2(-6, -5), Vector2(-3, -7)]:
		_rect(roundi(tray.x + date.x), roundi(tray.y + date.y), 2, 1, "leather_dark")
	_ellipse(tray + Vector2(1, -5), 2, 1, "tan")
	_pxv(tray + Vector2(0, -6), "gold")
	for cup in [Vector2(4, -6), Vector2(6, -4)]:
		_rect(roundi(tray.x + cup.x), roundi(tray.y + cup.y) - 2, 2, 3, "teal")
		_px(roundi(tray.x + cup.x), roundi(tray.y + cup.y) - 2, "teal_light")
	_cushion(_iso(.3, .14))


## Almofada de chão quadrada e fofa: vermelha com debrum dourado, um losango
## índigo no meio e borlas nas pontas.
func _cushion(at: Vector2) -> void:
	var tile := Vector2((at.x / 32.0 + at.y / 16.0) * .5, (at.y / 16.0 - at.x / 32.0) * .5)
	var top := _top_box(tile, Vector2(.32, .32), 0, 5, ["rust", "clay", "clay_dark"])
	_poly(top, "rust")
	var center := (top[0] + top[2]) * .5
	var inner := PackedVector2Array()
	for corner in top:
		inner.append(corner.lerp(center, .2))
	for index in range(4):
		_line(inner[index], inner[(index + 1) % 4], "gold_dark")
	var diamond := PackedVector2Array()
	for corner in top:
		diamond.append(corner.lerp(center, .62))
	_poly(diamond, "lapis")
	_pxv(center, "cream")
	_pxv(top[3].lerp(top[2], .5) + Vector2(0, 2), "gold_dark")
	for corner in [top[1], top[2], top[3]]:
		_pxv(corner + Vector2(0, 1), "gold")


## Fardos de pano amarrados com corda e lacrados com selo de barro.
func _bales() -> void:
	var left := _top_box(Vector2(-.2, 0), Vector2(.42, .5), 0, 13, ["linen", "sand", "sand_dark"])
	_rope(left, 13)
	var high := _top_box(Vector2(-.2, 0), Vector2(.34, .4), 13, 9, ["cream", "linen", "bone"])
	_rope(high, 9)
	var right := _top_box(Vector2(.24, .04), Vector2(.4, .46), 0, 11, ["teal_light", "teal", "teal_dark"])
	_rope(right, 11)


func _rope(top: PackedVector2Array, height: float) -> void:
	var down := Vector2(0, height)
	var front := top[3].lerp(top[2], .5)
	var side := top[1].lerp(top[2], .5)
	_line(top[0].lerp(top[1], .5), front, "tan")
	_line(top[0].lerp(top[3], .5), side, "tan")
	_line(front, front + down, "tan")
	_line(side, side + down, "tan")
	_rect(roundi(front.x) - 1, roundi(front.y) + 2, 3, 3, "rust")
	_px(roundi(front.x), roundi(front.y) + 3, "clay_dark")


## Placas de sal-gema trazidas pela Estrada do Sal, empilhadas e amarradas.
func _salt_slabs() -> void:
	var tones := [["cream", "linen", "bone"], ["linen", "bone", "lichen"], ["cream", "linen", "bone"]]
	var height := 0.0
	var top := PackedVector2Array()
	for index in range(3):
		var thick := 5.0 if index < 2 else 4.0
		top = _top_box(Vector2(.02 * (index - 1), -.01 * index), Vector2(.7 - index * .03, .32), height, thick, tones[index])
		height += thick
	for vein in [Vector2(-12, -3), Vector2(-5, 0), Vector2(4, 3), Vector2(-9, -8), Vector2(2, -6)]:
		_pxv(vein, "sand")
		_pxv(vein + Vector2(1, 0), "lichen")
	for t in [.25, .75]:
		var back := top[0].lerp(top[1], t)
		var front := top[3].lerp(top[2], t)
		_line(back, front, "tan")
		_line(front, front + Vector2(0, height), "tan")


## Tapete de caravana pendurado na lona: losangos índigo sobre vermelho e franja.
func _kilim_r() -> void:
	_thick_line(_wr(-.6, 55), _wr(.6, 55), "wood_light", "wood_dark")
	for spot in [-.44, .44]:
		_line(_wr(spot, 55), _wr(spot, 51), "tan")
	var weave := func(s: float, h: float) -> String:
		if absf(s) > .46 or h < 15.0 or h > 49.0:
			return "gold_dark" if posmod(floori(h), 4) != 0 else "umber"
		var cell := Vector2(fposmod(s + .5, .25) - .125, fposmod(h - 15.0, 17.0) - 8.5)
		var d := absf(cell.x) / .125 + absf(cell.y) / 8.5
		if d < .35:
			return "cream"
		if d < .7:
			return "lapis"
		if d < .85:
			return "cream"
		return "rust" if posmod(floori(h / 2.0), 2) == 0 else "clay"
	_wall_paint("r", -.5, .5, 12, 52, weave)
	for step in range(-12, 13, 2):
		_line(_wr(step * .04, 12), _wr(step * .04, 9), "cream")


## Arreios de camelo: cabeçada trançada com borlas e sininhos, e um rolo de corda.
func _tack_l() -> void:
	for spot in [-.26, .28]:
		var peg := _wl(spot, 46)
		_rect(roundi(peg.x) - 1, roundi(peg.y), 3, 2, "wood_dark")
	var loop := _wl(-.26, 45) + Vector2(0, 11)
	_ellipse(loop, 6, 10, "rust", true)
	for step in range(12):
		if step % 2 == 0:
			_pxv(loop + Vector2(cos(step * TAU / 12.0) * 5.5, sin(step * TAU / 12.0) * 9.5), "lapis")
	_line(loop + Vector2(-5, 4), loop + Vector2(5, 4), "rust")
	for tassel in [[-3, "gold"], [0, "lapis"], [3, "rust"]]:
		var top := loop + Vector2(tassel[0], 10)
		_pxv(top, "gold_dark")
		_line(top + Vector2(0, 1), top + Vector2(0, 5), tassel[1])
	for side in [-6, 6]:
		var bell := loop + Vector2(side, 2)
		_rect(roundi(bell.x) - 1, roundi(bell.y), 2, 2, "bronze_light")
		_px(roundi(bell.x) - 1, roundi(bell.y) + 2, "bronze_dark")
	var coil := _wl(.28, 45) + Vector2(0, 9)
	_ellipse(coil, 7, 8, "tan", true)
	_ellipse(coil, 5, 6, "wood_light", true)
	_ellipse(coil + Vector2(0, 1), 3, 4, "tan", true)
	_line(coil + Vector2(-2, 7), coil + Vector2(-3, 14), "tan")
	_rect(roundi(coil.x) - 1, roundi(coil.y) - 9, 3, 3, "wood_dark")


## Aba da tenda enrolada para cima: a abertura mostra o céu e as dunas lá fora.
## A abertura usa a mesma altura das janelas, para a luz sair dela.
func _flap_l() -> void:
	var view := func(s: float, h: float) -> String:
		var dune := 40.0 + sin(s * 22.0) * 1.6 + s * 4.0
		if h > 46.0:
			return "sky"
		if h > dune + 1.5:
			return "cream"
		if h > dune - 2.0:
			return "gold"
		return "sand" if h > 37.0 else "gold_dark"
	_wall_paint("l", -.17, .17, 35, 51, view)
	var palm := _wl(.07, 40)
	_line(palm, palm + Vector2(0, -6), "wood_dark")
	for frond in [Vector2(-3, -6), Vector2(3, -6), Vector2(-2, -8), Vector2(2, -8)]:
		_line(palm + Vector2(0, -7), palm + frond, "olive_dark")
	_line(_wl(-.17, 35), _wl(-.17, 51), "umber")
	_line(_wl(.17, 35), _wl(.17, 51), "umber")
	_line(_wl(-.17, 35), _wl(.17, 35), "umber")
	var roll := func(s: float, h: float) -> String:
		if h > 55.0:
			return "clay_light"
		return "clay" if h > 52.5 else "clay_dark"
	_wall_paint("l", -.26, .26, 50, 57, roll)
	for spot in [-.2, .2]:
		_line(_wl(spot, 57), _wl(spot, 47), "tan")


# --- Costas das peças v4 (sala girada) --------------------------------------------

func _v4_base(name: String) -> Array:
	var base := []
	for point in _v4["sprites"][name]["ground_base"]:
		base.append(Vector2(point[0], point[1]))
	return base


## Caixa sobre uma base de quatro pontos (fundo, direita, frente, esquerda).
func _base_box(base: Array, height: float, top: String, left: String, right: String) -> Array:
	var up := Vector2(0, -height)
	_tex_poly([base[3], base[2], base[2] + up, base[3] + up], [left, left, top], 31)
	_tex_poly([base[1], base[2], base[2] + up, base[1] + up], [right, right, left], 37)
	_tex_poly([base[0] + up, base[1] + up, base[2] + up, base[3] + up], [top, top, left], 41)
	_line(base[2], base[2] + up, "umber")
	return [base[0] + up, base[1] + up, base[2] + up, base[3] + up]


## Costas de uma estante: tábuas verticais, travessa e as pontas das prateleiras.
func _shelf_back(source: String) -> void:
	var base := _v4_base(source)
	var lid := _base_box(base, 40, "wood_light", "wood", "wood_dark")
	var d: Vector2 = base[3]
	var c: Vector2 = base[2]
	var b: Vector2 = base[1]
	for step in range(1, 8):
		var foot := d.lerp(c, step / 8.0)
		_line(foot + Vector2(0, -2), foot + Vector2(0, -38), "wood_dark")
	_thick_line(d + Vector2(0, -21), c + Vector2(0, -21), "wood_light", "umber")
	for h in [6, 18, 30]:
		_line(c + Vector2(0, -h), b + Vector2(0, -h), "wood_light")
	# Um rolo e a tampa de um frasco aparecem por cima da estante.
	var middle: Vector2 = (lid[0] + lid[2]) * .5
	_rect(roundi(middle.x) - 6, roundi(middle.y) - 2, 7, 2, "cream")
	_px(roundi(middle.x) - 6, roundi(middle.y) - 2, "linen")
	_rect(roundi(middle.x) + 5, roundi(middle.y) - 3, 3, 3, "teal")


func _shelf_a_back() -> void:
	_shelf_back("shelf_a")


func _shelf_b_back() -> void:
	_shelf_back("shelf_b")


## Costas do forno: alvenaria com juntas, fuligem no alto e a chaminé.
func _furnace_back() -> void:
	var base := _v4_base("furnace")
	_base_box(base, 40, "stone_light", "stone", "stone_dark")
	var d: Vector2 = base[3]
	var c: Vector2 = base[2]
	var b: Vector2 = base[1]
	for row in range(1, 5):
		var h := row * 8.0
		_line(d + Vector2(0, -h), c + Vector2(0, -h), "stone_dark")
		_line(c + Vector2(0, -h), b + Vector2(0, -h), "charcoal")
		for step in range(0, 6):
			var t := (step + (.5 if row % 2 == 0 else 0.0)) / 6.0
			if t <= 0.0 or t >= 1.0:
				continue
			var joint := d.lerp(c, t) + Vector2(0, -h)
			_line(joint, joint + Vector2(0, 7), "stone_dark")
	for spot in [Vector2(-20, -44), Vector2(-6, -40), Vector2(10, -36), Vector2(24, -30), Vector2(-14, -38)]:
		_rect(roundi(spot.x), roundi(spot.y), 4, 2, "charcoal")
		_px(roundi(spot.x) + 1, roundi(spot.y) - 1, "soot")
	var chimney := _top_box(Vector2(0, 0), Vector2(.36, .36), 40, 18, ["stone_light", "stone", "stone_dark"])
	_poly(chimney, "soot")
	_ellipse((chimney[0] + chimney[2]) * .5, 4, 2, "charcoal")


## Costas do armeiro: os montantes, duas travessas e as lâminas vistas por trás.
func _rack_back() -> void:
	var base := _v4_base("rack")
	var d: Vector2 = base[3]
	var c: Vector2 = base[2]
	var b: Vector2 = base[1]
	_poly([d, c, b, base[0]], "umber")
	for t in [.22, .4, .58, .76]:
		var foot := d.lerp(c, t)
		_line(foot + Vector2(0, -6), foot + Vector2(0, -32), "stone_light")
		_line(foot + Vector2(1, -6), foot + Vector2(1, -31), "stone")
		_rect(roundi(foot.x) - 1, roundi(foot.y) - 6, 3, 2, "gold_dark")
	for t in [.03, .97]:
		var post := d.lerp(c, t)
		_rect(roundi(post.x) - 1, roundi(post.y) - 34, 3, 34, "wood")
		_line(post + Vector2(-1, -34), post + Vector2(-1, -1), "wood_light")
	_thick_line(d + Vector2(0, -10), c + Vector2(0, -10), "wood_light", "wood_dark")
	_thick_line(d + Vector2(0, -27), c + Vector2(0, -27), "wood_light", "wood_dark")


## Lado de dentro do balcão: nichos com frascos e panos, e a balança em cima.
func _counter_back() -> void:
	var base := _v4_base("counter")
	var lid := _base_box(base, 14, "wood_light", "wood", "wood_dark")
	var d: Vector2 = base[3]
	var c: Vector2 = base[2]
	_line(lid[3], lid[2], "tan")
	var stock := [["teal", "cream"], ["clay_light", "teal_light"], ["linen", "rust"]]
	for index in range(3):
		var from := .07 + index * .31
		var to := from + .24
		_poly([d.lerp(c, from) + Vector2(0, -2), d.lerp(c, to) + Vector2(0, -2), d.lerp(c, to) + Vector2(0, -11), d.lerp(c, from) + Vector2(0, -11)], "umber")
		for slot in range(2):
			var spot: Vector2 = d.lerp(c, from + .06 + slot * .11) + Vector2(0, -3)
			_rect(roundi(spot.x) - 1, roundi(spot.y) - 5, 3, 5, stock[index][slot])
			_px(roundi(spot.x), roundi(spot.y) - 6, "wood_dark")
	var middle: Vector2 = (lid[0] + lid[2]) * .5
	_line(middle + Vector2(-12, -1), middle + Vector2(-12, -10), "gold_dark")
	_line(middle + Vector2(-17, -9), middle + Vector2(-7, -9), "gold")
	_rect(roundi(middle.x) - 19, roundi(middle.y) - 8, 4, 2, "gold_dark")
	_rect(roundi(middle.x) - 9, roundi(middle.y) - 8, 4, 2, "gold_dark")
	_lathe(middle + Vector2(10, 0), [[0, 2], [-3, 3], [-6, 2], [-7, 1]], ["clay_light", "clay", "clay_dark"], 5)


## Cavalete visto por trás: o verso da prancha com as travessas e as três pernas.
func _easel_back() -> void:
	_line(Vector2(0, 2), Vector2(0, -20), "wood_dark")
	_poly([Vector2(-9, -12), Vector2(9, -14), Vector2(9, -30), Vector2(-9, -28)], "tan")
	_line(Vector2(-9, -12), Vector2(9, -14), "wood")
	_line(Vector2(-9, -28), Vector2(9, -30), "wood_light")
	_line(Vector2(-8, -20), Vector2(8, -22), "wood")
	_line(Vector2(-7, -14), Vector2(7, -28), "wood_dark")
	_thick_line(Vector2(-6, 0), Vector2(-2, -26), "wood_light", "wood_dark")
	_thick_line(Vector2(6, 0), Vector2(2, -26), "wood_light", "wood_dark")


# --- Paredes que ficavam na frente (sala girada) -------------------------------------

## Placa com dois khopesh cruzados, a espada da guarda e de Senu.
func _khopesh_pair_r() -> void:
	var plaque := func(s: float, h: float) -> String:
		if absf(s) > .32 or h < 15.0 or h > 47.0:
			return "wood_light"
		return "wood_dark" if posmod(floori(h / 4.0), 3) != 0 else "umber"
	_wall_paint("r", -.36, .36, 12, 50, plaque)
	for flip in [-1.0, 1.0]:
		var path := [Vector2(-.26, 17), Vector2(-.18, 23), Vector2(.02, 35), Vector2(.1, 41), Vector2(.2, 44), Vector2(.28, 41), Vector2(.24, 37)]
		var points := []
		for point: Vector2 in path:
			points.append(_wr(point.x * flip, point.y))
		_thick_line(points[0], points[1], "wood_light", "leather_dark")
		_rect(roundi(points[1].x) - 1, roundi(points[1].y) - 1, 3, 2, "gold")
		for index in range(1, points.size() - 1):
			_thick_line(points[index], points[index + 1], "bronze_light", "bronze_dark")
		_line(points[2], points[3], "bronze_shine")


## Arco composto e uma aljava de couro com flechas emplumadas.
func _bow_quiver_l() -> void:
	var peg := _wl(0, 47)
	_rect(roundi(peg.x) - 1, roundi(peg.y), 3, 2, "umber")
	var bow := [Vector2(-.24, 15), Vector2(-.33, 22), Vector2(-.36, 31), Vector2(-.33, 40), Vector2(-.24, 47)]
	for index in range(bow.size() - 1):
		_thick_line(_wl(bow[index].x, bow[index].y), _wl(bow[index + 1].x, bow[index + 1].y), "wood_light", "wood_dark")
	_line(_wl(-.24, 16), _wl(-.24, 46), "linen")
	_line(_wl(-.24, 47), peg, "tan")
	var quiver := func(s: float, h: float) -> String:
		if absf(s - .17) > .09:
			return ""
		if h > 36.0:
			return "leather_dark"
		if absf(s - .17) > .06:
			return "leather_dark" if s > .17 else "leather_light"
		return "leather" if posmod(floori(h), 7) != 0 else "gold_dark"
	_wall_paint("l", .08, .26, 16, 38, quiver)
	for arrow in [[.11, "rust"], [.16, "cream"], [.21, "rust"], [.14, "linen"]]:
		var foot := _wl(arrow[0], 38)
		_line(foot, foot + Vector2(0, -6), "wood_light")
		_px(roundi(foot.x) - 1, roundi(foot.y) - 6, arrow[1])
		_px(roundi(foot.x) + 1, roundi(foot.y) - 6, arrow[1])
		_px(roundi(foot.x), roundi(foot.y) - 7, arrow[1])
	_line(_wl(.12, 37), peg, "leather_dark")


## Tábua com o que sai da forja: duas adagas, uma cabeça de machado e uma ponta de lança.
func _blades_board_r() -> void:
	var board := func(s: float, h: float) -> String:
		if absf(s) > .44 or h < 17.0 or h > 43.0:
			return "wood"
		return "wood_dark" if posmod(floori((s + .5) * 20.0), 5) != 0 else "umber"
	_wall_paint("r", -.48, .48, 14, 46, board)
	for s in [-.34, -.2]:
		_line(_wr(s, 20), _wr(s, 24), "leather")
		_rect(roundi(_wr(s, 25).x) - 1, roundi(_wr(s, 25).y), 3, 1, "gold")
		_line(_wr(s, 26), _wr(s, 39), "bronze_light")
		_line(_wr(s + .025, 26), _wr(s + .02, 38), "bronze_shine")
	var axe := _wr(.08, 31)
	_poly([axe + Vector2(-3, -5), axe + Vector2(4, -7), axe + Vector2(6, -1), axe + Vector2(4, 5), axe + Vector2(-3, 3)], "bronze")
	_line(axe + Vector2(4, -7), axe + Vector2(6, -1), "bronze_shine")
	_rect(roundi(axe.x) - 2, roundi(axe.y) - 2, 2, 3, "umber")
	var spear := _wr(.32, 22)
	_poly([spear + Vector2(0, 1), spear + Vector2(2, -6), spear + Vector2(0, -16), spear + Vector2(-2, -6)], "bronze_light")
	_line(spear + Vector2(0, -15), spear + Vector2(0, -1), "bronze_shine")
	for corner in [Vector2(-.42, 41), Vector2(.42, 41)]:
		_pxv(_wr(corner.x, corner.y), "bronze_dark")


## Nicho de dois andares com os frascos dos perfumes: alabastro, faiança e um lótus.
func _perfume_niche_r() -> void:
	var niche := func(s: float, h: float) -> String:
		if absf(s) > .3 or h < 14.0 or h > 46.0:
			return "stone_light" if h > 46.0 or absf(s) > .32 else "sand_dark"
		if absf(h - 30.0) < 1.5:
			return "stone_light"
		return "night" if s > -.22 else "ink"
	_wall_paint("r", -.36, .36, 11, 49, niche)
	var cornice := func(s: float, h: float) -> String:
		return ["teal_light", "gold_dark", "lapis", "gold_dark"][posmod(floori(s * 16.0), 4)] if h < 51.0 else "gold"
	_wall_paint("r", -.4, .4, 49, 53, cornice)
	for jar in [[-.2, 16, ["cream", "linen", "bone"], 5], [-.04, 16, ["teal_light", "teal", "teal_dark"], 4], [.14, 16, ["bone", "linen", "sand_dark"], 6],
			[-.16, 32, ["clay_light", "clay", "clay_dark"], 4], [.02, 32, ["cream", "linen", "bone"], 6], [.18, 32, ["teal_light", "teal", "teal_dark"], 5]]:
		var foot := _wr(jar[0], jar[1])
		var tall: int = jar[3]
		_lathe(foot, [[0, 1], [-2, 2], [-tall + 1, 2], [-tall, 1]], jar[2], tall)
		_px(roundi(foot.x), roundi(foot.y) - tall - 1, "gold_dark")
	var lotus := _wr(.02, 37)
	_line(lotus, lotus + Vector2(0, -4), "olive")
	_pxv(lotus + Vector2(-1, -5), "lapis")
	_pxv(lotus + Vector2(0, -6), "sky")
	_pxv(lotus + Vector2(1, -5), "lapis")


## Escaninhos de madeira com os rolos de receitas: as pontas dos papiros à mostra.
func _recipe_scrolls_l() -> void:
	var grid := func(s: float, h: float) -> String:
		if absf(s) > .42 or h < 18.0 or h > 46.0:
			return "wood_light"
		var column := fposmod(s + .42, .28)
		var row := fposmod(h - 18.0, 14.0)
		if column < .035 or row < 2.0:
			return "wood"
		return "umber"
	_wall_paint("l", -.46, .46, 15, 49, grid)
	for column in range(3):
		for row in range(2):
			var s := -.42 + .28 * column + .14
			var h := 18.0 + 14.0 * row + 6.0
			for roll in [-.05, .05]:
				var end := _wl(s + roll, h + (2.0 if roll > 0 else 0.0))
				_ellipse(end, 2, 2, "linen")
				_pxv(end, "sand_dark")
				_pxv(end + Vector2(-1, -1), "cream")


## Couro esticado com o mapa das rotas de Adiam: rio, oásis, pirâmides e as trilhas.
func _route_hide_r() -> void:
	var hide := func(s: float, h: float) -> String:
		var edge := absf(s) / .44 + absf(h - 31.0) / 17.0
		if edge > 1.18 or absf(s) > .44 or absf(h - 31.0) > 17.0:
			return ""
		if edge > 1.08:
			return "leather"
		return "tan" if posmod(floori(h * 1.3 + s * 17.0), 11) != 0 else "leather_light"
	_wall_paint("r", -.46, .46, 13, 49, hide)
	var river := [Vector2(-.3, 44), Vector2(-.18, 38), Vector2(-.22, 30), Vector2(-.1, 22), Vector2(-.12, 16)]
	for index in range(river.size() - 1):
		_line(_wr(river[index].x, river[index].y), _wr(river[index + 1].x, river[index + 1].y), "lapis")
	var trail := [Vector2(-.18, 34), Vector2(0, 36), Vector2(.18, 30), Vector2(.3, 24), Vector2(.1, 20)]
	for index in range(trail.size() - 1):
		_dotted(_wr(trail[index].x, trail[index].y), _wr(trail[index + 1].x, trail[index + 1].y), "rust")
	for oasis in [Vector2(.18, 30), Vector2(.1, 20)]:
		var at := _wr(oasis.x, oasis.y)
		_rect(roundi(at.x) - 1, roundi(at.y) - 1, 3, 2, "teal")
		_px(roundi(at.x), roundi(at.y) - 2, "olive")
	var pyramid := _wr(.04, 40)
	_poly([pyramid + Vector2(-4, 2), pyramid + Vector2(0, -3), pyramid + Vector2(4, 2)], "gold_dark")
	_line(pyramid + Vector2(0, -3), pyramid + Vector2(4, 2), "wood_light")
	for corner in [Vector2(-.42, 46), Vector2(.42, 46), Vector2(-.42, 16), Vector2(.42, 16)]:
		var pin := _wr(corner.x, corner.y)
		_line(pin, pin + Vector2(signf(corner.x) * 3, -2 if corner.y > 30 else 2), "wood_light")


## Cordões de contas e amuletos à venda: cornalina, lápis-lazúli, ouro e malaquita,
## com um escaravelho, um olho de Hórus e um ankh nas pontas.
func _amulet_strings_l() -> void:
	_thick_line(_wl(-.5, 48), _wl(.5, 48), "wood_light", "wood_dark")
	var strings := [[-.38, 18, "rust", "clay_light", "drop"], [-.19, 22, "lapis", "sky", "scarab"], [0.0, 16, "gold_dark", "gold", "ankh"],
		[.19, 21, "malachite", "malachite_light", "eye"], [.38, 17, "clay_light", "rust", "drop"]]
	for item in strings:
		var top := _wl(item[0], 47)
		var length: int = item[1]
		for bead in range(0, length, 2):
			_px(roundi(top.x), roundi(top.y) + 1 + bead, item[2] if bead % 4 == 0 else item[3])
		var end := top + Vector2(0, length + 2)
		match str(item[4]):
			"drop":
				_rect(roundi(end.x) - 1, roundi(end.y), 3, 3, "rust")
				_px(roundi(end.x), roundi(end.y) + 3, "clay_dark")
				_px(roundi(end.x) - 1, roundi(end.y), "flame")
			"scarab":
				_rect(roundi(end.x) - 2, roundi(end.y), 5, 4, "lapis")
				_line(end + Vector2(0, 0), end + Vector2(0, 3), "teal_dark")
				_px(roundi(end.x) - 1, roundi(end.y) + 1, "sky")
			"ankh":
				_ellipse(end + Vector2(0, 1), 2, 2, "gold", true)
				_line(end + Vector2(-2, 3), end + Vector2(2, 3), "gold")
				_line(end + Vector2(0, 3), end + Vector2(0, 7), "gold")
			"eye":
				_rect(roundi(end.x) - 2, roundi(end.y), 5, 2, "cream")
				_px(roundi(end.x), roundi(end.y), "ink")
				_line(end + Vector2(-2, -1), end + Vector2(2, -1), "ink")
				_line(end + Vector2(0, 2), end + Vector2(-1, 4), "ink")


# --- Mercado das Cinzas: Depósito das Cargas Sem Dono ------------------------------
# O registro do mercador, diante da porta, conta que as cargas chegaram e ninguém
# lembrava quem as vendeu: tudo aqui está lacrado, etiquetado e sem dono.

## Estrado comprido com seis ânforas em pé entre travessas; os tampões de barro
## levam o selo de quem as despachou, e um deles ficou sem selo.
func _amphora_rack() -> void:
	_box(2.0, .5, 3, "wood_light", "wood", "wood_dark")
	var back_left := _iso(-.95, -.12)
	var back_right := _iso(.95, -.12)
	for t in [0.0, .5, 1.0]:
		var post: Vector2 = back_left.lerp(back_right, t)
		_rect(roundi(post.x) - 1, roundi(post.y) - 31, 3, 29, "wood")
		_line(post + Vector2(-1, -31), post + Vector2(-1, -3), "wood_light")
	_thick_line(back_left + Vector2(0, -29), back_right + Vector2(0, -29), "wood_light", "wood_dark")
	var tones := [["clay_light", "clay", "clay_dark"], ["sand", "tan", "wood_light"], ["clay_light", "clay", "clay_dark"]]
	var row_left := _iso(-.82, .02)
	var row_right := _iso(.82, .02)
	for index in range(6):
		var foot: Vector2 = row_left.lerp(row_right, index / 5.0) + Vector2(0, -3)
		var tone: Array = tones[index % 3]
		_lathe(foot, [[0, 1], [-2, 3], [-7, 5], [-14, 5], [-18, 3], [-20, 2], [-22, 2]], tone, 7 + index)
		_px(roundi(foot.x) - 3, roundi(foot.y) - 19, tone[2])
		_px(roundi(foot.x) + 3, roundi(foot.y) - 19, tone[2])
		var cap := foot + Vector2(0, -22)
		_rect(roundi(cap.x) - 2, roundi(cap.y) - 2, 5, 2, "clay_dark")
		_px(roundi(cap.x), roundi(cap.y) - 2, "bone" if index == 3 else "rust")
	# Montantes e travessa da frente, na altura da barriga das ânforas.
	var front_left := _iso(-.95, .2)
	var front_right := _iso(.95, .2)
	for t in [0.0, 1.0]:
		var post: Vector2 = front_left.lerp(front_right, t)
		_rect(roundi(post.x) - 1, roundi(post.y) - 14, 2, 12, "wood_dark")
	_thick_line(front_left + Vector2(0, -12), front_right + Vector2(0, -12), "wood_light", "wood_dark")


## Três caixotes de cedro empilhados; de cada um pende uma etiqueta de barro, e a
## marca do dono, pintada na tábua, foi raspada.
func _crate_stack() -> void:
	var low := _top_box(Vector2(-.05, 0), Vector2(.8, .62), 0, 15, ["wood_light", "wood", "wood_dark"])
	_crate_marks(low, 15, 3)
	var middle := _top_box(Vector2(.02, -.04), Vector2(.6, .48), 15, 12, ["tan", "wood_light", "wood"])
	_crate_marks(middle, 12, 5)
	var top := _top_box(Vector2(-.06, -.02), Vector2(.34, .3), 27, 7, ["wood_light", "wood", "wood_dark"])
	_line(top[3], top[2], "tan")


func _crate_marks(top: PackedVector2Array, height: float, seed: int) -> void:
	var down := Vector2(0, height)
	for h in range(4, int(height) - 1, 5):
		_line(top[3] + Vector2(0, h), top[2] + Vector2(0, h), "wood_dark")
		_line(top[2] + Vector2(0, h), top[1] + Vector2(0, h), "umber")
	for corner in [top[3], top[2], top[1]]:
		_line(corner + Vector2(0, 1), corner + down, "wood_dark")
	_line(top[3], top[2], "tan")
	var mark: Vector2 = top[3].lerp(top[2], .55) + Vector2(0, height * .5)
	for index in range(3):
		_pxv(mark + Vector2(-2 + index * 2, -1 + (index + seed) % 2), "sand_dark")
	var tag: Vector2 = top[3].lerp(top[2], .18 + .08 * (seed % 3)) + Vector2(0, 2)
	_line(tag, tag + Vector2(0, 3), "tan")
	_rect(roundi(tag.x) - 1, roundi(tag.y) + 3, 3, 3, "clay")
	_px(roundi(tag.x), roundi(tag.y) + 4, "rust")


## Jarros de armazenagem com tampões de barro selados e o conteúdo escrito em tinta
## na barriga; o selo de um deles partiu, e o caco ficou no chão.
func _sealed_jars() -> void:
	var jars := [[Vector2(-.2, -.14), ["sand", "tan", "wood_light"], 0], [Vector2(.18, -.16), ["clay_light", "clay", "clay_dark"], 1],
		[Vector2(-.26, .12), ["clay_light", "clay", "clay_dark"], 2], [Vector2(.14, .1), ["sand", "tan", "wood_light"], 3]]
	for jar: Array in jars:
		var at: Vector2 = jar[0]
		var index: int = jar[2]
		var foot := _iso(at.x, at.y)
		_lathe(foot, [[0, 3], [-3, 6], [-8, 8], [-13, 7], [-16, 4], [-17, 3]], jar[1], 3 + index)
		var cap := foot + Vector2(0, -17)
		_ellipse(cap + Vector2(0, -1), 4, 2, "clay_dark")
		_ellipse(cap + Vector2(0, -2), 3, 1, "umber")
		if index == 2:
			_line(cap + Vector2(-2, -3), cap + Vector2(1, -1), "soot")
			_rect(roundi(foot.x) + 9, roundi(foot.y) + 3, 2, 1, "clay_dark")
		else:
			_px(roundi(cap.x), roundi(cap.y) - 2, "rust")
		for row in range(3):
			_pxv(foot + Vector2(-2 - row % 2, -12 + row * 2), "wood_dark")


## Rolos de corda de fibra de palmeira, um sobre o outro, e a ponta solta no chão.
func _rope_coils() -> void:
	for coil: Array in [[Vector2(-.14, -.04), 3, 11.0], [Vector2(.22, .1), 2, 8.0]]:
		var at: Vector2 = coil[0]
		var layers: int = coil[1]
		var rx: float = coil[2]
		var center := _iso(at.x, at.y)
		for layer in range(layers):
			var lift := center + Vector2(0, -2 - layer * 3)
			_ellipse(lift + Vector2(0, 1), rx, rx * .5, "wood_dark")
			_ellipse(lift, rx, rx * .5, "tan")
			_ellipse(lift, rx - 2, rx * .5 - 1, "wood_light", true)
		var top := center + Vector2(0, -2 - (layers - 1) * 3)
		_ellipse(top, rx * .45, rx * .22, "umber")
		for step in range(-int(rx) + 2, int(rx) - 1, 3):
			_px(roundi(top.x) + step, roundi(top.y) + 2, "wood")
	_line(_iso(.38, .1) + Vector2(0, -2), _iso(.44, .3), "tan")
	_line(_iso(.44, .3), _iso(.32, .4), "tan")


## Sacos de cevada com a marca do dono e o heqat, a medida de madeira; grãos
## derramados no chão (claros: nada dourado, que se confundiria com óbolos).
func _grain_sacks() -> void:
	for sack: Array in [[Vector2(-3, -6), 13], [Vector2(-14, -2), 11], [Vector2(8, 0), 9]]:
		var at: Vector2 = sack[0]
		var tall: int = sack[1]
		var body := [at + Vector2(-8, 0), at + Vector2(-9, -6), at + Vector2(-7, -tall + 2), at + Vector2(-3, -tall), at + Vector2(3, -tall),
			at + Vector2(7, -tall + 2), at + Vector2(8, -6), at + Vector2(7, 0), at + Vector2(0, 2)]
		_tex_poly(body, ["linen", "linen", "sand", "bone"], tall)
		_poly([at + Vector2(2, 1), at + Vector2(4, -tall + 1), at + Vector2(7, -tall + 2), at + Vector2(8, -6), at + Vector2(7, 0)], "sand")
		_poly([at + Vector2(-3, -tall), at + Vector2(-2, -tall - 3), at + Vector2(2, -tall - 3), at + Vector2(3, -tall)], "linen")
		_line(at + Vector2(-3, -tall - 1), at + Vector2(3, -tall - 1), "tan")
		_pxv(at + Vector2(-2, -tall * .5), "rust")
		_pxv(at + Vector2(-1, -tall * .5 - 1), "rust")
		_pxv(at + Vector2(0, -tall * .5), "rust")
	# Cevada derramada: uma mancha, e não grãos soltos (o contorno os escureceria).
	_tex_poly([Vector2(4, 7), Vector2(11, 5), Vector2(20, 8), Vector2(17, 12), Vector2(9, 12)], ["sand", "linen", "sand_dark"], 9)
	var heqat := Vector2(15, 6)
	_lathe(heqat, [[0, 5], [-7, 5]], ["wood_light", "wood", "wood_dark"], 4)
	_ellipse(heqat + Vector2(0, -7), 5, 2, "wood_dark")
	_ellipse(heqat + Vector2(0, -7), 4, 1, "sand")
	_line(heqat + Vector2(-5, -3), heqat + Vector2(5, -3), "wood_dark")


## Selos sem dono: etiquetas de barro penduradas numa ripa, cada uma com o carimbo
## de um remetente que ninguém lembra; duas estão em branco.
func _seal_tags_l() -> void:
	_thick_line(_wl(-.52, 46), _wl(.52, 46), "wood_light", "wood_dark")
	for peg in [-.47, .47]:
		_pxv(_wl(peg, 47), "umber")
	var tags := [[-.42, 14, "clay"], [-.29, 19, "clay_light"], [-.16, 12, "clay_dark"], [-.03, 17, "clay"], [.1, 13, "clay_light"], [.23, 20, "clay"], [.36, 15, "clay_dark"]]
	for index in range(tags.size()):
		var tag: Array = tags[index]
		var top := _wl(tag[0], 45)
		var end := top + Vector2(0, tag[1])
		_line(top, end, "tan")
		_ellipse(end + Vector2(0, 2), 2.5, 2.5, tag[2])
		_pxv(end + Vector2(-1, 1), "clay" if tag[2] == "clay_dark" else "clay_light")
		if index % 3 != 1:
			_pxv(end + Vector2(0, 2), "umber")
			_pxv(end + Vector2(1, 3), "umber")


## A lista das cargas pregada numa tábua: três folhas de papiro com colunas em tinta
## preta e, em vermelho, as cargas que ninguém veio buscar.
func _manifest_board_r() -> void:
	var board := func(s: float, h: float) -> String:
		if absf(s) > .44 or h < 15.0 or h > 47.0:
			return "wood"
		return "wood_dark" if posmod(floori(h / 3.0), 4) != 0 else "umber"
	_wall_paint("r", -.48, .48, 13, 49, board)
	var paper := func(s: float, h: float) -> String:
		return "cream" if posmod(floori(h * 1.3 + s * 19.0), 7) != 0 else "linen"
	for sheet: Array in [[-.24, 44.0, 22.0], [.04, 45.0, 19.0], [.28, 42.0, 21.0]]:
		var middle: float = sheet[0]
		var top: float = sheet[1]
		var bottom: float = sheet[2]
		_wall_paint("r", middle - .1, middle + .1, bottom, top, paper)
		var row := top - 3.0
		var count := 0
		while row > bottom + 1.5:
			_line(_wr(middle - .07, row), _wr(middle + .06 - .03 * (count % 2), row), "rust" if count % 4 == 2 else "ink")
			row -= 3.0
			count += 1
		_pxv(_wr(middle, top + 1), "bronze_dark")


# --- Mercado das Cinzas: Casa de Pesagem ----------------------------------------------
# Onde as cargas do Mercado são pesadas e registradas. A balança é a mesma da pesagem
# do coração: Thoth anota, e o peso justo é o de Maat.

## A grande balança: coluna de cedro num pedestal de pedra, travessão de bronze com
## dois pratos, o prumo que mostra o equilíbrio e, no topo, o babuíno de Thoth com o
## disco da lua. Num prato um peso em forma de pato; no outro, anéis de cobre.
func _great_balance() -> void:
	_box(.7, .7, 4, "stone_light", "stone", "stone_dark")
	var step := _top_box(Vector2.ZERO, Vector2(.46, .46), 4, 4, ["sand", "stone_light", "stone"])
	var foot: Vector2 = ((step[0] + step[2]) * .5).round()
	_rect(roundi(foot.x) - 2, roundi(foot.y) - 50, 4, 50, "wood")
	_line(foot + Vector2(-2, -50), foot + Vector2(-2, -1), "wood_light")
	_line(foot + Vector2(1, -50), foot + Vector2(1, -1), "wood_dark")
	for band in [14, 30, 46]:
		_rect(roundi(foot.x) - 2, roundi(foot.y) - band, 4, 1, "gold_dark")
	var pivot := foot + Vector2(0, -50)
	var left_end := pivot + Vector2(-22, -1)
	var right_end := pivot + Vector2(22, 1)
	_thick_line(left_end, right_end, "bronze_light", "bronze_dark")
	_rect(roundi(pivot.x) - 2, roundi(pivot.y) - 2, 5, 4, "bronze")
	_line(pivot + Vector2(3, 2), pivot + Vector2(3, 14), "linen")
	_rect(roundi(pivot.x) + 2, roundi(pivot.y) + 14, 3, 3, "rust")
	for side: Array in [[left_end, 20, true], [right_end, 22, false]]:
		var end: Vector2 = side[0]
		var pan := end + Vector2(0, side[1])
		for spread in [-6, 0, 6]:
			_line(end, pan + Vector2(spread, -1), "tan")
		_ellipse(pan + Vector2(0, 1), 7, 2, "bronze_dark")
		_ellipse(pan, 7, 2, "bronze")
		_line(pan + Vector2(-6, -1), pan + Vector2(5, -1), "bronze_shine")
		if side[2]:
			_rect(roundi(pan.x) - 3, roundi(pan.y) - 4, 6, 3, "stone_dark")
			_rect(roundi(pan.x) - 3, roundi(pan.y) - 4, 6, 1, "stone_light")
			_px(roundi(pan.x) + 3, roundi(pan.y) - 5, "stone_dark")
			_px(roundi(pan.x) + 4, roundi(pan.y) - 5, "stone")
		else:
			for ring in range(3):
				_ellipse(pan + Vector2(-1 + ring, -2 - ring * 2), 3, 1.2, "bronze_light" if ring % 2 == 0 else "bronze", true)
	var seat := pivot + Vector2(0, -3)
	_rect(roundi(seat.x) - 3, roundi(seat.y) - 7, 6, 7, "stone")
	_rect(roundi(seat.x) - 3, roundi(seat.y) - 7, 2, 7, "stone_light")
	_rect(roundi(seat.x) - 2, roundi(seat.y) - 11, 5, 4, "stone")
	_px(roundi(seat.x) + 2, roundi(seat.y) - 9, "stone_dark")
	_px(roundi(seat.x) + 1, roundi(seat.y) - 10, "ink")
	_ellipse(seat + Vector2(0, -15), 3, 3, "gold")
	_ellipse(seat + Vector2(0, -15), 1.5, 1.5, "cream")


## Mesa dos pesos sobre um pano de linho: patos de pedra deitados, do maior ao menor,
## cúpulas de hematita, uma cabeça de boi de bronze e a pilha de anéis de cobre.
func _weights_table() -> void:
	var lid := _box(1.3, .55, 9, "wood_light", "wood", "wood_dark")
	_line(lid[3], lid[2], "tan")
	var cloth := [_bilerp(lid, .06, .12), _bilerp(lid, .94, .12), _bilerp(lid, .94, .92), _bilerp(lid, .06, .92)]
	_poly(cloth, "linen")
	_line(cloth[3], cloth[2], "bone")
	_line(cloth[3], cloth[3] + Vector2(0, 3), "linen")
	_line(cloth[2], cloth[2] + Vector2(0, 3), "linen")
	for index in range(4):
		var at := _bilerp(lid, .16 + index * .17, .34)
		var size := 5 - index
		_rect(roundi(at.x) - size, roundi(at.y) - 3, size * 2, 3, "stone_dark")
		_rect(roundi(at.x) - size, roundi(at.y) - 3, size * 2, 1, "stone_light")
		_px(roundi(at.x) + size, roundi(at.y) - 4, "stone_dark")
	for index in range(3):
		var at := _bilerp(lid, .14 + index * .13, .72)
		_ellipse(at + Vector2(0, -1), 3.0 - index * .5, 2, "charcoal")
		_pxv(at + Vector2(-1, -2), "coal_light")
	var bull := _bilerp(lid, .6, .72)
	_rect(roundi(bull.x) - 2, roundi(bull.y) - 5, 5, 5, "bronze")
	_rect(roundi(bull.x) - 2, roundi(bull.y) - 5, 5, 1, "bronze_light")
	_px(roundi(bull.x) - 3, roundi(bull.y) - 6, "bronze_light")
	_px(roundi(bull.x) + 3, roundi(bull.y) - 6, "bronze_light")
	_px(roundi(bull.x) - 1, roundi(bull.y) - 3, "ink")
	_px(roundi(bull.x) + 1, roundi(bull.y) - 3, "ink")
	var rings := _bilerp(lid, .84, .62)
	for ring in range(4):
		_ellipse(rings + Vector2(0, -ring * 2), 4.0 - ring * .6, 1.5, "bronze_light" if ring % 2 == 0 else "bronze", true)


## Mesa do escriba: o rolo aberto com as contas do dia (a rubrica em vermelho), a
## paleta com tinta preta e vermelha, o pote d'água e dois rolos lacrados.
func _scribe_desk() -> void:
	var lid := _box(1.0, .55, 8, "wood_light", "wood", "wood_dark")
	_line(lid[3], lid[2], "tan")
	var a := _bilerp(lid, .1, .44)
	var b := _bilerp(lid, .62, .44)
	var c := _bilerp(lid, .62, .78)
	var d := _bilerp(lid, .1, .78)
	_poly([a, b, c, d], "cream")
	for v in [.53, .61, .69]:
		_line(_bilerp(lid, .17, v), _bilerp(lid, .55 - (v - .53), v), "wood_dark")
	_line(_bilerp(lid, .17, .53), _bilerp(lid, .27, .53), "rust")
	_thick_line(a, d, "linen", "sand_dark")
	_thick_line(b, c, "linen", "sand_dark")
	_poly([_bilerp(lid, .7, .18), _bilerp(lid, .92, .18), _bilerp(lid, .92, .36), _bilerp(lid, .7, .36)], "tan")
	_pxv(_bilerp(lid, .75, .27), "ink")
	_pxv(_bilerp(lid, .81, .27), "rust")
	_line(_bilerp(lid, .76, .32), _bilerp(lid, .9, .32), "wood_dark")
	_lathe(_bilerp(lid, .82, .7), [[0, 2], [-3, 3], [-4, 2]], ["clay_light", "clay", "clay_dark"], 5)
	for roll in [.2, .36]:
		var at := _bilerp(lid, roll, .2)
		_rect(roundi(at.x) - 3, roundi(at.y) - 2, 7, 2, "linen")
		_px(roundi(at.x) - 3, roundi(at.y) - 2, "cream")
		_px(roundi(at.x), roundi(at.y) - 2, "rust")


## Thoth, o escriba dos deuses, de cabeça de íbis, com a paleta e o junco: relevo
## pintado em calcário com a borda de blocos coloridos.
func _thoth_relief_l() -> void:
	_limestone_panel("l", .3, 14, 50)
	_wall_bitmap("l", 0.0, 46, [
		".....kk......",
		"....kkkk.....",
		"....kkkkkk...",
		"....kkk..kk..",
		".....kk...kk.",
		"....LLL....k.",
		"...LLLLL.....",
		"...LLLLL.....",
		"..GGGGGGG....",
		"..ccccccc....",
		"..ccccccccP..",
		"..cc.ccc..P..",
		"..cc.ccc..P..",
		"..c..ccc..P..",
		"..t..GGG.....",
		"..t..mmm.....",
		"....mmmmm....",
		"....mmmmm....",
		"...mmmmmmm...",
		"...mmmmmmm...",
		"....cc.cc....",
		"....cc.cc....",
		"....cc..cc...",
		"....cc..cc...",
		"...kkk..kkk.."], {"k": "ink", "L": "lapis", "G": "gold", "c": "clay", "P": "tan", "t": "wood_light", "m": "cream"})


## A pesagem: o coração num prato, a pena de Maat no outro; Anúbis, de cabeça de
## chacal, confere o prumo, e Thoth anota o resultado na paleta.
func _weighing_scene_r() -> void:
	_limestone_panel("r", .5, 12, 46)
	_wall_bitmap("r", 0.0, 41, [
		"..............G.............",
		".............GGG............",
		"..............B.............",
		"......BBBBBBBBBBBBBBBB......",
		"......t......BB......t......",
		".....t.t.....BB.....t.t.....",
		"....t...t....BB....t...t....",
		"k.k.t...t....BB....t...t..kk",
		"kkk..RRR.....BB.....F.....kk",
		"kkkkRRRRR....BB....FFF..kkkk",
		".kk.BBBBB....BB...BBBBB.kk..",
		".LL..........BB..........LL.",
		".cc..........BB..........cc.",
		"cccc.........BB.........cccc",
		"cc.cc........BB........PPc.c",
		"c..c.c.......BB........P.c.c",
		"...mm........BB..........mm.",
		"..mmmm.......BB.........mmmm",
		"..mmmm.......BB.........mmmm",
		"...cc.......SSSS.........cc.",
		"...cc......SSSSSS........cc.",
		"..kkk......SSSSSS.......kkk."], {"k": "ink", "L": "lapis", "G": "gold", "B": "gold_dark", "t": "tan", "R": "rust", "F": "sky",
			"c": "clay", "m": "cream", "P": "tan", "S": "stone"})


## Estela da tabela de pesos: o disco alado no alto e, em colunas, os números
## egípcios (traços para as unidades, arcos para as dezenas) em preto e vermelho.
func _tariff_tablet_l() -> void:
	_wall_bitmap("l", 0.0, 48, [
		"....ooooo....",
		"..oosssssoo..",
		".osGGsGsGGso.",
		".ossssGsssso.",
		"ossssssssssso",
		"osdddddddddso",
		"osksksrsnnsso",
		"osksksrsnsnso",
		"ossssssssssso",
		"osnnsskkksrso",
		"osnsnskkksrso",
		"ossssssssssso",
		"osksrsnnsskso",
		"osksrsnsnskso",
		"ossssssssssso",
		"osrrsksksksso",
		"osrrsksksksso",
		"ossssssssssso",
		"osnnskskrrsso",
		"osnsnsksrrsso",
		"ossssssssssso",
		"ossssssssssso",
		"odddddddddddo",
		"ooooooooooooo"], {"o": "stone_dark", "s": "stone_light", "d": "stone", "G": "gold", "k": "ink", "r": "rust", "n": "ink"})


## Varas de côvado em dois pinos, com as marcas dos palmos, e a corda de nós dos
## agrimensores enrolada no terceiro.
func _cubit_rods_r() -> void:
	for peg in [-.36, .02, .34]:
		var at := _wr(peg, 44)
		_rect(roundi(at.x) - 1, roundi(at.y), 2, 2, "umber")
	for rod: Array in [[42.0, -.44, .1, "wood_light"], [38.0, -.4, .08, "tan"], [34.0, -.46, .12, "wood"]]:
		var h: float = rod[0]
		var s0: float = rod[1]
		var s1: float = rod[2]
		_thick_line(_wr(s0, h), _wr(s1, h), rod[3], "wood_dark")
		var count := 0
		var s := s0 + .04
		while s < s1 - .02:
			_pxv(_wr(s, h + (1.0 if count % 4 == 0 else 0.0)), "ink" if count % 4 == 0 else "wood_dark")
			s += 2.0 / 32.0
			count += 1
		_pxv(_wr(s0, h), "gold_dark")
		_pxv(_wr(s1, h), "gold_dark")
	var hook := _wr(.34, 44)
	for loop in range(3):
		_ellipse(hook + Vector2(0, 9 + loop), 5 - loop, 7 - loop, "tan", true)
	for knot in [Vector2(-4, 8), Vector2(3, 12), Vector2(-2, 15), Vector2(4, 6)]:
		_pxv(hook + knot, "wood_dark")
	_line(hook + Vector2(1, 15), hook + Vector2(2, 24), "tan")
	_pxv(hook + Vector2(2, 24), "wood_dark")


# --- Sacristia das Oferendas (Santuário da Primeira Palavra) ----------------------------
# Onde se guarda o que se leva ao santuário. Ptah criou o mundo pela palavra: quem
# esquece o nome de uma coisa a desfaz um pouco.

## Mesa de oferendas: a laje de calcário com a bica do sinal hetep sobre um pedestal,
## com pães cônicos, um pato, figos, lótus azuis e o jarro de cerveja.
func _offering_table() -> void:
	_lathe(Vector2(0, -1), [[0, 5], [-2, 4], [-8, 3], [-10, 5]], ["stone_light", "stone", "stone_dark"], 3)
	var lid := _top_box(Vector2.ZERO, Vector2(.82, .52), 10, 3, ["bone", "sand_dark", "stone"])
	var spout := _bilerp(lid, .5, 1.0)
	_rect(roundi(spout.x) - 2, roundi(spout.y), 4, 3, "sand_dark")
	_px(roundi(spout.x) - 1, roundi(spout.y) + 3, "sand_dark")
	for t in [.18, .3, .42]:
		var at := _bilerp(lid, t, .32)
		_poly([at + Vector2(-2, 0), at + Vector2(0, -7), at + Vector2(2, 0)], "tan")
		_pxv(at + Vector2(-1, -3), "gold_dark")
	var duck := _bilerp(lid, .6, .5)
	_ellipse(duck + Vector2(0, -2), 4, 2, "cream")
	_px(roundi(duck.x) + 4, roundi(duck.y) - 4, "cream")
	_px(roundi(duck.x) + 5, roundi(duck.y) - 4, "rust")
	for fig in [Vector2(-1, 0), Vector2(1, 1), Vector2(0, -1)]:
		_pxv(_bilerp(lid, .42, .74) + fig, "clay_dark" if fig.y >= 0 else "olive")
	var lotus := _bilerp(lid, .82, .3)
	for stem in [-2, 0, 2]:
		_line(lotus + Vector2(0, -1), lotus + Vector2(stem, -9), "olive")
		_pxv(lotus + Vector2(stem, -10), "lapis")
		_pxv(lotus + Vector2(stem, -11), "sky")
	_lathe(_bilerp(lid, .24, .72), [[0, 2], [-3, 3], [-6, 2], [-7, 1]], ["clay_light", "clay", "clay_dark"], 6)


## Naos de cedro sobre um trenó: aberta, mostra Ptah sentado, de pele verde e gorro
## azul, com o cetro; a cornija em gola leva um friso de uraeus.
func _naos() -> void:
	_box(.8, .5, 3, "wood_light", "wood", "wood_dark")
	_top_box(Vector2.ZERO, Vector2(.66, .38), 3, 34, ["wood", "wood_light", "wood_dark"])
	var cornice := _top_box(Vector2.ZERO, Vector2(.74, .46), 37, 4, ["gold_dark", "tan", "wood"])
	var d := _iso(-.33, .19)
	var c := _iso(.33, .19)
	_poly([_face(d, c, .24, 7), _face(d, c, .76, 7), _face(d, c, .76, 32), _face(d, c, .24, 32)], "night")
	# As portas, abertas e rebatidas contra a frente, com o ferrolho de bronze.
	for side in [[.04, .22], [.78, .96]]:
		_poly([_face(d, c, side[0], 6), _face(d, c, side[1], 6), _face(d, c, side[1], 33), _face(d, c, side[0], 33)], "wood_light")
		_line(_face(d, c, (side[0] + side[1]) * .5, 9), _face(d, c, (side[0] + side[1]) * .5, 30), "wood")
		_pxv(_face(d, c, side[1] - .03, 19), "gold")
	var seat := _face(d, c, .5, 8).round()
	_rect(roundi(seat.x) - 3, roundi(seat.y) - 2, 7, 2, "wood_dark")
	_rect(roundi(seat.x) - 2, roundi(seat.y) - 15, 4, 13, "cream")
	_rect(roundi(seat.x) - 2, roundi(seat.y) - 15, 1, 13, "bone")
	_rect(roundi(seat.x) - 2, roundi(seat.y) - 19, 4, 4, "jade")
	_rect(roundi(seat.x) - 2, roundi(seat.y) - 20, 4, 2, "lapis")
	_px(roundi(seat.x) + 1, roundi(seat.y) - 15, "ink")
	_line(seat + Vector2(3, -2), seat + Vector2(3, -17), "gold")
	_rect(roundi(seat.x) + 2, roundi(seat.y) - 18, 3, 1, "gold")
	_rect(roundi(seat.x) + 2, roundi(seat.y) - 16, 3, 1, "gold")
	_rect(roundi(seat.x) + 1, roundi(seat.y) - 9, 3, 1, "jade")
	# Friso de uraeus na cornija.
	for t in range(1, 9):
		_pxv(_face(_iso(-.37, .23), _iso(.37, .23), t / 9.0, 40), "rust" if t % 2 == 0 else "gold")
	_line(cornice[3], cornice[2], "gold")


## Costas da naos: tábuas de cedro, as travessas e a cornija.
func _naos_back() -> void:
	_box(.8, .5, 3, "wood_light", "wood", "wood_dark")
	_top_box(Vector2.ZERO, Vector2(.66, .38), 3, 34, ["wood", "wood_light", "wood_dark"])
	var cornice := _top_box(Vector2.ZERO, Vector2(.74, .46), 37, 4, ["gold_dark", "tan", "wood"])
	var d := _iso(-.33, .19)
	var c := _iso(.33, .19)
	for step in range(1, 6):
		_line(_face(d, c, step / 6.0, 4), _face(d, c, step / 6.0, 36), "wood_dark")
	for h in [12, 28]:
		_thick_line(_face(d, c, .02, h), _face(d, c, .98, h), "wood_light", "umber")
	_line(cornice[3], cornice[2], "gold_dark")


## Lampadário de bronze: haste alta com a tigela de óleo (a chama vem por cima).
func _lamp_stand() -> void:
	_ellipse(Vector2(0, 0), 5, 2, "bronze_dark")
	_ellipse(Vector2(0, -1), 4, 1, "bronze")
	_lathe(Vector2(0, -1), [[0, 3], [-2, 2], [-3, 1], [-26, 1], [-27, 2]], ["bronze_light", "bronze", "bronze_dark"], 4)
	for ring in [-10, -19]:
		_rect(-2, ring, 4, 1, "bronze_light")
	_ellipse(Vector2(0, -29), 5, 2, "bronze_dark")
	_ellipse(Vector2(0, -30), 4, 1, "clay_light")
	_px(-1, -30, "gold_dark")


func _lamp_flame(phase: int) -> void:
	var flame := [[Vector2(2, -31), "glow"], [Vector2(2, -32), "flame"], [Vector2(2, -33), "glow"], [Vector2(1, -32), "glow"]]
	if phase == 1:
		flame = [[Vector2(2, -31), "glow"], [Vector2(3, -32), "flame"], [Vector2(2, -33), "flame"], [Vector2(2, -34), "glow"], [Vector2(1, -31), "glow"]]
	for spark: Array in flame:
		_pxv(spark[0], spark[1])


## Ptah, que criou o mundo dizendo o nome das coisas: de pele verde, gorro azul e o
## cetro de três símbolos; ao lado, a boca, a água, o sol, a colina do começo e o ankh.
func _ptah_relief_r() -> void:
	_limestone_panel("r", .44, 12, 50)
	_wall_bitmap("r", 0.0, 46, [
		"...LLLL....G..............",
		"..LLLLLL..GG......RRRR....",
		"..LjjjjL...G.....R....R...",
		"...jjjj....G......RRRR....",
		"...jjj.....G..............",
		"...kk....GGGGG..LLLLLLLL..",
		"..mGGGm....G..............",
		"..mGGGm..GGGGG..L.L.L.L...",
		"..mmmmm....G..............",
		"..mmmjjjjjjG....GGG.......",
		"..mmmmm....G...GGGGG......",
		"..mmmmm....G...GGGGG......",
		"..mmmmm....G....GGG.......",
		"..mmmmm....G..............",
		"..mmmmm....G......G.......",
		"..mmmmm....G.....GGG......",
		"..mmmmm....G....GGGGG.....",
		"..mmmmm....G...GGGGGGG....",
		"..mmmmm....G..............",
		"..mmmmm....G.....G........",
		"..mmmmm....G....G.G.......",
		"..mmmmm....G.....G........",
		"..mmmmm....G...GGGGG......",
		"..mmmmm....G.....G........",
		"..mmmmm....G.....G........",
		".kkkkkkk..kkk............."], {"L": "lapis", "j": "jade", "k": "ink", "m": "cream", "G": "gold_dark", "R": "rust"})


## Cabide da sacristia: a túnica de linho, a pele de leopardo do sacerdote sem e o
## sistro de bronze.
func _vestment_pegs_l() -> void:
	_thick_line(_wl(-.5, 48), _wl(.5, 48), "wood_light", "wood_dark")
	var robe := _wl(-.3, 47)
	_tex_poly([robe + Vector2(-3, 1), robe + Vector2(3, 1), robe + Vector2(6, 10), robe + Vector2(7, 27), robe + Vector2(-7, 27), robe + Vector2(-6, 10)], ["cream", "cream", "linen"], 5)
	for fold in [-3, 1, 4]:
		_line(robe + Vector2(fold, 9), robe + Vector2(fold + (1 if fold > 0 else -1), 26), "bone")
	_line(robe + Vector2(-3, 2), robe + Vector2(3, 2), "gold_dark")
	var skin := _wl(.02, 47)
	_tex_poly([skin + Vector2(-4, 1), skin + Vector2(4, 1), skin + Vector2(7, 8), skin + Vector2(5, 22), skin + Vector2(2, 25), skin + Vector2(-2, 25), skin + Vector2(-5, 22), skin + Vector2(-7, 8)], ["gold_dark", "gold_dark", "tan"], 9)
	for spot in [Vector2(-3, 6), Vector2(2, 8), Vector2(-1, 12), Vector2(4, 14), Vector2(-4, 16), Vector2(1, 19), Vector2(-2, 22), Vector2(3, 4)]:
		_pxv(skin + spot, "umber")
	for paw in [Vector2(-7, 8), Vector2(7, 8)]:
		_pxv(skin + paw + Vector2(0, 2), "tan")
	var sistrum := _wl(.32, 47)
	_line(sistrum, sistrum + Vector2(0, 3), "tan")
	_ellipse(sistrum + Vector2(0, 8), 3, 5, "gold", true)
	for bar in [6, 8, 10]:
		_line(sistrum + Vector2(-2, bar), sistrum + Vector2(2, bar), "gold_dark")
	_line(sistrum + Vector2(0, 13), sistrum + Vector2(0, 21), "bronze")


# --- Salgadeira da Estrada do Sal ---------------------------------------------------------

## Tanque de salga de pedra: peixes em camadas na salmoura, sal grosso por cima e a
## pá de madeira atravessada na borda.
func _salting_vat() -> void:
	var lid := _box(1.4, .7, 10, "stone_light", "stone", "stone_dark")
	var inner := [_bilerp(lid, .06, .12), _bilerp(lid, .94, .12), _bilerp(lid, .94, .88), _bilerp(lid, .06, .88)]
	_poly(inner, "teal_dark")
	_line(inner[0], inner[1], "night")
	_line(inner[0], inner[3], "night")
	for row in range(3):
		for column in range(5):
			var at := _bilerp(lid, .15 + column * .17, .32 + row * .2)
			var tone := "sage" if (row + column) % 3 != 0 else "lichen"
			_line(at + Vector2(-3, 0), at + Vector2(2, 0), tone)
			_pxv(at + Vector2(3, 0), "bone")
			_pxv(at + Vector2(-4, -1), tone)
			_pxv(at + Vector2(-4, 1), tone)
	for grain in range(14):
		_pxv(_bilerp(lid, .1 + fposmod(grain * .37, .8), .2 + fposmod(grain * .53, .6)), "cream")
	_thick_line(_bilerp(lid, .55, .0) + Vector2(0, -3), _bilerp(lid, .98, .7) + Vector2(0, -2), "wood_light", "wood_dark")
	var blade := _bilerp(lid, .55, .0) + Vector2(0, -3)
	_poly([blade + Vector2(-4, -2), blade + Vector2(2, -2), blade + Vector2(2, 2), blade + Vector2(-4, 2)], "wood_light")


## Varal de secar peixe: dois postes, duas travessas e os peixes abertos pendurados.
func _fish_rack() -> void:
	var back_left := _iso(-.56, 0)
	var back_right := _iso(.56, 0)
	for t in [0.0, 1.0]:
		var post: Vector2 = back_left.lerp(back_right, t)
		_rect(roundi(post.x) - 1, roundi(post.y) - 37, 3, 37, "wood")
		_line(post + Vector2(-1, -37), post + Vector2(-1, -1), "wood_light")
	var tones := ["sand", "tan", "sand_dark", "wood_light", "sand"]
	for bar in [35, 22]:
		_thick_line(back_left + Vector2(0, -bar), back_right + Vector2(0, -bar), "wood_light", "wood_dark")
		for index in range(5):
			var hook: Vector2 = back_left.lerp(back_right, .14 + index * .18) + Vector2(0, -bar + 1)
			var tone: String = tones[(index + bar) % tones.size()]
			_pxv(hook + Vector2(-1, 0), tone)
			_pxv(hook + Vector2(1, 0), tone)
			_poly([hook + Vector2(-1, 1), hook + Vector2(1, 1), hook + Vector2(2, 5), hook + Vector2(1, 9), hook + Vector2(-1, 9), hook + Vector2(-2, 5)], tone)
			_pxv(hook + Vector2(0, 5), "clay")
	_tex_poly([_iso(-.4, .1), _iso(.3, .05), _iso(.42, .16), _iso(-.3, .2)], ["linen", "cream", "bone"], 4)


## Monte de sal grosso com a pá de madeira enfiada.
func _salt_heap() -> void:
	var mound := [Vector2(-20, 2), Vector2(-14, -6), Vector2(-6, -13), Vector2(2, -15), Vector2(9, -11), Vector2(16, -4), Vector2(20, 2), Vector2(4, 7), Vector2(-10, 6)]
	_tex_poly(mound, ["cream", "linen", "sky"], 7)
	_tex_poly([Vector2(4, 7), Vector2(20, 2), Vector2(16, -4), Vector2(9, -11), Vector2(6, -3)], ["linen", "bone"], 11)
	_line(Vector2(-6, -13), Vector2(2, -15), "sky")
	_thick_line(Vector2(6, -10), Vector2(15, -30), "wood_light", "wood_dark")
	_poly([Vector2(2, -6), Vector2(8, -9), Vector2(9, -13), Vector2(3, -11)], "wood_light")
	_line(Vector2(2, -6), Vector2(8, -9), "wood_dark")


## Dois cestos de peixe fresco, com rabos e cabeças à mostra.
func _fish_baskets() -> void:
	for basket: Array in [[Vector2(-7, -1), 7, 9], [Vector2(8, 3), 6, 8]]:
		var at: Vector2 = basket[0]
		var half: int = basket[1]
		var tall: int = basket[2]
		for row in range(tall):
			for x in range(-half, half + 1):
				var weave := posmod(x + (row / 2) * 2, 4) < 2
				var tone := "wood_light" if weave else "tan"
				if x > half - 3: tone = "wood" if weave else "wood_light"
				if row == 0: tone = "wood_dark"
				_px(roundi(at.x) + x, roundi(at.y) - row, tone)
		var rim := at + Vector2(0, -tall)
		_ellipse(rim, half, 3, "wood_dark")
		for fish: Array in [[Vector2(-3, -1), "sage"], [Vector2(2, -2), "lichen"], [Vector2(-1, 1), "stone_light"], [Vector2(3, 1), "sage"]]:
			var spot: Vector2 = rim + fish[0]
			_line(spot + Vector2(-2, 0), spot + Vector2(2, -1), fish[1])
			_pxv(spot + Vector2(3, -2), "bone")
		_ellipse(rim, half, 3, "wood_light", true, true)


## Peixes secos em cordões, pendurados de uma ripa.
func _dried_fish_l() -> void:
	_thick_line(_wl(-.5, 48), _wl(.5, 48), "wood_light", "wood_dark")
	for index in range(5):
		var top := _wl(-.4 + index * .2, 47)
		_line(top, top + Vector2(0, 4), "tan")
		for fish in range(2 + index % 2):
			var at := top + Vector2(0, 6 + fish * 8)
			var tone: String = ["tan", "sand_dark", "wood_light"][(index + fish) % 3]
			_poly([at + Vector2(-1, -2), at + Vector2(1, -2), at + Vector2(2, 2), at + Vector2(1, 5), at + Vector2(-1, 5), at + Vector2(-2, 2)], tone)
			_pxv(at + Vector2(0, 1), "clay")


## Ferramentas do sal na parede: a pá larga, o rodo de raspar e a peneira.
func _salt_tools_r() -> void:
	for peg in [-.34, 0.0, .32]:
		_pxv(_wr(peg, 47), "umber")
	var shovel := _wr(-.34, 47)
	_line(shovel, shovel + Vector2(0, 20), "wood_light")
	_poly([shovel + Vector2(-3, 19), shovel + Vector2(3, 19), shovel + Vector2(3, 27), shovel + Vector2(-3, 27)], "wood")
	_line(shovel + Vector2(-3, 27), shovel + Vector2(3, 27), "cream")
	var rake := _wr(0.0, 47)
	_line(rake, rake + Vector2(0, 22), "wood_light")
	_line(rake + Vector2(-5, 22), rake + Vector2(5, 22), "wood")
	for tooth in range(-5, 6, 2):
		_pxv(rake + Vector2(tooth, 23), "wood_dark")
	var sieve := _wr(.32, 44) + Vector2(0, 8)
	_ellipse(sieve, 6, 6, "wood_light", true)
	for line in [-3, 0, 3]:
		_line(sieve + Vector2(-4, line), sieve + Vector2(4, line), "tan")
		_line(sieve + Vector2(line, -4), sieve + Vector2(line, 4), "tan")
	_line(_wr(.32, 47), sieve + Vector2(0, -6), "tan")


# --- Armazém do Cobre (Cais do Cobre) ---------------------------------------------------------

## Âncoras de pedra dos navios do cobre: uma em pé, outra deitada, com o furo da corda.
func _anchor_stones() -> void:
	var lying := _top_box(Vector2(.14, .08), Vector2(.5, .34), 0, 5, ["stone_light", "stone", "stone_dark"])
	_ellipse((lying[0] + lying[2]) * .5, 2, 1, "soot")
	var foot := _iso(-.22, -.06)
	_tex_poly([foot + Vector2(-6, 0), foot + Vector2(6, 0), foot + Vector2(4, -18), foot + Vector2(-4, -18)], ["stone_light", "stone", "stone_light"], 5)
	_poly([foot + Vector2(6, 0), foot + Vector2(8, -2), foot + Vector2(6, -19), foot + Vector2(4, -18)], "stone_dark")
	_ellipse(foot + Vector2(0, -14), 2, 2, "soot")
	_line(foot + Vector2(1, -14), foot + Vector2(9, -6), "tan")
	_line(foot + Vector2(9, -6), foot + Vector2(14, 2), "tan")
	_ellipse(foot + Vector2(17, 3), 4, 2, "tan", true)


## Cavalete com os remos do navio, de pá larga, em pé.
func _oars_rack() -> void:
	_box(1.2, .3, 4, "wood_light", "wood", "wood_dark")
	var back_left := _iso(-.55, 0)
	var back_right := _iso(.55, 0)
	for t in [0.0, 1.0]:
		var post: Vector2 = back_left.lerp(back_right, t)
		_rect(roundi(post.x) - 1, roundi(post.y) - 30, 3, 27, "wood")
		_line(post + Vector2(-1, -30), post + Vector2(-1, -4), "wood_light")
	for t in [.18, .4, .62, .84]:
		var foot: Vector2 = back_left.lerp(back_right, t) + Vector2(0, -4)
		_line(foot, foot + Vector2(0, -30), "tan")
		_line(foot + Vector2(1, 0), foot + Vector2(1, -30), "wood")
		var blade := foot + Vector2(0, -30)
		_poly([blade + Vector2(0, 1), blade + Vector2(3, -4), blade + Vector2(3, -14), blade + Vector2(0, -17), blade + Vector2(-2, -14), blade + Vector2(-2, -4)], "wood_light")
		_line(blade + Vector2(0, -1), blade + Vector2(0, -15), "wood")
		_pxv(blade + Vector2(1, -8), "rust")
	_thick_line(back_left + Vector2(0, -24), back_right + Vector2(0, -24), "wood_light", "wood_dark")


## Caldeirões e jarros de cobre batido, prontos para embarcar.
func _copper_vessels() -> void:
	var copper := ["bronze_light", "bronze", "bronze_dark"]
	_lathe(_iso(-.12, -.1), [[0, 6], [-3, 9], [-9, 10], [-12, 9], [-13, 10]], copper, 3)
	_ellipse(_iso(-.12, -.1) + Vector2(0, -13), 9, 3, "bronze_dark")
	_lathe(_iso(-.12, -.1) + Vector2(0, -12), [[0, 4], [-3, 6], [-6, 6], [-7, 7]], copper, 5)
	_ellipse(_iso(-.12, -.1) + Vector2(0, -19), 6, 2, "bronze_dark")
	_lathe(_iso(.22, .14), [[0, 3], [-3, 5], [-8, 5], [-11, 2], [-14, 2], [-15, 3]], copper, 7)
	_line(_iso(.22, .14) + Vector2(5, -12), _iso(.22, .14) + Vector2(7, -6), "bronze_dark")
	_lathe(_iso(-.3, .2), [[0, 5], [-2, 6], [-4, 6]], copper, 9)
	for patina in [Vector2(-8, -6), Vector2(6, -2), Vector2(-14, 1)]:
		_pxv(patina, "malachite")


## Relevo pintado de um navio de carga: casco curvo, mastro com a vela, remadores e a
## água em zigue-zague.
func _ship_relief_r() -> void:
	_limestone_panel("r", .52, 14, 46)
	_wall_bitmap("r", 0.0, 42, [
		"..............GG..............",
		"..............GG..............",
		"........mmmmmmmmmmmmmm........",
		"........mmmmmmmmmmmmmm........",
		"........mmmmmmmmmmmmmm........",
		"........mmmmmmmmmmmmmm........",
		"........mmmmmmmmmmmmmm........",
		"........mmmmmmmmmmmmmm........",
		"..............GG..............",
		"..t...........GG.........t....",
		"...t..k.k.k.k.GG.k.k.k..t.....",
		"r...ttwwwwwwwwwwwwwwwwwtt...rr",
		".rr..ttwwwwwwwwwwwwwwwtt..rr..",
		"...rrr.tttttttttttttttt.rr....",
		"......rrrrrrrrrrrrrrrrrr......",
		"..............................",
		".L...L...L...L...L...L...L...L",
		"L.L.L.L.L.L.L.L.L.L.L.L.L.L.L.",
		"...L...L...L...L...L...L...L.."], {"G": "wood_dark", "m": "cream", "t": "wood", "w": "tan", "k": "ink", "r": "rust", "L": "lapis"})


## Rede de carga pendurada em dois pinos, com boias de cortiça e pesos de pedra.
func _net_hooks_l() -> void:
	var left := _wl(-.44, 46)
	var right := _wl(.44, 46)
	for peg in [left, right]:
		_rect(roundi(peg.x) - 1, roundi(peg.y) - 1, 2, 2, "umber")
	for step in range(9):
		var top: Vector2 = left.lerp(right, step / 8.0) + Vector2(0, 1 + absf(step - 4) * -.4 + 2)
		var sag := 4.0 - absf(step - 4)
		_line(top, top + Vector2(-4, 22 + sag), "tan")
		_line(top, top + Vector2(4, 22 + sag), "tan")
		if step % 2 == 0:
			_rect(roundi(top.x) - 1, roundi(top.y), 3, 2, "gold_dark")
		else:
			_rect(roundi(top.x), roundi(top.y + 22 + sag), 2, 2, "stone_dark")
	_line(left, right, "wood_light")


## Painel de calcário pintado com a borda de blocos coloridos, para os relevos.
func _limestone_panel(wall: String, half: float, h0: float, h1: float) -> void:
	var blocks := ["lapis", "sky", "rust", "sky", "malachite", "sky"]
	var paint := func(s: float, h: float) -> String:
		if half - absf(s) < 2.0 / 32.0:
			return blocks[posmod(floori(h / 3.0), blocks.size())]
		if h - h0 < 2.0 or h1 - h < 2.0:
			return blocks[posmod(floori(s * 32.0 / 3.0), blocks.size())]
		return "bone" if posmod(floori(h * 1.7 + s * 29.0), 9) != 0 else "linen"
	_wall_paint(wall, -half, half, h0, h1, paint)


## Desenho de pixels pintado na própria parede (relevo): `rows` de cima para baixo,
## colunas da esquerda para a direita na tela; "." fica vazio.
func _wall_bitmap(wall: String, center: float, top: float, rows: Array, tones: Dictionary) -> void:
	var width := 0
	for row in rows:
		width = maxi(width, str(row).length())
	var dir := -1.0 if wall == "l" else 1.0
	for r in range(rows.size()):
		var line := str(rows[r])
		for c in range(line.length()):
			var key := line[c]
			if not tones.has(key):
				continue
			var s := center + dir * (c + .5 - width * .5) / 32.0
			var h := top - r - .5
			_pxv(Vector2(32.0 * dir * s, 16.0 * s - h), tones[key])


# --- Primitivas -----------------------------------------------------------------

## Pinta pixel a pixel um trecho da parede: `s` ao longo (tiles), `h` para cima (px).
## `paint` devolve o tom do ponto ou "" para deixá-lo vazio.
func _wall_paint(wall: String, s0: float, s1: float, h0: float, h1: float, paint: Callable) -> void:
	var dir := -1.0 if wall == "l" else 1.0
	var corners := [Vector2(32.0 * dir * s0, 16.0 * s0 - h0), Vector2(32.0 * dir * s1, 16.0 * s1 - h0), Vector2(32.0 * dir * s1, 16.0 * s1 - h1), Vector2(32.0 * dir * s0, 16.0 * s0 - h1)]
	var bounds := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		bounds = bounds.expand(corner)
	for y in range(floori(bounds.position.y), ceili(bounds.end.y) + 1):
		for x in range(floori(bounds.position.x), ceili(bounds.end.x) + 1):
			var s := dir * (x + .5) / 32.0
			var h := 16.0 * s - (y + .5)
			if s < s0 or s > s1 or h < h0 or h > h1:
				continue
			var tone: String = paint.call(s, h)
			if tone != "":
				_px(x, y, tone)


## Ponto de um quadrilátero (fundo-esq., fundo-dir., frente-dir., frente-esq.).
func _bilerp(quad: PackedVector2Array, u: float, v: float) -> Vector2:
	return quad[0].lerp(quad[1], u).lerp(quad[3].lerp(quad[2], u), v)


func _dotted(a: Vector2, b: Vector2, color: String) -> void:
	var steps := maxi(absi(roundi(b.x - a.x)), absi(roundi(b.y - a.y)))
	for step in range(0, steps + 1, 2):
		_pxv(a.lerp(b, step / float(maxi(1, steps))), color)


func _begin() -> void:
	_img = Image.create_empty(CELL.x, CELL.y, false, Image.FORMAT_RGBA8)


func _end(name: String) -> void:
	_frames.append(_img)
	if not _sprites.has(name):
		_sprites[name] = {"frames": []}
	_sprites[name]["frames"].append(_frames.size() - 1)


func _iso(tx: float, ty: float) -> Vector2:
	return Vector2((tx - ty) * 32.0, (tx + ty) * 16.0)


func _face(a: Vector2, b: Vector2, t: float, h: float) -> Vector2:
	return a.lerp(b, t) + Vector2(0, -h)


func _px(x: int, y: int, color: String) -> void:
	var point := PIVOT + Vector2i(x, y)
	if point.x >= 0 and point.y >= 0 and point.x < CELL.x and point.y < CELL.y:
		_img.set_pixelv(point, Color(PAL[color]))


func _pxv(point: Vector2, color: String) -> void:
	_px(roundi(point.x), roundi(point.y), color)


func _rect(x: int, y: int, w: int, h: int, color: String) -> void:
	for row in range(h):
		for column in range(w):
			_px(x + column, y + row, color)


func _poly(points: Array, color: String) -> void:
	_tex_poly(points, [color], 0)


## Preenche com tons da paleta escolhidos por um ruído fixo (textura de pedra/madeira).
## O primeiro tom domina; os outros salpicam.
func _tex_poly(points: Array, tones: Array, seed: int) -> void:
	var polygon := PackedVector2Array(points)
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	for y in range(floori(bounds.position.y), ceili(bounds.end.y) + 1):
		for x in range(floori(bounds.position.x), ceili(bounds.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + .5, y + .5), polygon):
				_px(x, y, tones[_pick(x, y, seed, tones.size())])


func _pick(x: int, y: int, seed: int, count: int) -> int:
	if count == 1:
		return 0
	var noise := absi((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) % 100
	if noise < 62:
		return 0
	return 1 + noise % (count - 1)


func _line(a: Vector2, b: Vector2, color: String) -> void:
	var from := Vector2i(roundi(a.x), roundi(a.y))
	var to := Vector2i(roundi(b.x), roundi(b.y))
	var delta := Vector2i(absi(to.x - from.x), -absi(to.y - from.y))
	var step := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var error := delta.x + delta.y
	while true:
		_px(from.x, from.y, color)
		if from == to:
			break
		var twice := 2 * error
		if twice >= delta.y:
			error += delta.y
			from.x += step.x
		if twice <= delta.x:
			error += delta.x
			from.y += step.y


func _thick_line(a: Vector2, b: Vector2, color: String, under: String) -> void:
	_line(a + Vector2(0, 1), b + Vector2(0, 1), under)
	_line(a, b, color)


## Elipse cheia; `ring` pinta só a borda e `front_only` só a metade de baixo (a borda
## da frente de um cesto, que passa diante do que está dentro).
func _ellipse(center: Vector2, rx: float, ry: float, color: String, ring: bool = false, front_only: bool = false) -> void:
	for y in range(floori(center.y - ry), ceili(center.y + ry) + 1):
		if front_only and y < roundi(center.y):
			continue
		for x in range(floori(center.x - rx), ceili(center.x + rx) + 1):
			var d := pow((x - center.x) / rx, 2) + pow((y - center.y) / ry, 2)
			if ring:
				if d <= 1.0 and d >= .55:
					_px(x, y, color)
			elif d <= 1.0:
				_px(x, y, color)


## Objeto torneado (pote, cesto): `profile` lista [dy, meia-largura] de baixo para
## cima; à esquerda tom claro, no meio o médio e à direita o escuro.
func _lathe(base: Vector2, profile: Array, tones: Array, seed: int) -> void:
	var top := int(profile[profile.size() - 1][0])
	for dy in range(0, top - 1, -1):
		var half := 0.0
		for index in range(profile.size() - 1):
			var a: Array = profile[index]
			var b: Array = profile[index + 1]
			if dy <= int(a[0]) and dy >= int(b[0]):
				var span := float(int(a[0]) - int(b[0]))
				var t := 0.0 if span == 0.0 else float(int(a[0]) - dy) / span
				half = lerpf(float(a[1]), float(b[1]), t)
				break
		var width := roundi(half)
		for x in range(-width, width + 1):
			var side := float(x) / maxf(1.0, float(width))
			var tone: String = tones[1]
			if side < -.35: tone = tones[0]
			elif side > .45: tone = tones[2]
			if _pick(x + roundi(base.x), dy, seed, 3) == 2 and absf(side) < .8:
				tone = tones[0] if side < 0 else tones[1]
			_px(roundi(base.x) + x, roundi(base.y) + dy, tone)


## Caixa isométrica (medidas em tiles), devolve o tampo: fundo, direita, frente, esquerda.
func _box(size_x: float, size_y: float, height: float, top: String, left: String, right: String) -> PackedVector2Array:
	var a := _iso(-size_x * .5, -size_y * .5)
	var b := _iso(size_x * .5, -size_y * .5)
	var c := _iso(size_x * .5, size_y * .5)
	var d := _iso(-size_x * .5, size_y * .5)
	var up := Vector2(0, -height)
	_tex_poly([d, c, c + up, d + up], [left, left, top], 31)
	_tex_poly([b, c, c + up, b + up], [right, right, left], 37)
	_tex_poly([a + up, b + up, c + up, d + up], [top, top, left], 41)
	_line(c, c + up, "umber")
	_line(d + up, c + up, top)
	return PackedVector2Array([a + up, b + up, c + up, d + up])


## Caixinha apoiada no tampo de outra peça (altura `base`), devolve o tampo dela.
func _top_box(center: Vector2, size: Vector2, base: float, height: float, tones: Array) -> PackedVector2Array:
	var a := _iso(center.x - size.x * .5, center.y - size.y * .5) + Vector2(0, -base)
	var b := _iso(center.x + size.x * .5, center.y - size.y * .5) + Vector2(0, -base)
	var c := _iso(center.x + size.x * .5, center.y + size.y * .5) + Vector2(0, -base)
	var d := _iso(center.x - size.x * .5, center.y + size.y * .5) + Vector2(0, -base)
	var up := Vector2(0, -height)
	_poly([d, c, c + up, d + up], tones[1])
	_poly([b, c, c + up, b + up], tones[2])
	_tex_poly([a + up, b + up, c + up, d + up], [tones[0], tones[1]], 43)
	return PackedVector2Array([a + up, b + up, c + up, d + up])


## Contorno escuro de 1 pixel em volta da silhueta, como nos móveis v4.
func _outline(color: String = "ink") -> void:
	var source := _img.duplicate() as Image
	for y in range(CELL.y):
		for x in range(CELL.x):
			if source.get_pixel(x, y).a > 0:
				continue
			for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var neighbor: Vector2i = Vector2i(x, y) + direction
				if neighbor.x >= 0 and neighbor.y >= 0 and neighbor.x < CELL.x and neighbor.y < CELL.y and source.get_pixelv(neighbor).a > 0:
					_img.set_pixel(x, y, Color(PAL[color]))
					break


# --- Arquivos -------------------------------------------------------------------

## Base no chão (mesma ordem de interiors_v4: fundo, direita, frente, esquerda) e
## colunas pintadas de cada peça, medidas nos pixels de todos os quadros.
func _finish_sprites() -> void:
	for name in _sprites:
		var sprite: Dictionary = _sprites[name]
		if BACKS.has(name):
			sprite["ground_base"] = _v4["sprites"][BACKS[name]]["ground_base"].duplicate(true)
			sprite["placement"] = "floor"
		elif FLOOR.has(name):
			var size: Vector2 = FLOOR[name]
			var base := []
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := _iso(size.x * .5 * corner.x, size.y * .5 * corner.y)
				base.append([point.x, point.y])
			sprite["ground_base"] = base
			sprite["placement"] = "floor"
		else:
			sprite["placement"] = "wall_left" if name.ends_with("_l") else "wall_right"
		var low := CELL.x
		var high := 0
		for index in sprite["frames"]:
			var frame: Image = _frames[index]
			for x in range(CELL.x):
				for y in range(CELL.y):
					if frame.get_pixel(x, y).a > 0:
						low = mini(low, x)
						high = maxi(high, x + 1)
						break
		sprite["painted_columns"] = [low - PIVOT.x, high - PIVOT.x]
		if not sprite.has("fps"):
			sprite["fps"] = 1.0
			sprite["sequence"] = [0]


func _write_pxo() -> void:
	var frames := []
	for index in range(_frames.size()):
		frames.append({"cels": [{"opacity": 1.0, "z_index": 0}], "duration": 1.0})
	var tags := []
	for name in _sprites:
		var list: Array = _sprites[name]["frames"]
		tags.append({"name": name, "color": "6db0a4ff", "from": int(list[0]) + 1, "to": int(list[list.size() - 1]) + 1})
	var data := {
		"pixelorama_version": "v1.2.3-stable", "pxo_version": 7,
		"size_x": CELL.x, "size_y": CELL.y, "color_mode": 5,
		"layers": [{"name": "Detalhes", "type": 0, "new_cels_linked": false, "visible": true, "locked": false, "blend_mode": 0, "opacity": 1.0, "parent": -1, "effects": []}],
		"frames": frames, "tags": tags, "fps": 12.0, "current_frame": 0, "current_layer": 0,
		"export_profile": {"orientation": "1", "lines_count": str(COLUMNS), "current_tab": "1", "crop_mode": "0", "resize": "100", "interpolation": "0"}
	}
	var zip := ZIPPacker.new()
	var error := zip.open(ProjectSettings.globalize_path(PXO))
	assert(error == OK, "não foi possível criar " + PXO)
	_zip_file(zip, "mimetype", "application/x-pixelorama".to_utf8_buffer())
	_zip_file(zip, "data.json", JSON.stringify(data).to_utf8_buffer())
	for index in range(_frames.size()):
		_zip_file(zip, "image_data/frames/%d/layer_1" % (index + 1), _frames[index].get_data())
	_zip_file(zip, "preview.png", _frames[0].save_png_to_buffer())
	zip.close()


func _zip_file(zip: ZIPPacker, path: String, bytes: PackedByteArray) -> void:
	zip.start_file(path)
	zip.write_file(bytes)
	zip.close_file()


func _plan() -> Dictionary:
	return {
		"version": 1, "pixel_art": true,
		"canvas": [CELL.x, CELL.y], "pivot": [PIVOT.x, PIVOT.y], "columns": COLUMNS,
		"frames": _frames.size(), "texture": TEXTURE,
		"source": "res://art/pixelorama/interiors_decor_v1/interiors_decor_v1.pxo",
		"sprites": _sprites
	}


func _write_plan() -> void:
	var file := FileAccess.open(PLAN, FileAccess.WRITE)
	file.store_string(JSON.stringify(_plan(), "\t"))
	file.close()


## O atlas do jogo: mesmos pixels dos cels, 8 colunas, como a exportação do Pixelorama.
func _write_atlas() -> void:
	var rows := ceili(_frames.size() / float(COLUMNS))
	var sheet := Image.create_empty(CELL.x * COLUMNS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	for index in range(_frames.size()):
		sheet.blit_rect(_frames[index], Rect2i(Vector2i.ZERO, CELL), Vector2i((index % COLUMNS) * CELL.x, (index / COLUMNS) * CELL.y))
	sheet.save_png(TEXTURE)
	var file := FileAccess.open(MANIFEST, FileAccess.WRITE)
	file.store_string(JSON.stringify(_plan(), "\t"))
	file.close()


func _write_preview() -> void:
	var rows := ceili(_frames.size() / float(COLUMNS))
	var sheet := Image.create_empty(CELL.x * COLUMNS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("0b1a1f"))
	for index in range(_frames.size()):
		sheet.blend_rect(_frames[index], Rect2i(Vector2i.ZERO, CELL), Vector2i((index % COLUMNS) * CELL.x, (index / COLUMNS) * CELL.y))
	sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa"))
	sheet.save_png("res://qa/interiors_decor_v1_preview.png")
