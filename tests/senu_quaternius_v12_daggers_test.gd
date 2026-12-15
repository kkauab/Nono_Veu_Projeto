extends SceneTree
var checks:=0
var failures:Array=[]
var hits:Array=[]
var player:Node
var started:=0.0
func _initialize() -> void:_run.call_deferred()
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures.append(message);push_error(message)
func hit(amount:int) -> void:hits.append({"damage":amount,"elapsed":float(player._time)-started})
func _run() -> void:
	root.mode = Window.MODE_MINIMIZED
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v12/demo.tscn").instantiate()
	root.add_child(demo);await process_frame;demo.toggle_effects()
	if DisplayServer.get_name() != "headless": RenderingServer.force_draw(false)
	player=demo.player;var p=player.presentation;demo.target.struck.connect(hit)
	var results:Array=[]
	for mode in range(3):
		demo.set_mode(mode)
		for direction in range(8):
			player.cancel_actions();player._combo_step=0;player._combo_timer=0;player.position=Vector2(300,250)
			check(player.equip_weapon(1),"equip daggers")
			var aim:=Vector2.from_angle(direction*PI/4);player.facing=aim
			demo.target.position=player.position+Vector2(aim.x,aim.y*.7)*32
			hits=[];started=player._time
			var before:int=player.accepted_attack_count
			var event:=InputEventKey.new();event.physical_keycode=KEY_J;event.pressed=true
			root.push_input(event);await physics_frame
			event.pressed=false;root.push_input(event)
			# physics_frame is emitted before actor callbacks; observe after the tick.
			await physics_frame
			var visual_start:float=p._action_started
			check(p.clip=="daggers_light","one J starts the dual-cut clip")
			for i in range(24):
				if i==6:demo.set_mode(2 if mode==1 else 1)
				if i==10:demo.set_mode(mode)
				await physics_frame
			check(player.accepted_attack_count==before+1,"one input accepted once")
			check(is_equal_approx(p._action_started,visual_start),"second hit does not restart animation")
			check(hits.size()==2,"exactly two contacts, never extra hits")
			if hits.size()==2:
				check(hits[0].damage==10 and hits[1].damage==10,"damage remains 10 + 10")
				check(absf(hits[0].elapsed-.075)<.025,"right cut at first contact")
				check(absf(hits[1].elapsed-.17)<.025,"left cut at second contact")
				check(hits[1].elapsed-hits[0].elapsed>.07,"contacts remain distinct")
			results.append({"mode":mode,"direction":direction,"hits":hits.duplicate(true)})
	# The coordinated heavy animation still has one gameplay contact.
	player.cancel_actions();player.position=Vector2(300,250);player.facing=Vector2.RIGHT
	demo.target.position=Vector2(332,250);hits=[];started=player._time
	check(player.try_attack(true),"heavy accepted")
	for i in range(40):await physics_frame
	check(hits.size()==1 and hits[0].damage==17,"heavy retains one 17-damage contact")
	var f:=FileAccess.open("res://qa/senu_quaternius_v12/dagger_contacts.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":results},"\t"))
	print("DAGGER_INPUT_CONTACTS ",checks," failures=",failures)
	demo.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)

