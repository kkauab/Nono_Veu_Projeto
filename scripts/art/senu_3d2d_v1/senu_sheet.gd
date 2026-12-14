extends RefCounted
## Leitura do manifesto do Senu 3D+2D v1: fonte única de quadros e de eventos por clipe.
## Tempo do clipe em segundos; cada quadro dura `ticks` de 1/24 s (durações variáveis).

const ATLAS_PATH := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1.png"
const MANIFEST_PATH := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1.json"
const TICK := 1.0 / 24.0

var atlas: Texture2D
var clips: Dictionary = {}


func _init(atlas_path := ATLAS_PATH, manifest_path := MANIFEST_PATH) -> void:
	atlas = load(atlas_path)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	clips = data["clipes"]


func has_clip(clip: String) -> bool:
	return clips.has(clip)


func duration(clip: String) -> float:
	return float(clips[clip]["duracao"])


func is_loop(clip: String) -> bool:
	return bool(clips[clip]["loop"])


## Segundos do evento dentro do clipe, ou -1 se o clipe não tem esse evento.
func event_time(clip: String, event: String) -> float:
	return float(clips[clip]["eventos"].get(event, -1.0))


## Eventos cujo instante caiu em (from, to]. Usado pelo ator para disparar cada evento uma vez.
func events_between(clip: String, from: float, to: float) -> Array[String]:
	var out: Array[String] = []
	for name: String in clips[clip]["eventos"]:
		var at := float(clips[clip]["eventos"][name])
		if at > from and at <= to:
			out.append(name)
		elif from < 0.0 and at == 0.0 and to >= 0.0:
			out.append(name)
	return out


func frame_index(clip: String, time: float) -> int:
	var ticks: Array = clips[clip]["ticks"]
	var total := 0
	for tick in ticks:
		total += int(tick)
	var at := int(floor(time / TICK + 0.0001))
	if is_loop(clip):
		at = posmod(at, total)
	var acc := 0
	for i in ticks.size():
		acc += int(ticks[i])
		if at < acc:
			return i
	return ticks.size() - 1


func frame_count(clip: String) -> int:
	return (clips[clip]["ticks"] as Array).size()


## [Rect2 região no atlas, Vector2 deslocamento do canto relativo ao pivô dos pés].
func cel(clip: String, direction: int, index: int) -> Array:
	var row: Array = clips[clip]["direcoes"][str(posmod(direction, 8))][index]
	return [Rect2(row[0], row[1], row[2], row[3]), Vector2(row[4], row[5])]
