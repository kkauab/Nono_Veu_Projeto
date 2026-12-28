extends SceneTree
## Letra do jogo (Alegreya Sans, 25/12/2026): acentos, algarismos altos e a mesma fonte nos controles.
const Typography = preload("res://scripts/ui/ui_typography.gd")
func _initialize() -> void:
	var failures: Array[String] = []
	var glyphs := 0
	for face: Font in [Typography.body(), Typography.title(), Typography.crisp(), Typography.crisp(true)]:
		if not face.get_font_name().begins_with("Alegreya Sans"): failures.append("Fonte errada: " + face.get_font_name())
		for character in "ÁÀÂÃÉÊÍÓÔÕÚÜÇáàâãéêíóôõúüç0123456789“”…—·×":
			glyphs += 1
			if not face.has_char(character.unicode_at(0)): failures.append(character)
		if not (face as FontVariation).opentype_features.values().has(1): failures.append("Os algarismos altos precisam estar ligados")
	if Typography.make_theme().default_font != Typography.body(): failures.append("Os controles nativos precisam herdar a mesma fonte")
	print("GAME FONT glyphs=", glyphs, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
