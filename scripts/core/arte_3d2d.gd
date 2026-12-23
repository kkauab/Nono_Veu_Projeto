extends RefCounted
## Chave da arte 3D+2D na campanha (docs/INTEGRACAO_3D2D.md). Só troca o desenho:
## IDs, saves, colisões e regras de jogo são os mesmos com a chave ligada ou desligada.
##
## Ligada por padrão. Para voltar aos sprites antigos:
##   - project.godot: [nono_veu] arte_3d2d/inimigos=false, arte_3d2d/moradores=false, arte_3d2d/senu=false, arte_3d2d/porteiro=false
##   - ou na linha de comando, depois de "--": --arte-antiga (tudo), --inimigos-antigos, --moradores-antigos, --senu-antigo, --porteiro-antigo, --remo-antigo, --objetos-antigos
## Com o Senu 3D+2D ligado, player.gd também usa o buffer de comando, a esquiva que cancela a recuperação depois
## do contato e o hitstop local (combat_fx.gd).
const KINDS := {"inimigos": "--inimigos-antigos", "moradores": "--moradores-antigos", "senu": "--senu-antigo", "porteiro": "--porteiro-antigo", "monumentos": "--monumentos-antigos", "remo": "--remo-antigo", "objetos": "--objetos-antigos"}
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
