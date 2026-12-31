extends RefCounted

## O que chama para a porta da Casa da Vida no pátio do Arquivo (docs/CASA_DA_VIDA.md): luz no vão
## do templo, dois braseiros e dois estandartes ao lado dos degraus. Só peças que o jogo já tem. As
## luzes da noite entram pelo meta `night_lamp`, lido por street_lamps.gd.

const Layout = preload("res://scripts/world/port_layout.gd")
const Crypt = preload("res://scripts/world/catacombs_ground.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const StreetLamps = preload("res://scripts/world/street_lamps.gd")

## [peça, tile do Porto]. Fora do caminho até a porta e dos pontos das estelas.
const PIECES := [
	["sinos_braseiro_b", Vector2(3.25, -31.45)], ["sinos_braseiro_b", Vector2(7.0, -31.7)],
	["sinos_estandarte", Vector2(3.4, -32.1)], ["sinos_estandarte", Vector2(7.75, -31.95)],
]
const FLAME_HEIGHT := 27.0
## O vão pintado em marco_templo.png, e a cor escura dele.
const HOLE := Rect2i(145, 308, 25, 108)
const HOLE_COLOR := Color("372f33")
## Luz do vão, de cima para baixo, em degraus.
const GLOW := [Color("4a2f2a"), Color("6d4029"), Color("95592c"), Color("c07c38"), Color("e0a64f"), Color("f3cd7c")]


## Um pedaço do vão aceso, filho da coluna da fachada que o cobre: tem a ordem e o esmaecer dela.
class Lit extends Node2D:
	var mask: Texture2D
	var region := Rect2()

	func _draw() -> void:
		draw_texture_rect_region(mask, Rect2(Vector2.ZERO, region.size), region)


static func build(game, ground: Node2D) -> void:
	for data in PIECES:
		var art := Bairros3D.entry(data[0])
		if art.is_empty():
			continue
		art = art.duplicate()
		var feet: Array[PackedVector2Array] = [PackedVector2Array(StreetLamps.BASE)]
		art["foundations"] = feet
		var piece := Bairros3D.Decor.new()
		piece.art = art
		piece.solid = true
		piece.position = Layout.iso(data[1]).round()
		piece.add_to_group("bairro3d_tick")
		piece.add_to_group("life_house_gate")
		game.actors.add_child(piece)
		if data[0] == "sinos_estandarte":
			continue
		piece.set_meta("night_lamp", [FLAME_HEIGHT, 150.0, 1.0, true])
		var flame := Crypt.Flame.new()
		flame.ground = ground
		flame.seed = Crypt.fire_seed(data[1])
		flame.size = Vector2(9, 9)
		flame.position = Vector2(0, -FLAME_HEIGHT + 4.0)
		piece.add_child(flame)
	_light_doorway(game)


static func _light_doorway(game) -> void:
	for temple in game.actors.get_children():
		if not temple is PortProp or not temple.has_meta("bairro3d") or str(temple.get_meta("bairro3d")["name"]) != "marco_templo":
			continue
		var art: Dictionary = temple.get_meta("bairro3d")
		var pivot := Vector2i(art["pivot"])
		var mask := _mask(art["image"])
		for column in temple.get_children():
			if not column is PortProp.ArtColumns:
				continue
			var from := maxi(column.from + pivot.x, HOLE.position.x)
			var to := mini(column.to + pivot.x, HOLE.end.x)
			if from >= to:
				continue
			var lit := Lit.new()
			lit.mask = mask
			lit.region = Rect2(from - HOLE.position.x, 0, to - from, HOLE.size.y)
			lit.position = Vector2(from, HOLE.position.y) - Vector2(pivot) - column.position
			lit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			lit.add_to_group("life_house_gate")
			column.add_child(lit)
		# De noite, a claridade que sai do vão.
		var glow := Node2D.new()
		glow.name = "LuzDoTemplo"
		glow.position = temple.position + Vector2(HOLE.get_center().x, HOLE.end.y) - Vector2(pivot)
		glow.set_meta("night_lamp", [40.0, 120.0, 1.0, false])
		game.actors.add_child(glow)
		return


static func _mask(source: Image) -> Texture2D:
	var image := Image.create(HOLE.size.x, HOLE.size.y, false, Image.FORMAT_RGBA8)
	for x in range(HOLE.size.x):
		for y in range(HOLE.size.y):
			var tone := source.get_pixel(HOLE.position.x + x, HOLE.position.y + y)
			if absf(tone.r - HOLE_COLOR.r) + absf(tone.g - HOLE_COLOR.g) + absf(tone.b - HOLE_COLOR.b) > .06:
				continue
			# Mais claro embaixo; a divisa dos tons é pontilhada, como na arte.
			var level := (y - x * .5) / float(HOLE.size.y - 14) * GLOW.size()
			var step := int(level + (.35 if (x + y) % 2 == 0 else 0.0))
			image.set_pixel(x, y, GLOW[clampi(step, 0, GLOW.size() - 1)])
	return ImageTexture.create_from_image(image)
