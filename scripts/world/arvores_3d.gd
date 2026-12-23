extends RefCounted
## Árvores 3D+2D do Porto e das ilhas (22/12/2026): troca só o desenho das palmeiras, acácias e sicômoros, e dos arbustos,
## juncos e troncos caídos das ilhas, e põe terra, canteiro ou lajes quebradas no pé. O tipo da peça continua o mesmo: colisão, rotas, IDs e saves não mudam.
## Distribuição fixa em arvores.json, por posição (tools/blender/arvores_3d/distribuir.gd). Sem o JSON, tudo volta ao v7.
## Desligar: project.godot [nono_veu] arte_3d2d/arvores=false ou "-- --arte-antiga".
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const DIR := "res://assets/world/arvores_3d_v1/"
## Tipos trocados e o desenho de quem ainda não está na tabela (peça nova ou mudada de lugar).
const KINDS := {"palm": "tamareira", "acacia": "acacia", "sycamore": "sicomoro",
	"bush_a": "arbusto_a", "bush_b": "florido_a", "reeds": "juncos_a", "driftwood": "tronco_a"}
const TREES := ["palm", "acacia", "sycamore"]
const CELL := 192
const PIVOT := Vector2(96, 176)
## Folha plantas.png: arbustos, juncos e troncos.
const PLANT_CELL := 96
const PLANT_PIVOT := Vector2(48, 80)
const BASE := Vector2(128, 80)
static var _data := {}
static var _loaded := false
static var _trees: Texture2D
static var _plants: Texture2D
static var _bases: Texture2D


## Base no chão: fora da transparência da árvore e abaixo dos personagens e das sombras.
class GroundBase extends Node2D:
	var cell := 0
	var sheet: Texture2D

	func _draw() -> void:
		draw_texture_rect_region(sheet, Rect2(-BASE * .5, BASE), Rect2(Vector2(cell * BASE.x, 0), BASE))


static func data() -> Dictionary:
	if not _loaded:
		_loaded = true
		if Arte3D2D.on("arvores") and FileAccess.file_exists(DIR + "arvores.json") and ResourceLoader.exists(DIR + "arvores.png") and ResourceLoader.exists(DIR + "bases.png"):
			var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "arvores.json"))
			if read is Dictionary:
				_data = read
				_trees = load(DIR + "arvores.png")
				_bases = load(DIR + "bases.png")
				_plants = load(DIR + "plantas.png")
	return _data


## Peça do mundo que este módulo desenha. Os juncos do Porto (PortProp) são outra arte e ficam de fora.
static func replaces(node: Node) -> bool:
	return "kind" in node and "solid" in node and KINDS.has(str(node.get("kind"))) and (node.get("kind") == "palm" or not node is PortProp)


static func key(point: Vector2) -> String:
	return "%d,%d" % [roundi(point.x), roundi(point.y)]


## O que a tabela diz desta palmeira: {"arvore", "base", "desvio"}; vazio se ela não está lá.
static func entry(prop: Node2D) -> Dictionary:
	return data().get("lugares", {}).get(key(prop.global_position), {})


## Árvore desta peça: quadro, tamanho e poleiro. Vazio só com a chave desligada ou sem os arquivos.
static func variant(prop: Node2D) -> Dictionary:
	return data().get("variantes", {}).get(entry(prop).get("arvore", KINDS.get(prop.get("kind"), "")), {})


static func add_base(prop: Node2D) -> void:
	var place := entry(prop)
	if place.get("base", "") == "":
		return
	var base := GroundBase.new()
	base.name = "BaseArvore"
	base.cell = int(data()["bases"].find(place["base"]))
	base.sheet = _bases
	base.top_level = true
	base.z_index = -1
	base.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prop.add_child(base)
	base.global_position = prop.global_position + Vector2(place["desvio"][0], place["desvio"][1])


static func draw(canvas: CanvasItem, tree: Dictionary) -> void:
	# Sem espelhar: a luz vem sempre da esquerda. A variedade está nos quadros.
	canvas.draw_set_transform(Vector2.ZERO)
	if tree.get("folha", "") == "plantas":
		canvas.draw_texture_rect_region(_plants, Rect2(-PLANT_PIVOT, Vector2(PLANT_CELL, PLANT_CELL)), Rect2(int(tree["quadro"]) * PLANT_CELL, 0, PLANT_CELL, PLANT_CELL))
		return
	canvas.draw_texture_rect_region(_trees, Rect2(-PIVOT, Vector2(CELL, CELL)), Rect2(int(tree["quadro"]) * CELL, 0, CELL, CELL))


static func reset() -> void:
	_loaded = false
	_data = {}