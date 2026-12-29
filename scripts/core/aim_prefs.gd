extends RefCounted
## Escolhas da mira (Ajustes do caderno), guardadas com as outras preferências em ui_preferences.cfg.
## `--mira-antiga` depois de "--" volta à mira anterior a 28/12/2026: ponteiro do sistema e corpo virado para o passo.
const BODIES := {"mira": "A mira", "passo": "O passo"}
const MARKS := {"selo": "Selo no chão", "graos": "Grãos de luz", "pes": "Luz nos pés"}

## Para onde o corpo olha enquanto Senu anda: a marca ou a direção do passo.
static var body := "mira"
static var mark := "selo"
## Ajuda leve: puxa o golpe até 20 graus para o inimigo perto da marca.
static var assist := true
static var _modern := -1


static func modern() -> bool:
	if _modern < 0:
		_modern = 0 if "--mira-antiga" in OS.get_cmdline_user_args() else 1
	return _modern == 1


## Para testes: força a mira nova ou a antiga sem reiniciar o jogo.
static func set_modern(value: bool) -> void:
	_modern = int(value)


static func value(key: String) -> Variant:
	return {"body": body, "mark": mark, "assist": assist}[key]


static func choose(key: String, chosen: Variant) -> void:
	match key:
		"body": body = str(chosen)
		"mark": mark = str(chosen)
		"assist": assist = bool(chosen)


static func read(config: ConfigFile) -> void:
	var saved_body := str(config.get_value("aim", "body", "mira"))
	var saved_mark := str(config.get_value("aim", "mark", "selo"))
	body = saved_body if BODIES.has(saved_body) else "mira"
	mark = saved_mark if MARKS.has(saved_mark) else "selo"
	assist = bool(config.get_value("aim", "assist", true))


static func write(config: ConfigFile) -> void:
	config.set_value("aim", "body", body)
	config.set_value("aim", "mark", mark)
	config.set_value("aim", "assist", assist)
