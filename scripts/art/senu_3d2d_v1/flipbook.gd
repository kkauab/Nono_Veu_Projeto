extends Sprite2D
## Flipbook de uso único (arcos, poeira, faíscas). Quadros desenhados à parte; nada é escalado/girado.
## Congela junto com o dono durante o hitstop local.

var cell := Vector2i(16, 16)
var row := 0
var ticks: Array = [1]
var source: Node = null  # ator cujo hitstop também pausa este efeito
var _time := 0.0


func setup(sheet: Texture2D, cell_size: Vector2i, pivot: Vector2i, sheet_row: int, frame_ticks: Array, owner_actor: Node = null) -> void:
	texture = sheet
	cell = cell_size
	row = sheet_row
	ticks = frame_ticks
	source = owner_actor
	centered = false
	offset = -Vector2(pivot)
	region_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_show(0)


func _process(delta: float) -> void:
	if source and is_instance_valid(source) and source.get("freeze") > 0.0:
		return
	_time += delta
	var at := int(floor(_time * 24.0 + 0.0001))
	var acc := 0
	for i in ticks.size():
		acc += int(ticks[i])
		if at < acc:
			_show(i)
			return
	queue_free()


func _show(index: int) -> void:
	region_rect = Rect2(index * cell.x, row * cell.y, cell.x, cell.y)
