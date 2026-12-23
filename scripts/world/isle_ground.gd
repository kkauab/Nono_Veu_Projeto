extends Node2D
## Chão natural das ilhas: cada ilha inteira numa imagem só, com praia, lama ou rocha no lugar do paredão. Arte feita por
## tools/blender/ilha_natural/ (chao.py: Bennu; ilhas.py: Íbis e Recife). Só desenho: os temas dos tiles, a colisão, a linha
## da água, o mapa e os saves são os de isle_layout.gd, far_isles_layout.gd e port_layout.gd; as plantas daqui não têm colisão.
## Desligar uma ilha: project.godot [nono_veu] arte_3d2d/ilha_natural (Bennu), ilha_ibis ou ilha_recife = false; todas: "-- --arte-antiga".
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Arvores = preload("res://scripts/world/arvores_3d.gd")
const IsleLayout = preload("res://scripts/world/isle_layout.gd")
const FarIslesLayout = preload("res://scripts/world/far_isles_layout.gd")
const DIR := "res://assets/world/ilha_bennu_v1/"
## Canto da imagem no mundo (o mesmo OX, OY do gerador).
const ORIGIN := Vector2(-2100, 2190)
## "step": quanto vale cada número de superficie.png.
const ISLES := {
	"isle": {"key": "ilha_natural", "dir": DIR, "origin": ORIGIN, "step": 40.0, "node": "IsleGround"},
	"ibis": {"key": "ilha_ibis", "dir": "res://assets/world/ilha_ibis_v1/", "origin": Vector2(-3700, 1640), "step": 32.0, "node": "IsleGroundIbis"},
	"wreck": {"key": "ilha_recife", "dir": "res://assets/world/ilha_recife_v1/", "origin": Vector2(-150, 3170), "step": 32.0, "node": "IsleGroundRecife"},
}
var isle := "isle"
var _ground: Texture2D


## Papiro ou junco sem colisão, ordenado com os atores; some um pouco quando alguém passa atrás.
## Desenho em papiros.png: quatro moitas, em três alturas.
class Plant extends Node2D:
	var sheet: Texture2D
	var source: Rect2
	var pivot: Vector2
	var tall := 58.0
	var _tick := 0.0

	func _process(delta: float) -> void:
		_tick += delta
		if _tick < .12: return
		_tick = 0.0
		var hides := false
		for group in ["player", "enemies"]:
			for body: Node2D in get_tree().get_nodes_in_group(group):
				var d := body.global_position - global_position
				hides = hides or (absf(d.x) < 30.0 and d.y < -2.0 and d.y > -tall - 4.0)
		modulate.a = .42 if hides else 1.0

	func _draw() -> void:
		draw_texture_rect_region(sheet, Rect2(-pivot, source.size), source)


static func on(id := "isle") -> bool:
	var info: Dictionary = ISLES[id]
	return Arte3D2D.on(info["key"]) and ResourceLoader.exists(info["dir"] + "chao.png") and ResourceLoader.exists(info["dir"] + "espuma.png")


## A ilha cuja imagem cobre este tile (tudo menos o píer), ou "".
static func isle_of(tile: Vector2i) -> String:
	if IsleLayout.theme_at(tile) not in ["", "wood"]: return "isle"
	var id := FarIslesLayout.isle_at(Vector2(tile))
	return id if id != "" and FarIslesLayout.theme_at(id, tile) not in ["", "wood"] else ""


static func covers(tile: Vector2i) -> bool:
	return isle_of(tile) != ""


## O chão deste tile é o da imagem: o port_layout.gd não desenha o piso antigo.
static func paints(tile: Vector2i) -> bool:
	var id := isle_of(tile)
	return id != "" and on(id)


## Borda natural (sem paredão nem escada).
static func beach(tile: Vector2i) -> bool:
	return paints(tile)


static func mount(layout: Node2D) -> void:
	for id in ISLES:
		if not on(id): continue
		var ground = load("res://scripts/world/isle_ground.gd").new()
		ground.isle = id
		layout.add_child(ground)


func _ready() -> void:
	var info: Dictionary = ISLES[isle]
	name = info["node"]
	_ground = load(info["dir"] + "chao.png")
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var foam := Sprite2D.new()
	foam.name = "Foam"
	foam.texture = load(info["dir"] + "espuma.png")
	foam.centered = false
	foam.position = info["origin"]
	foam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var wave := ShaderMaterial.new()
	wave.shader = preload("res://assets/shaders/isle_beach_foam.gdshader")
	foam.material = wave
	add_child(foam)
	if FileAccess.file_exists(info["dir"] + "plantas.json"): _plant.call_deferred(info["dir"] + "plantas.json")


func _draw() -> void:
	draw_texture(_ground, ISLES[isle]["origin"])


## Depois que o mundo montou os atores (port_demo.gd): as plantas entram na mesma ordenação deles.
func _plant(path: String) -> void:
	var stage := get_parent().get_parent() if is_inside_tree() else null
	var actors := stage.get_node_or_null("DepthSortedWorld") as Node2D if stage != null else null
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if actors == null or not read is Dictionary: return
	if read["plantas"].is_empty(): return
	var sheet: Texture2D = load(str(ISLES[isle]["dir"]) + "papiros.png")
	var cell := float(read["celula"])
	for item in read["plantas"]:
		var plant := Plant.new()
		plant.sheet = sheet
		plant.source = Rect2(Vector2(int(item[0]) % 4, int(item[0]) / 4) * cell, Vector2(cell, cell))
		plant.pivot = Arvores.PLANT_PIVOT
		plant.tall = float(read["alturas"][int(item[0])])
		plant.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plant.position = PortLayout.iso(Vector2(item[1], item[2])).round()
		plant.add_to_group("isle_plants")
		actors.add_child(plant)
