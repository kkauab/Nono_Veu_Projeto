extends SceneTree
## Recalcula as vagas dos navios (objetos_3d.gd) com o mundo montado em --qa e grava o arquivo do projeto
## assets/world/objetos_3d_v1/vagas.json com a assinatura atual. Rode depois de mudar chão, margens ou
## a arte dos navios (o teste objetos_3d_barcos_test falha enquanto o arquivo estiver velho).
## Uso: godot --headless --path . --script res://tools/objetos_3d/gravar_vagas.gd -- --qa
const MainScene = preload("res://scenes/boot/main.tscn")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE needs -- --qa")
		quit(1)
		return
	# Ignora o arquivo velho: recalcula tudo.
	Objetos3D.reset()
	Objetos3D._saved_read = true
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 4:
		await process_frame
	# A assinatura sai com o mundo montado (o chão natural só se decide ao carregar), como no jogo e no teste.
	Objetos3D._signature = Objetos3D.signature()
	for node in world.actors.get_children():
		if node is PortProp and node.kind == "boat":
			Objetos3D.boat_art(node)
			# Barcos pequenos das bacias fechadas: grava a vaga deles também com a chave desligada.
			var small: Variant = Objetos3D._tile_key(node, Objetos3D.PEQUENOS)
			if small != null:
				Objetos3D.small_berth(Objetos3D.PEQUENOS[small])
				if Objetos3D.PEQUENOS[small].has("extra"):
					Objetos3D.small_berth(Objetos3D.PEQUENOS[small]["extra"])
	Objetos3D.save_project()
	var data := Objetos3D.saved_data()
	print("VAGAS gravadas ", data["vagas"].size(), " vagas, ", data["encalhados"].size(), " encalhados, assinatura ", data["assinatura"])
	quit()
