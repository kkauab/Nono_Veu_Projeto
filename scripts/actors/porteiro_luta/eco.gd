extends Node2D
## Eco do combo (fase 2): refaz o último combo do Porteiro no mesmo lugar, cerca de 1 s depois.
## Espera se o Porteiro estiver para acertar: os dois nunca batem no mesmo instante.
const Vista := preload("res://scripts/actors/porteiro_luta/vista.gd")
const TINT := Color(.60, .98, .95, .62)
var boss: Node2D
var frames: Array = []
var hits: Array = []
var tuning: Dictionary = {}
var clock := 0.0
var _held := 0.0
var _fade := 0.0
var _index := 0
var _next := 0
var _running := {}


func setup(owner_boss: Node2D, recorded: Array, recorded_hits: Array, rules: Dictionary) -> void:
	boss = owner_boss
	frames = recorded
	hits = recorded_hits
	tuning = rules
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# O primeiro golpe do eco vem pelo menos `atraso` segundos depois do fim do combo.
	clock = minf(0.0, float(hits[0]["t"]) - float(tuning["atraso"]))
	name = "EcoDoPorteiro"
	global_position = frames[0]["at"]


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or not boss.encounter_active or not is_instance_valid(boss.target) or not bool(boss.target.controls_enabled):
		return
	_fade = minf(1, _fade + delta / .35)
	var margin := float(tuning["folga"])
	if _next < hits.size() and float(hits[_next]["t"]) - clock < .1 and float(hits[_next]["t"]) > clock and _held < 2.0 and boss.contact_near(margin):
		_held += delta
		queue_redraw()
		return
	clock += delta
	while _index < frames.size() - 1 and float(frames[_index + 1]["t"]) <= clock:
		_index += 1
	var pose: Dictionary = frames[_index]
	global_position = pose["at"]
	while _next < hits.size() and clock >= float(hits[_next]["t"]):
		_running = hits[_next].duplicate()
		_next += 1
		if _running["forma"]["kind"] == "disc":
			boss.ground.book("impacto", _running["at"] + boss.AttackData.orient(boss.AttackData.vector(_running["forma"]["offset"]), _running["aim"]))
	if _next < hits.size() and hits[_next]["forma"]["kind"] == "disc" and not hits[_next].has("aviso") and float(hits[_next]["t"]) - clock < .6:
		hits[_next]["aviso"] = true
		boss.ground.warn(hits[_next]["forma"], hits[_next]["at"], hits[_next]["aim"], float(hits[_next]["t"]) - clock, true)
	if not _running.is_empty():
		var follows: bool = _running.has("segue")
		if clock - float(_running["t"]) > (1.4 if follows else .1) or (follows and not str(pose["clip"]) in ["corre", "prepara"]):
			_running = {}
		else:
			var at: Vector2 = global_position if follows else _running["at"]
			if boss.touch_area(_running["forma"], maxi(1, roundi(int(_running["dano"]) * float(tuning["dano"]))), true, at, _running["aim"], 0) >= 0:
				_running = {}
	var blade: Array = Vista.blade(pose["clip"], pose["dir"], pose["ct"])
	if clock > 0 and not blade.is_empty():
		var lift := global_position - Vector2(0, float(pose["alto"]))
		boss.ground.add_blade(lift + blade[0], lift + blade[1], -1 - _next, true)
	if clock >= float(frames.back()["t"]) + .25:
		queue_free()
	elif clock > float(frames.back()["t"]):
		_fade = 1.0 - (clock - float(frames.back()["t"])) / .25
	queue_redraw()


func _draw() -> void:
	if frames.is_empty():
		return
	var pose: Dictionary = frames[_index]
	var tint := TINT
	tint.a *= clampf(_fade, 0, 1)
	Vista.draw(self, pose["clip"], pose["dir"], pose["frame"], Vector2(0, -roundf(float(pose["alto"]))), tint)
