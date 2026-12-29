extends PortInteractable

## Um morador do Porto (docs/MUNDO_VIDA.md). Segue a rotina do catálogo, parada
## a parada, pelos caminhos que port_life.gd calcula em volta do cenário. Senu
## esbarra nele (camada 4, a dos inimigos), mas a espada não o acerta: ele não
## está no grupo "enemies". Longe de Senu, a rotina pausa.
## `kind` é "townsfolk" (fala ao apertar E) ou "vendor" (vende na bancada).

const SHEET := "res://assets/world/townsfolk_v3.png"
const WalkArt = preload("res://scripts/world/npc_walk_art.gd")
const Art3D2D = preload("res://scripts/world/townsfolk_3d2d_art.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const ROD_TIP_3D2D := Vector2(42, -58)  ## ponta da vara no atlas 3D+2D (remador_extra, fish, direção 1, já com o apoio dos pés)
const LOOK_NAMES := ["estivador", "carregador", "peixeira", "mercador", "marinheiro", "remador", "escriba", "peregrina", "velho", "aguadeira", "padeira", "caravaneiro", "sacerdote", "alquimista", "sentinela", "mercadora"]
const CELL := Vector2(64, 64)
const PIVOT := Vector2(32, 58)
const POSES := ["idle", "walk_1", "walk_2", "walk_3", "walk_4", "talk", "carry_idle", "carry_1", "carry_2", "carry_3", "carry_4", "bend", "breathe", "blink", "carry_breathe", "carry_blink"]
## Aparências depois das linhas da v3 (sacerdote, alquimista, sentinela,
## mercadora): folha própria no mesmo contrato da v3 (64 × 64, 16 poses, pivô
## 32,58), gerada por tools/pixelorama/build_townsfolk_v3_extra.gd. A linha da
## extra é `look` menos as linhas da v3: se o Kauã acrescentar linhas na v3, elas valem.
const EXTRA_SHEET := "res://assets/world/townsfolk_v3_extra.png"
## Último recurso, sem a folha extra: a v1, que só tem as 12 primeiras poses.
const LEGACY_SHEET := "res://assets/world/townsfolk_v1.png"
const LEGACY_CELL := Vector2(32, 52)
const LEGACY_PIVOT := Vector2(16, 49)
## Mesma escala vertical do passo de Senu (player.gd).
const ISO_Y := .70
## Distância de Senu em que a rotina anda; além disso tudo para.
const AWAKE_RANGE := 1100.0
## Raio do corpo e quanto espaço à frente o morador espera Senu liberar.
const BODY_RADIUS := 5.0
const MAKE_WAY := 16.0
## Parado diante de Senu por este tempo, o morador contorna; sem lado livre,
## deixa de ser sólido e passa (como em _make_way). Ninguém fica preso para sempre.
const DETOUR_AFTER := .6
const PASS_AFTER := 2.0
static var _sheet: Texture2D
static var _extra_sheet: Texture2D
static var _legacy_sheet: Texture2D
static var _floor: Dictionary = {}

var look := 0
var title := ""
var lines: Array = []
var speed := 30.0
## Paradas: [{"at": Vector2 (px), "act": String, "time": float, "extra": Variant, "path": PackedVector2Array}].
var stops: Array = []
## Vendedor: o que vende, por quanto e quanto cura.
var goods: Dictionary = {}
## Navios por id, para os estivadores saberem quando há carga.
var ships: Dictionary = {}
var facing := 1.0
## Direção do último passo (pixels de tela), para a arte 3D+2D em 8 direções.
var move_dir := Vector2(1, .7)
var carrying := false
var talks := 0
## Paradas cumpridas desde que o mundo montou.
var visits := 0
var _stop := 0
var _waypoint := 0
var _acting := false
var _clock := 0.0
var _walk_time := 0.0
var _walk_distance := 0.0
var _walking := false
var _gesture := 0.0
var _attend_clock := 0.0
var _pushed := 0.0
var _ghost := 0.0
## Tempo parado à espera de Senu sair da frente.
var _blocked := 0.0
## Longe de Senu (além de AWAKE_RANGE): sem rotina e sem redesenho.
var _asleep := false
var _hero: Node2D
var _body: AnimatableBody2D
var _oud_player: AudioStreamPlayer2D
## Atlas 3D+2D próprio, para os donos das lojas (port_routine.gd); vazio usa o da aparência.
var atlas := ""
## Dentro de casa (port_routine.gd): fora da rua, sem corpo e sem conversa.
var indoors := false
## Caminho até a primeira parada de uma rotina nova; depois vale o de cada parada.
var _entry := PackedVector2Array()
## Tempo que falta para se levantar, para quem dorme sentado na rua.
var _rising := 0.0
const OUD_STREAM = preload("res://assets/audio/music/beggar_oud_melody.wav")


func _ready() -> void:
	super._ready()
	add_to_group("townsfolk")
	if _sheet == null and ResourceLoader.exists(SHEET):
		_sheet = load(SHEET) as Texture2D
	if _extra_sheet == null and ResourceLoader.exists(EXTRA_SHEET):
		_extra_sheet = load(EXTRA_SHEET) as Texture2D
	if _legacy_sheet == null and ResourceLoader.exists(LEGACY_SHEET):
		_legacy_sheet = load(LEGACY_SHEET) as Texture2D
	_body = AnimatableBody2D.new()
	# Sincronizado com a física, o corpo ficava parado na origem em vez de seguir o morador.
	_body.sync_to_physics = false
	_body.collision_layer = 4
	_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	shape.shape = circle
	_body.add_child(shape)
	add_child(_body)
	if not stops.is_empty():
		position = stops[0]["at"]
		_begin_act()
		for stop in stops:
			if stop.get("act") == "play":
				_setup_oud_music()
				break


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group("player") as Node2D
	_asleep = is_instance_valid(_hero) and position.distance_squared_to(_hero.position) > AWAKE_RANGE * AWAKE_RANGE
	if _asleep or indoors:
		if _asleep and not stops.is_empty() and stops[_stop]["act"] == "leave":
			queue_free()
		if _walking:
			_walking = false
			queue_redraw()
		return
	advance(delta)
	# As notas e a mão do alaúde andam a cada quadro; o resto redesenha a 10 Hz (PortInteractable).
	if is_playing():
		queue_redraw()


## Longe de Senu o relógio da respiração segue, mas nada é redesenhado (fora da tela).
func _process(delta: float) -> void:
	if _asleep or indoors:
		time += delta
		return
	super._process(delta)


## Fora da bancada à noite (night_trade.gd): o vendedor some e deixa de ocupar lugar.
var away := false
var _fading: Tween

func set_away(gone: bool, seconds: float) -> void:
	away = gone
	_body.collision_layer = 0 if gone else 4
	if seconds <= 0.0:
		self_modulate.a = 0.0 if gone else 1.0
		return
	# A espera na torre passa por várias horas de uma vez: vale só o último pedido.
	if _fading != null: _fading.kill()
	_fading = create_tween()
	_fading.tween_property(self, "self_modulate:a", 0.0 if gone else 1.0, seconds)


# ---------------------------------------------------------------- rotina do dia (port_routine.gd)

## Larga o que fazia e segue outra rotina; `entry` é o caminho de onde está até a primeira parada.
func change_route(new_stops: Array, entry: PackedVector2Array) -> void:
	if indoors:
		set_indoors(false, .8 if not entry.is_empty() else 0.0)
	stops = new_stops
	_entry = entry
	_stop = 0
	_waypoint = 0
	_acting = false
	_rising = 0.0
	_blocked = 0.0
	queue_redraw()


## Já lá: longe de Senu ou com a hora saltando, ninguém precisa ver a caminhada.
func arrive() -> void:
	_entry = PackedVector2Array()
	_walking = false
	position = stops[_stop]["at"]
	_begin_act()
	_clock = 10.0 if stops[_stop]["act"] == "sleep" else 0.0
	if indoors:
		set_indoors(true, 0.0)
	queue_redraw()


## Ainda no caminho para a primeira parada da rotina nova.
func travelling() -> bool:
	return not _entry.is_empty()


## Dormindo sentado na rua.
func sleeping() -> bool:
	return _acting and not indoors and not stops.is_empty() and stops[_stop]["act"] == "sleep"


## Quem dormia sentado se levanta antes de andar.
func get_up() -> void:
	if art_3d2d_name() != "" and Art3D2D.has_clip(art_3d2d_name(), "sit_up") and visible:
		_rising = Art3D2D.clip_length(art_3d2d_name(), "sit_up")


func set_indoors(inside: bool, seconds: float) -> void:
	indoors = inside
	active = not inside
	_body.collision_layer = 0 if inside else 4
	if _fading != null: _fading.kill()
	visible = true
	if seconds <= 0.0:
		self_modulate.a = 0.0 if inside else 1.0
		visible = not inside
		return
	_fading = create_tween()
	_fading.tween_property(self, "self_modulate:a", 0.0 if inside else 1.0, seconds)
	if inside:
		_fading.tween_callback(func(): visible = false)


## Sai de cena de vez.
func dismiss(seconds: float) -> void:
	if seconds <= 0.0:
		queue_free()
		return
	set_indoors(true, seconds)
	_fading.tween_callback(queue_free)


func is_playing() -> bool:
	return _acting and not stops.is_empty() and stops[_stop]["act"] == "play"


## Um passo da rotina. Separado de _physics_process para os testes avançarem o tempo.
func advance(delta: float) -> void:
	var previous := position
	var was_walking := _walking
	_walking = false
	_advance_route(delta)
	# Measure the displacement that actually happened, including the short final
	# waypoint step and making way for Senu. Time, speed and facing never reset it.
	var moved := position - previous
	var distance := Vector2(moved.x, moved.y / ISO_Y).length()
	if distance > .0001 and kind != "vendor":
		_walk_distance += distance
		_walk_time += distance / maxf(speed, .001)
		_walking = true
		if absf(moved.x) > .05:
			facing = signf(moved.x)
		move_dir = moved
	if _walking or was_walking:
		queue_redraw()


## Ground distance is independent of facing, load, stops and rendering cadence.
func walk_distance() -> float:
	return _walk_distance


func is_walking() -> bool:
	return _walking


func _advance_route(delta: float) -> void:
	_gesture = maxf(0.0, _gesture - delta)
	if kind == "vendor":
		_attend(delta)
		return
	if stops.is_empty() or _make_way(delta):
		return
	if _acting:
		_act(delta)
		return
	if _rising > 0.0:
		_rising -= delta
		return
	var path: PackedVector2Array = stops[_stop]["path"] if _entry.is_empty() else _entry
	if _waypoint >= path.size():
		_begin_act()
		return
	var target := path[_waypoint]
	var offset := target - position
	# A conta é feita no plano do chão, como o passo de Senu.
	var ground := Vector2(offset.x, offset.y / ISO_Y)
	var step := speed * delta
	if ground.length() <= step:
		position = target
		_waypoint += 1
		return
	var direction := ground.normalized()
	var move := Vector2(direction.x, direction.y * ISO_Y) * step
	if _blocked_by_hero(move) and _ghost <= 0.0:
		_detour(move, delta)
		return
	# Só esquece a espera longe de Senu: dando a volta e esbarrando de novo, uma hora ele passa.
	if not is_instance_valid(_hero) or position.distance_to(_hero.position) > MAKE_WAY + 12.0:
		_blocked = 0.0
	if absf(move.x) > .05:
		facing = signf(move.x)
	position += move


## Senu parado no caminho: espera um instante, depois dá a volta por fora dele,
## pelo lado livre. Antes o morador esperava para sempre a 16 px de Senu.
func _detour(move: Vector2, delta: float) -> void:
	_blocked += delta
	if _blocked < DETOUR_AFTER:
		return
	# Preso entre Senu e o cenário, ou esbarrando sem parar: atravessa como em _make_way.
	if _blocked > PASS_AFTER:
		_blocked = 0.0
		_ghost = 1.5
		_body.collision_layer = 0
		return
	var side := Vector2(-move.y, move.x).normalized()
	if side.dot(position - _hero.position) < 0.0:
		side = -side
	for direction in [side, -side]:
		var step: Vector2 = direction * speed * delta
		if _free(position + step):
			position += step
			return


## Senu encostado: o morador dá um passo para o lado, para fora da linha do
## Senu. Encostado e travado, o Senu fica com velocidade zero; por isso conta o
## tempo de contato, não o empurrão. Sem chão livre por um segundo, o morador
## deixa de ser sólido um instante e o Senu passa. Ninguém tranca um corredor.
func _make_way(delta: float) -> bool:
	if _ghost > 0.0:
		_ghost -= delta
		if _ghost <= 0.0: _body.collision_layer = 4
		elif not _acting: return false
	if not is_instance_valid(_hero):
		return false
	var away := position - _hero.position
	if away.length() > BODY_RADIUS + 8.0:
		_pushed = 0.0
		return false
	_pushed += delta
	if _pushed < .2:
		return false
	var push: Vector2 = _hero.velocity if "velocity" in _hero else Vector2.ZERO
	var line := push if push.length() > 10.0 else away
	var side := Vector2(-line.y, line.x).normalized()
	if side.dot(away) < 0.0: side = -side
	var step := speed * 1.2 * delta
	for direction in [side, -side, away.normalized()]:
		if _free(position + direction * step):
			position += direction * step
			return true
	if _pushed > 1.2 and _ghost <= 0.0:
		_ghost = 1.5
		_body.collision_layer = 0
	return true


## Chão sem cenário para o corpo, e dentro do piso.
func _free(point: Vector2) -> bool:
	if _floor.is_empty():
		_floor = PortLayout.tile_catalog()
	if not _floor.has(Vector2i((PortLayout.unproject(point) + Vector2(.5, .5)).floor())):
		return false
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS + 1.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.collision_mask = 1
	query.transform = Transform2D(0, point)
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _blocked_by_hero(move: Vector2) -> bool:
	if not is_instance_valid(_hero):
		return false
	var away := _hero.position - position
	return away.length() < MAKE_WAY and away.dot(move) > 0.0


func _begin_act() -> void:
	_acting = true
	_clock = 0.0
	_entry = PackedVector2Array()
	var stop: Dictionary = stops[_stop]
	# O alaúde cala quando o tocador dorme.
	if _oud_player != null:
		_oud_player.stream_paused = stop["act"] == "sleep"
	if stop["act"] == "leave":
		dismiss(.8)
		return
	if stop["act"] == "sleep":
		if stop["extra"] == "in":
			set_indoors(true, .8)
		return
	if stop.get("extra") is int:
		facing = float(stop["extra"])
	elif stop["act"] == "buy" and stop.get("vendor") != null:
		_face(stop["vendor"].position)
	elif stop["act"] == "chat":
		# Conversa com quem estiver mais perto, se houver alguém.
		var nearest: Node2D = null
		for other in get_tree().get_nodes_in_group("townsfolk"):
			if other != self and other.position.distance_to(position) < 70 and (nearest == null or other.position.distance_to(position) < nearest.position.distance_to(position)):
				nearest = other
		if nearest != null: _face(nearest.position)


func _face(point: Vector2) -> void:
	if absf(point.x - position.x) > 1.0:
		facing = signf(point.x - position.x)


## O vendedor gesticula enquanto algum freguês compra na bancada dele.
func _attend(delta: float) -> void:
	_attend_clock += delta
	if away or _attend_clock < .5:
		return
	_attend_clock = 0.0
	for other in get_tree().get_nodes_in_group("townsfolk"):
		if other.kind == "townsfolk" and other.is_buying_at(item_id):
			gesture(.6)
			_face(other.position)
			return


func _act(delta: float) -> void:
	var stop: Dictionary = stops[_stop]
	if stop["act"] in ["sleep", "stay", "leave"]:
		_clock += delta
		return
	if stop["act"] == "ship":
		var ship: Node = ships.get(stop["extra"])
		# Sem navio atracado, o estivador espera olhando o mar.
		if ship == null or not ship.docked():
			_clock = 0.0
			return
	_clock += delta
	if _clock < float(stop["time"]):
		return
	match stop["act"]:
		"pick", "ship":
			carrying = true
		"buy":
			# Com a barraca fechada, o freguês segue de mãos vazias.
			carrying = stop.get("vendor") == null or not stop["vendor"].away
		"drop":
			carrying = false
	_acting = false
	visits += 1
	_stop = (_stop + 1) % stops.size()
	_waypoint = 0


## A pose de agora: coluna da folha de arte.
func pose() -> int:
	if kind == "vendor":
		return 5 if _gesture > 0.0 and fmod(time, .6) < .4 else rest_pose()
	if is_walking():
		var frame := int(_walk_distance / 6.0) % 4
		return (7 if carrying else 1) + frame
	if not _acting:
		return rest_pose()
	var stop: Dictionary = stops[_stop]
	match stop["act"]:
		"pray":
			return 11
		"play":
			# Toca de pé, respirando e piscando; na v3 a pose 11 é curvar-se até o
			# chão (pegar carga) e escondia o alaúde atrás do corpo.
			return rest_pose()
		"pick", "drop", "ship":
			# À espera do navio o estivador respira e pisca, como em qualquer repouso.
			return 11 if _clock > .2 or stop["act"] != "ship" else rest_pose()
		"chat", "buy":
			return 5 if fmod(time + float(look) * .37, 1.6) < .8 else rest_pose()
		"fish":
			# Braço estendido da pose de fala: a mão segura a vara (ROD_HAND).
			return 5
	return rest_pose()

## Asynchronous rest cycle: short closed eyelid, slower chest lift, feet fixed.
func rest_pose() -> int:
	var clock := fposmod(time + float(look) * .37, 5.8)
	if clock >= 4.7 and clock < 4.825: return 15 if carrying else 13
	if (clock >= 1.1 and clock < 1.9) or (clock >= 3.1 and clock < 3.9):
		return 14 if carrying else 12
	return 6 if carrying else 0


## Freguês parado na bancada `vendor_id`: o vendedor gesticula para ele.
func is_buying_at(vendor_id: String) -> bool:
	return _acting and stops[_stop]["act"] == "buy" and stops[_stop].get("extra") == vendor_id


func gesture(seconds: float = 1.6) -> void:
	_gesture = seconds


func _draw() -> void:
	# Sombra de contato sob os pés; o corpo cobre o meio dela.
	draw_rect(Rect2(-7, -2, 14, 4), Color(.01, .025, .03, .22))
	draw_rect(Rect2(-5, -3, 10, 6), Color(.01, .025, .03, .14))
	if highlighted:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 17, 0, TAU, 24, Color("dcc28c"), 1)
		draw_set_transform(Vector2.ZERO)
	if sleeping():
		_draw_snore()
	if _acting and stops[_stop]["act"] == "fish" and not (art_3d2d_name() != "" and Art3D2D.has_clip(art_3d2d_name(), "fish")):
		_fishing_line()
	if _sheet == null:
		draw_rect(Rect2(-5, -36, 10, 36), Color("7d6a52"))
		return
	if _draw_3d2d():
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	var sheet_rows := int(_sheet.get_height() / CELL.y)
	if is_walking() and WalkArt.draw(self, look, carrying, walk_distance()):
		pass
	elif look < sheet_rows:
		var region := Rect2(Vector2(pose(), look) * CELL, CELL)
		draw_texture_rect_region(_sheet, Rect2(-PIVOT, CELL), region)
	elif _extra_sheet != null and look - sheet_rows < int(_extra_sheet.get_height() / CELL.y):
		var region := Rect2(Vector2(pose(), look - sheet_rows) * CELL, CELL)
		draw_texture_rect_region(_extra_sheet, Rect2(-PIVOT, CELL), region)
	elif _legacy_sheet != null:
		_draw_legacy()
	draw_set_transform(Vector2.ZERO)
	if is_playing():
		_draw_oud()


## Arte 3D+2D (chave "moradores"): repouso, passo e conversa em 8 direções, mais as poses extras
## (carregar parado/andando, curvar-se para pegar/soltar/rezar, pescar, tocar alaúde) quando o atlas
## `<nome>_extra` existe. Pose sem 3D+2D: retorna false e fica a arte antiga.
func _draw_3d2d() -> bool:
	var name := art_3d2d_name()
	if name == "":
		return false
	var side := 1 if facing >= 0.0 else 3
	if is_walking():
		if carrying:
			if not Art3D2D.has_clip(name, "carry_walk"):
				return false
			return Art3D2D.draw(self, name, "carry_walk", Art3D2D.walk_time(name, walk_distance()), Art3D2D.direction_of(move_dir))
		return Art3D2D.draw(self, name, "walk", Art3D2D.walk_time(name, walk_distance()), Art3D2D.direction_of(move_dir))
	var clip := ""
	var act: String = stops[_stop]["act"] if _acting and not stops.is_empty() else ""
	var life := _life_clip(name, act)
	if not life.is_empty():
		if str(life[0]).begins_with("sit"):
			# Sentado: a direção 1 espelhada, a vista em que as pernas se leem melhor.
			draw_set_transform(Vector2.ZERO, 0, Vector2(1.0 if facing >= 0.0 else -1.0, 1))
			var seated := Art3D2D.draw(self, name, life[0], life[1], 1)
			draw_set_transform(Vector2.ZERO)
			return seated
		return Art3D2D.draw(self, name, life[0], life[1], side)
	if act == "fish":
		clip = "fish"
	elif act == "play":
		clip = "play"
	else:
		var column := pose()
		if column == 11:
			clip = "bend"
		elif column == 5:
			clip = "talk"
		elif column in [0, 12, 13]:
			clip = "idle"
		elif column in [6, 14, 15]:
			clip = "carry_idle"
	if clip == "" or not Art3D2D.has_clip(name, clip):
		return false
	if clip in ["fish", "play"]:
		# Pescador e tocador: a direção 1 (vara inclinada, alaúde à vista), espelhada para quem olha para a esquerda.
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0 if facing >= 0.0 else -1.0, 1))
		var drawn := Art3D2D.draw(self, name, clip, time + float(look) * .37, 1)
		draw_set_transform(Vector2.ZERO)
		if drawn and clip == "fish":
			_fishing_line_3d2d()
		return drawn
	return Art3D2D.draw(self, name, clip, time + float(look) * .37, side)


## Descanso, aceno e bancada dos presets CC0 (`<nome>_vida`): [clipe, tempo], ou [] para a pose de sempre.
## Só desenho: segue o relógio da parada, sem mudar rota, tempo nem colisão.
const SIT_FROM := 5.0      ## paradas mais curtas que isso são de pé
const WORK_CYCLE := 8.0    ## vendedor: trabalha na bancada e depois olha o movimento
const WORK_TIME := 5.0

func _life_clip(name: String, act: String) -> Array:
	if carrying:
		return []
	if act == "sleep" and Art3D2D.has_clip(name, "sit"):
		var lower := Art3D2D.clip_length(name, "sit_down")
		# Sentado, respirando devagar.
		return ["sit_down", _clock] if _clock < lower else ["sit", (_clock - lower) * .5]
	if _rising > 0.0 and Art3D2D.has_clip(name, "sit_up"):
		return ["sit_up", Art3D2D.clip_length(name, "sit_up") - _rising]
	if kind == "vendor":
		var beat := fposmod(time + float(look) * .37, WORK_CYCLE)
		return ["work", beat] if _gesture <= 0.0 and beat < WORK_TIME and Art3D2D.has_clip(name, "work") else []
	if act == "chat" and Art3D2D.has_clip(name, "wave") and _clock < Art3D2D.clip_length(name, "wave"):
		return ["wave", _clock]
	if act == "idle" and float(stops[_stop]["time"]) >= SIT_FROM and Art3D2D.has_clip(name, "sit"):
		var down := Art3D2D.clip_length(name, "sit_down")
		var up_at := float(stops[_stop]["time"]) - Art3D2D.clip_length(name, "sit_up")
		if _clock < down:
			return ["sit_down", _clock]
		return ["sit", _clock - down] if _clock < up_at else ["sit_up", _clock - up_at]
	return []


## Letras miúdas subindo de quem dorme na rua.
func _draw_snore() -> void:
	for index in range(3):
		var part := fposmod(time * .28 + index / 3.0, 1.0)
		var side := 1.0 + part * 1.2
		var at := Vector2(facing * (6 + part * 10) + sin(time * 1.6 + index * 2.0) * 1.5, -34 - part * 22).round()
		var tone := Color(.86, .91, 1.0, .85 * sin(PI * part))
		var wide := roundf(2.0 * side)
		draw_polyline(PackedVector2Array([at, at + Vector2(wide, 0), at + Vector2(0, wide), at + Vector2(wide, wide)]), tone, 1.0)


## Linha e boia a partir da ponta da vara do atlas 3D+2D (direções 1/3, espelhadas).
func _fishing_line_3d2d() -> void:
	var side := 1.0 if facing >= 0.0 else -1.0
	var tip := Vector2(ROD_TIP_3D2D.x * side, ROD_TIP_3D2D.y)
	var float_at := Vector2(52 * side, 12 + roundf(sin(time * 2.2) * 1.5))
	draw_line(tip, float_at, Color(.86, .82, .7, .55), 1)
	draw_rect(Rect2(float_at - Vector2(1, 1), Vector2(2, 2)), Color("d7a35a"))


## Nome do atlas 3D+2D deste morador, ou "" com a chave desligada / sem atlas.
func art_3d2d_name() -> String:
	if not Arte3D2D.on("moradores") or look < 0 or look >= LOOK_NAMES.size():
		return ""
	if atlas != "" and Art3D2D.has(atlas):
		return atlas
	return LOOK_NAMES[look] if Art3D2D.has(LOOK_NAMES[look]) else ""


## Que folha desenha este morador parado: "v3", "v3_extra" ou "v1". Para testes.
func sheet_kind() -> String:
	if _sheet == null:
		return ""
	var sheet_rows := int(_sheet.get_height() / CELL.y)
	if look < sheet_rows:
		return "v3"
	if _extra_sheet != null and look - sheet_rows < int(_extra_sheet.get_height() / CELL.y):
		return "v3_extra"
	return "v1" if _legacy_sheet != null else ""


func _draw_legacy() -> void:
	var column := pose()
	if column >= 12:
		column = 6 if carrying else 0
	# A v1 tem as mesmas linhas da v3 e mais as quatro do fim (port_life_catalog.LOOKS).
	var region := Rect2(Vector2(column, look) * LEGACY_CELL, LEGACY_CELL)
	draw_texture_rect_region(_legacy_sheet, Rect2(-LEGACY_PIVOT, LEGACY_CELL), region)


func _setup_oud_music() -> void:
	if _oud_player != null:
		return
	_oud_player = AudioStreamPlayer2D.new()
	_oud_player.name = "OudMusic2D"
	_oud_player.stream = OUD_STREAM
	_oud_player.bus = "Musica" if AudioServer.get_bus_index("Musica") >= 0 else "Ambiente"
	_oud_player.volume_db = -5.0
	_oud_player.max_distance = 460.0
	_oud_player.attenuation = 1.3
	_oud_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_oud_player.autoplay = true
	add_child(_oud_player)
	if is_inside_tree():
		_oud_player.play()


## Alaúde no colo do corpo v3 (pivô 32,58; uns 44 px de altura): o bojo fica
## na frente da barriga, à altura das mãos (~22 px acima dos pés), e o braço
## sobe para a frente. Desenhado em pixels inteiros, sem suavização, espelhado
## com o morador; a mão direita dedilha sobre o tampo.
const OUD_CENTER := Vector2(5, -21)

## Tampo do alaúde em gota: eixo `u` ao longo do braço (a ponta estreita encosta
## nele), `v` atravessado. Em pixels, antes da inclinação.
const OUD_TEAR := [Vector2(6, 0), Vector2(4, 2.5), Vector2(1, 4.5), Vector2(-3, 5), Vector2(-6, 3), Vector2(-7, 0), Vector2(-6, -3), Vector2(-3, -5), Vector2(1, -4.5), Vector2(4, -2.5)]
## Inclinação do braço: para a frente e para cima.
const OUD_AXIS := Vector2(.75, -.66)

func _oud_shape(center: Vector2, scale: float) -> PackedVector2Array:
	var axis := OUD_AXIS.normalized()
	var across := Vector2(-axis.y, axis.x)
	var points := PackedVector2Array()
	for point: Vector2 in OUD_TEAR:
		points.append((center + axis * point.x * scale + across * point.y * scale).round())
	return points

func _draw_oud() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	var c := OUD_CENTER
	var axis := OUD_AXIS.normalized()
	var across := Vector2(-axis.y, axis.x)
	var ink := Color("2a1508")
	# 1. Bojo de madeira em gota, com contorno escuro, e o tampo claro por cima.
	draw_colored_polygon(_oud_shape(c, 1.2), ink)
	draw_colored_polygon(_oud_shape(c, 1.0), Color("8d4a27"))
	draw_colored_polygon(_oud_shape(c + axis * .5, .68), Color("c99763"))
	draw_rect(Rect2((c + axis * 1.5).floor(), Vector2(2, 2)), Color("351b0d"))
	# 2. Braço inclinado e cravelhame dobrado para trás.
	for step in range(9):
		draw_rect(Rect2((c + axis * (7.0 + step * 1.15)).floor(), Vector2(2, 2)), Color("4a220e"))
	var head := (c + axis * 17.5).floor()
	draw_rect(Rect2(head, Vector2(3, 2)), Color("6b3315"))
	draw_rect(Rect2(head + Vector2(2, 2), Vector2(1, 1)), ink)
	# Cordas: pontos claros do cavalete ao fim do braço.
	for step in range(12):
		draw_rect(Rect2((c - axis * 3.0 + axis * step * 1.6).floor(), Vector2.ONE), Color("faedd2", .7))
	# 3. Mão que dedilha: sobe e desce sobre as cordas, abaixo da rosácea.
	var strum := 1.0 if fmod(time * 5.0, 1.0) < .5 else -1.0
	var hand := (c - axis * 2.5 + across * strum).floor()
	draw_rect(Rect2(hand, Vector2(2, 2)), Color("be733a"))
	draw_rect(Rect2(hand + Vector2(0, 2), Vector2(2, 1)), Color("674d34"))
	# 4. Notas douradas sobem do braço do alaúde.
	var neck_tip := c + axis * 17.0
	var note_time := time * 1.8
	for i in range(3):
		var phase := fposmod(note_time + float(i) * 1.3, 3.6)
		if phase < 2.4:
			var progress := phase / 2.4
			var note_pos := (neck_tip + Vector2(sin(progress * TAU + float(i)) * 6.0, -progress * 24.0 - 6.0)).floor()
			var alpha := sin(progress * PI) * 0.75
			draw_rect(Rect2(note_pos, Vector2(2, 2)), Color("f3d489", alpha))
			draw_rect(Rect2(note_pos, Vector2.ONE), Color("ffffff", alpha))
	draw_set_transform(Vector2.ZERO)


## Mão da frente na pose 5 (fala) do corpo v3, medida no remador: a vara sai dela.
const ROD_HAND := Vector2(12, -30)

func _fishing_line() -> void:
	var bob := roundf(sin(time * 2.2) * 1.0)
	var hand := Vector2(ROD_HAND.x * facing, ROD_HAND.y)
	var tip := Vector2(28 * facing, -46 + bob)
	# 40 px para o lado e 12 para baixo: a boia cai na água, além da borda.
	var float_at := Vector2(40 * facing, 12 + roundf(sin(time * 2.2) * 1.5))
	draw_line(hand + Vector2(0, 1), tip + Vector2(0, 1), Color("4b3b2d"), 1)
	draw_line(hand, tip, Color("a27d50"), 1)
	draw_line(tip, float_at, Color(.86, .82, .7, .55), 1)
	draw_rect(Rect2(float_at - Vector2(1, 1), Vector2(2, 2)), Color("d7a35a"))
