extends "res://scripts/actors/ground_seal.gd"
## Uma plaquinha da chuva de nomes (o Arquivista): a sombra cresce no chão e a placa cai do teto nela.
## Só fere Senu, e só no instante em que bate.

const HEIGHT := 190.0
const FALL := .28
const PAPER := Color("ead9b4")
const INK := Color("17131f")
var shape := 0


func _ready() -> void:
	super._ready()
	radius = 20.0


func _strike() -> void:
	Sfx.play(self, "hit_light", global_position, -7.0, .7)
	if is_instance_valid(target) and not target.dead and covers(target.global_position, 2.0):
		target.receive_attack(damage, global_position, writer if is_instance_valid(writer) else null, false)


func _plate(at: Vector2, alpha: float) -> void:
	draw_rect(Rect2(at + Vector2(-6, -22), Vector2(12, 22)), Color(INK, alpha))
	draw_rect(Rect2(at + Vector2(-5, -21), Vector2(10, 20)), Color(PAPER, alpha))
	draw_rect(Rect2(at + Vector2(-5, -21), Vector2(3, 20)), Color(PAPER.lightened(.35), alpha))
	draw_rect(Rect2(at + Vector2(-1, -18), Vector2(2, 14)), Color(Defense.DODGE.darkened(.35), alpha))
	draw_rect(Rect2(at + Vector2(-3, -16 + shape % 3 * 3), Vector2(6, 1)), Color(INK, .7 * alpha))


func _draw() -> void:
	var tone := Defense.DODGE
	if _burst >= 0.0:
		var age := _burst / BURST
		draw_polyline(_ring(radius * (1.0 + .25 * age)), Color(tone, 1.0 - age), 2.0)
		_plate(Vector2.ZERO, 1.0 - age * age)
		for shard in 8:
			var way := Vector2.from_angle(TAU * shard / 8.0 + .3) * (6.0 + 18.0 * age)
			draw_rect(Rect2(Vector2(way.x, way.y * .7 - 12.0 * sin(PI * age)).round(), Vector2(2, 2)), Color(PAPER if shard % 2 else tone, 1.0 - age))
		return
	var full := clampf(_time / warning, 0.0, 1.0)
	var fade := _cancelled / .25 if _cancelled > 0.0 else 1.0
	draw_colored_polygon(_ring(maxf(2.0, radius * (.35 + .65 * full))), Color(.02, .01, .05, .5 * full * fade))
	draw_polyline(_ring(radius, 24), Color(tone, (.5 + .5 * full) * fade), 2.0 if full > .6 else 1.0)
	var left := warning - _time
	if left < FALL and _cancelled <= 0.0:
		z_index = 1
		_plate(Vector2(0, -HEIGHT * left / FALL).round(), 1.0)
