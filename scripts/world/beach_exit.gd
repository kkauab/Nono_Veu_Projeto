extends Node2D
## Senu sai do mar andando pela areia (praia da Ilha do Bennu): água na cintura no começo, pés secos no fim.
## Só apresentação, no mesmo encaixe do salto de desembarque de sea.gd (meta "sea_transfer").
const Senu3D2D = preload("res://scripts/actors/senu_3d2d_view.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const IsleGround = preload("res://scripts/world/isle_ground.gd")
## Altura da água no corpo quando Senu ainda nada (a mesma de sea_swim.gd).
const WAIST := 15.0
const SPEED := 62.0
var actor: Node2D
var state := "wade"
var facing := Vector2.RIGHT
var progress := 0.0
var travel := 0.0


static func fits(point: Node2D) -> bool:
	return point.label == "Sair pela areia" and Arte3D2D.on("senu") and Senu3D2D.available()


static func duration(from: Vector2, to: Vector2) -> float:
	return clampf(from.distance_to(to) / SPEED, .45, 1.1)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	if not is_instance_valid(actor):
		queue_free()


func _draw() -> void:
	# A água acaba antes do fim do caminho: os últimos passos são na areia.
	var depth := roundf(WAIST * clampf(1.0 - progress / .7, 0.0, 1.0))
	var stride: float = Senu3D2D.STRIDE["andar"]
	var time := fposmod(travel * progress, stride) / stride * Senu3D2D.clip_duration("espada", "andar")
	if depth > 0.0:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 9.0 + 4.0 * fposmod(progress * 4.0, 1.0), 0, TAU, 20, Color(.86, .94, .9, .5), 1)
		draw_set_transform(Vector2.ZERO)
	Senu3D2D.draw_clip(self, "espada", "andar", time, Senu3D2D.direction_of(Vector2(facing.x, facing.y * 2.0)),
		Vector2(0, depth), Color.WHITE, depth)
	if depth > 0.0:
		draw_line(Vector2(-6, 0), Vector2(6, 0), Color(.86, .94, .9, .7), 1)
