extends RefCounted
## Leitura genérica de um manifesto 3D+2D (mesmo formato do Senu 3D+2D v1): quadros, ticks e eventos por clipe.

const TICK := 1.0 / 24.0

var atlas: Texture2D
var clips: Dictionary = {}
var data: Dictionary = {}


func _init(atlas_path: String, manifest_path: String) -> void:
	atlas = load(atlas_path)
	data = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	clips = data["clipes"]


func has_clip(clip: String) -> bool:
	return clips.has(clip)


func duration(clip: String) -> float:
	return float(clips[clip]["duracao"])


func is_loop(clip: String) -> bool:
	return bool(clips[clip]["loop"])


func event_time(clip: String, event: String) -> float:
	return float(clips[clip]["eventos"].get(event, -1.0))


func events_between(clip: String, from: float, to: float) -> Array[String]:
	var out: Array[String] = []
	for name: String in clips[clip]["eventos"]:
		var at := float(clips[clip]["eventos"][name])
		if (at > from and at <= to) or (from < 0.0 and at == 0.0 and to >= 0.0):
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


func cel(clip: String, direction: int, index: int) -> Array:
	var row: Array = clips[clip]["direcoes"][str(posmod(direction, 8))][index]
	return [Rect2(row[0], row[1], row[2], row[3]), Vector2(row[4], row[5])]
