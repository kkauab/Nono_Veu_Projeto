extends SceneTree

## Chão e paredes pintados das Catacumbas (scripts/world/catacumbas_pintadas.gd): a pintura cobre
## todo o chão das nove salas, no lugar certo, e não mostra o Nicho Velado antes da hora.
## Rodar: godot --headless --path . --script res://tests/catacumbas_pintadas_test.gd

const Painted = preload("res://scripts/world/catacumbas_pintadas.gd")
const Ground = preload("res://scripts/world/catacombs_ground.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Port = preload("res://scripts/world/port_layout.gd")
const BACK := Color("070d10")
var checks := 0
var failures := 0
var _images := {}

func _initialize() -> void: _run.call_deferred()

func _check(value: bool, text: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FALHOU: " + text)

func _run() -> void:
	_check(Painted.on(), "A pintura existe e está ligada")
	var closed := Plan.tiles(false)
	var opened := Plan.tiles(true)
	var bare := 0
	for tile: Vector2i in closed:
		if closed[tile]["kind"] in ["floor", "shallow"] and _light(tile, ["chao"]) < .10: bare += 1
	_check(bare == 0, "Todo chão pisável tem pintura (%d sem)" % bare)
	var early := 0
	var late := 0
	for tile: Vector2i in opened:
		# Os tiles colados à Galeria ficam atrás da parede dela enquanto a laje está fechada.
		if closed.has(tile) or tile.y - Plan.ORIGIN.y > -6: continue
		if _light(tile, ["chao"]) > _light(tile, ["velado"]) * .75: early += 1
		if _light(tile, ["velado"]) < .10: late += 1
	_check(opened.size() > closed.size() and early == 0, "O Nicho Velado não aparece antes do Ren (%d tiles à mostra)" % early)
	_check(late == 0, "Aberto, o Nicho Velado tem chão pintado (%d sem)" % late)
	var ground := Ground.new()
	root.add_child(ground)
	await process_frame
	var art := ground.get_node_or_null("CatacumbasPintadas")
	_check(ground.painted and art != null and art.get_child_count() == Painted.data()["chao"].size(), "O chão usa os blocos da pintura")
	ground.revealed = true
	ground.rebuild()
	art = ground.get_node_or_null("CatacumbasPintadas")
	_check(art != null and art.get_child_count() == Painted.data()["chao"].size() + Painted.data()["velado"].size(), "Com a laje aberta entram os blocos do nicho")
	ground.queue_free()
	await process_frame
	print("CATACUMBAS_PINTADAS_TEST status=%s checks=%d failures=%d" % ["ok" if failures == 0 else "falhou", checks, failures])
	quit(0 if failures == 0 else 1)

## Média de luz em volta do centro do tile, nos blocos pedidos.
func _light(tile: Vector2i, kinds: Array) -> float:
	var total := 0.0
	for x in range(-8, 9, 4):
		for y in range(-4, 5, 2):
			total += _pixel(Port.iso(Vector2(tile)) + Vector2(x, y), kinds).get_luminance()
	return total / 25.0

func _pixel(at: Vector2, kinds: Array) -> Color:
	for kind: String in kinds:
		for block: Array in Painted.data()[kind]:
			var local := Vector2i((at - Painted.corner(block)).floor())
			var path := Painted.path(kind, block)
			if not _images.has(path): _images[path] = (load(path) as Texture2D).get_image()
			var image: Image = _images[path]
			if Rect2i(Vector2i.ZERO, image.get_size()).has_point(local): return image.get_pixelv(local)
	return BACK
