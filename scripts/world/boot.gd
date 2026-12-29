extends Node
## Primeira cena do jogo: põe a tela de carregamento no ar e só então lê e monta o porto.
## Os testes e as capturas (`--qa`) vão direto para a cena do porto.

const LoadingVeil = preload("res://scripts/ui/loading_veil.gd")
const GameCursor = preload("res://scripts/ui/game_cursor.gd")
const MAIN := "res://scenes/boot/main.tscn"
## Lidos um a um, com um quadro entre eles, para a tela não parar. Ordem: dos mais leves ao porto.
const PARTS := [
	"res://assets/ui/titulo_veu/veu_laco.webp", "res://assets/ui/titulo_veu/veu_abre.webp",
	"res://scripts/world/port_layout.gd", "res://scripts/world/port_dressing.gd", "res://scripts/world/bairros_3d.gd",
	"res://scripts/world/port_life.gd", "res://scripts/world/houses.gd", "res://scripts/world/sea.gd",
	"res://scripts/world/bird_life.gd", "res://scripts/world/animal_life.gd", "res://scripts/world/gatekeeper_encounter.gd",
	"res://scripts/ui/opening_shadow.gd", "res://scripts/ui/game_hud_v6.gd"]
const SHARE := .28
var _kept: Array[Resource] = []

func _ready() -> void:
	GameCursor.use_pen(DisplayServer.window_get_size().y)
	if not LoadingVeil.wanted(get_tree()):
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	var veil := LoadingVeil.open(get_tree())
	await veil.ready
	await get_tree().process_frame
	await get_tree().process_frame
	for index in range(PARTS.size()):
		_kept.append(load(PARTS[index]))
		LoadingVeil.step(SHARE * (index + 1) / (PARTS.size() + 1))
		await get_tree().process_frame
	var main: PackedScene = load(MAIN)
	LoadingVeil.step(SHARE)
	get_tree().change_scene_to_packed(main)
