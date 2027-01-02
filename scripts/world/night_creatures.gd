extends Node
## Quem sai quando escurece (docs/DIA_E_NOITE.md). O Vulto Sem Rosto, a partir das 20h, sobe do chão
## nos cantos sem luz quando Senu chega perto; os Chacais de Cinza, a partir das 21h, rondam em
## matilhas de três os distritos de areia. Às 6h todos se desfazem. Nada disso vai para o save: o
## vencido só volta na noite seguinte. Volta: "-- --sem-criaturas" (ou "--sem-dia-noite").

const Creature = preload("res://scripts/actors/night_enemy.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Skins = preload("res://scripts/progression/senu_skins.gd")

## Longe das luminárias, das torres, dos inimigos do dia e de onde os moradores passam a noite;
## tests/night_creatures_test.gd confere.
const VULTO_SPOTS := {
	"patio": Vector2(31, 28), "embarcadouro": Vector2(26, 34), "jardim": Vector2(21, 24), "arquivo": Vector2(-3, -27),
	"sinos": Vector2(21, -23), "soterrado": Vector2(-9, 39), "reservatorio": Vector2(72, 35), "observatorio": Vector2(83, 38),
	"cobre": Vector2(54, 37), "cisterna": Vector2(13, 39), "comportas": Vector2(1, 40), "farol": Vector2(77, 24),
}
## Quantos desses cantos têm Vulto em cada noite; o sorteio muda com o dia.
const VULTOS_A_NIGHT := 8
const PACKS := {"caravanas": Vector2(43, 5), "sal": Vector2(70, 19), "escadaria": Vector2(28, -19)}
const PACK_PLACES := [Vector2(0, 0), Vector2(-1, 0), Vector2(0, -1)]
const VULTO_HOUR := 20.0
const CHACAL_HOUR := 21.0
## Distâncias em pixels de chão até Senu.
const VULTO_WAKES := 180.0
const PACK_NEAR := 400.0
const PACK_FAR := 760.0
const FORGET := 980.0
const LOOK_EVERY := .25
## O que sobra de alguns Vultos: um pedaço de quem eles foram.
const MEMORIES := [
	"“Eu remava. Disso eu lembro. O nome do barco era o meu.”",
	"“Diga à minha filha que a rede ficou pronta.”",
	"“Alguém riscou meu rosto antes de riscar meu nome.”",
	"“Era noite quando pararam de me chamar.”",
	"“Eu devia três óbolos ao barqueiro. Ele ainda espera.”",
	"“O Porto tinha mais janelas. Eu acendia todas.”",
	"“Não me lembre o que fui. Lembre que fui.”",
]
const MEMORY_CHANCE := .4

var game: Node
var clock: Node
var light: Node2D
## Vencidos desta noite: "vulto:patio", "chacal:sal:1".
var slain: Dictionary = {}
var tonight: Array = []
## chave -> criatura viva
var alive: Dictionary = {}
var _night := -1
var _look := 0.0
var _memory := 0


static func on() -> bool:
	return "--sem-criaturas" not in OS.get_cmdline_user_args()


static func build(world: Node, day_night: Node) -> void:
	if not on():
		return
	var creatures: Node = load("res://scripts/world/night_creatures.gd").new()
	creatures.name = "NightCreatures"
	creatures.game = world
	creatures.clock = day_night
	creatures.light = world.world_stage.get_node("NightLight")
	day_night.add_child(creatures)


func _process(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	refresh()


## A noite que começa às 20h do dia 3 ainda é a do dia 3 às 5h da manhã.
func night_id() -> int:
	return clock.day if clock.hour >= clock.DUSK else clock.day - 1


func refresh() -> void:
	for key in alive.keys():
		if not is_instance_valid(alive[key]) or alive[key].is_queued_for_deletion():
			alive.erase(key)
	if not clock.night():
		dismiss()
		return
	if night_id() != _night:
		dismiss()
		_night = night_id()
		slain.clear()
		tonight = draw_spots(_night)
	if game.respawning:
		dismiss()
		return
	if not is_instance_valid(game.player) or game.opening_active or game.tower_travelling or not light.outdoors():
		return
	for key in alive:
		if alive[key].state == Creature.State.WAIT and _gap(alive[key].global_position) > FORGET:
			alive[key].queue_free()
	for spot in tonight:
		var key: String = "vulto:" + spot
		if _free(key) and _gap(PortLayout.iso(VULTO_SPOTS[spot])) < VULTO_WAKES:
			_spawn(key, "vulto", VULTO_SPOTS[spot])
	if clock.hour >= CHACAL_HOUR or clock.hour < clock.DAWN:
		for den in PACKS:
			var gap := _gap(PortLayout.iso(PACKS[den]))
			# Fora da tela: a matilha já estava ali quando Senu a encontra.
			if gap > PACK_NEAR and gap < PACK_FAR:
				_gather(den)


static func draw_spots(night: int) -> Array:
	var spots := VULTO_SPOTS.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("noite %d" % night)
	for index in range(spots.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held = spots[index]
		spots[index] = spots[other]
		spots[other] = held
	return spots.slice(0, VULTOS_A_NIGHT)


## Ponto do chão sob uma luminária acesa.
func lit(at: Vector2) -> bool:
	for lamp: Dictionary in light.lamps:
		var gap: Vector2 = at - lamp["at"]
		if Vector2(gap.x, gap.y / .70).length() < lamp["radius"] * .8 and not (lamp["house"] != "" and clock.closed(lamp["house"])):
			return true
	return false


func dismiss() -> void:
	for key in alive:
		if is_instance_valid(alive[key]):
			alive[key].leave()


func _free(key: String) -> bool:
	return not slain.has(key) and not alive.has(key)


func _gap(at: Vector2) -> float:
	var gap: Vector2 = at - game.player.global_position
	return Vector2(gap.x, gap.y / .70).length()


func _gather(den: String) -> void:
	var pack := {"members": [], "turn": null, "since": 0.0, "bit": false}
	for index in range(PACK_PLACES.size()):
		if alive.has("chacal:%s:%d" % [den, index]):
			return
	for index in range(PACK_PLACES.size()):
		var key := "chacal:%s:%d" % [den, index]
		if _free(key):
			var one := _spawn(key, "chacal", PACKS[den] + PACK_PLACES[index])
			one.pack = pack
			pack["members"].append(one)


func _spawn(key: String, kind: String, tile: Vector2) -> VeilEnemy:
	var creature: VeilEnemy = Creature.new()
	creature.enemy_id = "noite_%d:%s" % [_night, key]
	creature.archetype = kind
	creature.target = game.player
	creature.lit_at = lit
	creature.sky = clock.tint
	creature.position = PortLayout.iso(tile)
	creature.facing = Vector2.from_angle(randf() * TAU) if kind == "chacal" else creature._metric(game.player.global_position - creature.position).normalized()
	creature._visual_facing = creature.facing
	creature.defeated.connect(_on_defeated.bind(key, creature))
	alive[key] = creature
	game.actors.add_child(creature)
	return creature


func _on_defeated(id: String, _is_boss: bool, key: String, creature: VeilEnemy) -> void:
	slain[key] = true
	var reward := Economy.reward_for(id, creature.archetype, false)
	for piece in Economy.xp_pieces(reward["xp"]):
		game._spawn_loot("xp", piece, creature.position)
	for piece in Economy.coin_pieces(reward["coins"]):
		game._spawn_loot("coin", piece, creature.position)
	game.count_kill()
	Skins.night_defeated(creature.archetype, game.store.data)
	if creature.archetype == "vulto" and randf() < MEMORY_CHANCE:
		game.hud.toast(MEMORIES[_memory % MEMORIES.size()], Color("b9cdf5"), 4.5)
		_memory += 1
