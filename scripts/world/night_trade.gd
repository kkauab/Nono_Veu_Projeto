extends Node

## Portas e bancas ao longo do dia (docs/DIA_E_NOITE.md): a cada hora cheia acerta o
## letreiro das portas, recolhe os vendedores e troca o desenho das bancas da rua pelo
## de pano baixado (tools/noite/bancas_fechadas.py).

const CLOSED_ART := "res://assets/world/noite_v1/%s_fechada.png"
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const LEAVE := 1.2

var game: Node
var clock: Node
var _vendors: Array[Node2D] = []
var _labels := {}
var _stalls: Array[Node2D] = []
var _open_art := {}
var _closed_art := {}
var _doors: Array[Node2D] = []
var stalls_shut := false


static func build(world: Node, day_night: Node) -> void:
	var trade: Node = load("res://scripts/world/night_trade.gd").new()
	trade.name = "NightTrade"
	trade.game = world
	trade.clock = day_night
	day_night.add_child(trade)
	trade._gather()
	day_night.hour_changed.connect(func(_hour: int) -> void: trade.refresh(true))
	trade.refresh(false)


func _gather() -> void:
	for node in game.actors.get_children():
		var art: Dictionary = _art_of(node)
		if not art.is_empty():
			var path: String = CLOSED_ART % art["name"]
			if ResourceLoader.exists(path):
				var shut := art.duplicate()
				shut["texture"] = load(path)
				_open_art[node] = art
				_closed_art[node] = shut
				_stalls.append(node)
		elif node is PortInteractable and node.kind == "vendor":
			_vendors.append(node)
			_labels[node] = node.label
		elif node is PortInteractable and node.kind == "door" and node.get("leads_inside") == true:
			_doors.append(node)
			_labels[node] = node.label


## O desenho 3D+2D de uma peça de cena ou de enfeite, ou {}.
static func _art_of(node: Node) -> Dictionary:
	if node is PortProp:
		return node.get_meta("bairro3d") if node.has_meta("bairro3d") else {}
	return node.art if node is Bairros3D.Decor else {}


func refresh(gently: bool) -> void:
	for door in _doors:
		var shut: bool = clock.closed(door.house_id)
		door.shut = shut
		door.label = "Bater na porta · %s (abre às %dh)" % [str(_labels[door]).trim_prefix("Entrar · "), clock.hours_of(door.house_id)[0]] if shut else _labels[door]
		door.queue_redraw()
	if clock.stalls_closed() == stalls_shut:
		return
	stalls_shut = clock.stalls_closed()
	for vendor in _vendors:
		vendor.set_away(stalls_shut, LEAVE if gently else 0.0)
		vendor.label = "Barraca fechada · abre às %dh" % clock.STALL_HOURS[0] if stalls_shut else _labels[vendor]
	for stall in _stalls:
		var art: Dictionary = _closed_art[stall] if stalls_shut else _open_art[stall]
		if stall is PortProp:
			stall.set_meta("bairro3d", art)
		else:
			stall.art = art
		stall.queue_redraw()
		for child in stall.get_children():
			if child is CanvasItem:
				child.queue_redraw()
