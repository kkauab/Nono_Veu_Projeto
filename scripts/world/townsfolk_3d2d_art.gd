extends RefCounted
## Desenho 3D+2D dos moradores e NPCs nomeados (assets/sprites/moradores_3d2d_v1: idle, walk, talk em
## 8 direções) e as poses extras em `<nome>_extra` (carry_idle, carry_walk, bend, fish, play; render_porto.py
## --extras). Quem não tem a pose recebe `false` e segue com a arte antiga.
## Chave: scripts/core/arte_3d2d.gd ("moradores").

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const DIR := "res://assets/sprites/moradores_3d2d_v1/"
const ISO_Y := .70
const WALK_STRIDE := 34.0   ## px de chão por ciclo do clipe walk (1,0 s)
static var _sheets: Dictionary = {}
static var _lift: Dictionary = {}


static func has(name: String) -> bool:
	return sheet(name) != null


static func sheet(name: String):
	if not _sheets.has(name):
		var path := DIR + name
		if name == "" or not ResourceLoader.exists(path + ".png") or not FileAccess.file_exists(path + ".json"):
			_sheets[name] = null
		else:
			var s = Sheet.new(path + ".png", path + ".json")
			_sheets[name] = s
			if name.ends_with("_extra") or name.ends_with("_vida"):
				# As poses extras apoiam os pés na mesma altura do repouso do próprio morador.
				var base := name.trim_suffix("_extra").trim_suffix("_vida")
				sheet(base)
				_lift[name] = _lift.get(base, 0.0)
				return s
			var soles: Array = []
			for d in 8:
				var row: Array = s.clips["idle"]["direcoes"][str(d)][0]
				soles.append(float(row[5]) + float(row[3]))
			soles.sort()
			# O pivô do render é o centro dos pés; a arte antiga apoia a sola no pivô.
			_lift[name] = maxf(0.0, soles[4] - 1.0)
	return _sheets[name]


static func direction_of(move: Vector2) -> int:
	## `move` em pixels de tela; 0 direita, 2 baixo, 4 esquerda, 6 cima.
	if move.length() < .001:
		return 1
	return posmod(roundi(Vector2(move.x, move.y / ISO_Y).angle() / (PI / 4.0)), 8)


static func walk_time(name: String, distance: float) -> float:
	var s = sheet(name)
	return fposmod(distance, WALK_STRIDE) / WALK_STRIDE * s.duration("walk")


const EXTRA_CLIPS := ["carry_idle", "carry_walk", "bend", "fish", "play"]
## Presets CC0 em `<nome>_vida` (render_porto.py --vida, clips_vida.py): sentar, acenar, bancada e martelo.
const VIDA_CLIPS := ["sit_down", "sit", "sit_up", "wave", "work", "hammer"]


static func _file_of(name: String, clip: String) -> String:
	if clip in EXTRA_CLIPS:
		return name + "_extra"
	return name + "_vida" if clip in VIDA_CLIPS else name


static func clip_length(name: String, clip: String) -> float:
	var s = sheet(_file_of(name, clip))
	return s.duration(clip) if s != null and s.has_clip(clip) else 0.0


static func has_clip(name: String, clip: String) -> bool:
	var s = sheet(_file_of(name, clip))
	return s != null and s.has_clip(clip)


static func draw(canvas: CanvasItem, name: String, clip: String, time: float, direction: int, tint := Color.WHITE) -> bool:
	name = _file_of(name, clip)
	var s = sheet(name)
	if s == null or not s.has_clip(clip):
		return false
	var cel: Array = s.cel(clip, direction, s.frame_index(clip, time))
	var region: Rect2 = cel[0]
	canvas.draw_texture_rect_region(s.atlas, Rect2(cel[1] - Vector2(0, _lift[name]), region.size), region, tint)
	return true
