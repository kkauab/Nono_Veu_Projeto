extends SceneTree
## Fase 5: um save gravado com a árvore antiga de 13 nós abre na árvore de 73 sem perder nada.
## Usa somente arquivos exclusivos em user://qa; nunca abre progress.json.

const Catalog = preload("res://scripts/progression/skill_catalog.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
var checks := 0
var failures: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("user://qa")
	var path := "user://qa/skill_tree_migration_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	# Save antigo: as 13 emanações de antes, gravado como texto (como estava no disco).
	var old := SaveStore.fresh_data()
	old["skills"] = ["vontade", "materia", "intelecto", "ritmo_lamina", "passo_etereo", "selo_mercurio", "lamina_ascendente", "pele_alabastro", "olho_escriba", "contra_ataque_agil", "reflexo_palavra", "esquiva_eterea", "convergencia_nous"]
	old["fragments"] = 5
	for key in ["mastery", "weapon_stage", "inscriptions"]: old.erase(key)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	var store := SaveStore.new(path)
	_check(store.load_progress(), "O save de 13 nós abre na árvore nova")
	_check(store.data["skills"] == old["skills"] and int(store.data["fragments"]) == 5, "Emanações e Nous ficam como estavam")
	var effects := Catalog.effects(store.data["skills"])
	_check(effects["damage_bonus"] == 4 and effects["health_bonus"] == 20 and is_equal_approx(effects["power_cooldown_scale"], .8), "Os efeitos antigos continuam iguais")
	_check(is_equal_approx(effects["damage_reduction"], .15) and effects["mercury_pierce"] == 3 and is_equal_approx(effects["mercury_cooldown"], 6.0), "Pele de alabastro e Convergência seguem iguais")
	_check(effects["damage_percent"] == 0.0 and effects["fire_scale"] == 1.0 and effects["mercury_charges"] == 1, "Nada novo chega sem ser aprendido")
	_check(Catalog.blocker(store.data, "pedra_limiar") == "" and Catalog.blocker(store.data, "braco_montu") == "" and Catalog.blocker(store.data, "cheia_hapi") == "", "As três sefirot da base já podem ser aprendidas")
	_check(Catalog.blocker(store.data, "raiz_da_lua").contains("um destes"), "Os caminhos novos pedem uma sefirá")
	_check(store.purchase("pedra_limiar") and int(store.data["fragments"]) == 3, "Pedra do Limiar custa 2 Nous")
	_check(store.purchase("raiz_da_lua") and store.purchase("lua_khonsu") and int(store.data["fragments"]) == 0, "Raiz da Lua abre a Lua de Khonsu")
	_check(not store.purchase("boca_de_apep"), "Folha velada não se compra sem o Ren")
	_check(store.save_progress(), "A árvore nova grava")
	var reloaded := SaveStore.new(path)
	_check(reloaded.load_progress() and reloaded.data["skills"].size() == 16, "Recarrega 13 + 3 emanações")
	_check(int(reloaded.data.get("version", 0)) == SaveStore.VERSION, "A versão do save não muda")
	var broken := SaveStore.fresh_data()
	broken["skills"] = ["vontade", "furia_sekhmet"]
	_check(not reloaded._valid(broken), "Uma sefirá sem caminho é recusada")
	DirAccess.remove_absolute(path)
	print("SKILL_TREE_MIGRATION checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)
