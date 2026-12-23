extends SceneTree
## Verificações dos moradores/NPCs 3D+2D (laboratório): manifesto (3 clipes × 8 direções, pivô nos pés,
## roupa/capa sem erros) e comportamento (anda até o ponto, vira e conversa quando o Senu chega, conversa com o par).
## godot --headless --path . --script res://tests/moradores_3d2d_test.gd
const Morador := preload("res://scripts/art/personagens_3d2d/morador_3d2d.gd")
const DT := 1.0 / 60.0
const PEOPLE := ["estivador", "carregador", "peixeira", "mercador", "marinheiro", "remador", "escriba", "peregrina",
	"velho", "aguadeira", "padeira", "caravaneiro", "sacerdote", "alquimista", "sentinela", "mercadora",
	"hori", "sabu", "merit", "nakht", "adiam", "tarek", "ankhet"]
const EXTRAS := ["carregador", "estivador", "aguadeira", "alquimista", "marinheiro", "caravaneiro", "remador", "peregrina",
	"escriba", "sacerdote", "velho"]
## Presets CC0 (render_porto.py --vida, 21/12/2026).
const VIDA := {"marinheiro": ["sit_down", "sit", "sit_up", "wave"], "velho": ["sit_down", "sit", "sit_up", "wave"],
	"aguadeira": ["wave"], "caravaneiro": ["wave"], "escriba": ["wave"], "padeira": ["wave", "work"], "sacerdote": ["wave"],
	"mercadora": ["wave"], "peixeira": ["work"], "nakht": ["hammer"]}
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func ok(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		print("FALHOU: ", label)


func _run() -> void:
	for who in PEOPLE:
		_manifest(who)
	# Poses extras (render_porto.py --extras): carregar, curvar-se; pescar e alaúde só em quem tem.
	for who in EXTRAS:
		var names: Array = ["carry_idle", "carry_walk", "bend"]
		if who == "remador":
			names.append("fish")
		if who == "velho":
			names.append("play")
		_manifest(who + "_extra", names)
	for who in VIDA:
		_vida(who, VIDA[who])
	await _behaviour("peixeira")
	await _behaviour("sentinela")
	await _behaviour("ankhet")
	print("MORADORES_3D2D %d verificações, %d falhas" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _manifest(who: String, clips: Array = ["idle", "walk", "talk"]) -> void:
	var path := "res://assets/sprites/moradores_3d2d_v1/%s" % who
	ok(FileAccess.file_exists(path + ".json"), who + " manifesto existe")
	if not FileAccess.file_exists(path + ".json"):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var atlas: Texture2D = load(path + ".png")
	ok(atlas != null, who + " atlas importado")
	if atlas == null:
		return
	var size := atlas.get_size()
	ok(data["fps"] == 24, who + " 24 qps")
	ok(int(data["verificacao_manto"].get("erros", 0)) == 0, who + " roupa/capa 0 erros")
	for name in clips:
		ok(data["clipes"].has(name), "%s clipe %s" % [who, name])
		if not data["clipes"].has(name):
			continue
		var clip: Dictionary = data["clipes"][name]
		ok(bool(clip["loop"]), "%s/%s em laço" % [who, name])
		var total := 0
		for tick in clip["ticks"]:
			total += int(tick)
		ok(absf(total / 24.0 - float(clip["duracao"])) < 0.002, "%s/%s duração" % [who, name])
		ok((clip["direcoes"] as Dictionary).size() == 8, "%s/%s 8 direções" % [who, name])
		for d in clip["direcoes"]:
			ok((clip["direcoes"][d] as Array).size() == (clip["ticks"] as Array).size(), "%s/%s/%s quadros" % [who, name, d])
			for row: Array in clip["direcoes"][d]:
				ok(row[0] + row[2] <= size.x and row[1] + row[3] <= size.y, "%s/%s região" % [who, name])
				# Curvado (pegar carga, rezar) o corpo fica mais baixo: de 18 px para cima em vez de 28.
				var low := 18 if name == "bend" else 28
				ok(row[4] < 0 and row[4] + row[2] > 0 and row[5] < -(low - 3) and row[5] + row[3] <= 14, "%s/%s pivô nos pés %s" % [who, name, str(row)])
				ok(-row[5] >= low and -row[5] <= 75, "%s/%s altura %d px" % [who, name, -row[5]])


func _vida(who: String, clips: Array) -> void:
	var Art := preload("res://scripts/world/townsfolk_3d2d_art.gd")
	for name: String in clips:
		ok(Art.has_clip(who, name), "%s_vida tem %s" % [who, name])
		if not Art.has_clip(who, name):
			continue
		var s = Art.sheet(who + "_vida")
		ok(s.is_loop(name) == (name in ["sit", "work", "hammer"]), "%s/%s laço" % [who, name])
		ok(int(s.data["verificacao_manto"].get("erros", 0)) == 0, who + "_vida roupa/capa 0 erros")
		for d in 8:
			for row: Array in s.clips[name]["direcoes"][str(d)]:
				ok(row[0] + row[2] <= s.atlas.get_width() and row[1] + row[3] <= s.atlas.get_height(), "%s/%s região" % [who, name])
				ok(row[4] < 0 and row[4] + row[2] > 0 and row[5] < -12 and row[5] + row[3] <= 20, "%s/%s sobre o pivô %s" % [who, name, str(row)])


func _behaviour(who: String) -> void:
	var root_node := Node2D.new()
	root.add_child(root_node)
	var senu := Node2D.new()
	senu.position = Vector2(500, 300)
	root_node.add_child(senu)
	var m := Morador.new()
	m.who = who
	m.position = Vector2(200, 200)
	m.senu = senu
	m.bounds = Rect2(0, 0, 640, 360)
	root_node.add_child(m)
	await process_frame
	# anda até o ponto e para
	m.goal = Vector2(260, 200)
	m._wait = 99.0
	for i in 12:
		m._process(DT)
	ok(m.clip == "walk", who + " anda até o ponto")
	ok(m.direction == 0, who + " virado para a direita andando (%d)" % m.direction)
	for i in 300:
		m._process(DT)
	ok(m.position.distance_to(Vector2(260, 200)) < 2.5, who + " chegou ao ponto")
	ok(m.clip == "idle", who + " repouso ao chegar")
	# Senu chega perto: vira e conversa
	senu.position = m.position + Vector2(0, 30)
	m._process(DT)
	ok(m.clip == "talk", who + " conversa com o Senu perto")
	ok(m.direction == 2, who + " virado para o Senu (%d)" % m.direction)
	senu.position = m.position + Vector2(-30, 0)
	m._process(DT)
	ok(m.direction == 4, who + " acompanha o Senu (%d)" % m.direction)
	# Senu sai: volta ao repouso
	senu.position = Vector2(600, 340)
	m._process(DT)
	ok(m.clip == "idle", who + " volta ao repouso")
	# quadros mudam ao longo do clipe
	var seen := {}
	for i in 90:
		m._process(DT)
		seen[m.sprite.region_rect] = true
	ok(seen.size() > 1, who + " repouso animado (%d quadros)" % seen.size())
	root_node.queue_free()
	await process_frame
