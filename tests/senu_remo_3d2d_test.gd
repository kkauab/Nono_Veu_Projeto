extends SceneTree

## Senu 3D+2D remando: contrato do atlas (16 direções, 4 clipes, camadas do casco), escolha de clipe/quadro pelo
## estado do barco, desenho com a chave ligada/desligada e o giro que escolhe a remada de um lado só.
## Não carrega mundo nem save.
const View = preload("res://scripts/world/senu_remo_view.gd")
const Boat = preload("res://scripts/world/sea_boat.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const CLIPS := {"parado": 4, "remar": 8, "virar_estibordo": 8, "virar_bombordo": 8}
var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Arte3D2D.set_on("senu", true)
	Arte3D2D.set_on("remo", true)
	_check(View.available(), "Atlas do remo carrega")
	var data := View.data()
	_check(int(data.get("direcoes", 0)) == 16, "16 direções, as mesmas do casco boat_v4")
	_check(_vec(data.get("tile", [])) == Vector2(128, 112) and _vec(data.get("pivo", [])) == Vector2(64, 80), "Célula 128x112 com o centro do barco no pivô")
	_check(_vec(data.get("casco_pivo", [])) == Vector2(64, 64), "Casco com o pivô do boat_v4")
	var atlas := load(View.PATH + ".png") as Texture2D
	var size := atlas.get_size() if atlas else Vector2.ZERO
	for clip in CLIPS:
		var info: Dictionary = data.get("clipes", {}).get(clip, {})
		_check((info.get("ticks", []) as Array).size() == CLIPS[clip], "%s tem %d quadros" % [clip, CLIPS[clip]])
		_check(bool(info.get("loop", false)), "%s é ciclo" % clip)
		for d in range(16):
			var bases: Array = info.get("direcoes", {}).get(str(d), [])
			var fora: Array = info.get("fora", {}).get(str(d), [])
			_check(bases.size() == CLIPS[clip] and fora.size() == CLIPS[clip], "%s direção %d: base e fora por quadro" % [clip, d])
			var unique := {}
			for rect in bases:
				_check(_inside(rect, size), "%s %d: recorte dentro do atlas" % [clip, d])
				unique[str(rect.slice(0, 4))] = true
			if clip != "parado":
				_check(unique.size() == CLIPS[clip], "%s %d: oito poses diferentes" % [clip, d])
	for d in range(16):
		for key in ["fundo", "borda"]:
			var rect: Array = data.get("casco", {}).get(key, {}).get(str(d), [])
			_check(_inside(rect, size), "Casco %s %d no atlas" % [key, d])
	# Escolha de clipe/quadro
	_check(View.pick(false, .3, 0.0, 0.0)[0] == "parado", "Sem remar: parado")
	_check(View.pick(true, 0.0, 0.0, 0.0) == ["remar", 0], "Pegada no início da remada")
	_check(View.pick(true, .99, 0.0, 0.0) == ["remar", 7], "Fim da remada no último quadro")
	_check(View.pick(true, .5, 2.0, 0.0)[0] == "virar_estibordo", "Proa girando para estibordo: rema bombordo")
	_check(View.pick(true, .5, -2.0, 0.0)[0] == "virar_bombordo", "Proa girando para bombordo: rema estibordo")
	var seen := {}
	for i in range(48):
		seen[View.pick(false, 0.0, 0.0, i / 24.0)[1]] = true
	_check(seen.size() == 4, "Parado percorre os 4 quadros de respiração")
	# Barco: giro medido e desenho
	var boat: CharacterBody2D = Boat.new()
	root.add_child(boat)
	boat.rider = Node2D.new()
	root.add_child(boat.rider)
	boat.heading = 0.0
	for i in range(20):
		boat.drive(Vector2(0, 1), false, 1.0 / 60.0)
	_check(boat.turn > View.TURN_MIN, "Virar a proa para baixo (estibordo) marca giro positivo (%.2f)" % boat.turn)
	for i in range(120):
		boat.drive(Vector2(0, 1), false, 1.0 / 60.0)
	_check(absf(boat.turn) < View.TURN_MIN, "Rumo estável: giro volta a zero (%.2f)" % boat.turn)
	# Troca de clipe só na fase em que o remo que para está junto do outro; tecla solta termina o curso.
	boat.stroke = .6
	boat.pose_turn = 0.0
	var switched_at := -1.0
	for i in range(200):
		boat.drive(Vector2(1, 0) if i < 40 else Vector2(0, -1) if i < 80 else Vector2(-1, 0) if i < 120 else Vector2(0, 1), false, 1.0 / 60.0)
		if switched_at < 0.0 and absf(boat.pose_turn) > View.TURN_MIN:
			switched_at = boat.stroke
	_check(switched_at >= boat.SWITCH_FROM and switched_at < boat.SWITCH_TO, "Remada de um lado só começa sem pulo do remo (%.2f)" % switched_at)
	boat.stroke = .9
	boat.drive(Vector2.ZERO, false, 1.0 / 60.0)
	_check(boat.finishing and not boat.rowing, "Soltar a tecla termina a remada no desenho")
	for i in range(60):
		boat.drive(Vector2.ZERO, false, 1.0 / 60.0)
	_check(not boat.finishing and is_equal_approx(boat.stroke, boat.REST_PHASE), "A remada termina com os remos pousados")
	# Senu inteiro: a borda só cobre o costado, nunca a linha do meio do barco na altura do banco.
	var hull := Objetos3D.casco_senu()
	var pixels := Objetos3D.casco_atlas().get_image()
	for d in range(16):
		var edge: Array = hull.get("borda", {}).get(str(d), [])
		var covered := 0
		for y in range(-24, -7):
			var at := Vector2i(int(edge[0]) - int(edge[4]), int(edge[1]) + y - int(edge[5]))
			if Rect2i(int(edge[0]), int(edge[1]), int(edge[2]), int(edge[3])).has_point(at) and pixels.get_pixelv(at).a > .5:
				covered += 1
		_check(covered <= 4, "Borda %d não corta o Senu ao meio (%d px)" % [d, covered])
	boat.transfer_locked = true
	var probe := Node2D.new()
	var drawn := [false]
	var dir: int = boat.direction()
	probe.draw.connect(func(): drawn[0] = View.draw(probe, dir, "remar", 3, Vector2.ZERO))
	root.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	_check(drawn[0], "Desenha as quatro camadas")
	probe.free()
	Arte3D2D.set_on("remo", false)
	_check(not View.available(), "--remo-antigo desliga o remo 3D+2D")
	Arte3D2D.set_on("remo", true)
	Arte3D2D.set_on("senu", false)
	_check(not View.available(), "--senu-antigo também volta ao remo antigo")
	Arte3D2D.set_on("senu", true)
	boat.rider.free()
	boat.free()
	_finish()


func _vec(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1])) if a is Array and a.size() == 2 else Vector2(-1, -1)


func _inside(rect: Array, size: Vector2) -> bool:
	return rect.size() == 6 and float(rect[2]) > 0 and float(rect[3]) > 0 and float(rect[0]) + float(rect[2]) <= size.x \
		and float(rect[1]) + float(rect[3]) <= size.y


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("FALHOU: " + label)


func _finish() -> void:
	print("SENU_REMO_3D2D checks=%d failures=%d" % [checks, failures.size()])
	for f in failures:
		print("  - " + f)
	quit(1 if failures else 0)
