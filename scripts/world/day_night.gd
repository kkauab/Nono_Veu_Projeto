extends Node

## Relógio do Porto (docs/DIA_E_NOITE.md): hora, contagem de dias, quanto é noite,
## o que está aberto e a espera na torre. Só conta o tempo; a luz fica em
## night_light.gd, e portas e bancas consultam `closed`.
##
## O dia (6h às 20h) leva 14 minutos e a noite 5. O relógio para com o jogo pausado,
## na abertura, na morte, na viagem entre torres e durante a luta com o Porteiro.
## A hora só vai para o disco quando uma torre grava (campo opcional "clock").
## Volta: "-- --sem-dia-noite". Nos testes (--qa) ele nasce parado às 10h, com luz neutra.

signal hour_changed(hour: int)

const NightLight = preload("res://scripts/world/night_light.gd")
const StreetLamps = preload("res://scripts/world/street_lamps.gd")
const NightTrade = preload("res://scripts/world/night_trade.gd")
const NightCreatures = preload("res://scripts/world/night_creatures.gd")
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")

const DAWN := 6.0
const DUSK := 20.0
## Horas do jogo por segundo real.
const DAY_RATE := 1.0 / 60.0
const NIGHT_RATE := 1.0 / 30.0
const FIRST_HOUR := 8.0
const QA_HOUR := 10.0
const ClockState = preload("res://scripts/save/clock_state.gd")
const LAST_DAY := ClockState.LAST_DAY
## Esperar na torre: duas vezes; depois, só passada 1 hora de verdade da última (Kauã, 28/12/2026).
## Conta também com o jogo fechado. Quem espera uma vez só recupera do mesmo jeito.
const WAIT_LIMIT := ClockState.WAIT_LIMIT
const WAIT_REST := 3600.0

## [abre, fecha]. Casa sem entrada fica sempre aberta: na Casa da Guarda há sempre alguém de turno.
const HOUSE_HOURS := {
	"emporio_merit": [7, 19], "forja_nakht": [6, 20], "tenda_adiam": [8, 20],
	"deposito_cargas": [6, 19], "casa_pesagem": [7, 19], "sacristia_santuario": [6, 21],
	"salgadeira_estrada": [6, 19], "armazem_cobre": [6, 20],
}
const STALL_HOURS := [6, 19]
## O que se ouve por trás da porta trancada, uma resposta por vez.
const KNOCKS := {
	"emporio_merit": ["Já fechei os frascos por hoje. De noite confundo os cheiros, e um cheiro errado mata.", "Se for ferida, lave com água limpa. Se for saudade, volte de manhã."],
	"forja_nakht": ["O forno está acordado, mas eu não. Bronze batido de noite sai torto.", "Largue o martelo da porta. De manhã eu abro."],
	"tenda_adiam": ["No escuro os nós são todos iguais. Volte com o sol.", "Quem viaja de noite não precisa de mapa, precisa de sorte."],
	"deposito_cargas": ["As cargas dormem, e eu durmo encostado nelas. De manhã a gente conversa.", "Ninguém retira nada depois que o sol cai. Regra minha, se bem me lembro."],
	"casa_pesagem": ["A balança não mente, mas de noite eu leio errado. Amanhã.", "Já guardei os pesos. Volte quando der para ver os números."],
	"sacristia_santuario": ["As oferendas descansam. Reze aí fora, os deuses ouvem do mesmo jeito.", "Só abro quando a luz tocar o altar."],
	"salgadeira_estrada": ["O sal já está coberto, por causa do sereno. De manhã eu destampo.", "Peixe não foge. Pode voltar amanhã."],
	"armazem_cobre": ["Cais fechado, armazém fechado. O cobre não sai daqui no escuro.", "Se for navio, que espere a maré da manhã."],
}
## Cor que multiplica o mundo em cada hora.
const NIGHT_COLOR := Color(.24, .37, .84)
const TINTS := [
	[0.0, NIGHT_COLOR], [4.6, NIGHT_COLOR], [5.6, Color(.52, .5, .74)], [6.5, Color(1.0, .83, .7)], [7.8, Color.WHITE],
	[16.6, Color.WHITE], [18.0, Color(1.0, .86, .66)], [19.1, Color(.87, .65, .68)], [20.2, Color(.42, .47, .84)], [21.4, NIGHT_COLOR], [24.0, NIGHT_COLOR],
]

var game: Node
var day := 1
var hour := FIRST_HOUR
## Falso nos testes: a hora fica onde está e nada é gravado.
var running := true
## Esperas seguidas e quando foi a última, em segundos do relógio do computador.
var waits := 0
var waited_at := 0.0
var _last_hour := -1
var _knocks := {}


static func on() -> bool:
	return "--sem-dia-noite" not in OS.get_cmdline_user_args()


## Monta o relógio, a luz, as luminárias e o fechamento das bancas. Vem antes da vida do
## Porto: os caminhos dos moradores precisam ver os postes novos.
static func build(world: Node) -> void:
	world.day_night = null
	if not on():
		return
	var clock: Node = load("res://scripts/world/day_night.gd").new()
	clock.name = "DayNight"
	clock.game = world
	clock.read(world.store.data)
	if world.qa_mode:
		clock.running = false
		clock.hour = QA_HOUR
	world.day_night = clock
	world.add_child(clock)
	StreetLamps.build(world)


## O que depende dos vendedores e das portas já criados.
static func finish(world: Node) -> void:
	var clock: Node = world.day_night
	if clock == null:
		return
	NightTrade.build(world, clock)
	NightLight.build(world, clock)
	NightCreatures.build(world, clock)
	clock.announce(true)


# ---------------------------------------------------------------- tempo

func _process(delta: float) -> void:
	if running and not held():
		advance(delta)


## Momentos em que a hora não anda.
func held() -> bool:
	if game.opening_active or game.respawning or game.tower_travelling or is_instance_valid(game.tower_item):
		return true
	var encounter: Variant = game.gatekeeper_encounter
	return encounter != null and is_instance_valid(encounter) and bool(encounter.gate_locked)


## Passa `delta` segundos reais.
func advance(delta: float) -> void:
	hour += delta * (NIGHT_RATE if night() else DAY_RATE)
	while hour >= 24.0:
		hour -= 24.0
		day = mini(day + 1, LAST_DAY)
	announce()


## Avisa uma vez por hora cheia: portas, bancas e o recado do amanhecer e do anoitecer.
func announce(silent := false) -> void:
	var now := int(hour)
	if now == _last_hour:
		return
	_last_hour = now
	hour_changed.emit(now)
	if silent or game.get("hud") == null or str(game.hud.overlay) != "" or game.inside_house != "":
		return
	if now == int(DAWN):
		game.hud.toast("Amanhece no Porto · dia %d" % day, Color("f0d3a0"), 4.0)
	elif now == int(DUSK):
		game.hud.toast("A noite cai no Porto · lojas e barracas fecham até de manhã", Color("a9bdf0"), 4.0)


func night() -> bool:
	return hour >= DUSK or hour < DAWN


## Quanto as luminárias aparecem: 0 de dia, 1 à noite.
func darkness() -> float:
	if hour < 12.0:
		return 1.0 - smoothstep(5.2, 7.0, hour)
	return smoothstep(17.6, 20.0, hour)


func tint() -> Color:
	for index in range(TINTS.size() - 1):
		var from: Array = TINTS[index]
		var to: Array = TINTS[index + 1]
		if hour <= to[0]:
			return (from[1] as Color).lerp(to[1], inverse_lerp(from[0], to[0], hour))
	return NIGHT_COLOR


func clock_text() -> String:
	return "%dh" % int(hour)


# ---------------------------------------------------------------- portas

static func hours_of(house_id: String) -> Array:
	return HOUSE_HOURS.get(house_id, [])


func closed(house_id: String) -> bool:
	return not _within(hours_of(house_id))


func stalls_closed() -> bool:
	return not _within(STALL_HOURS)


func _within(span: Array) -> bool:
	return span.is_empty() or (hour >= span[0] and hour < span[1])


## A resposta de quem está dentro, com a hora em que abre.
func knock(house_id: String) -> Dictionary:
	var house: Dictionary = HouseCatalog.HOUSES[house_id]
	var lines: Array = KNOCKS.get(house_id, ["Está fechado. Volte de manhã."])
	var turn := int(_knocks.get(house_id, 0))
	_knocks[house_id] = turn + 1
	var routine := get_node_or_null("PortRoutine")
	var out: String = routine.out_of(house_id) if routine != null else ""
	if out != "":
		var quiet := ["Ninguém responde. %s ainda está na rua e só volta depois da meia-noite.", "Nenhum passo lá dentro. %s deve estar aqui por perto, conversando."]
		return {"title": str(house["name"]), "text": "%s\n\n%s abre às %dh." % [quiet[turn % 2] % out, house["name"], hours_of(house_id)[0]]}
	return {
		"title": str(house.get("keeper_title", house.get("keeper", house["name"]))),
		"text": "%s\n\n%s abre às %dh. Uma torre deixa esperar o amanhecer." % [lines[turn % lines.size()], house["name"], hours_of(house_id)[0]],
	}


# ---------------------------------------------------------------- torre e gravação

## Próxima hora em que se pode esperar, a partir da torre: "amanhecer" ou "anoitecer".
static func wait_hour(id: String) -> float:
	return DAWN + 1.0 if id == "amanhecer" else DUSK + 1.0


static func wall_clock() -> float:
	return Time.get_unix_time_from_system()


## Segundos até a pedra descansar por inteiro. Relógio do computador atrasado não prende ninguém.
func _rest_left() -> float:
	var gone := wall_clock() - waited_at
	return 0.0 if waits == 0 or gone < -60.0 else maxf(0.0, WAIT_REST - gone)


## Quantas esperas ainda cabem agora.
func waits_left() -> int:
	return WAIT_LIMIT - waits if _rest_left() > 0.0 else WAIT_LIMIT


## Minutos até poder esperar de novo; 0 quando já pode.
func wait_minutes() -> int:
	return 0 if waits_left() > 0 else maxi(1, ceili(_rest_left() / 60.0))


## Adianta o relógio até a próxima ocorrência da hora pedida. Falso quando a pedra descansa.
func wait_until(id: String) -> bool:
	if waits_left() <= 0:
		return false
	waits = WAIT_LIMIT - waits_left() + 1
	waited_at = floorf(wall_clock())
	var goal := wait_hour(id)
	if goal <= hour:
		day = mini(day + 1, LAST_DAY)
	hour = goal
	announce(true)
	write(game.store.data)
	return true


func write(data: Dictionary) -> void:
	data["clock"] = {"day": day, "hour": snappedf(hour, .01)}
	if waits > 0:
		data["clock"]["waits"] = [waits, waited_at]


## Jornada nova ou save antigo: dia 1, 8h.
func read(data: Dictionary) -> void:
	var saved: Variant = data.get("clock")
	day = int(saved["day"]) if saved is Dictionary else 1
	hour = float(saved["hour"]) if saved is Dictionary else FIRST_HOUR
	var rest: Array = saved.get("waits", [0, 0.0]) if saved is Dictionary else [0, 0.0]
	waits = int(rest[0])
	waited_at = float(rest[1])

