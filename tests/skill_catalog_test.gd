extends SceneTree
## Contratos da árvore: dependências, débito atômico e leitura dos saves antigos.
## Usa somente um arquivo exclusivo em user://qa; nunca abre progress.json.

const Catalog = preload("res://scripts/progression/skill_catalog.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
var checks := 0
var failures: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_check(Catalog.ORDER.size() == 73 and Catalog.NODES.size() == 73, "Phase 5: 73 nodes with stable IDs")
	_check(Catalog.LEGACY_ORDER.size() == 13 and Catalog.ORDER.slice(0, 13) == Catalog.LEGACY_ORDER, "The 13 old IDs come first, in their old order")
	_check(SaveStore.SKILLS == Catalog.NODES, "Legacy SKILLS alias uses the full catalog")
	var ordered: Array = []
	var cost := 0
	for id in Catalog.LEGACY_ORDER:
		_check(Catalog.requires_met(ordered, id), "Legacy order follows prerequisite graph: " + id)
		ordered.append(id)
		cost += int(Catalog.NODES[id]["cost"])
	_check(cost == 28, "The 13 old nodes still cost 28 Nous")
	_phase5_contracts()
	ordered = _reach_all()
	_check(ordered.size() == 73, "Every node is reachable from the three roots (%d)" % ordered.size())
	_check(Catalog.total_cost() == 98, "Entire tree costs 98 Nous (%d)" % Catalog.total_cost())
	_check(Catalog.valid_owned(ordered), "Full graph is a valid saved build")
	_check(not Catalog.valid_owned(["vontade", "vontade"]), "Duplicate saved IDs are rejected")
	_check(not Catalog.valid_owned(["not_a_skill"]), "Unknown saved IDs are rejected")
	_check(not Catalog.valid_owned(["ritmo_lamina"]), "Missing saved prerequisites are rejected")
	_check(not Catalog.valid_owned(["vontade", 7]), "Malformed saved IDs are rejected")
	_check(Catalog.valid_owned(["intelecto", "materia", "vontade"]), "Old root-only builds remain valid in any order")
	var store := SaveStore.new("user://qa/skill_catalog_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	store.collect("qa_finite_supply", 22)
	var before: Dictionary = store.data.duplicate(true)
	_check(not store.purchase("convergencia_nous") and store.data == before, "Missing several prerequisites cannot spend Nous")
	_check(not store.purchase("unknown") and store.data == before, "Unknown purchase cannot mutate the save")
	_check(store.purchase("vontade") and store.data["fragments"] == 21, "Original Vontade price remains one")
	before = store.data.duplicate(true)
	_check(not store.purchase("vontade") and store.data == before, "Duplicate purchase leaves every field unchanged")
	_check(store.purchase("ritmo_lamina"), "First Vontade dependency unlocks")
	before = store.data.duplicate(true)
	_check(not store.purchase("contra_ataque_agil") and store.data == before, "A hybrid needs both branches, even when affordable")
	for id in ["materia", "intelecto", "passo_etereo", "selo_mercurio", "contra_ataque_agil", "reflexo_palavra", "esquiva_eterea", "convergencia_nous"]:
		_check(store.purchase(id), "Finite 22-Nous build can purchase " + id)
	_check(store.data["fragments"] == 2, "Convergence path costs 20 and leaves two of the 22 available")
	before = store.data.duplicate(true)
	_check(not store.purchase("pele_alabastro") and store.data == before, "Insufficient funds leaves every field unchanged")
	var baseline := Catalog.effects([])
	var final_effects := Catalog.effects(store.data["skills"])
	_check(baseline["damage_bonus"] == 0 and baseline["power_cooldown_scale"] == 1.0 and not baseline["mercury_unlocked"], "No skills preserve baseline statistics")
	_check(final_effects["damage_bonus"] == 4 and final_effects["health_bonus"] == 20 and is_equal_approx(final_effects["power_cooldown_scale"], .8), "Legacy base effects remain unchanged")
	_check(final_effects["mercury_pierce"] == 3 and is_equal_approx(final_effects["mercury_cooldown"], 6.0), "Convergence overrides the basic projectile")
	final_effects["damage_bonus"] = 999
	_check(Catalog.effects(store.data["skills"])["damage_bonus"] == 4, "Rebuilding effects cannot stack or modify catalog data")
	_check(store.save_progress(), "New dependency build writes an isolated save")
	var loaded := SaveStore.new(store.path)
	_check(loaded.load_progress() and loaded.data == JSON.parse_string(JSON.stringify(store.data)), "Full skill graph and balance survive JSON roundtrip")
	_check(not loaded.purchase("convergencia_nous") and loaded.data["fragments"] == 2, "Reload cannot rebuy the final skill")
	var old_save := SaveStore.fresh_data()
	old_save["skills"] = ["vontade", "materia", "intelecto"]
	old_save["fragments"] = 8
	_check(loaded._valid(old_save), "Old three-skill format is accepted without migration")
	old_save["skills"] = ["vontade", "ritmo_lamina", "contra_ataque_agil"]
	_check(not loaded._valid(old_save), "Save schema rejects a hybrid missing its other branch")
	print("SKILL_CATALOG_RESULT checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

## Contratos da fase 5: tipos, custos, requisitos de "um dos vizinhos" e efeitos que somam.
func _phase5_contracts() -> void:
	var kinds := {}
	for id in Catalog.ORDER:
		var node: Dictionary = Catalog.NODES[id]
		kinds[node["kind"]] = kinds.get(node["kind"], 0) + 1
		var expected_cost := 2 if node["kind"] == "sefira" else 1
		if id not in Catalog.LEGACY_ORDER:
			_check(int(node["cost"]) == expected_cost, "%s costs %d" % [id, expected_cost])
		for other in Catalog.links(id):
			_check(Catalog.NODES.has(other), "%s links to an existing node (%s)" % [id, other])
		var at: Vector2 = node["ui_position"]
		_check(at.x >= 0.0 and at.x <= 1.0 and at.y >= 0.0 and at.y <= 1.0, "%s sits inside the graph" % id)
	_check(kinds == {"folha": 36, "caminho": 22, "sefira": 10, "segredo": 5}, "10 sefirot, 22 paths, 36 leaves and 5 veiled leaves: %s" % kinds)
	_check(Catalog.requires_met(["vontade"], "braco_montu") and not Catalog.requires_met([], "braco_montu"), "Braço de Montu opens from Vontade")
	_check(Catalog.requires_met(["vontade", "braco_montu"], "tempera") and Catalog.requires_met(["vontade", "braco_montu"], "contra_ataque_agil") == false, "A new path needs one end; an old hybrid keeps both roots")
	_check(Catalog.requires_met(["vontade", "braco_montu", "tempera"], "furia_sekhmet"), "A sefirá opens from any touching path")
	_check(not Catalog.valid_owned(["furia_sekhmet"]), "A sefirá without any path is rejected")
	_check(Catalog.blocker({"skills": ["vontade"], "fragments": 9}, "furia_sekhmet").contains("um destes"), "Blocker names the any-of requirement")
	_check(Catalog.veiled({"skills": []}, "boca_de_apep") and not Catalog.veiled({"skills": [], "souls": ["ren"]}, "boca_de_apep") and not Catalog.veiled({}, "vontade"), "Apep leaves stay veiled until Ren")
	var montu := Catalog.effects(["vontade", "braco_montu", "punho_de_bronze"])
	_check(montu["damage_bonus"] == 13, "Damage bonuses add up: 4 + 6 + 3 (%s)" % montu["damage_bonus"])
	var cool := Catalog.effects(["intelecto", "cheia_hapi", "orvalho"])
	_check(is_equal_approx(cool["power_cooldown_scale"], .8 * .9), "New cooldown scales multiply the old one")
	var neutral := Catalog.effects([])
	_check(neutral["damage_percent"] == 0.0 and neutral["fire_scale"] == 1.0 and neutral["mercury_charges"] == 1 and neutral["mind_stagger_hits"] == 3, "Phase 5 keys start neutral")
	var all := Catalog.effects(_reach_all())
	_check(all["damage_reduction"] <= Catalog.DAMAGE_REDUCTION_CAP, "Damage reduction is capped")
	_check(all["mercury_pierce"] == 3 and is_equal_approx(all["mercury_cooldown"], 6.0), "Convergence still overrides the basic seal")

func _reach_all() -> Array:
	var owned: Array = []
	var changed := true
	while changed:
		changed = false
		for id in Catalog.ORDER:
			if id not in owned and Catalog.requires_met(owned, id):
				owned.append(id)
				changed = true
	return owned

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)
