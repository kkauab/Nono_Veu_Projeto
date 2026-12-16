extends SceneTree
var checks:=0
var failures:Array=[]
var hits:Array=[]
func _initialize() -> void:_run.call_deferred()
func check(value:bool,message:String) -> void:
	checks+=1
	if not value:failures.append(message);push_error(message)
func _hit(amount:int) -> void:hits.append({"amount":amount,"at":float(get_meta("player")._time)-float(get_meta("started"))})
func _settle(player:Node) -> void:
	player.cancel_actions();player.invulnerability_timer=0;player._hurt_visual=0;player._combo_step=0;player._combo_timer=0;player.dodge_cooldown_remaining=0
	player.position=Vector2(300,250)
	for i in range(player._power_cooldowns.size()):player._power_cooldowns[i]=0
	await physics_frame
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v2/demo.tscn").instantiate()
	root.add_child(demo);await process_frame
	demo.toggle_effects()
	var player=demo.player;var p=player.presentation
	set_meta("player",player);demo.target.struck.connect(_hit)
	check(player.weapon_unlocked==[true,true,true],"lab unlocks three weapons")
	check(p.animator.get_animation_list().size()>=52,"all requested clips loaded")
	var results:Array=[]
	for weapon in range(3):
		await _settle(player)
		check(player.equip_weapon(weapon),"equip weapon %d"%weapon)
		for direction in range(8):
			var aim:=Vector2.from_angle(direction*PI/4)
			for action in ["light","heavy","power"]:
				await _settle(player)
				player.facing=aim
				demo.target.position=player.position+Vector2(aim.x,aim.y*.7)*(42 if weapon==1 and action=="power" else 32)
				hits=[];set_meta("started",player._time)
				var accepted:bool=player.try_power() if action=="power" else player.try_attack(action=="heavy")
				check(accepted,"action accepted %d/%d/%s"%[weapon,direction,action])
				await physics_frame
				check(p.clip==p.WEAPONS[weapon]+"_"+action,"correct clip %d/%d/%s"%[weapon,direction,action])
				check(p.direction==direction,"correct attack heading %d/%d/%s"%[weapon,direction,action])
				var guard:=0
				while (player.attack_timer>0 or player._dodge_timer>0 or player._key_spear._wave_elapsed>=0) and guard<180:
					await physics_frame;guard+=1
				for i in range(3):await physics_frame
				var expected_count:=2 if weapon==1 and action in ["light","power"] else 1
				check(hits.size()==expected_count,"hit count %d/%d/%s: %s"%[weapon,direction,action,str(hits)])
				var expected_damage:Array=([[22],[37],[36]] if weapon==0 else ([[10,10],[17],[12,24]] if weapon==1 else [[36],[61],[24]]))[["light","heavy","power"].find(action)]
				check(hits.map(func(h):return h.amount)==expected_damage,"damage unchanged %d/%d/%s"%[weapon,direction,action])
				if hits.size()>0 and not (weapon==1 and action=="power") and not (weapon==2 and action=="power"):
					var expected:float=p.specification.contacts[p.WEAPONS[weapon]+"_"+action][0]
					check(absf(hits[0].at-expected)<.035,"hit clock %d/%d/%s"%[weapon,direction,action])
				results.append({"weapon":weapon,"direction":direction,"action":action,"hits":hits.duplicate(true)})
			await _settle(player);player.facing=aim;demo.target.position=Vector2(450,140)
			var before:Vector2=player.position
			check(player.try_dodge(),"dodge accepted %d/%d"%[weapon,direction])
			await physics_frame
			check(p.clip==("spear_dodge" if weapon==2 else "dodge") and p.direction==direction,"directional dodge presentation")
			check(player.invulnerability_timer>0,"actual dodge invulnerability")
			while player._dodge_timer>0:await physics_frame
			var distance:float=player._metric(player.position-before).length()
			check(absf(distance-60)<3,"same dodge travel %.3f"%distance)
	# Real keyboard dispatch, including Tab and Space, in the embedded world.
	await _settle(player);player.equip_weapon(0)
	for spec in [[KEY_TAB,1],[KEY_TAB,2],[KEY_TAB,0]]:
		var event:=InputEventKey.new();event.physical_keycode=spec[0];event.pressed=true;root.push_input(event)
		await physics_frame
		check(player.weapon_index==spec[1],"Tab cycles actual arsenal")
		event.pressed=false;root.push_input(event)
	var event:=InputEventKey.new();event.physical_keycode=KEY_SPACE;event.pressed=true;root.push_input(event)
	await physics_frame;check(player._dodge_timer>0,"Space reaches real dodge")
	event.pressed=false;root.push_input(event)
	await _settle(player);player.equip_weapon(2);player.facing=Vector2.RIGHT
	demo.target.position=player.position+Vector2(32,0);hits=[];set_meta("started",player._time)
	player.try_power()
	for i in range(15):await physics_frame
	player.receive_hit(1,player.position+Vector2(20,0))
	for i in range(100):await physics_frame
	check(hits.is_empty(),"hurt cancels unfinished heavy power and wave")
	check(player.presentation.clip!="spear_power","cancelled action releases presentation")
	var f:=FileAccess.open("res://qa/senu_quaternius_v2/functional.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"actions":results},"\t"))
	print("SENU_ARSENAL_TEST ",checks," failures=",failures)
	demo.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
