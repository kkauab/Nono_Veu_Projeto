extends RefCounted

## Luminárias das ruas (docs/DIA_E_NOITE.md): postes que faltavam entre as tochas que o
## Porto já tinha, e a lista de tudo o que ilumina à noite para night_light.gd.
## Os postes ficam na borda do piso, longe de portas, mecanismos e paradas dos moradores;
## foram escolhidos por tools/noite/escolher_postes.gd e tests/day_night_test.gd confere.

const Layout = preload("res://scripts/world/port_layout.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")

## Base do poste no chão, em pixels a partir do pivô.
const BASE := [Vector2(-7, -1), Vector2(0, -5), Vector2(7, -1), Vector2(0, 3)]
## [tile, peça de assets/world/bairros_3d_v1].
const POSTS := [
	[Vector2(22.05, 44.15), "carav_lanterna"],
	[Vector2(81.05, 41.15), "merc_tocha"],
	[Vector2(64.65, 41.15), "jard_lampiao"],
	[Vector2(55.15, 9.15), "carav_lanterna"],
	[Vector2(0.45, 44.15), "carav_lanterna"],
	[Vector2(44.35, 9.15), "carav_lanterna"],
	[Vector2(53.95, 42.15), "carav_lanterna"],
	[Vector2(25.05, 29.15), "merc_tocha"],
	[Vector2(11.85, 42.25), "carav_lanterna"],
	[Vector2(41.35, 42.15), "carav_lanterna"],
	[Vector2(14.15, -8.75), "merc_tocha"],
	[Vector2(56.85, 18.35), "carav_lanterna"],
	[Vector2(31.00, 22.00), "merc_tocha"],
	[Vector2(-4.15, -10.25), "merc_tocha"],
	[Vector2(5.00, -10.00), "merc_tocha"],
	[Vector2(21.00, -27.00), "merc_tocha"],
	[Vector2(66.00, 20.00), "carav_lanterna"],
	[Vector2(87.15, 19.85), "merc_tocha"],
	[Vector2(33.15, -26.85), "merc_tocha"],
	[Vector2(87.15, 35.85), "merc_tocha"],
	[Vector2(76.00, 20.00), "merc_tocha"],
	[Vector2(23.00, -12.00), "carav_lanterna"],
	[Vector2(63.00, 6.00), "merc_tocha"],
	[Vector2(72.15, 39.45), "jard_lampiao"],
	[Vector2(22.15, 36.25), "carav_lanterna"],
	[Vector2(38.15, 19.45), "merc_tocha"],
	[Vector2(-8.75, 13.15), "jard_lampiao"],
	[Vector2(28.75, 8.15), "merc_tocha"],
	[Vector2(50.00, 4.00), "carav_lanterna"],
	[Vector2(59.00, 37.00), "jard_lampiao"],
	[Vector2(11.85, 25.85), "jard_lampiao"],
	[Vector2(5.00, 39.00), "carav_lanterna"],
	[Vector2(38.15, 6.25), "merc_tocha"],
	[Vector2(72.15, 6.65), "merc_tocha"],
	[Vector2(80.00, 34.00), "merc_tocha"],
	[Vector2(11.15, 17.45), "merc_tocha"],
	[Vector2(67.00, 35.00), "jard_lampiao"],
	[Vector2(19.00, 27.00), "jard_lampiao"],
	[Vector2(28.45, -7.85), "carav_lanterna"],
	[Vector2(25.00, -18.00), "carav_lanterna"],
	[Vector2(27.00, -28.00), "merc_tocha"],
	[Vector2(15.85, -24.15), "merc_tocha"],
	[Vector2(17.00, 39.00), "carav_lanterna"],
	[Vector2(10.00, -13.00), "merc_tocha"],
	[Vector2(63.00, 15.00), "carav_lanterna"],
	[Vector2(50.00, 38.00), "carav_lanterna"],
	[Vector2(72.15, 24.05), "carav_lanterna"],
	[Vector2(10.55, 2.15), "merc_tocha"],
	[Vector2(72.15, 15.65), "carav_lanterna"],
	[Vector2(6.75, 44.15), "carav_lanterna"],
	[Vector2(1.00, -14.00), "merc_tocha"],
	[Vector2(86.45, 41.15), "merc_tocha"],
	[Vector2(56.85, 23.75), "carav_lanterna"],
	[Vector2(33.00, 5.00), "merc_tocha"],
	[Vector2(1.85, 18.35), "merc_tocha"],
	[Vector2(81.00, 18.00), "merc_tocha"],
	[Vector2(26.00, 24.00), "merc_tocha"],
	[Vector2(-6.00, 6.00), "jard_lampiao"],
	[Vector2(20.15, 4.15), "merc_tocha"],
	[Vector2(16.65, 44.15), "carav_lanterna"],
	[Vector2(49.75, 9.15), "carav_lanterna"],
	[Vector2(26.25, 18.85), "merc_tocha"],
	[Vector2(59.00, 2.00), "merc_tocha"],
	[Vector2(42.00, 37.00), "carav_lanterna"],
	[Vector2(17.75, -5.15), "merc_tocha"],
	[Vector2(60.15, 10.85), "carav_lanterna"],
	[Vector2(87.15, 10.85), "merc_tocha"],
	[Vector2(36.00, 24.00), "merc_tocha"],
	[Vector2(62.00, 23.00), "carav_lanterna"],
	[Vector2(80.00, 23.00), "merc_tocha"],
	[Vector2(77.00, 38.00), "merc_tocha"],
	[Vector2(30.85, 16.95), "carav_lanterna"],
	[Vector2(1.85, 27.05), "merc_tocha"],
	[Vector2(9.35, -7.85), "merc_tocha"],
	[Vector2(-4.15, -15.35), "merc_tocha"],
	[Vector2(29.35, -2.15), "merc_tocha"],
	[Vector2(33.15, -8.75), "carav_lanterna"],
	[Vector2(6.35, 16.85), "merc_tocha"],
	[Vector2(55.15, -0.85), "carav_lanterna"],
	[Vector2(-5.15, -5.15), "jard_lampiao"],
	[Vector2(12.35, -2.15), "merc_tocha"],
	[Vector2(87.15, 15.35), "merc_tocha"],
	[Vector2(19.00, -10.00), "carav_lanterna"],
	[Vector2(27.00, -14.00), "carav_lanterna"],
	[Vector2(25.00, -24.00), "merc_tocha"],
	[Vector2(6.00, -15.00), "merc_tocha"],
	[Vector2(46.00, 2.00), "carav_lanterna"],
	[Vector2(67.00, 4.00), "merc_tocha"],
	[Vector2(56.85, 13.85), "carav_lanterna"],
	[Vector2(38.15, -2.15), "merc_tocha"],
	[Vector2(60.15, 41.15), "jard_lampiao"],
	[Vector2(20.85, 30.85), "carav_lanterna"],
	[Vector2(72.15, 11.15), "carav_lanterna"],
	[Vector2(87.15, 24.35), "merc_tocha"],
	[Vector2(33.15, -31.35), "merc_tocha"],
	[Vector2(55.15, 31.15), "carav_lanterna"],
	[Vector2(11.85, 21.65), "jard_lampiao"],
	[Vector2(33.15, -22.65), "merc_tocha"],
	[Vector2(45.55, 42.15), "carav_lanterna"],
	[Vector2(-4.55, 13.15), "jard_lampiao"],
	[Vector2(87.15, 31.65), "merc_tocha"],
	[Vector2(-0.15, 34.75), "carav_lanterna"],
	[Vector2(15.85, -32.25), "merc_tocha"],
	[Vector2(11.85, 34.75), "carav_lanterna"],
	[Vector2(49.75, 42.15), "carav_lanterna"],
	[Vector2(-12.95, 13.15), "jard_lampiao"],
	[Vector2(73.85, 31.65), "merc_tocha"],
	[Vector2(8.45, 28.15), "merc_tocha"],
	[Vector2(34.15, 8.85), "carav_lanterna"],
	[Vector2(15.85, -16.25), "carav_lanterna"],
	[Vector2(24.25, -7.85), "carav_lanterna"],
	[Vector2(22.15, 40.15), "carav_lanterna"],
]
## Altura da chama e desvio lateral de cada peça; as outras usam a altura do desenho.
const FLAMES := {
	"carav_lanterna": Vector2(-7, 49), "merc_tocha": Vector2(0, 74), "jard_lampiao": Vector2(0, 49), "cata_lampada": Vector2(0, 38),
	"forn_braseiro": Vector2(0, 36), "farol_braseiro": Vector2(0, 60), "sinos_braseiro": Vector2(0, 27), "sinos_braseiro_b": Vector2(0, 27), "soter_braseiro": Vector2(0, 28),
	# Braseiros 3D que trocaram as caixas antigas (restantes_3d.gd, 28/12/2026): altura do fogo de cada um.
	"rest_braseiro_pedra": Vector2(0, 42), "rest_braseiro_cais": Vector2(0, 48), "rest_braseiro_ruina": Vector2(0, 38),
}
const TORCH_RADIUS := 150.0
const POST_RADIUS := 168.0
## Fornos acesos: a boca do forno clareia mais que uma tocha.
const FURNACES := ["forn_grande", "forn_menor", "forn_forja"]


static func build(world: Node) -> void:
	if not Bairros3D.on():
		return
	for post: Array in POSTS:
		var art := Bairros3D.entry(post[1])
		if art.is_empty():
			continue
		art = art.duplicate()
		var feet: Array[PackedVector2Array] = [PackedVector2Array(BASE)]
		art["foundations"] = feet
		var lamp := Bairros3D.Decor.new()
		lamp.art = art
		lamp.solid = true
		lamp.position = Layout.iso(post[0])
		lamp.add_to_group("bairro3d_tick")
		lamp.add_to_group("street_lamps")
		world.actors.add_child(lamp)


## Tudo o que ilumina: tochas e braseiros do Porto, postes, fornos e a porta das casas abertas.
static func sources(world: Node) -> Array:
	var lamps := []
	for node in world.actors.get_children():
		var name := ""
		if node is PortProp and node.has_meta("bairro3d"):
			name = str(node.get_meta("bairro3d")["name"])
		elif node is Bairros3D.Decor:
			name = str(node.art["name"])
		if node is PortProp and node.kind == "torch" or node.is_in_group("street_lamps"):
			var flame: Vector2 = FLAMES.get(name, Vector2(0, 38))
			lamps.append(_lamp(node.position + Vector2(flame.x * (-1.0 if node.get("mirror") == true else 1.0), 0), flame.y, POST_RADIUS if node.is_in_group("street_lamps") else TORCH_RADIUS, 1.0))
			if name == "carav_lanterna":
				_light_lantern(node, flame)
		elif name in FURNACES:
			lamps.append(_lamp(node.position, 8.0, 170.0, 1.0))
		elif node.has_meta("night_lamp"):
			# Outros módulos acendem uma peça assim: [altura, raio, força, tem chama].
			var light: Array = node.get_meta("night_lamp")
			lamps.append(_lamp(node.position, light[0], light[1], light[2]))
			lamps[-1]["halo"] = light[3]
		elif node is PortInteractable and node.kind == "shrine":
			lamps.append(_lamp(node.position, 30.0, 96.0, .55))
	for id in HouseCatalog.HOUSES:
		var door := _lamp(Layout.iso(HouseCatalog.HOUSES[id]["door"]), 24.0, 84.0, .8)
		door["house"] = id
		lamps.append(door)
	return lamps


static func _lamp(at: Vector2, height: float, radius: float, strength: float) -> Dictionary:
	return {"at": at, "height": height, "radius": radius, "strength": strength, "phase": fposmod(at.x * .37 + at.y * .73, TAU), "house": ""}


## A lanterna das caravanas não tem chama desenhada: ganha um miolo aceso.
static func _light_lantern(node: Node2D, flame: Vector2) -> void:
	var core := LanternCore.new()
	core.position = Vector2(flame.x * (-1.0 if node.get("mirror") == true else 1.0), -flame.y)
	node.add_child(core)


class LanternCore extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(-2, -4, 4, 8), Color("e6933f"))
		draw_rect(Rect2(-1, -2, 2, 5), Color("ffe3a0"))
