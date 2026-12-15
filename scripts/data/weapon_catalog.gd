extends RefCounted
## Stable equipment order shared by player, inventory and save validation.
const KHOPESH=preload("res://resources/weapons/khopesh.tres")
const DAGGERS=preload("res://resources/weapons/daggers.tres")
const KEY_SPEAR=preload("res://resources/weapons/gatekeeper_key_spear.tres")
const DEFINITIONS: Array[WeaponDefinition]=[KHOPESH,DAGGERS,KEY_SPEAR]
const IDS=["e01_khopesh_discipulo","l01_adagas_reverso","p01_chave_lanca_porteiro"]

static func owns(data: Dictionary,id: String) -> bool:
	return id in data.get("weapons",[]) or (id==KEY_SPEAR.id and "gatekeeper_key_spear" in data.get("collected",[]))

static func normalize_owned(data: Dictionary) -> void:
	# Prior victories kept the spear as a collected heirloom. Migration changes
	# memory only; the next tower anchors the equipment alongside the reward.
	if owns(data,KEY_SPEAR.id) and KEY_SPEAR.id not in data["weapons"]:data["weapons"].append(KEY_SPEAR.id)

static func cooldown_slots() -> Array[float]:
	var result: Array[float]=[]
	result.resize(DEFINITIONS.size());result.fill(0.0)
	return result
