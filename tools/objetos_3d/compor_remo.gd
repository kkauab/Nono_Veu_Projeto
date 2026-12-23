extends SceneTree
## Prévia: Senu remando no casco antigo (boat_v4) e no casco 3D+2D novo (qa/objetos_3d/casco/).
## Só imagens, sem jogo. Uso: godot --headless --path . --script res://tools/objetos_3d/compor_remo.gd -- --dirs=0,4 --clip=remar --quadro=2
## Saída: qa/objetos_3d/casco/remo_DD.png (antigo à esquerda, novo à direita, ampliação 3×).

const ATLAS := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1_remo"
var NEW_DIR := "res://qa/objetos_3d/casco/"
const SCALE := 3

var atlas: Image
var data: Dictionary


func _init() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			args[arg.substr(2).get_slice("=", 0)] = arg.get_slice("=", 1)
	atlas = Image.load_from_file(ProjectSettings.globalize_path(ATLAS + ".png"))
	atlas.convert(Image.FORMAT_RGBA8)
	data = JSON.parse_string(FileAccess.get_file_as_string(ATLAS + ".json"))
	NEW_DIR = "res://" + str(args.get("pasta", "qa/objetos_3d/casco")) + "/"
	var clip: String = args.get("clip", "remar")
	var index := int(args.get("quadro", "2"))
	for d in str(args.get("dirs", "0,4")).split(","):
		var pair := Image.create(256, 128, false, Image.FORMAT_RGBA8)
		pair.fill(Color("1e343a"))
		compose(pair, int(d), clip, index, Vector2i(64, 80), false)
		compose(pair, int(d), clip, index, Vector2i(192, 80), true)
		pair.resize(256 * SCALE, 128 * SCALE, Image.INTERPOLATE_NEAREST)
		pair.save_png(ProjectSettings.globalize_path(NEW_DIR + "remo_%02d.png" % int(d)))
		print("REMO_COMPOSTO ", d)
	quit()


func blit(target: Image, rect: Array, at: Vector2i) -> void:
	if rect.size() < 6:
		return
	var region := Rect2i(int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3]))
	target.blend_rect(atlas, region, at + Vector2i(int(rect[4]), int(rect[5])))


func blit_png(target: Image, path: String, at: Vector2i) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	target.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at - Vector2i(64, 64))


func compose(target: Image, d: int, clip: String, index: int, at: Vector2i, novo: bool) -> void:
	var key := str(d)
	var info: Dictionary = data["clipes"][clip]
	var bases: Array = info["direcoes"][key]
	var i := clampi(index, 0, bases.size() - 1)
	var hull: Dictionary = data["casco"]
	if novo:
		blit_png(target, NEW_DIR + "fundo_%02d.png" % d, at)
	else:
		blit(target, hull["fundo"][key], at)
	blit(target, bases[i], at)
	if novo:
		blit_png(target, NEW_DIR + "borda_%02d.png" % d, at)
	else:
		blit(target, hull["borda"][key], at)
	var fora: Array = info["fora"][key]
	if i < fora.size():
		blit(target, fora[i], at)
