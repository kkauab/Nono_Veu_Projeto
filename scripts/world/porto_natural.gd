extends Node2D
## Porto natural (docs/PORTO_NATURAL.md): o Porto inteiro com ruas de laje, chão próprio de cada bairro, margens, cais e
## divisórias, em blocos de até 1024 px. Arte em assets/world/porto_natural_v2, feita por tools/blender/porto_natural/porto.py.
## Só desenho: temas dos tiles, colisão, passagens, linha da água, mapa e saves continuam os de port_layout.gd; nenhuma peça
## daqui tem colisão. A madeira dos píeres continua desenhada pelo port_layout.gd.
## Desligar: project.godot [nono_veu] arte_3d2d/porto_natural=false ou "-- --porto-antigo" ou "-- --arte-antiga".
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Arvores = preload("res://scripts/world/arvores_3d.gd")
const DIR := "res://assets/world/porto_natural_v2/"
## Papiros em três alturas, os mesmos da Ilha do Íbis (tools/blender/ilha_natural/ilhas.py).
const REEDS := "res://assets/world/ilha_ibis_v1/papiros.png"
static var _data := {}
static var _covered := {}


## O que passa do chão (muro, canteiro, ruína), um tile por vez, ordenado com os atores pelo centro do tile.
class Relief extends Node2D:
	var sheet: Texture2D
	var source: Rect2
	var offset: Vector2

	func _draw() -> void:
		draw_texture_rect_region(sheet, Rect2(offset, source.size), source)


## Planta da folha das ilhas (arvores_3d_v1/plantas.png), sem colisão.
class Plant extends Node2D:
	var entry: Dictionary
	var reeds := -1   # quadro de papiros.png: desenho + 4 * altura
	var sheet: Texture2D

	func _draw() -> void:
		if reeds < 0: Arvores.draw(self, entry)
		else: draw_texture_rect_region(sheet, Rect2(-Arvores.PLANT_PIVOT, Vector2(96, 96)), Rect2(Vector2(reeds % 4, reeds / 4) * 96.0, Vector2(96, 96)))


static func on() -> bool:
	if "--porto-antigo" in OS.get_cmdline_user_args() or not Arte3D2D.on("porto_natural") or data().is_empty():
		return false
	var first: Array = data()["blocos"][0]
	return ResourceLoader.exists(_path("chao", first)) and ResourceLoader.exists(DIR + "altos.png")


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DIR + "porto.json"):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "porto.json"))
		if read is Dictionary:
			_data = read
			for tile in read["tiles"]: _covered[Vector2i(tile[0], tile[1])] = true
	return _data


## Tiles que a imagem cobre por inteiro; os outros continuam desenhados pelo port_layout.gd.
static func covers(tile: Vector2i) -> bool:
	return not data().is_empty() and _covered.has(tile)


static func _path(what: String, block: Array) -> String:
	return DIR + "%s_%d_%d.png" % [what, block[0], block[1]]


## Canto do bloco no mundo: [coluna, linha, recorte x, recorte y].
static func corner(block: Array) -> Vector2:
	var side := float(data()["lado"])
	return Vector2(data()["canto"][0] + block[0] * side + block[2], data()["canto"][1] + block[1] * side + block[3])


func _ready() -> void:
	name = "PortoNatural"
	show_behind_parent = true
	var wave := ShaderMaterial.new()
	wave.shader = preload("res://assets/shaders/isle_beach_foam.gdshader")
	for block: Array in data()["espumas"]:
		var foam := _sprite("espuma", block)
		foam.scale = Vector2(2, 2)   # a espuma é guardada na metade da resolução
		foam.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # são distâncias, não pixels: o risco sai com 1 px
		foam.material = wave
	for block: Array in data()["blocos"]: _sprite("chao", block)
	_people_the_place.call_deferred()


func _sprite(what: String, block: Array) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = "%s_%d_%d" % [what, block[0], block[1]]
	sprite.texture = load(_path(what, block))
	sprite.centered = false
	sprite.position = corner(block)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite


## Depois que o mundo montou os atores (port_demo.gd): muros, plantas e casas entram na mesma ordenação deles.
func _people_the_place() -> void:
	var stage := get_parent().get_parent() if is_inside_tree() else null
	var actors := stage.get_node_or_null("DepthSortedWorld") as Node2D if stage != null else null
	if actors != null: populate(actors)


## Muros, plantas e casas entram entre os atores, para o Senu passar na frente e atrás.
static func populate(actors: Node2D) -> void:
	# Muros soltos: 33 na terra, sem colisão, saem; 42 junto da mureta mudam de desenho. A peça antiga só fica invisível:
	# base e colisão são as mesmas.
	var old := {}
	for spot in data().get("muros_fora", []) + data().get("muros_novos", []): old[Arvores.key(PortLayout.iso(Vector2(spot[0], spot[1])))] = true
	for node in actors.get_children():
		if node is PortProp and node.kind == "wall" and old.has(Arvores.key(node.position)): node.visible = false
	var sheet: Texture2D = load(DIR + "altos.png")
	var cell := Vector2(data()["celula"][0], data()["celula"][1])
	for item in data()["altos"]:
		var part := Relief.new()
		part.sheet = sheet
		part.source = Rect2(Vector2(item[2], item[3]), cell)
		part.offset = Vector2(-48, -24 - float(data()["topo"]))
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.position = (PortLayout.iso(Vector2(item[0], item[1])) + Vector2(.5, .5)).floor()
		part.add_to_group("porto_natural")
		actors.add_child(part)
	var extra := {}
	if FileAccess.file_exists(DIR + "pecas.json"): extra = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pecas.json"))
	var reeds: Texture2D = load(REEDS) if ResourceLoader.exists(REEDS) else null
	for item in extra.get("plantas", []):
		var plant := Plant.new()
		if item[0] is String:
			plant.entry = Arvores.data().get("variantes", {}).get(item[0], {})
		elif reeds != null:
			plant.reeds = int(item[0])
			plant.sheet = reeds
		if plant.entry.is_empty() and plant.reeds < 0:
			plant.free()
			continue
		plant.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plant.position = PortLayout.iso(Vector2(item[1], item[2])).round()
		plant.add_to_group("porto_natural")
		actors.add_child(plant)
	for item in extra.get("pecas", []):
		var prop := PortProp.new()
		prop.kind = item[0]
		prop.solid = false
		prop.tint = Color("8d826c")
		prop.position = PortLayout.iso(Vector2(item[1], item[2])).round()
		prop.add_to_group("porto_natural")
		actors.add_child(prop)
