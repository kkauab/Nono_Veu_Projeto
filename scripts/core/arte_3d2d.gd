extends RefCounted
## Chave da arte 3D+2D na campanha (docs/INTEGRACAO_3D2D.md). Só troca o desenho:
## IDs, saves, colisões e regras de jogo são os mesmos com a chave ligada ou desligada.
##
## Ligada por padrão. Para voltar aos sprites antigos:
##   - project.godot: [nono_veu] arte_3d2d/inimigos=false  e/ou  arte_3d2d/moradores=false
##   - ou na linha de comando, depois de "--": --arte-antiga (tudo), --inimigos-antigos, --moradores-antigos
const KINDS := {"inimigos": "--inimigos-antigos", "moradores": "--moradores-antigos"}
static var _cache: Dictionary = {}


static func on(kind: String) -> bool:
	if _cache.has(kind):
		return _cache[kind]
	var args := OS.get_cmdline_user_args()
	var value := bool(ProjectSettings.get_setting("nono_veu/arte_3d2d/" + kind, true))
	if "--arte-antiga" in args or KINDS.get(kind, "") in args:
		value = false
	_cache[kind] = value
	return value


## Para testes: força a chave sem reiniciar o jogo.
static func set_on(kind: String, value: bool) -> void:
	_cache[kind] = value
