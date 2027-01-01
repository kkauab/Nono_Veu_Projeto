extends RefCounted
## Ritmo dos inimigos comuns do porto (combate ágil, 13/12/2026). Um lugar só para ajustar:
## enemy.gd (campanha), o laboratório 3D+2D e as animações do Blender (clips_porto.py) leem estes valores.
##
## Antes (v9): preparação guarda .76 / corredor .60 / lanceiro .98 / guardião 1.08 s; golpe .22 s;
## recuperação .78 s; atordoamento .92 s; velocidade 52 / 70 / 46 / 38 px/s; sem combo, investida ou recuo.
##
## windup   preparação até o contato (o dano acontece na entrada do golpe, no evento `contato`)
## strike   golpe; recover: recuperação; speed: perseguição (px/s)
## combo    golpes extras logo após o primeiro, com `combo_windup` de preparação cada
## lunge    investida durante o fim da preparação (px/s, nos últimos `lunge_time` s)
## retreat  recuo na recuperação quando Senu está perto (px/s)
## track    fração da preparação em que ainda vira para o Senu
const TEMPO := {
	"guard": {"windup": .38, "strike": .16, "recover": .40, "speed": 74.0, "combo": 1, "combo_windup": .22, "track": .45},
	"runner": {"windup": .28, "strike": .14, "recover": .32, "speed": 98.0, "lunge": 150.0, "lunge_time": .12, "track": .60},
	"lancer": {"windup": .48, "strike": .18, "recover": .42, "speed": 64.0, "retreat": 46.0, "track": .40},
	# Criaturas da noite (night_enemy.gd).
	"vulto": {"windup": .40, "strike": .16, "recover": .52, "speed": 86.0, "combo": 1, "combo_windup": .30, "lunge": 95.0, "lunge_time": .12, "track": .50},
	"chacal": {"windup": .46, "strike": .14, "recover": .55, "speed": 116.0, "lunge": 270.0, "lunge_time": .17, "retreat": 78.0, "track": .45},
	"keeper": {"windup": .55, "strike": .22, "recover": .48, "speed": 52.0, "track": .35},
	# Casa da Vida (life_house_scribe.gd): `strike` são os três sinais, um a cada 0,70 s.
	"escriba": {"windup": .40, "strike": 1.56, "recover": .90, "speed": 70.0, "track": 1.0},
	# life_house_watcher.gd: encara 1,20 s + aviso de 0,55 s; `strike` é o raio.
	"vigia": {"windup": 1.75, "strike": .18, "recover": 1.10, "speed": 46.0, "track": 1.0},
	"selos": {"windup": .80, "strike": .30, "recover": .90, "speed": 52.0, "track": 1.0},
}
## Ritmo antigo (v9), para comparar: `-- --ritmo-antigo` na linha de comando.
const ANTES := {
	"guard": {"windup": .76, "strike": .22, "recover": .78, "speed": 52.0, "track": 0.0},
	"runner": {"windup": .60, "strike": .22, "recover": .78, "speed": 70.0, "track": 0.0},
	"lancer": {"windup": .98, "strike": .22, "recover": .78, "speed": 46.0, "track": 0.0},
	"keeper": {"windup": 1.08, "strike": .22, "recover": .78, "speed": 38.0, "track": 0.0},
}
const STAGGER := .70        ## antes .92
const STAGGER_RECOVER := .30 ## antes .40


static func antigo() -> bool:
	return "--ritmo-antigo" in OS.get_cmdline_user_args()


static func of(kind: String) -> Dictionary:
	var table: Dictionary = ANTES if antigo() else TEMPO
	return table.get(kind, table["guard"])


static func stagger() -> float:
	return .92 if antigo() else STAGGER


static func stagger_recover() -> float:
	return .40 if antigo() else STAGGER_RECOVER
