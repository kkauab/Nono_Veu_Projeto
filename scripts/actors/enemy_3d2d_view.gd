extends RefCounted
## Desenho 3D+2D dos inimigos comuns do porto (assets/sprites/porto_3d2d_v1, render do Blender em
## 8 direções). Mesmos estados e tempos de enemy.gd: a preparação corre até o evento `contato`
## do manifesto, que coincide com o dano na entrada do golpe. Só desenho; nada de regra de jogo.
## Chave: scripts/core/arte_3d2d.gd ("inimigos"). Desligada, enemy.gd usa enemy_pixel_view.gd.

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const DIR := "res://assets/sprites/porto_3d2d_v1/"
const KINDS := ["guard", "runner", "lancer", "keeper"]
const WALK_STRIDE := 40.0   ## px de chão por ciclo do clipe walk (1,0 s)
static var _sheets: Dictionary = {}
static var _lift: Dictionary = {}


static func sheet(kind: String):
	if not _sheets.has(kind):
		var path := DIR + kind
		if not ResourceLoader.exists(path + ".png") or not FileAccess.file_exists(path + ".json"):
			_sheets[kind] = null
		else:
			var s = Sheet.new(path + ".png", path + ".json")
			_sheets[kind] = s
			_lift[kind] = sole_lift(s)
	return _sheets[kind]


## O pivô do render fica no centro dos pés; os sprites antigos apoiam a sola no pivô.
## Sobe o desenho pela mediana da sola no repouso para os pés caírem na mesma linha da sombra.
static func sole_lift(s) -> float:
	var soles: Array = []
	for d in 8:
		var row: Array = s.clips["idle"]["direcoes"][str(d)][0]
		soles.append(float(row[5]) + float(row[3]))
	soles.sort()
	return maxf(0.0, soles[4] - 1.0)


static func direction_of(facing: Vector2) -> int:
	## `facing` já está no espaço métrico de enemy.gd (y / 0,70).
	if facing.length() < .01:
		return 2
	return posmod(roundi(facing.angle() / (PI / 4.0)), 8)


## Clipe e tempo para o estado de enemy.gd (State: WAIT, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD).
static func clip_for(s, state: int, distance_walked: float, moving: bool, progress: float, hurt_amount: float, time: float, variant: int = 0) -> Array:
	# Segundo golpe, segunda reação de dano e repouso que olha em volta: mesmos tempos, só arte.
	var attack: String = "attack_b" if variant & 1 and s.has_clip("attack_b") else "attack"
	var contact: float = s.event_time(attack, "contato")
	var strike_end: float = s.event_time(attack, "recuperacao")
	if strike_end <= contact:
		strike_end = contact + .22
	match state:
		2: return [attack, progress * contact]
		3: return [attack, contact + progress * (strike_end - contact)]
		4: return [attack, strike_end + progress * (s.duration(attack) - strike_end - .001)]
		5: return ["stagger", progress * (s.duration("stagger") - .001)]
		6: return ["death", progress * (s.duration("death") - .001)]
	if hurt_amount > 0.0:
		var hurt: String = "hurt_b" if variant & 2 and s.has_clip("hurt_b") else "hurt"
		return [hurt, (1.0 - clampf(hurt_amount, 0.0, 1.0)) * (s.duration(hurt) - .001)]
	if moving:
		return ["walk", fposmod(distance_walked, WALK_STRIDE) / WALK_STRIDE * s.duration("walk")]
	# Três respiros e um olhar em volta (defasado por inimigo, porque `time` já vem com a fase de cada um).
	if s.has_clip("idle_b"):
		var calm: float = s.duration("idle") * 3.0
		var phase: float = fposmod(time, calm + s.duration("idle_b"))
		return ["idle", phase] if phase < calm else ["idle_b", phase - calm]
	return ["idle", time]


static func frame_key(kind: String, state: int, distance_walked: float, moving: bool, facing: Vector2, progress: float, hurt_amount: float, time: float) -> int:
	var s = sheet(kind)
	if s == null:
		return -1
	var pick := clip_for(s, state, distance_walked, moving, progress, hurt_amount, time)
	return hash([pick[0], s.frame_index(pick[0], pick[1]), direction_of(facing)])


static func draw_actor(canvas: CanvasItem, kind: String, state: int, distance_walked: float, moving: bool, facing: Vector2, tint: Color, size: float, progress: float = 0.0, time: float = 0.0, hurt_amount: float = 0.0, variant: int = 0) -> bool:
	var s = sheet(kind)
	if s == null:
		return false
	var pick := clip_for(s, state, distance_walked, moving, progress, hurt_amount, time, variant)
	var cel: Array = s.cel(pick[0], direction_of(facing), s.frame_index(pick[0], pick[1]))
	var region: Rect2 = cel[0]
	var offset: Vector2 = cel[1] - Vector2(0, _lift[kind])
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size)
	canvas.draw_texture_rect_region(s.atlas, Rect2(offset, region.size), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)
	return true
