extends Control
## Original RPG-style arrival scene. The actual game world stays paused.
signal finished

const DURATION := 21.0
const HOLD_TO_SKIP := 3.0
const SKIP_INSTRUCTION := "Mantenha Espaço pressionado por 3 s para pular"
const ATLAS_PATH := "res://assets/cinematics/rpg_v11/intro_atlas.png"
const FISHERMAN_PATH := "res://assets/cinematics/rpg_v12/fisherman.png"
const BOAT_PATH := "res://assets/cinematics/rpg_v12/arrival_boat.png"
const BOAT_START := Vector2(95,287)
const BOAT_MOORED := Vector2(125,280)
const BOAT_STANDING := Vector2(5,-25)
const BOAT_BOARDING := Vector2(25,-24)
const QUAY_EDGE := Vector2(175,243)
const LANDING := Vector2(209,214)
## Ampliação inteira do mundo (3× em 720p): atores com presença, pixels nítidos.
const VIEW_SHRINK := 3
## Câmera de referência para as camadas de paralaxe (posição na conversa).
const CAMERA_REFERENCE := Vector2(231,200)
## Linha do horizonte em coordenadas de tela, a partir do centro da vista.
const HORIZON_Y := -76.0
## Quadro de passada usado como postura ereta e calma de Senu fora do combate.
const CALM_STANCE_TIME := .76
## On the game's own map: the arrival boat moors at this edge of the Cais dos Esquecidos,
## Senu leaves towards the market and Djedi returns to his fishing spot (pescador_cais).
const WORLD_EDGE := Vector2(10.2,2.5)
const WORLD_EXIT := Vector2(16.2,-.4)
const WORLD_FISH := Vector2(8.6,2.2)
const WORLD_FISHERMAN_ID := "pescador_cais"
const FISHERMAN_LOOK := "remador"
const Layout = preload("res://scripts/world/port_layout.gd")
const Folk3D2D = preload("res://scripts/world/townsfolk_3d2d_art.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Senu3D2D = preload("res://scripts/actors/senu_3d2d_view.gd")
const LAMPS: Array[Vector2] = [Vector2(333,200),Vector2(485,215),Vector2(118,176)]
const Conversation = preload("res://resources/dialogue/opening_fisherman.gd")
const PortraitDialogue = preload("res://scripts/ui/portrait_dialogue.gd")
const DialogueBabble = preload("res://scripts/audio/dialogue_babble.gd")
static var DIALOGUES: Array = Conversation.legacy_lines()
static var DIALOGUE_COUNT: int = DIALOGUES.size()
static var DIALOGUE_CUES: Array[float] = _make_dialogue_cues()

static func _make_dialogue_cues() -> Array[float]:
	var result: Array[float] = []
	for index in range(DIALOGUE_COUNT):
		# The fisherman first receives the rope; Senu only disembarks after it.
		# Later cues share the span before the departure walk at 12 s, whatever the line count.
		result.append(1.8 if index==0 else 4.0+(index-1)*minf(.3,7.6/maxf(1,DIALOGUE_COUNT-2)))
	return result
var elapsed := 0.0
var active := false
var hold_elapsed := 0.0
var dialogue_active := false
var dialogue_index := -1
var dialogue_visible_characters := 0
var _dialogue_clock := 0.0
var _dialogue_ack: Array[bool] = []
var _animation_clock := 0.0
var _space_down := false
var _has_focus := true
var _require_release := false
var _finished := false
var _font: Font
var _title_font: Font
var _container: SubViewportContainer
var _view: SubViewport
var _stage: ArrivalStage
var _backdrop: ArrivalBackdrop
var _lights: ArrivalLights
var _foreground: ArrivalForeground
var _grade: ArrivalGrade
var _boat: ArrivalBoat
var _fisherman: ArrivalFisherman
## Set by attach_world(): the scene is staged on the real map, seen through its World2D.
var _world: Node
var _shift := Vector2.ZERO
var _world_restore: Array = []
var _hero: SenuPlayer
var _camera: Camera2D
var _dialogue_view: VeilPortraitDialogue
var _babble: VeilDialogueBabble
var _factor := 1.0
var _offset := Vector2.ZERO
var _last_size := Vector2.ZERO

class ArrivalWater extends Node2D:
	var clock := 0.0
	var effect: ShaderMaterial
	func _ready() -> void:
		effect = ShaderMaterial.new()
		effect.shader = preload("res://assets/shaders/opening_rpg_water_v11.gdshader")
		material = effect
	func _draw() -> void:
		draw_rect(Rect2(-300,-300,1400,1000),Color.WHITE)
	func animate(value: float) -> void:
		clock = value
		if effect != null: effect.set_shader_parameter("clock",clock)

class ArrivalStage extends Node2D:
	var atlas: Texture2D
	var fisherman: Texture2D
	var boat: Texture2D
	var rim: BoatRim
	var clock := 0.0
	var boat_position := BOAT_START
	var npc_position := Vector2(274,181)
	var npc_moving := false
	var npc_facing := 1.0
	var npc_distance := 0.0
	var npc_speaking := false
	var npc_farewell := false
	var npc_working := false
	var npc_fishing := false
	var npc_knotting := false
	var npc_heading := Vector2(-1,.5)
	var show_dock := true
	var story_time := 0.0
	var water: ArrivalWater

	func _ready() -> void:
		load_art()
		water = ArrivalWater.new()
		water.z_index = -10
		add_child(water)
		rim = BoatRim.new()
		rim.z_index = 2
		rim.atlas = boat
		add_child(rim)
	func load_art() -> void:
		if atlas == null and ResourceLoader.exists(ATLAS_PATH): atlas = load(ATLAS_PATH) as Texture2D
		if fisherman == null and ResourceLoader.exists(FISHERMAN_PATH): fisherman = load(FISHERMAN_PATH) as Texture2D
		if boat == null and ResourceLoader.exists(BOAT_PATH): boat = load(BOAT_PATH) as Texture2D
	func boat_part(frame: int, at: Vector2) -> void:
		if boat != null: draw_texture_rect_region(boat,Rect2(at.round()-Vector2(64,112),Vector2(128,128)),Rect2(frame*128,0,128,128))
	func tile(frame: int, at: Vector2) -> void:
		if atlas != null:
			var origin := Vector2(frame%4,frame/4)*128+Vector2(32,96)
			draw_texture_rect_region(atlas,Rect2(at+Vector2(-32,-16),Vector2(64,32)),Rect2(origin,Vector2(64,32)))
		else:
			draw_colored_polygon(PackedVector2Array([at+Vector2(-32,0),at+Vector2(0,-16),at+Vector2(32,0),at+Vector2(0,16)]),Color("655b44") if frame==1 else Color("657466"))
	func prop(frame: int, at: Vector2, flip: float = 1.0) -> void:
		if atlas == null: return
		draw_set_transform(at.round(),0,Vector2(flip,1))
		draw_texture_rect_region(atlas,Rect2(-64,-112,128,128),Rect2(frame%4*128,frame/4*128,128,128))
		draw_set_transform(Vector2.ZERO)
	func rope_coil(at: Vector2, variation: int) -> void:
		draw_set_transform(at,0,Vector2(1,.4))
		for radius in [4,6,8]:
			draw_arc(Vector2.ZERO,radius,0,TAU,16,Color("b99660"),1)
		draw_set_transform(Vector2.ZERO)
		draw_line(at+Vector2(6,0),at+Vector2(12+variation*3,3),Color("8b704a"),1)
	func fishing_net(at: Vector2) -> void:
		# A distinct work surface gives the fisherman a reason to stay at this quay.
		draw_colored_polygon(PackedVector2Array([at+Vector2(-14,0),at+Vector2(1,-7),at+Vector2(16,1),at+Vector2(0,9)]),Color("344d48"))
		for strand in range(6):
			var offset := Vector2(strand*5-13,strand*2.5-6)
			draw_line(at+offset,at+offset+Vector2(-14,7),Color("93896b"),1)
			var cross := Vector2(strand*5-13,7-strand*2.5)
			draw_line(at+cross,at+cross+Vector2(14,7),Color("7a7b61"),1)
		rope_coil(at+Vector2(17,6),0)
	func dock_shadow(origin: Vector2) -> void:
		# The raised quay casts a soft band on the water: the platform reads as standing above the river.
		var shade := Color(.0,.02,.03,.34)
		var fall := Vector2(-7,10)
		for cell_x in range(-4,9):
			var at := origin+Vector2((cell_x-5)*32,(cell_x+5)*16)
			var depth := 9.0 if cell_x<3 else 16.0
			var a := at+Vector2(0,16+depth)
			var b := at+Vector2(-32,depth)
			draw_colored_polygon(PackedVector2Array([a,b,b+fall,a+fall]),shade)
		for cell_y in range(-1,6):
			var at := origin+Vector2((8-cell_y)*32,(8+cell_y)*16)
			var a := at+Vector2(32,16)
			var b := at+Vector2(0,32)
			draw_colored_polygon(PackedVector2Array([a,b,b+fall,a+fall]),shade)
	func _draw() -> void:
		if not show_dock: return
		var origin := Vector2(330,145)
		dock_shadow(origin)
		var floor_cells: Array[Vector2i] = []
		for x in range(-4,9):
			for y in range(-1,6): floor_cells.append(Vector2i(x,y))
		floor_cells.sort_custom(func(a,b): return a.x+a.y < b.x+b.y)
		for cell in floor_cells:
			var at := origin+Vector2((cell.x-cell.y)*32,(cell.x+cell.y)*16)
			# Front faces and piles physically support the surface above the river.
			var wooden := cell.x<3
			var depth := 9.0 if wooden else 16.0
			for side in [Vector2i.RIGHT,Vector2i.DOWN]:
				if (side.x==1 and cell.x!=8) or (side.y==1 and cell.y!=5): continue
				var a := at+(Vector2(32,0) if side.x==1 else Vector2(0,16))
				var b := at+(Vector2(0,16) if side.x==1 else Vector2(-32,0))
				var face := Color("55452e") if wooden else Color("405951")
				if side.x==1: face = face.darkened(.16)
				draw_colored_polygon(PackedVector2Array([a,b,b+Vector2(0,depth),a+Vector2(0,depth)]),face)
				draw_line(a+Vector2(0,depth),b+Vector2(0,depth),Color("263e3e"),1)
				if not wooden: draw_line(a+Vector2(0,8),b+Vector2(0,8),Color("304b45"),1)
				if wooden and cell.x%2==0:
					var piling := (a+b)*.5+Vector2(0,depth)
					draw_line(piling,piling+Vector2(0,16),Color("3d3c2d"),4)
					draw_line(piling+Vector2(1,0),piling+Vector2(1,14),Color("786044"),1)
			tile(1 if cell.x<3 else 0,at)
		# The far-side rope rail stays clear of the boat and walking route.
		var previous_post := Vector2.INF
		for x in range(-4,9,2):
			var post := origin+Vector2((x+1)*32,(x-1)*16)+Vector2(16,-8)
			draw_rect(Rect2(post+Vector2(-2,-15),Vector2(4,17)),Color("6d5639"))
			draw_rect(Rect2(post+Vector2(-3,-16),Vector2(6,3)),Color("b59862"))
			if previous_post!=Vector2.INF:
				var a := previous_post+Vector2(0,-12)
				var b := post+Vector2(0,-12)
				draw_polyline(PackedVector2Array([a,(a+b)*.5+Vector2(0,2),b]),Color("b4a176"),1)
			previous_post = post
		rope_coil(Vector2(312,175),0)
		rope_coil(Vector2(390,190),1)
		fishing_net(Vector2(271,200))
		prop(7,Vector2(470,177))
		for lamp: Vector2 in LAMPS:
			prop(6,lamp)
			var flame := lamp+Vector2(0,-32)
			draw_rect(Rect2(flame+Vector2(-1,-3+roundf(sin(clock*9)*1)),Vector2(3,5)),Color("efbd68"))

class ArrivalBoat extends Node2D:
	## Boat interior, wake, gangplank, mooring post and rope. Drawn in stage space, so the
	## same choreography works on the standalone quay and, shifted, on the game's map.
	var stage: ArrivalStage
	var shift := Vector2.ZERO
	func place() -> void:
		position = (stage.boat_position+Vector2(0,-40)).round()+shift
	func boat_part(frame: int, at: Vector2) -> void:
		if stage.boat != null: draw_texture_rect_region(stage.boat,Rect2(at.round()-Vector2(64,112),Vector2(128,128)),Rect2(frame*128,0,128,128))
	func _draw() -> void:
		if stage == null: return
		draw_set_transform(shift-position)
		var story_time := stage.story_time
		var boat_position := stage.boat_position
		var bank := QUAY_EDGE
		var deck := boat_position+BOAT_BOARDING
		if story_time>1.6:
			var end := bank.lerp(deck,clampf((story_time-1.6)/.25,0,1))
			var edge := Vector2(2,5)
			draw_colored_polygon(PackedVector2Array([bank-edge,bank+edge,end+edge,end-edge]),Color("a88552"))
			for plank in range(1,8):
				var at := bank.lerp(end,plank/8.0)
				draw_line(at-edge,at+edge,Color("5a452f"),1)
		for wake in range(3):
			var point := boat_position+Vector2(-46-wake*7,2+wake*2)
			draw_line(point,point+Vector2(17-wake*3,-1),Color(.43,.65,.62,.32-wake*.07),1)
		boat_part(2+int(stage.clock*3)%2,boat_position)
		boat_part(0,boat_position)
		var mooring_post := QUAY_EDGE+Vector2(8,-2)
		draw_rect(Rect2(mooring_post+Vector2(-2,-12),Vector2(5,13)),Color("614c34"))
		draw_rect(Rect2(mooring_post+Vector2(-3,-13),Vector2(7,3)),Color("b29866"))
		if story_time>1.7:
			var held_rope := stage.npc_position+Vector2(-5,-17) if story_time<1.81 else mooring_post+Vector2(0,-9)
			draw_line(boat_position+Vector2(39,-15),held_rope,Color("b89a65"),1)
			draw_line(held_rope,mooring_post+Vector2(1,-6),Color("9f8557"),1)
		draw_set_transform(Vector2.ZERO)

class ArrivalFisherman extends Node2D:
	## Djedi. Uses the same 3D+2D look as the fisherman of the Cais in the game (remador):
	## talks with the talk clip, bends to tie the knot and ends fishing at his spot.
	var stage: ArrivalStage
	var shift := Vector2.ZERO
	func place() -> void:
		position = stage.npc_position.round()+shift
	func uses_3d2d() -> bool:
		return Arte3D2D.on("moradores") and Folk3D2D.has(FISHERMAN_LOOK)
	func current_clip() -> String:
		if stage.npc_moving: return "walk"
		if stage.npc_fishing: return "fish"
		if stage.npc_knotting: return "bend"
		if stage.npc_speaking: return "talk"
		return "idle"
	func _draw() -> void:
		if stage == null: return
		draw_rect(Rect2(Vector2(-9,-2),Vector2(18,4)),Color(.02,.04,.04,.35))
		if uses_3d2d():
			var clip := current_clip()
			if Folk3D2D.has_clip(FISHERMAN_LOOK,clip):
				var clock := stage.clock
				if clip=="walk":
					Folk3D2D.draw(self,FISHERMAN_LOOK,clip,Folk3D2D.walk_time(FISHERMAN_LOOK,stage.npc_distance),Folk3D2D.direction_of(stage.npc_heading))
				elif clip=="fish":
					# As in townsfolk.gd: view 1 with the rod, mirrored to face the water on the left.
					draw_set_transform(Vector2.ZERO,0,Vector2(stage.npc_facing,1))
					Folk3D2D.draw(self,FISHERMAN_LOOK,clip,clock,1)
					draw_set_transform(Vector2.ZERO)
					var tip := Vector2(42*stage.npc_facing,-58)
					var bob := Vector2(52*stage.npc_facing,12+roundf(sin(clock*2.2)*1.5))
					draw_line(tip,bob,Color(.86,.82,.7,.55),1)
					draw_rect(Rect2(bob-Vector2(1,1),Vector2(2,2)),Color("d7a35a"))
				else:
					Folk3D2D.draw(self,FISHERMAN_LOOK,clip,clock,Folk3D2D.direction_of(stage.npc_heading))
				return
		# Former hand-drawn fisherman, kept as fallback when the 3D+2D art is off or missing.
		var frame: int = [1,2,3,4][int(stage.npc_distance/24*4)%4] if stage.npc_moving else 6
		if not stage.npc_moving:
			if stage.npc_speaking: frame = 5 if int(stage.clock*2)%4<2 else 0
			elif stage.npc_farewell: frame = 7
			elif stage.npc_working or stage.npc_fishing or stage.npc_knotting: frame = 5 if int(stage.clock*1.5)%2==0 else 6
		if stage.fisherman != null:
			draw_set_transform(Vector2.ZERO,0,Vector2(stage.npc_facing,1))
			draw_texture_rect_region(stage.fisherman,Rect2(-64,-112,128,128),Rect2(frame%4*128,frame/4*128,128,128))
			draw_set_transform(Vector2.ZERO)

class Depth:
	## Places a layer that follows the camera at `factor` of the world's speed (0 = fixed on screen,
	## 1 = world, >1 = foreground). Horizon layers share one vertical factor so they stay aligned.
	static func layer_origin(camera_at: Vector2, factor_x: float, factor_y: float) -> Vector2:
		var drift := camera_at-CAMERA_REFERENCE
		return (camera_at-Vector2(drift.x*factor_x,drift.y*factor_y)).round()

	static func upper_ellipse(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
		var points := PackedVector2Array()
		for step in range(17): points.append(center+Vector2(cos(PI+PI*step/16.0)*radius.x,sin(PI+PI*step/16.0)*radius.y).round())
		canvas.draw_colored_polygon(points,color)

class ArrivalBackdrop extends Node2D:
	## Dawn sky, Alexandria skyline and harbour in three parallax depths, behind the quay.
	const HORIZON_PARALLAX := .08
	var camera_at := CAMERA_REFERENCE
	var clock := 0.0
	var dawn := 0.0
	func _layer(factor_x: float) -> void:
		draw_set_transform(Depth.layer_origin(camera_at,factor_x,HORIZON_PARALLAX))
	func _draw() -> void:
		_sky()
		_far_city()
		_harbour_wall()
		_moored_ships()
		_water_haze()
		_mist()
		draw_set_transform(Vector2.ZERO)
	func _sky() -> void:
		_layer(.02)
		var top := Color("121a2a").lerp(Color("1d2a44"),dawn)
		var low := Color("6f5260").lerp(Color("d0905e"),dawn)
		var bands := 10
		for band in range(bands):
			var y := HORIZON_Y-150+band*15.0 if band<bands-1 else HORIZON_Y-15
			var tone := top.lerp(low,pow(band/float(bands-1),2.2))
			draw_rect(Rect2(-420,y,840,HORIZON_Y-y),tone)
			# One dithered row softens each step without leaving the pixel grid.
			if band>0:
				var above := top.lerp(low,pow((band-1)/float(bands-1),2.2))
				for x in range(-420,420,2): draw_rect(Rect2(x+(band%2),y,1,1),above)
		var sun := Vector2(96,HORIZON_Y)
		var glow := Color("ffbf78")
		for ring in [[Vector2(120,34),.07],[Vector2(74,20),.10],[Vector2(40,11),.16],[Vector2(18,6),.26]]:
			Depth.upper_ellipse(self,sun,ring[0],Color(glow,float(ring[1])*(.55+.45*dawn)))
		Depth.upper_ellipse(self,sun,Vector2(4+5*dawn,2+4*dawn),Color("ffe2a6"))
		for gull in range(3):
			var x := fposmod(clock*5.0+gull*83.0,360.0)-200.0
			var y := HORIZON_Y-52+gull*9+roundf(sin(clock*1.7+gull)*2)
			var wing := 1.0 if int(clock*4+gull)%2==0 else 0.0
			var ink := Color("1a2131")
			draw_rect(Rect2(x-2,y-wing,2,1),ink)
			draw_rect(Rect2(x,y,1,1),ink)
			draw_rect(Rect2(x+1,y-wing,2,1),ink)
	func _far_city() -> void:
		_layer(.14)
		var ink := Color("3a4255").lerp(Color("5b4b5b"),dawn*.6)
		var edge := ink.lightened(.12)
		draw_rect(Rect2(-420,HORIZON_Y-3,840,3),ink)
		# Temples, an obelisk and palms: low, hazy shapes that only suggest the city.
		for part in [[-205,22,9],[-182,14,14],[-96,30,11],[-62,12,17],[-46,26,8],[-14,18,12],[18,34,7],[62,16,13],[150,28,10],[184,14,15],[212,30,8],[262,20,12]]:
			draw_rect(Rect2(part[0],HORIZON_Y-part[2],part[1],part[2]),ink)
			draw_rect(Rect2(part[0],HORIZON_Y-part[2],part[1],1),edge)
		for obelisk in [-70,170]:
			draw_colored_polygon(PackedVector2Array([Vector2(obelisk-2,HORIZON_Y-3),Vector2(obelisk-1,HORIZON_Y-27),Vector2(obelisk,HORIZON_Y-30),Vector2(obelisk+1,HORIZON_Y-27),Vector2(obelisk+2,HORIZON_Y-3)]),ink)
		for palm in [-30,-24,124,236]:
			draw_rect(Rect2(palm,HORIZON_Y-17,1,15),ink)
			for leaf in [Vector2(-4,1),Vector2(4,1),Vector2(-3,-1),Vector2(3,-1)]:
				draw_line(Vector2(palm,HORIZON_Y-17),Vector2(palm,HORIZON_Y-17)+leaf,ink,1)
		# The Pharos: the one landmark on the horizon, its fire still burning at dawn.
		var pharos := Vector2(-128,HORIZON_Y)
		for tier in [[Rect2(-15,-6,30,6)],[Rect2(-8,-34,16,28)],[Rect2(-6,-48,12,14)],[Rect2(-4,-57,8,9)]]:
			var shape: Rect2 = tier[0]
			draw_rect(Rect2(pharos+shape.position,shape.size),ink)
			draw_rect(Rect2(pharos+shape.position,Vector2(shape.size.x,1)),edge)
		for slot in range(3): draw_rect(Rect2(pharos+Vector2(-1,-29+slot*8),Vector2(2,3)),Color("8f6a4a").lerp(ink,.3))
		var flicker := 1.0+sin(clock*7.3)*.12+sin(clock*12.1)*.06
		var fire := pharos+Vector2(0,-60)
		for ring in [[22.0,.06],[12.0,.10],[6.0,.18]]:
			draw_circle(fire,float(ring[0])*flicker,Color(1,.74,.38,float(ring[1])*(1-.4*dawn)))
		draw_rect(Rect2(fire+Vector2(-2,-2),Vector2(4,4)),Color("ffd58a"))
		draw_rect(Rect2(fire+Vector2(-1,-3-roundf(flicker)),Vector2(2,2)),Color("fff1c8"))
	func _harbour_wall() -> void:
		_layer(.34)
		var base := HORIZON_Y+6
		var ink := Color("242d3c").lerp(Color("3a3442"),dawn*.5)
		var top := ink.lightened(.14)
		draw_rect(Rect2(-420,base-4,900,6),ink)
		draw_rect(Rect2(-420,base-4,900,1),top)
		var window := Color("e2a35c")
		for block in [[-236,34,16],[-196,22,22],[-168,40,14],[-110,28,19],[-74,46,13],[-20,30,21],[18,26,15],[50,44,18],[200,36,16],[240,30,22],[278,48,14],[332,34,19]]:
			var at := Vector2(block[0],base-4-block[2])
			draw_rect(Rect2(at,Vector2(block[1],block[2])),ink)
			draw_rect(Rect2(at-Vector2(1,1),Vector2(block[1]+2,1)),top)
			draw_rect(Rect2(at+Vector2(block[1]*.5-3,block[2]-7),Vector2(6,7)),ink.darkened(.35))
			if int(block[0])%3!=0: draw_rect(Rect2(at+Vector2(4,4),Vector2(2,2)),Color(window,.85))
		# The warehouse gate the fisherman points to: Senu's destination stays in view at the end.
		var gate := Vector2(140,base-4)
		for side in [-1,1]:
			var foot := gate+Vector2(side*18,0)
			draw_colored_polygon(PackedVector2Array([foot+Vector2(-9,0),foot+Vector2(-7,-30),foot+Vector2(7,-30),foot+Vector2(9,0)]),ink)
			draw_rect(Rect2(foot+Vector2(-7,-31),Vector2(14,1)),top)
			var torch := foot+Vector2(-side*9,-14)
			draw_circle(torch,6+sin(clock*8+side)*.6,Color(1,.6,.28,.18))
			draw_rect(Rect2(torch-Vector2(1,1),Vector2(2,3)),Color("f4c06e"))
		draw_rect(Rect2(gate+Vector2(-9,-22),Vector2(18,22)),ink.darkened(.45))
		draw_rect(Rect2(gate+Vector2(-11,-25),Vector2(22,3)),ink)
	func _moored_ships() -> void:
		_layer(.56)
		var ink := Color("19212d")
		var rig := Color("2a3340")
		for ship in [[-30.0,1.0],[250.0,-1.0],[-260.0,1.0]]:
			var at := Vector2(ship[0],HORIZON_Y+15)
			var dir: float = ship[1]
			draw_colored_polygon(PackedVector2Array([at+Vector2(-26*dir,-6),at+Vector2(24*dir,-7),at+Vector2(30*dir,-12),at+Vector2(18*dir,0),at+Vector2(-20*dir,0)]),ink)
			var mast := at+Vector2(2*dir,-7)
			draw_line(mast,mast+Vector2(0,-44),ink,1)
			draw_line(mast+Vector2(-14,-38),mast+Vector2(14,-40),ink,1)
			draw_line(mast+Vector2(0,-44),at+Vector2(28*dir,-11),rig,1)
			draw_line(mast+Vector2(0,-44),at+Vector2(-25*dir,-6),rig,1)
			draw_line(at+Vector2(-24,1),at+Vector2(24,1),Color(.55,.5,.45,.18),1)
	func _water_haze() -> void:
		_layer(.14)
		# Light on the far water fades towards the quay: aerial perspective.
		var haze := Color("e0a06a").lerp(Color("9aa7a6"),.35)
		for band in range(8):
			var y := HORIZON_Y+band*5.0
			draw_rect(Rect2(-420,y,840,5),Color(haze,(.24-band*.03)*(.55+.45*dawn)))
		# Glints under the sun and under the Pharos fire, broken by the waves.
		for column in [[96.0,9.0,Color("ffd39a")],[-128.0,4.0,Color("ffc472")]]:
			var center: float = column[0]
			for row in range(9):
				var y := HORIZON_Y+2+row*4
				var spread: float = float(column[1])*(1.0+row*.35)
				var sway := roundf(sin(clock*2.3+row*1.9)*2)
				var width := maxf(2,spread*(.5+.5*sin(clock*3.1+row*2.7)))
				draw_rect(Rect2(center-width*.5+sway,y,width,1),Color(column[2],.55-row*.055))
	func _mist() -> void:
		draw_set_transform(Vector2.ZERO)
		for strand in range(4):
			var y: float = [120.0,262.0,318.0,350.0][strand]
			var x := fposmod(clock*(3.0+strand)+strand*230.0,980.0)-260.0
			draw_rect(Rect2(x,y,150+strand*30,2),Color(.78,.86,.84,.05))
			draw_rect(Rect2(x+20,y+2,90,1),Color(.78,.86,.84,.035))

class ArrivalLights extends Node2D:
	## Additive warm light: lamp pools on the planks and halos around the flames.
	var clock := 0.0
	var dawn := 0.0
	func _ready() -> void:
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
	func _pool(at: Vector2, radius: float, color: Color) -> void:
		draw_set_transform(at,0,Vector2(1,.5))
		for step in [1.0,.68,.4]: draw_circle(Vector2.ZERO,roundf(radius*step),color)
		draw_set_transform(Vector2.ZERO)
	func _draw() -> void:
		var strength := 1.0-.35*dawn
		for lamp in LAMPS:
			var flicker := 1.0+sin(clock*9+lamp.x)*.05
			_pool(lamp+Vector2(0,1),44*flicker,Color(.42,.24,.09,.075*strength))
			var flame := lamp+Vector2(0,-31)
			for ring in [[13.0,.06],[8.0,.08],[4.0,.12]]:
				draw_circle(flame,float(ring[0])*flicker,Color(.62,.38,.14,float(ring[1])*strength))

class ArrivalForeground extends Node2D:
	## An out-of-focus mooring post nearer than the quay. It moves faster than the world.
	const PARALLAX := 1.35
	var camera_at := CAMERA_REFERENCE
	var clock := 0.0
	func _draw() -> void:
		draw_set_transform(Depth.layer_origin(camera_at,PARALLAX,PARALLAX))
		var ink := Color("0a1016")
		var rim := Color("5c4330")
		# Left: a thick mooring post with a slack rope and a hanging net.
		draw_rect(Rect2(-226,-14,15,200),ink)
		draw_rect(Rect2(-212,-14,1,200),rim)
		draw_rect(Rect2(-228,-18,19,5),ink)
		draw_rect(Rect2(-228,-18,19,1),rim)
		draw_polyline(PackedVector2Array([Vector2(-212,-8),Vector2(-203,30),Vector2(-199,80),Vector2(-198,190)]),ink,2)
		for strand in range(4):
			var sway := roundf(sin(clock*1.3+strand)*1)
			draw_line(Vector2(-211,2+strand*4),Vector2(-205+strand*2+sway,40+strand*9),Color(ink,.9),1)
		draw_set_transform(Vector2.ZERO)

class ArrivalGrade extends Node2D:
	## Screen-space vignette inside the pixel view: draws the eye to the lit centre.
	var camera_at := CAMERA_REFERENCE
	var vignette: GradientTexture2D
	func _ready() -> void:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0,.58,1])
		ramp.colors = PackedColorArray([Color(0,0,0,0),Color(.01,.02,.04,.08),Color(.01,.02,.04,.62)])
		vignette = GradientTexture2D.new()
		vignette.gradient = ramp
		vignette.width = 96
		vignette.height = 54
		vignette.fill = GradientTexture2D.FILL_RADIAL
		vignette.fill_from = Vector2(.5,.46)
		vignette.fill_to = Vector2(.5,1.18)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	func _draw() -> void:
		draw_texture_rect(vignette,Rect2(camera_at.round()-Vector2(222,126),Vector2(444,252)),false)

class BoatRim extends Node2D:
	var atlas: Texture2D
	func _draw() -> void:
		if atlas != null: draw_texture_rect_region(atlas,Rect2(-64,-112,128,128),Rect2(128,0,128,128))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = preload("res://scripts/ui/ui_typography.gd").body()
	_title_font = preload("res://scripts/ui/ui_typography.gd").title()
	theme = preload("res://scripts/ui/ui_typography.gd").make_theme()
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.stretch_shrink = VIEW_SHRINK
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.show_behind_parent = true
	add_child(_container)
	_view = SubViewport.new()
	_view.size = Vector2i(1280/VIEW_SHRINK,720/VIEW_SHRINK)
	_view.disable_3d = true
	_view.world_2d = World2D.new()
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_view.snap_2d_transforms_to_pixel = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_view)
	_stage = ArrivalStage.new()
	_view.add_child(_stage)
	# Depth, back to front: sky/city/harbour (behind the quay), lamp light, actors, foreground, vignette.
	_backdrop = ArrivalBackdrop.new()
	_backdrop.z_index = -9
	_stage.add_child(_backdrop)
	_lights = ArrivalLights.new()
	_lights.z_index = 1
	_stage.add_child(_lights)
	_foreground = ArrivalForeground.new()
	_foreground.z_index = 40
	_stage.add_child(_foreground)
	_grade = ArrivalGrade.new()
	_grade.z_index = 60
	_stage.add_child(_grade)
	_hero = SenuPlayer.new()
	_hero.name = "CinematicSenu"
	_hero.controls_enabled = false
	_stage.add_child(_hero)
	_hero.remove_from_group("player")
	_hero.set_physics_process(false)
	_hero.invulnerability_timer = 0
	_hero.collision_layer = 0
	_hero.collision_mask = 0
	_stage.y_sort_enabled = true
	_boat = ArrivalBoat.new()
	_boat.stage = _stage
	_stage.add_child(_boat)
	_fisherman = ArrivalFisherman.new()
	_fisherman.stage = _stage
	_stage.add_child(_fisherman)
	_camera = Camera2D.new()
	_camera.position = Vector2(320,180)
	_stage.add_child(_camera)
	_dialogue_view = PortraitDialogue.new()
	_dialogue_view.name = "PortraitDialogue"
	add_child(_dialogue_view)
	# One clock owns both the story and the facial/typewriter animation.
	_dialogue_view.set_process(false)
	_dialogue_view.advance_requested.connect(advance_dialogue)
	# Babble follows the speaker's mouth. As a child it processes after this node ticks the view.
	_babble = DialogueBabble.new()
	_babble.name = "DialogueBabble"
	_babble.dialogue = _dialogue_view
	add_child(_babble)
	_geometry()
	visible = false

func resources_ready() -> bool:
	return is_instance_valid(_stage) and _stage.atlas != null and _stage.fisherman != null and _stage.boat != null and is_instance_valid(_dialogue_view) and _dialogue_view.resources_ready()
func begin() -> void:
	elapsed = 0
	hold_elapsed = 0
	_animation_clock = 0
	_space_down = false
	_require_release = false
	_finished = false
	dialogue_active = false
	dialogue_index = -1
	dialogue_visible_characters = 0
	_dialogue_clock = 0
	_dialogue_view.clear()
	_dialogue_ack.resize(DIALOGUE_COUNT)
	_dialogue_ack.fill(false)
	active = true
	visible = true
	_stage.load_art()
	_update_scene()
	queue_redraw()
func seek(seconds: float) -> void:
	elapsed = clampf(seconds,0,DURATION)
	_animation_clock = elapsed
	dialogue_active = false
	_dialogue_clock = 0
	_dialogue_view.clear()
	dialogue_visible_characters = 0
	_dialogue_ack.resize(DIALOGUE_COUNT)
	for index in range(DIALOGUE_COUNT): _dialogue_ack[index] = elapsed>DIALOGUE_CUES[index]
	_update_scene()
	queue_redraw()
func _geometry() -> void:
	_last_size = size
	var dimensions := size if size.x>0 else get_viewport_rect().size
	_factor = minf(dimensions.x/1280.0,dimensions.y/720.0)
	_offset = (dimensions-Vector2(1280,720)*_factor)*.5
	if is_instance_valid(_container):
		_container.position = _offset
		_container.size = Vector2(1280,720)*_factor
func _process(delta: float) -> void:
	if not active: return
	if size!=_last_size: _geometry()
	_animation_clock += delta
	_dialogue_view.tick(delta)
	if dialogue_active:
		_dialogue_clock += delta
		dialogue_visible_characters = _dialogue_view.visible_characters
	else:
		var next := minf(DURATION,elapsed+delta)
		for index in range(DIALOGUE_COUNT):
			if not _dialogue_ack[index] and elapsed<=DIALOGUE_CUES[index] and next>=DIALOGUE_CUES[index]:
				next = DIALOGUE_CUES[index]
				_begin_dialogue(index)
				break
		elapsed = next
	if _require_release and not _space_down and not Input.is_physical_key_pressed(KEY_SPACE): _require_release = false
	if _has_focus and not _require_release and (_space_down or Input.is_physical_key_pressed(KEY_SPACE)):
		hold_elapsed += delta
	else: hold_elapsed = 0
	_update_scene()
	queue_redraw()
	if hold_elapsed>=HOLD_TO_SKIP or elapsed>=DURATION: _finish()
func _dialogue_text() -> String:
	return str(DIALOGUES[dialogue_index][1]) if dialogue_index>=0 else ""
func _begin_dialogue(index: int) -> void:
	dialogue_index = index
	dialogue_active = true
	_dialogue_clock = 0
	dialogue_visible_characters = 0
	var line: Dictionary = Conversation.LINES[index]
	_dialogue_view.begin_line(str(line["speaker"]),str(line["text"]),str(line["expression"]),str(line["listener_expression"]),float(Conversation.DELIVERY_SECONDS[index]))
func advance_dialogue() -> void:
	if not active or not dialogue_active: return
	var length := _dialogue_text().length()
	if not _dialogue_view.is_revealed():
		_dialogue_view.reveal_all()
		dialogue_visible_characters = _dialogue_view.visible_characters
	else:
		_dialogue_view.stop_talking()
		_dialogue_ack[dialogue_index] = true
		dialogue_active = false
		elapsed = DIALOGUE_CUES[dialogue_index]+.001
		if dialogue_index==DIALOGUE_COUNT-1:
			_dialogue_view.clear()
			elapsed = 12.0
	_update_scene()
	queue_redraw()
func _input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if code==KEY_SPACE and not event.echo:
			_space_down = event.pressed
			if not _space_down:
				hold_elapsed = 0
				_require_release = false
		elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_E] and event.pressed and not event.echo:
			advance_dialogue()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not dialogue_active:
		get_viewport().set_input_as_handled()
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_has_focus = false
		_space_down = false
		_require_release = true
		hold_elapsed = 0
	elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_IN]: _has_focus = true
func _finish() -> void:
	if _finished: return
	_finished = true
	active = false
	visible = false
	_space_down = false
	hold_elapsed = 0
	_dialogue_view.clear()
	_detach_world()
	finished.emit()

## Stages the arrival on the game's own Cais dos Esquecidos instead of the standalone quay.
## The cutscene view shares the world's World2D (its own camera, closer framing); the staged
## actors join the world's depth-sorted layer. The real player, the Cais fisherman and the
## enemies around are hidden until the end; then Senu is handed over where the scene left him.
func attach_world(world: Node) -> bool:
	var source: SubViewport = world.get("world_view") as SubViewport
	var actors: Node2D = world.get("actors") as Node2D
	if source==null or actors==null or not is_instance_valid(_stage): return false
	_world = world
	_view.world_2d = source.world_2d
	_shift = (Layout.iso(WORLD_EDGE)-QUAY_EDGE).round()
	_stage.show_dock = false
	for dressing in [_stage.water,_backdrop,_lights,_foreground]: dressing.visible = false
	for actor in [_boat,_fisherman,_stage.rim,_hero]: actor.reparent(actors,false)
	_world_restore.clear()
	var keep_out := Layout.iso(WORLD_EDGE)
	var hidden: Array = [world.get("player")]
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and (enemy as Node2D).global_position.distance_to(keep_out)<720: hidden.append(enemy)
	for person in get_tree().get_nodes_in_group("townsfolk"):
		if str(person.get("item_id"))==WORLD_FISHERMAN_ID: hidden.append(person)
		else:
			# The port keeps living around the conversation while the game itself stays paused.
			_world_restore.append([person,"process_mode",person.process_mode])
			person.process_mode = Node.PROCESS_MODE_ALWAYS
	for node in hidden:
		if node is CanvasItem:
			_world_restore.append([node,"visible",node.visible])
			node.visible = false
	_update_scene()
	return true
func is_on_world() -> bool:
	return _world!=null
## Where the staged Senu stands, in the world's coordinates (for the hand-over).
func hero_world_position() -> Vector2:
	return _hero.position
func _detach_world() -> void:
	if _world==null: return
	var player: Node2D = _world.get("player") as Node2D
	if is_instance_valid(player):
		# Natural end or skip: Senu is handed over at the end of the pier, never inside the boat.
		player.position = Layout.iso(WORLD_EXIT)
		player.set("facing",Vector2(1,-.5).normalized())
	for entry in _world_restore:
		if is_instance_valid(entry[0]): entry[0].set(entry[1],entry[2])
	_world_restore.clear()
	for actor in [_boat,_fisherman,_stage.rim,_hero]:
		if is_instance_valid(actor): actor.queue_free()
	_world = null
func _update_scene() -> void:
	if not is_instance_valid(_stage): return
	_stage.story_time = elapsed
	_stage.clock = _animation_clock
	if _stage.water!=null: _stage.water.animate(_animation_clock)
	var arrival := smoothstep(0,1.8,elapsed)
	_stage.boat_position = BOAT_START.lerp(BOAT_MOORED,arrival)
	if elapsed<1.8: _stage.boat_position.y += roundf(sin(_animation_clock*3)*1)
	_stage.rim.position = _stage.boat_position.round()+_shift
	_stage.rim.atlas = _stage.boat
	_stage.rim.queue_redraw()
	var at := _stage.boat_position+BOAT_STANDING
	var velocity := Vector2.ZERO
	var distance := 0.0
	var landing := LANDING
	_hero.facing = Vector2(1,-.5)
	if elapsed>=1.8 and elapsed<3.8:
		var walk := clampf((elapsed-1.8)/2,0,1)
		# Feet cross the hull opening and the physical quay edge in order.
		var route: Array[Vector2] = [BOAT_MOORED+BOAT_STANDING,BOAT_MOORED+BOAT_BOARDING,QUAY_EDGE,landing]
		var lengths: Array[float] = [route[0].distance_to(route[1]),route[1].distance_to(route[2]),route[2].distance_to(route[3])]
		var total: float = lengths[0]+lengths[1]+lengths[2]
		distance = total*walk
		var remaining := distance
		for segment in range(3):
			if remaining<=lengths[segment] or segment==2:
				at = route[segment].lerp(route[segment+1],clampf(remaining/lengths[segment],0,1))
				velocity = (route[segment+1]-route[segment]).normalized()*total/2
				break
			remaining -= lengths[segment]
	elif elapsed>=3.8:
		at = landing
	if dialogue_active and dialogue_index==0: velocity = Vector2.ZERO
	var npc_start := Vector2(254,191)
	var npc_mooring := Vector2(184,238)
	# On the map, Djedi ends at the Cais fisherman's own spot; on the standalone quay, at his net.
	var npc_rest := Layout.iso(WORLD_FISH)-_shift if is_on_world() else Vector2(263,205)
	var destination := Layout.iso(WORLD_EXIT)-_shift if is_on_world() else Vector2(447,226)
	if elapsed>=12:
		var walk := clampf((elapsed-12)/6.5,0,1)
		at = landing.lerp(destination,walk)
		if walk<1: velocity = (destination-landing)/6.5
		distance = (destination-landing).length()*walk
		_hero.facing = (destination-landing).normalized() if walk<1 else Vector2(1,-.7)
	_hero.position = at.round()+_shift
	_hero.velocity = velocity
	var npc_approach := clampf((elapsed-.5)/1.3,0,1)
	var npc_back := clampf((elapsed-1.9)/2,0,1)
	_stage.npc_position = npc_start.lerp(npc_mooring,npc_approach)
	_stage.npc_moving = npc_approach>0 and npc_approach<1
	_stage.npc_distance = npc_start.distance_to(npc_mooring)*npc_approach
	_stage.npc_heading = npc_mooring-npc_start
	if elapsed>=1.9:
		_stage.npc_position = npc_mooring.lerp(npc_start,npc_back)
		_stage.npc_moving = npc_back<1
		_stage.npc_distance += npc_mooring.distance_to(npc_start)*npc_back
		_stage.npc_heading = npc_start-npc_mooring if npc_back<1 else LANDING-npc_start
	var speaker := str(DIALOGUES[dialogue_index][0]) if dialogue_active else ""
	var talking := dialogue_active and _dialogue_view.is_speaking
	var beat := str(Conversation.LINES[dialogue_index].get("stage","")) if dialogue_active else ""
	_stage.npc_speaking = talking and speaker=="PESCADOR"
	_stage.npc_knotting = beat=="knot"
	_stage.npc_farewell = elapsed>=12 and elapsed<13
	_stage.npc_working = elapsed>=16
	_stage.npc_fishing = false
	_stage.npc_facing = 1 if _stage.npc_moving and npc_back>0 else -1
	if elapsed>=13:
		var returning := clampf((elapsed-13)/3,0,1)
		_stage.npc_position = npc_start.lerp(npc_rest,returning)
		_stage.npc_moving = returning<1
		_stage.npc_distance = npc_start.distance_to(npc_rest)*returning
		_stage.npc_heading = npc_rest-npc_start
		_stage.npc_facing = -1 if is_on_world() else 1
		_stage.npc_fishing = is_on_world() and returning>=1
	elif elapsed>=12:
		_stage.npc_heading = _hero.position-_shift-npc_start
	# Senu: upright and calm on the quay (the combat idle crouches), facing whoever talks to him,
	# with a hand gesture on the strong beats of his own lines.
	var calm := elapsed>=3.8 and velocity==Vector2.ZERO
	if calm and elapsed<12: _hero.facing = (_stage.npc_position-at).normalized()
	_hero.gesture = ""
	if calm:
		_hero.gesture = "andar"
		_hero.gesture_time = CALM_STANCE_TIME
		_hero.gesture_length = 1.0
		var gesture_sheet = Senu3D2D.sheet(Senu3D2D.find("espada","interagir"))
		if talking and speaker=="SENU" and gesture_sheet!=null:
			var length: float = gesture_sheet.duration("interagir")
			var raised := length*1.5/7.0
			var phase := fmod(_dialogue_clock+.15,2.8)
			if phase<1.5:
				_hero.gesture = "interagir"
				_hero.gesture_length = length
				_hero.gesture_time = raised*minf(1.0,minf(phase,1.5-phase)/.22)
	# The staged walk bypasses physics, so provide its authored ground travel
	# to the same visual observer used by the playable character.
	_hero._visual_speed = Vector2(velocity.x, velocity.y / SenuPlayer.ISO_Y).length()
	_hero._visual_distance = distance
	_hero._time = _animation_clock
	_hero._supplied_view.sample(_hero)
	_hero._supplied_view.gait_phase = fposmod(distance/28,1)
	_hero.queue_redraw()
	_boat.shift = _shift
	_boat.place()
	_boat.queue_redraw()
	_fisherman.shift = _shift
	_fisherman.place()
	_fisherman.queue_redraw()
	# Establishing tilt from the horizon down to the boat, then a closer two-shot kept
	# above the dialogue panel and between the busts, then a pan following Senu's way out.
	var departure := Vector2(380,204)
	if is_on_world(): departure = npc_rest.lerp(destination,.6)+Vector2(0,-14)
	var shot := Vector2(140,150).lerp(Vector2(190,236),smoothstep(0,1.9,elapsed))
	shot = shot.lerp(CAMERA_REFERENCE,smoothstep(1.8,4.2,elapsed))
	_camera.position = (shot.lerp(departure,smoothstep(12,18.5,elapsed))+_shift).round()
	var dawn := smoothstep(0,DURATION,elapsed)
	_backdrop.camera_at = _camera.position
	_backdrop.clock = _animation_clock
	_backdrop.dawn = dawn
	_backdrop.queue_redraw()
	_lights.clock = _animation_clock
	_lights.dawn = dawn
	_lights.queue_redraw()
	_foreground.camera_at = _camera.position
	_foreground.clock = _animation_clock
	_foreground.queue_redraw()
	_grade.camera_at = _camera.position
	_grade.queue_redraw()
	_stage.queue_redraw()
func _text(value: String, at: Vector2, point_size: int, color: Color, serif: bool=false) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_string(_title_font if serif else _font,(_offset+at*_factor).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(point_size*_factor),color)
	draw_set_transform(_offset,0,Vector2.ONE*_factor)
func _draw() -> void:
	if not active or _font==null: return
	draw_set_transform(_offset,0,Vector2.ONE*_factor)
	# The place card introduces the port, then clears the skyline for the rest of the scene.
	var card := 1.0-clampf((elapsed-5.5)/1.2,0,1)
	if card>0:
		draw_rect(Rect2(19,16,390,36),Color(.025,.06,.075,.85*card))
		_text("Porto dos Esquecidos / Alexandria",Vector2(31,41),17,Color(Color("e4d4ab"),card))
	draw_rect(Rect2(736,16,525,36),Color(.025,.06,.075,.85))
	_text(SKIP_INSTRUCTION,Vector2(750,40),17,Color("d8dfd0"))
	if hold_elapsed>0:
		draw_rect(Rect2(750,49,489,4),Color("324641"))
		draw_rect(Rect2(750,49,489*clampf(hold_elapsed/HOLD_TO_SKIP,0,1),4),Color("e6c889"))
	if elapsed>=18.5:
		var title := "Uma pista entre os armazéns"
		var width := _font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
		draw_rect(Rect2(640-width*.5-20,590,width+40,48),Color(.025,.06,.075,.88))
		_text(title,Vector2(640-width*.5,622),22,Color("e8d7ae"))
	var fade := maxf(1-clampf(elapsed/.55,0,1),clampf((elapsed-DURATION+.8)/.8,0,1))
	if fade>0: draw_rect(Rect2(0,0,1280,720),Color(0,0,0,fade))
