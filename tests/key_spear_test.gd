extends SceneTree
const Moves=preload("res://scripts/actors/key_spear_moves.gd")
const Catalog=preload("res://scripts/data/weapon_catalog.gd")
const View=preload("res://scripts/actors/senu_supplied_view.gd")
const Inventory=preload("res://scripts/economy/inventory_catalog.gd")
var checks:=0
var failures: Array[String]=[]
class Target extends Node2D:
	var health:=200
	var dead:=false
	var is_boss:=false
	var state:=0
	var hits:=0
	var staggers:=0
	func _ready() -> void:add_to_group("enemies")
	func receive_hit(amount: int,_from: Vector2,stagger: bool=false) -> void:
		if dead:return
		health=maxi(0,health-amount);hits+=1
		if stagger:staggers+=1
		dead=health<=0
func _initialize() -> void:_run.call_deferred()
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures.append(label);push_error(label)
func step(hero: SenuPlayer,seconds: float) -> void:
	var remaining:=seconds
	while remaining>0:
		var dt:=minf(.01,remaining);hero._physics_process(dt);remaining-=dt
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	preload("res://scripts/core/input_bindings.gd").install()
	preload("res://scripts/actors/combat_fx.gd").hitstop_enabled=false
	var world:=Node2D.new();root.add_child(world)
	var hero:=SenuPlayer.new();world.add_child(hero);hero.set_physics_process(false)
	check(not hero.equip_weapon(2),"The key-spear is locked before discovery")
	var state:=DemoSaveStore.fresh_data();state["collected"].append("gatekeeper_key_spear")
	Catalog.normalize_owned(state);hero.configure_weapons(state)
	check(state["weapons"].has(Catalog.KEY_SPEAR.id) and hero.weapon_unlocked[2],"Old heirloom ownership becomes usable equipment")
	check(hero.cycle_weapon() and hero.weapon_index==2,"Keyboard cycling skips the undiscovered daggers")
	check(hero.cycle_weapon() and hero.weapon_index==0,"Cycling returns to the khopesh")
	var target:=Target.new();target.position=Vector2(40,0);world.add_child(target)
	await physics_frame
	for id in ["light","heavy"]:
		hero.reset_at(Vector2.ZERO);hero.equip_weapon(2);hero.facing=Vector2.RIGHT
		target.health=200;target.hits=0;target.staggers=0;target.dead=false
		check(hero.try_attack(id=="heavy"),id+": starts a committed heavy-weapon animation")
		step(hero,Moves.contact_time(id)-.005)
		check(target.hits==0,id+": no damage before the authored contact")
		step(hero,.01)
		check(target.health==200-(36 if id=="light" else 61) and target.hits==1,id+": exactly one correctly scaled contact")
		check(not hero.equip_weapon(0) and not hero.try_dodge(),id+": commitment cannot be bypassed by switching/dodging")
		step(hero,Moves.duration(id))
		check(target.hits==1 and hero.equip_weapon(0),id+": recovery releases equipment without a second hit")
		if id=="heavy":check(target.staggers==1,"Ground slam staggers the target once")
	hero.reset_at(Vector2.ZERO);hero.equip_weapon(2);hero.facing=Vector2.RIGHT
	hero.configure_skills(["ritmo_lamina","contra_ataque_agil"])
	hero._combo_step=2;hero._combo_timer=.5;hero._counter_timer=2.8
	target.health=200;target.hits=0;target.staggers=0
	hero.try_attack();step(hero,.36)
	check(target.health==139 and hero._counter_attack_bonus==0,"Existing rhythm and agile-counter bonuses apply once to the spear contact")
	hero.configure_skills([])
	hero.reset_at(Vector2.ZERO);hero.equip_weapon(2);hero.facing=Vector2.RIGHT
	var back:=Target.new();back.position=Vector2(-45,0);world.add_child(back)
	var side:=Target.new();side.position=Vector2(0,28);world.add_child(side)
	target.health=200;target.hits=0;target.staggers=0
	check(hero.try_power(),"Last Call starts through the existing Q power input")
	step(hero,Moves.contact_time("power")-.005)
	check(target.hits==0 and back.hits==0,"The charged power cannot damage targets during its windup")
	step(hero,.015)
	check(target.hits==0,"The wave begins at the impact, rather than instantly hitting its full radius")
	step(hero,.32)
	check(target.health==176 and back.health==176 and side.health==176,"The expanding wave reaches nearby enemies in all directions")
	check(target.hits==1 and back.hits==1 and side.hits==1 and target.staggers==1,"Each enemy receives one wave contact and stagger")
	var barrier:=StaticBody2D.new();barrier.collision_layer=1;barrier.collision_mask=0;barrier.position=Vector2(50,0)
	var collider:=CollisionShape2D.new();var rectangle:=RectangleShape2D.new();rectangle.size=Vector2(6,48);collider.shape=rectangle;barrier.add_child(collider);world.add_child(barrier)
	await physics_frame
	hero.reset_at(Vector2.ZERO);hero.equip_weapon(2);target.position=Vector2(65,0);target.hits=0;target.health=200
	hero.try_power();step(hero,1.1)
	check(target.hits==0,"Last Call respects a stone wall instead of damaging through scenery")
	barrier.queue_free();await physics_frame;target.position=Vector2(40,0)
	hero.cancel_actions();hero.equip_weapon(0)
	check(hero.try_power(),"Khopesh power has an independent cooldown")
	hero.cancel_actions();hero.equip_weapon(2)
	check(not hero.try_power(),"Switching cannot reset Last Call's cooldown")
	hero.reset_at(Vector2.ZERO);hero.invulnerability_timer=0;hero.equip_weapon(2)
	target.health=200;target.hits=0;back.health=200;back.hits=0;side.health=200;side.hits=0
	hero.try_power();step(hero,.3);hero.receive_hit(1,Vector2(10,0));step(hero,2)
	check(target.hits==0 and back.hits==0,"Taking damage cancels the pending charged attack")
	var legacy_path:="user://qa/spear_heirloom_%d.json"%Time.get_ticks_usec()
	var old_save:=DemoSaveStore.new(legacy_path);old_save.data["collected"].append("gatekeeper_key_spear");old_save.save_progress()
	var migrated:=DemoSaveStore.new(legacy_path)
	check(migrated.load_progress() and Catalog.KEY_SPEAR.id in migrated.data["weapons"],"A prior heirloom save migrates without requiring another boss victory")
	check(not FileAccess.get_file_as_string(legacy_path).contains(Catalog.KEY_SPEAR.id),"Heirloom migration waits for a tower before writing the upgrade to disk")
	# Actual level victory, equipment UI, tower and reload (isolated progress).
	world.queue_free();await process_frame
	var game=load("res://scenes/boot/main.tscn").instantiate();root.add_child(game)
	await process_frame
	game.set_physics_process(false);game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):enemy.set_physics_process(false)
	game.hud.show_overlay("")
	preload("res://tests/gatekeeper_test_tools.gd").defeat(game)
	check(game.player.weapon_unlocked[2] and game.store.data["weapons"].has(Catalog.KEY_SPEAR.id),"The actual boss victory unlocks the usable reward")
	var entries:=Inventory.entries(game.store.data,game.player.weapons)
	check(entries.filter(func(e):return e["id"]==Catalog.KEY_SPEAR.id).size()==1,"The inventory has one weapon, not a duplicate heirloom")
	game.hud.set("_book_inventory_selected",Catalog.KEY_SPEAR.id);game.hud.show_overlay("inventory")
	await process_frame
	var equip=game.hud.find_child("InventoryEquip",true,false)
	check(equip!=null and not equip.disabled,"The existing notebook exposes a real Equip button")
	equip.pressed.emit()
	check(game.player.weapon_index==2 and game.store.data["equipped"]==Catalog.KEY_SPEAR.id,"Notebook equips the spear and updates session state")
	game.hud.show_overlay("")
	check(not FileAccess.file_exists(game.store.path),"Victory/equipment still do not autosave")
	var tower: Node2D
	for item in get_nodes_in_group("interactables"):
		if item.item_id=="s1":tower=item;break
	game.player.position=tower.position;game.activate(tower)
	var path: String=game.store.path
	game.queue_free();await process_frame;await process_frame
	game=load("res://scenes/boot/main.tscn").instantiate();game.qa_save_path=path;root.add_child(game)
	await process_frame
	game.hud.show_overlay("");game.set_physics_process(false);game.player.set_physics_process(false)
	check(game.player.weapon_index==2 and game.player.weapon_unlocked[2],"A tower snapshot reloads the equipped spear into the actual level")
	var view:=View.new()
	for index in range(8):
		game.player.facing=Vector2.RIGHT.rotated(index*PI/4)
		var frame:=view.sample(game.player)
		check(not frame.is_empty() and frame.get("weapon")=="pesada" and str(frame.get("texture_path","")).ends_with("senu_key_spear_v1.png"),"Native polearm presentation loads direction %d"%index)
	game.queue_free();await process_frame
	preload("res://scripts/actors/combat_fx.gd").hitstop_enabled=true
	print("KEY SPEAR checks=%d passed=%d failures=%s"%[checks,checks-failures.size(),failures])
	quit(0 if failures.is_empty() else 1)
