extends RefCounted
## O que o resto do jogo pergunta sobre as Irmãs do Eco (docs/CATACUMBAS.md). HUD, música, Sheut e
## vida das Catacumbas passam por aqui; quem manda na luta é `sisters_encounter.gd`. Sem esse
## arquivo a luta conta como parada, e a vitória continua a ser lida do save.

const ENCOUNTER := "res://scripts/world/sisters_encounter.gd"
const WON := "irmas_do_eco"
## Os testes trocam por um boneco com active(game) e boss(game).
static var encounter: Variant = null
static var _looked := false


static func active(game) -> bool:
	var script: Variant = _script()
	return script != null and is_instance_valid(game) and bool(script.active(game))


## O encontro existe nesta versão do jogo.
static func present() -> bool:
	return _script() != null


## A verdadeira, ou null.
static func boss(game) -> Node2D:
	var script: Variant = _script()
	if script == null or not is_instance_valid(game):
		return null
	var node: Variant = script.boss(game)
	return node as Node2D if is_instance_valid(node) else null


## A irmã que fala, "TABES" ou "SEBAT", ou null. Na primeira metade a verdadeira (`who`) é Tabes;
## depois da troca, Sebat. A outra é o eco.
static func sister(game, speaker: String) -> Node2D:
	var truth := boss(game)
	if truth == null:
		return null
	if speaker == str(truth.get("who")).to_upper():
		return truth
	return truth.get_tree().get_first_node_in_group("sister_echo") as Node2D


static func won(game) -> bool:
	return is_instance_valid(game) and game.store != null and WON in game.store.data["defeated"]


static func _script() -> Variant:
	if encounter == null and not _looked:
		_looked = true
		if ResourceLoader.exists(ENCOUNTER):
			encounter = load(ENCOUNTER)
	return encounter
