extends RefCounted
## Desenho 3D+2D dos inimigos comuns do porto (assets/sprites/porto_3d2d_v1, render do Blender em
## 8 direções). Mesmos estados e tempos de enemy.gd: a preparação corre até o evento `contato`
## do manifesto, que coincide com o dano na entrada do golpe. Só desenho; nada de regra de jogo.
## Chave: scripts/core/arte_3d2d.gd ("inimigos"). Desligada, enemy.gd usa enemy_pixel_view.gd.

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const DIR := "res://assets/sprites/porto_3d2d_v1/"
const KINDS := ["guard", "runner", "lancer", "keeper"]
## Criaturas da noite: folha própria, com uma segunda imagem só do que brilha.
const NIGHT_DIR := "res://assets/sprites/noite_v1/"
const NIGHT_KINDS := ["vulto", "chacal"]
## Casa da Vida (life_house_enemy.gd).
const HOUSE_DIR := "res://assets/sprites/casa_vida_personagens_v1/"
const HOUSE_KINDS := ["escriba", "vigia", "selos", "arquivista"]
const WALK_STRIDE := 40.0   ## px de chão por ciclo do clipe walk (1,0 s)
## Quanto o desenho sobe do pivô, que o render põe no centro dos pés. Subir pela perna mais aberta
## do repouso (6 a 8 px, como antes) deixava parado de frente e correndo de lado acima da sombra.
const SOLE_LIFT := 2.0
static var _sheets: Dictionary = {}
static var _glows: Dictionary = {}


static func sheet(kind: String):
	if not _sheets.has(kind):
		var path: String = (NIGHT_DIR if kind in NIGHT_KINDS else HOUSE_DIR if kind in HOUSE_KINDS else DIR) + kind
		if not ResourceLoader.exists(path + ".png") or not FileAccess.file_exists(path + ".json"):
			_sheets[kind] = null
		else:
			_sheets[kind] = Sheet.new(path + ".png", path + ".json")
	return _sheets[kind]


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
		var stride: float = s.data.get("passada", WALK_STRIDE)
		return ["walk", fposmod(distance_walked, stride) / stride * s.duration("walk")]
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
	var offset: Vector2 = cel[1] - Vector2(0, SOLE_LIFT)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size)
	canvas.draw_texture_rect_region(s.atlas, Rect2(offset, region.size), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)
	return true


## Só a imagem que brilha, no quadro que draw_actor desenharia. `at` é o pé, no espaço de `canvas`;
## `args`: kind, state, distance_walked, moving, facing, progress, time, hurt_amount, variant.
static func draw_glow(canvas: CanvasItem, at: Vector2, power: float, args: Array) -> void:
	var kind: String = args[0]
	var s = sheet(kind)
	if s == null:
		return
	if not _glows.has(kind):
		_glows[kind] = load(NIGHT_DIR + kind + "_brilho.png")
	var pick := clip_for(s, args[1], args[2], args[3], args[5], args[7], args[6], args[8])
	var cel: Array = s.cel(pick[0], direction_of(args[4]), s.frame_index(pick[0], pick[1]))
	var region: Rect2 = cel[0]
	canvas.draw_texture_rect_region(_glows[kind], Rect2(at + cel[1] - Vector2(0, SOLE_LIFT), region.size), region, Color(1, 1, 1, clampf(power, 0.0, 1.0)))
