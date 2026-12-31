extends RefCounted
## A cor de um aviso de golpe diz como se defender, no jogo todo (docs/DECISIONS.md):
## dourado se apara, violeta só se desvia. A magia de Senu é azul e fica fora daqui.
## Quem ataca se lê pelo corpo e pela posição, nunca por estas cores.

## Mais acesas que as do plano das dungeons (ffcf5e e b38dfe): a luz fria das salas as escurece, e o
## violeta não pode se confundir com o Selo do chão.
const PARRY := Color("ffb52e")
const DODGE := Color("c9b0ff")


## `parry` é o campo dos golpes em resources/bosses/*.json. O dano pergunta aqui também: a cor e o
## aparo não têm como discordar.
static func can_parry(parry: String) -> bool:
	return parry != "dodge"


static func of(parry: String) -> Color:
	return PARRY if can_parry(parry) else DODGE
