extends Node2D

## Chão e paredes pintados das Catacumbas do Eco (docs/CATACUMBAS.md, entrega 4), em blocos de 1024 px.
## Arte em assets/world/catacumbas_v1, feita por tools/catacumbas_pintadas/pintar.py a partir de
## catacombs_layout.gd. Só desenho: tiles, colisão, água, luzes e peças continuam nos módulos de sempre.
## Desligar: project.godot [nono_veu] arte_3d2d/catacumbas=false, "-- --catacumbas-antigas" ou "-- --arte-antiga".

const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Port = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const DIR := "res://assets/world/catacumbas_v1/"
static var _data := {}

## Com o Nicho Velado aberto, os blocos dele cobrem os da rocha fechada.
var revealed := false


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DIR + "catacumbas.json"):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "catacumbas.json"))
		if read is Dictionary:
			_data = read
	return _data


static func path(what: String, block: Array) -> String:
	return DIR + "%s_%d_%d.png" % [what, block[0], block[1]]


static func on() -> bool:
	if "--catacumbas-antigas" in OS.get_cmdline_user_args() or not Arte3D2D.on("catacumbas") or data().is_empty():
		return false
	for what in ["chao", "velado"]:
		for block: Array in data()[what]:
			if not ResourceLoader.exists(path(what, block)):
				return false
	return true


## Canto do bloco no mundo.
static func corner(block: Array) -> Vector2:
	var origin: Array = data()["origem"]
	return Port.iso(Vector2(Plan.ORIGIN)) - Vector2(origin[0], origin[1]) + Vector2(block[0], block[1]) * float(data()["lado"])


func _ready() -> void:
	name = "CatacumbasPintadas"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for what in ["chao", "velado"] if revealed else ["chao"]:
		for block: Array in data()[what]:
			var sprite := Sprite2D.new()
			sprite.texture = load(path(what, block))
			sprite.centered = false
			sprite.position = corner(block)
			add_child(sprite)
