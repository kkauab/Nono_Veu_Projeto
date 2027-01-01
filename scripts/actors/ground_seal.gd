extends Node2D
## Um selo no chão (Guardião dos selos): acende em violeta e estoura. Fere quem estiver em cima,
## Senu ou inimigo; não se apara, só se sai dele. Interrompido quem o ergueu, apaga sem estourar.

const Defense = preload("res://scripts/core/defense_tones.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const GROUP := "ground_seals"
const BURST := .32

var writer: Node2D
var target: Node2D
var radius := 34.0
var warning := .80
var damage := 18
var _time := 0.0
var _burst := -1.0
var _cancelled := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(delta: float) -> void:
	queue_redraw()
	if _cancelled > 0.0:
		_cancelled -= delta
		if _cancelled <= 0.0:
			queue_free()
		return
	if _burst >= 0.0:
		_burst += delta
		if _burst > BURST:
			queue_free()
		return
	_time += delta
	if _time >= warning:
		_burst = 0.0
		z_index = 0
		_strike()


func cancel() -> void:
	if _burst < 0.0 and _cancelled <= 0.0:
		_cancelled = .25


func covers(point: Vector2, body := 4.0) -> bool:
	var offset := point - global_position
	return Vector2(offset.x, offset.y / .70).length() <= radius + body


func _strike() -> void:
	Sfx.play(self, "hit_heavy", global_position, -3.0, .8)
	if is_instance_valid(target) and not target.dead and covers(target.global_position):
		target.receive_attack(damage, global_position, writer if is_instance_valid(writer) else null, false)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.has_method("receive_hit") and not enemy.get("dead") and covers(enemy.global_position):
			enemy.receive_hit(damage, global_position, true)


func _ring(size: float, steps := 32) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in steps + 1:
		points.append((Vector2.from_angle(TAU * step / steps) * Vector2(size, size * .70)).round())
	return points


func _draw() -> void:
	var tone := Defense.DODGE
	var fade := _cancelled / .25 if _cancelled > 0.0 else 1.0
	if _burst >= 0.0:
		var age := _burst / BURST
		draw_colored_polygon(_ring(radius), Color(tone, .5 * (1.0 - age)))
		draw_polyline(_ring(radius * (1.0 + .12 * age)), Color("fbf6ff", 1.0 - age), 2.0)
		for shard in 14:
			var way := Vector2.from_angle(TAU * shard / 14.0 + .2)
			var near := radius * (.35 + .6 * ((shard * 5) % 7) / 7.0)
			var foot := Vector2(way.x, way.y * .70) * near
			var tall := (26.0 + 9.0 * (shard % 3)) * sin(PI * minf(1.0, age * 1.15))
			draw_rect(Rect2((foot + Vector2(-1, -tall)).round(), Vector2(2, roundf(tall * .55) + 1)), Color(tone if shard % 2 else Color("f6efff"), 1.0 - age * .6))
		return
	var full := clampf(_time / warning, 0.0, 1.0)
	draw_colored_polygon(_ring(radius), Color(tone, .10 * fade))
	draw_colored_polygon(_ring(maxf(2.0, radius * full)), Color(tone, (.12 + .16 * full) * fade))
	draw_polyline(_ring(radius), Color(tone, (.55 + .45 * full) * fade), 2.0 if full > .6 else 1.0)
	draw_polyline(_ring(radius * .78), Color(tone, .45 * fade), 1.0)
	# Seis marcas na borda, como lacres, que giram devagar, e o olho no centro.
	for mark in 6:
		var at := Vector2.from_angle(TAU * mark / 6.0 + _time * .9) * radius * .89
		draw_rect(Rect2(Vector2(at.x, at.y * .70).round() - Vector2(1, 1), Vector2(3, 2)), Color("fff3c8", (.5 + .5 * full) * fade))
	draw_polyline(PackedVector2Array([Vector2(-9, 0), Vector2(0, -4), Vector2(9, 0), Vector2(0, 4), Vector2(-9, 0)]), Color(tone, .8 * fade), 1.0)
	draw_rect(Rect2(-1, -1, 3, 3), Color("fff3c8", fade))
