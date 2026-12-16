extends RefCounted
## A read-only projection of discovered equipment and carried possessions.
## Shop upgrades stay passive; quest objects disappear after their delivery.
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Skills = preload("res://scripts/progression/skill_catalog.gd")
const KHOPESH = preload("res://resources/weapons/khopesh.tres")
const DAGGERS = preload("res://resources/weapons/daggers.tres")
const KEY_SPEAR = preload("res://resources/weapons/gatekeeper_key_spear.tres")
const WeaponCatalog=preload("res://scripts/data/weapon_catalog.gd")
## Fase 3: nome, ícone e dano conforme o estágio da família da arma.
const Families = preload("res://scripts/progression/weapon_families.gd")
## Fase 4: glifos aprendidos e o tipo de dano de cada arma.
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const FILTERS := ["Todos", "Armas", "Itens", "Fragmentos", "Chaves"]
## Cada objeto tem o próprio ícone v1 (assets/ui/icones_v1/itens); ver inventory_book_page.gd.
const ITEM_ICONS := {
	"jarro_balsamo": "balsamo", "mirra": "mirra", "pedra_amolar": "pedra_amolar",
	"tempera_khopesh": "tempera_khopesh", "tempera_adagas": "tempera_adagas", "mapa_rotas": "mapa",
	"amuleto_cornalina": "amuleto", "sandalias_caravana": "sandalias", "pena_bennu": "pena"
}
const QUEST_OBJECTS := {
	"quest_mirra": ["Jarro de mirra", "Merit espera este jarro recuperado no Jardim Inundado.", "quest_done_merit", "jarro_mirra"],
	"quest_tenaz": ["Tenaz marcada", "A espiral no cabo pertence à ferramenta perdida de Nakht.", "quest_done_nakht", "tenaz"],
	"quest_escala": ["Escala da guarda", "O rolo conserva os nomes do turno de Tarek. Leve-o à Casa da Guarda.", "quest_done_tarek", "escala"],
	"fisher_knot": ["Cordão dos irmãos", "Um nó capaz de devolver a Sabu a lembrança do irmão.", "fisher_knot_shown", "cordao"],
	"isle_net": ["Rede de Hori", "Uma rede antiga recuperada na Ilha do Bennu. Hori ainda pode reconhecer os nós.", "isle_net_done", "rede"]
}

static func entries(data: Dictionary, weapons: Array = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var definitions: Array = weapons if not weapons.is_empty() else WeaponCatalog.DEFINITIONS
	for index in range(definitions.size()):
		var weapon: Resource = definitions[index]
		if not WeaponCatalog.owns(data,str(weapon.id)): continue
		result.append(_weapon(data, weapon, index))
	for id in Shop.ITEMS:
		var count := Shop.owned(data, id)
		# Os glifos do Nakht entram abaixo, junto dos outros glifos aprendidos.
		if count <= 0 or Shop.ITEMS[id].has("glyph"): continue
		var item: Dictionary = Shop.ITEMS[id]
		var icon := "jar"
		var stats: Array[String] = ["Quantidade adquirida: %d" % count]
		if id == "jarro_balsamo":
			stats = ["Cargas: %d / %d" % [Shop.charges(data, "balsamo"), Shop.capacity(data, "balsamo")], "Cura por carga: %d de vida" % Shop.balm_heal(data)]
		elif item.has("damage"):
			icon = "tool"
			stats = ["Bônus de dano: +%d" % int(item["damage"]), "Efeito já aplicado aos golpes"]
		elif item.has("health"):
			icon = "amulet"
			stats = ["Vida máxima: +%d" % int(item["health"]), "Melhoria permanente"]
		elif item.has("dodge_scale"):
			icon = "sandals"
			stats = ["Recarga da esquiva: −15%", "Melhoria permanente"]
		elif id == "mapa_rotas":
			icon = "map"
			stats = ["Revela contornos de setores", "Segredos continuam ocultos"]
		elif id == "mirra":
			stats = ["Cura adicional: +15 por carga", "Efeito já aplicado ao bálsamo"]
		elif id == "pena_bennu":
			icon = "feather"
			stats = ["Capacidade de bálsamo: +1", "Recompensa da Ilha do Bennu"]
		icon = str(ITEM_ICONS.get(id, icon))
		result.append({"id": id, "name": item["name"], "description": item["description"], "category": "Itens", "kind": "upgrade", "icon": icon, "count": count, "stats": stats, "note": "Melhoria ativa"})
	for glyph in Inscriptions.known_list(data):
		var carriers: Array[String] = []
		for weapon_id in WeaponCatalog.IDS:
			if Inscriptions.inscription(data, weapon_id) == glyph: carriers.append(Families.display_name(data, WeaponCatalog.DEFINITIONS[WeaponCatalog.IDS.find(weapon_id)]))
		result.append({"id": "glifo_" + glyph, "name": "Glifo · " + Inscriptions.glyph_name(glyph), "description": Inscriptions.describe(glyph), "category": "Itens", "kind": "glyph", "icon": "glifo_" + glyph, "count": 1,
			"stats": ["Gravado em: " + (", ".join(carriers) if not carriers.is_empty() else "nenhuma arma"), "Grave ou troque na Forja de uma torre"], "note": "Glifo de inscrição"})
	var collected: Array = data.get("collected", [])
	for id in QUEST_OBJECTS:
		var item: Array = QUEST_OBJECTS[id]
		if id not in collected or item[2] in collected: continue
		result.append({"id": id, "name": item[0], "description": item[1], "category": "Chaves", "kind": "quest", "icon": item[3], "count": 1, "stats": ["Objeto de missão", "Permanece até ser entregue"], "note": "Leve-o ao morador indicado"})
	var flags: Dictionary = data.get("flags", {})
	for pair in [["seal_bells", "Selo da Voz", "selo_voz"], ["seal_water", "Selo da Maré", "selo_mare"], ["seal_stars", "Selo do Céu", "selo_ceu"]]:
		if not bool(flags.get(pair[0], false)): continue
		result.append({"id": pair[0], "name": pair[1], "description": "Uma lembrança despertada. Integra a passagem das Três Lembranças.", "category": "Chaves", "kind": "key", "icon": pair[2], "count": 1, "stats": ["Selo despertado", "Acesso à Porta das Três Lembranças"], "note": "Registrado na travessia"})
	var fragments := int(data.get("fragments", 0))
	if fragments > 0:
		result.append({"id": "nous", "name": "Fragmentos de Nous", "description": "Lembranças da exploração que podem despertar capacidades na Árvore das Emanações.", "category": "Fragmentos", "kind": "resource", "icon": "fragmento", "count": fragments, "stats": ["Disponíveis: %d" % fragments, "Usados para aprender emanações"], "note": "Consulte a Árvore das Emanações"})
	return result

static func filtered(items: Array[Dictionary], category: String) -> Array[Dictionary]:
	if category == "Todos" or category not in FILTERS: return items
	var result: Array[Dictionary] = []
	for entry in items:
		if entry["category"] == category: result.append(entry)
	return result

static func _weapon(data: Dictionary, weapon: Resource, index: int) -> Dictionary:
	var effects := Skills.effects(data.get("skills", []))
	var bonus := int(effects["damage_bonus"]) + Economy.damage_bonus(Economy.level(data)) + Shop.damage_bonus(data, str(weapon.id)) + Families.damage_bonus(data, str(weapon.id))
	var cooldown := float(weapon.power_cooldown) * float(effects["power_cooldown_scale"])
	var stats: Array[String] = ["Dano por golpe: %d" % (int(weapon.damage) + bonus), "Intervalo entre golpes: %.2f s" % float(weapon.attack_interval), "Alcance: %d px" % int(weapon.range_px)]
	var glyph := Inscriptions.inscription(data, str(weapon.id))
	if glyph != "": stats.append("Inscrição: " + Inscriptions.glyph_name(glyph))
	return {"id": weapon.id, "name": Families.display_name(data, weapon), "description": weapon.description, "category": "Armas", "kind": "weapon", "icon": Families.icon_key(data, str(weapon.id)), "count": 1, "weapon_index": index, "stats": stats, "damage": int(weapon.damage) + bonus, "interval": weapon.attack_interval, "range": weapon.range_px, "power": "%s · %.1f s" % [weapon.power_name, cooldown], "equipped": str(data.get("equipped", "")) == str(weapon.id)}
