extends RefCounted

## As pinturas da Casa da Vida, feitas pixel a pixel em código e guardadas numa só textura:
## paredes (32 × 60 por tile, quatro variações por estilo), muretas e estantes baixas (32 × 22),
## folhas de porta e as colunas de papiro. As paredes são deitadas no ângulo do tile por
## life_house_ground.gd; uma textura só deixa a sala inteira sair em poucos desenhos.

const CELL := Vector2i(32, 60)
const LOW := 22
## O vão da saída dentro da célula "entrada" 3.
const DOORWAY := Rect2i(9, 17, 16, 43)
const DOOR := 44
const STYLES := ["entrada", "colunas", "luz", "estantes", "nomes", "nicho", "registro", "salao", "camara"]
const LOWS := ["vida_luz", "vida_estantes"]
const DOORS := ["luz", "estantes", "nicho", "registro", "salao", "camara"]

const SAND := Color("b89c70")
const PALE := Color("cdb78c")
const PLASTER := Color("c9b898")
const BLUE := Color("2f5f8c")
const NAVY := Color("1c3050")
const GOLD := Color("c79b45")
const RED := Color("96452f")
const WINE := Color("6e2c22")
const INK := Color("43352d")
const TEAL := Color("3d7a78")
const WOOD := Color("7d5835")
const DARK := Color("1b1613")
const OUTLINE := Color("14131a")

const GLYPHS := {
	"ankh": [".###.", ".#.#.", ".###.", "#####", "..#..", "..#..", "..#.."],
	"olho": [".####..", "#.##.#.", ".####..", "...#...", "..##..."],
	"agua": [".#...#.", "#.#.#.#", ".......", ".#...#.", "#.#.#.#"],
	"pena": ["..##", ".##.", ".##.", ".##.", ".#..", ".#..", ".#.."],
	"sol": [".###.", "##.##", "#.#.#", "##.##", ".###."],
	"ave": ["..##...", ".###...", "...##..", "..####.", "..#####", "...#.#.", "..##.#."],
	"pao": [".###.", "#####", ".....", "#####", ".###."],
	"cobra": ["##.....", ".#.....", ".##..##", "..####."],
	"calamo": ["....#", "...#.", "..#..", ".#...", "#...."],
	"casa": ["######", "#....#", "#....#", "##..##"],
}
const THOTH := [
	"......nnn.......", ".....nnnnn......", ".....nnwnkk.....", ".....nnnn.kk....", "....bbnn...k....", "....bbb.........",
	"...ggggg........", "...sssss....s...", "..sssssss..ss.k.", "..ss.sss.sss.k..", "..ss.ssssss.k...", "..ss.sss...k....",
	"..ss.sss..ww....", "..ssgggg.wwww...", "...swwwww.ww....", "...swwwwww......", "....wwwwww......", "....wwwwwww.....",
	"....wwwwwww.....", "....wwww.ww.....", "....sss..ss.....", "....ss...ss.....", "....ss...ss.....", "....ss...ss.....",
	"....sss..sss....",
]

static var _atlas: ImageTexture
static var _image: Image
static var _arts := {}


static func atlas() -> ImageTexture:
	if _atlas == null:
		_image = Image.create(CELL.x * 6, CELL.y * STYLES.size() + LOW * LOWS.size() + DOOR * (DOORS.size() + 1), false, Image.FORMAT_RGBA8)
		for row in range(STYLES.size()):
			for variant in range(4):
				_wall(Vector2i(variant * CELL.x, row * CELL.y), STYLES[row], variant)
		for row in range(LOWS.size()):
			for variant in range(4):
				_low(low_cell(LOWS[row], variant).position, LOWS[row] == "vida_estantes", variant)
		for id in DOORS:
			_door(door_cell(id).position, id)
		# A mesma porta do Registro com as placas nos encaixes.
		_door(filled_cell().position, "registro", true)
		# Um canto branco, para as cores lisas saírem no mesmo desenho.
		_image.fill_rect(Rect2i(CELL.x * 5, 0, 8, 8), Color.WHITE)
		_atlas = ImageTexture.create_from_image(_image)
	return _atlas


## As texturas são da partida: sem isto sobrariam depois do servidor de vídeo.
static func clear() -> void:
	_atlas = null
	_image = null
	_arts.clear()


static func wall_cell(style: String, variant: int) -> Rect2i:
	return Rect2i(Vector2i(variant * CELL.x, STYLES.find(style) * CELL.y), CELL)


static func low_cell(room: String, variant: int) -> Rect2i:
	return Rect2i(variant * CELL.x, STYLES.size() * CELL.y + LOWS.find(room) * LOW, CELL.x, LOW)


## As portas de três tiles têm 96 px; as de um, os primeiros 32.
static func door_cell(id: String) -> Rect2i:
	return Rect2i(0, STYLES.size() * CELL.y + LOWS.size() * LOW + DOORS.find(id) * DOOR, 32 if id in ["luz", "estantes"] else 96, DOOR)


static func filled_cell() -> Rect2i:
	return Rect2i(0, door_cell("registro").position.y + (DOORS.size() - DOORS.find("registro")) * DOOR, 96, DOOR)


## O encaixe (0 luz, 1 rolo, 2 nome) sob uma fatia de 8 px da porta do Registro, ou -1.
static func socket_at(slice: int) -> int:
	return [-1, -1, 0, 0, -1, 1, 1, -1, 2, 2, -1, -1][slice]


static func white() -> Vector2:
	return Vector2(CELL.x * 5 + 4, 4)


# ---------------------------------------------------------------- pincel

static func _noise(x: int, y: int, seed: int) -> int:
	return posmod((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791), 101)


static func _box(at: Vector2i, x: int, y: int, w: int, h: int, color: Color) -> void:
	_image.fill_rect(Rect2i(at.x + x, at.y + y, w, h), color)


static func _dot(at: Vector2i, x: int, y: int, color: Color) -> void:
	_image.set_pixel(at.x + x, at.y + y, color)


static func _art(at: Vector2i, x: int, y: int, rows: Array, colors: Dictionary) -> void:
	for row in range(rows.size()):
		for column in range(rows[row].length()):
			var key: String = rows[row][column]
			if colors.has(key):
				_dot(at, x + column, y + row, colors[key])


static func _glyph(at: Vector2i, x: int, y: int, name: String, color: Color) -> void:
	_art(at, x, y, GLYPHS[name], {"#": color})


## Fiadas de arenito com juntas e desgaste, de `top` até o chão.
static func _stone(at: Vector2i, top: int, bottom: int, tone: Color, seed: int) -> void:
	for y in range(top, bottom):
		var course := (59 - y) / 10
		var base := tone.lightened(.05) if (course + seed) % 3 == 0 else tone
		for x in range(32):
			var grain := _noise(x, y, seed)
			_dot(at, x, y, base.lightened(.07) if grain < 5 else (base.darkened(.08) if grain > 94 else base))
		if (59 - y) % 10 == 9:
			_box(at, 0, y, 32, 1, tone.darkened(.17))
		elif y > top:
			_dot(at, 8 if (course + seed) % 2 == 0 else 24, y, tone.darkened(.17))


## Cornija de garganta, a marca dos templos: caneluras pintadas sobre um filete de ouro.
static func _cornice(at: Vector2i, seed: int, first: Color, second: Color) -> void:
	_box(at, 0, 0, 32, 1, PALE.lightened(.25))
	_box(at, 0, 1, 32, 1, PALE)
	for step in range(8):
		var tone: Color = [first, PALE.darkened(.06), second, PALE.darkened(.06)][step % 4]
		_box(at, step * 4, 2, 3, 6, tone)
		_box(at, step * 4, 2, 3, 1, tone.lightened(.16))
		_box(at, step * 4 + 3, 2, 1, 6, tone.darkened(.45))
		if _noise(step, 3, seed) < 16:
			_box(at, step * 4, 4, 2, 3, SAND.darkened(.1))
	_box(at, 0, 8, 32, 2, GOLD)
	_box(at, 0, 9, 32, 1, GOLD.darkened(.35))
	_box(at, 0, 10, 32, 1, Color(DARK, 1).lerp(SAND, .35))


## Barra pintada ao pé da parede.
static func _dado(at: Vector2i, tone: Color, line: Color) -> void:
	_box(at, 0, 51, 32, 9, tone)
	_box(at, 0, 50, 32, 1, line)
	_box(at, 0, 53, 32, 1, tone.lightened(.12))
	_box(at, 0, 58, 32, 2, tone.darkened(.3))


## Uma coluna de escrita entre dois fios, de cima para baixo.
static func _script(at: Vector2i, x: int, top: int, bottom: int, seed: int, inks: Array) -> void:
	var names := GLYPHS.keys()
	var y := top
	var turn := 0
	while true:
		var name: String = names[_noise(x, turn, seed) % names.size()]
		var tall: int = GLYPHS[name].size()
		if y + tall > bottom:
			return
		_glyph(at, x + (8 - GLYPHS[name][0].length()) / 2, y, name, inks[(turn + seed) % inks.size()])
		y += tall + 2
		turn += 1


static func _star(at: Vector2i, x: int, y: int, tone: Color) -> void:
	_art(at, x, y, ["..#..", "#####", ".###.", ".#.#."], {"#": tone})


static func _disc(at: Vector2i, x: int, y: int, radius: float, tone: Color) -> void:
	for dx in range(-ceili(radius), ceili(radius) + 1):
		for dy in range(-ceili(radius), ceili(radius) + 1):
			if Vector2(dx, dy).length() <= radius:
				_dot(at, x + dx, y + dy, tone)


# ---------------------------------------------------------------- paredes

static func _wall(at: Vector2i, style: String, variant: int) -> void:
	match style:
		"entrada":
			_stone(at, 0, 60, SAND, variant)
			_dado(at, BLUE, GOLD)
			if variant == 3:
				_doorway(at)
				return
			_script(at, 12, 15, 48, variant + 3, [BLUE, INK])
		"colunas":
			_stone(at, 0, 60, SAND, variant)
			_dado(at, BLUE, GOLD)
			_box(at, 0, 13, 32, 1, BLUE)
			for x in [0, 11, 21]:
				_box(at, x, 14, 1, 35, SAND.darkened(.28))
			for column in range(3):
				_script(at, [2, 12, 23][column], 16, 49, variant * 3 + column, [BLUE.darkened(.1), RED, INK])
		"luz":
			_stone(at, 0, 60, PALE.lightened(.18), variant)
			_dado(at, GOLD.darkened(.08), RED)
			if variant == 3:
				_window(at)
			elif variant == 2:
				_sunrise(at)
			else:
				for ray in range(4):
					_box(at, 3 + ray * 8, 14, 1, 30, GOLD.lightened(.12))
					_box(at, 2 + ray * 8, 44, 3, 2, RED)
		"estantes":
			_shelves(at, 11, 60, variant)
		"nomes":
			_box(at, 0, 0, 32, 60, NAVY.lightened(.06))
			for x in range(32):
				for y in range(11, 50):
					if _noise(x, y, variant) > 95:
						_dot(at, x, y, NAVY.lightened(.16))
			_dado(at, GOLD.darkened(.3), GOLD)
			_cartouche(at, 3, 14, variant * 2, variant == 3)
			_cartouche(at, 18, 14, variant * 2 + 1, false)
		"nicho":
			_stone(at, 0, 60, PLASTER.darkened(.22), variant)
			# Obra parada: só o risco do desenhista, em violeta gasto.
			for x in range(0, 32, 4):
				for y in [14, 32, 49]:
					_box(at, x, y, 2, 1, Color("7d6fae"))
			_script(at, 5, 17, 31, variant, [Color("7d6fae")])
			_script(at, 19, 34, 49, variant + 5, [Color("7d6fae")])
			_box(at, 0, 0, 32, 1, PLASTER)
			return
		"registro":
			_stone(at, 0, 60, PLASTER.lightened(.06), variant)
			_dado(at, RED, GOLD)
			_box(at, 0, 12, 32, 8, BLUE)
			for x in range(3):
				_glyph(at, 2 + x * 11, 13, ["pao", "casa", "agua"][(x + variant) % 3], GOLD.lightened(.2))
			for y in range(22, 50, 5):
				_box(at, 0, y, 32, 1, RED.lightened(.18))
				for x in range(4):
					var marks := _noise(x, y, variant) % 5
					for mark in range(marks):
						_box(at, x * 8 + 2 + mark, y + 2, 1, 2 if mark % 2 == 0 else 1, INK)
			for x in [0, 8, 16, 24]:
				_box(at, x, 20, 1, 30, RED.lightened(.18))
		"salao":
			_box(at, 0, 0, 32, 60, RED.darkened(.08))
			for x in range(32):
				for y in range(11, 50):
					if _noise(x, y, variant) > 93:
						_dot(at, x, y, RED.darkened(.2))
			_dado(at, NAVY, GOLD)
			_box(at, 0, 12, 32, 9, NAVY)
			for x in range(4):
				_star(at, 2 + x * 8, 14, GOLD)
			_box(at, 0, 21, 32, 1, GOLD)
			if variant >= 2:
				_art(at, 8, 24, THOTH, {"n": INK.darkened(.3), "w": PALE.lightened(.2), "k": DARK, "b": BLUE.lightened(.1), "g": GOLD, "s": Color("5f3a2a")})
			else:
				_box(at, 6, 24, 20, 24, GOLD.darkened(.1))
				_box(at, 7, 25, 18, 22, PALE)
				_script(at, 8, 26, 47, variant, [INK, BLUE])
				_script(at, 17, 26, 47, variant + 7, [INK, RED])
		"camara":
			_box(at, 0, 0, 32, 60, NAVY)
			for star in range(9):
				_star(at, 1 + star % 3 * 11 + (star / 3 % 2) * 4, 13 + star / 3 * 8, GOLD.lightened(.1) if (star + variant) % 3 else PALE)
			_box(at, 0, 37, 32, 13, GOLD)
			_box(at, 0, 37, 32, 1, GOLD.lightened(.35))
			for x in range(4):
				_glyph(at, 2 + x * 8, 40, "ankh" if (x + variant) % 2 == 0 else "pena", WINE)
			_dado(at, GOLD.darkened(.25), WINE)
	_cornice(at, variant, RED if style in ["luz", "salao"] else BLUE, TEAL if style in ["estantes", "nomes"] else (BLUE if style in ["luz", "salao"] else RED))


## Vão da porta do templo. O pátio é pintado em cinza-claro: life_house_ground.gd (Patio) lhe dá a
## cor da hora.
static func _doorway(at: Vector2i) -> void:
	_cornice(at, 9, BLUE, RED)
	_box(at, 3, 12, 26, 48, GOLD.darkened(.15))
	_box(at, 4, 13, 24, 47, SAND.lightened(.1))
	for y in range(DOORWAY.position.y, DOORWAY.end.y):
		_box(at, DOORWAY.position.x, y, DOORWAY.size.x, 1, Color(.60, .66, .80).lerp(Color.WHITE, floorf((y - DOORWAY.position.y) / 6.0) / 7.0))
	_box(at, 7, 17, 2, 43, Color("4c5561"))


## Janela alta e estreita: a luz entra por uma fresta.
static func _window(at: Vector2i) -> void:
	_box(at, 10, 13, 12, 26, SAND.darkened(.25))
	_box(at, 11, 14, 10, 24, SAND.darkened(.5))
	for y in range(15, 37):
		_box(at, 13, y, 6, 1, Color("f7efcf").lerp(Color("bcd3dc"), (y - 15) / 22.0))
	_box(at, 15, 15, 1, 22, Color("8f8a74"))
	_box(at, 9, 38, 14, 2, PALE.lightened(.4))


## O sol cujos raios terminam em mãos.
static func _sunrise(at: Vector2i) -> void:
	for ray in range(5):
		var foot := 2 + ray * 7
		for y in range(24, 45):
			_dot(at, roundi(lerpf(16.0, foot, (y - 20) / 25.0)), y, GOLD.darkened(.05))
		_box(at, clampi(foot - 1, 0, 29), 45, 3, 2, RED)
	_disc(at, 16, 20, 7.2, RED)
	_disc(at, 16, 20, 6.0, GOLD.lightened(.12))
	_disc(at, 14, 18, 2.0, GOLD.lightened(.4))


## Nichos de madeira com as pontas dos rolos, de `top` a `bottom`.
static func _shelves(at: Vector2i, top: int, bottom: int, variant: int) -> void:
	_box(at, 0, top, 32, bottom - top, WOOD)
	for row in range((bottom - top) / 8):
		var y := top + 1 + row * 8
		for column in range(4):
			var x := column * 8 + 1
			_box(at, x, y, 7, 6, DARK)
			var fill := _noise(column, row, variant + top) % 7
			if fill < 5:
				var tone: Color = [PALE, PLASTER, PALE.darkened(.12)][fill % 3]
				_art(at, x + 1, y + 1, [".###.", "#####", "#####", "#####", ".###."], {"#": tone})
				_dot(at, x + 3, y + 3, INK)
				if fill == 1:
					_box(at, x + 1, y + 3, 2, 1, BLUE)
				elif fill == 4:
					_box(at, x + 1, y + 3, 2, 1, RED)
			elif fill == 5:
				_box(at, x + 1, y + 4, 5, 2, PLASTER.darkened(.2))
		_box(at, 0, y + 6, 32, 1, WOOD.lightened(.16))
	for x in [0, 16]:
		_box(at, x, top, 1, bottom - top, WOOD.darkened(.3))


## Um nome no seu anel de ouro; o raspado guarda só o anel.
static func _cartouche(at: Vector2i, x: int, y: int, seed: int, scraped: bool) -> void:
	_box(at, x + 1, y, 9, 32, GOLD)
	_box(at, x, y + 2, 11, 28, GOLD)
	_box(at, x + 2, y + 2, 7, 28, BLUE.darkened(.25))
	_box(at, x, y + 33, 11, 1, GOLD)
	if scraped:
		_box(at, x + 2, y + 2, 7, 28, PLASTER.darkened(.35))
		for stroke in range(9):
			for step in range(6):
				_dot(at, x + 2 + step, clampi(y + 4 + stroke * 3 - step / 2, y + 2, y + 29), PLASTER.darkened(.12))
	else:
		_script(at, x + 2, y + 4, y + 30, seed, [GOLD.lightened(.25)])


# ---------------------------------------------------------------- muretas e portas

static func _low(at: Vector2i, wooden: bool, variant: int) -> void:
	if wooden:
		_shelves(at, 0, LOW, variant)
		_box(at, 0, LOW - 5, 32, 5, WOOD.darkened(.2))
		return
	for y in range(LOW):
		for x in range(32):
			_dot(at, x, y, PALE.lightened(.10) if _noise(x, y, variant) > 6 else PALE.darkened(.04))
	_box(at, 0, 3, 32, 4, BLUE)
	_box(at, 0, 2, 32, 1, GOLD)
	_box(at, 0, 7, 32, 1, GOLD)
	for x in range(4):
		_box(at, x * 8 + 2, 4, 4, 2, PALE)
	_box(at, 0, 14, 32, 1, PALE.darkened(.14))
	_box(at, 8 + variant % 2 * 16, 8, 1, 6, PALE.darkened(.14))
	_box(at, 0, LOW - 2, 32, 2, PALE.darkened(.35))


static func _door(at: Vector2i, id: String, filled := false) -> void:
	var wide := door_cell(id).size.x
	if id == "nicho":
		_sealed_wall(at, wide)
		return
	var wood := WOOD.lightened(.06) if id in ["luz", "estantes"] else WOOD.darkened(.12)
	for x in range(wide):
		for y in range(DOOR):
			var grain := _noise(x / 2, y / 7, 4)
			_dot(at, x, y, wood.darkened(.3) if x % 8 == 0 else (wood.lightened(.06) if grain < 18 else wood))
	for y in [4, 31]:
		_box(at, 0, y, wide, 7, GOLD.darkened(.12))
		_box(at, 0, y, wide, 1, GOLD.lightened(.25))
		_box(at, 0, y + 6, wide, 1, GOLD.darkened(.45))
		for x in range(3, wide, 8):
			_box(at, x, y + 2, 3, 3, BLUE if id != "salao" else WINE)
	var middle := wide / 2
	_box(at, middle - 1, 0, 2, DOOR, DARK)
	match id:
		"luz":
			_box(at, middle - 8, 12, 16, 17, PALE)
			_art(at, middle - 6, 17, ["............", ".##########.", "############", ".##########.", "...#....#...", "..##....##.."], {"#": BLUE})
		"estantes":
			for x in [6, 20]:
				_box(at, x, 13, 6, 15, wood.darkened(.35))
		"registro":
			for socket in range(3):
				_socket(at + Vector2i(16 + socket * 24, 12), socket, filled)
		"salao":
			_box(at, middle - 18, 13, 36, 16, GOLD)
			_box(at, middle - 17, 14, 34, 14, wood.lightened(.12))
			_box(at, middle - 1, 14, 2, 14, DARK)
		"camara":
			for leaf in [middle - 24, middle + 14]:
				_disc(at, leaf + 5, 21, 7.0, GOLD)
				_glyph(at, leaf + 2, 18, "olho", NAVY)
	if wide > 32:
		# Umbrais de pedra: ficam de pé com a porta aberta.
		for x in [0, wide - 8]:
			_box(at, x, 0, 8, DOOR, PALE.darkened(.08))
			_box(at, x + 1, 5, 6, 1, GOLD)
			_box(at, x + 1, 6, 6, 5, BLUE)
			_box(at, x + 1, 11, 6, 1, GOLD)
			_box(at, x, DOOR - 3, 8, 3, PALE.darkened(.35))


## Um encaixe de 16 × 18: o sol redondo, o rolo deitado e o nome em pé. A forma é a do buraco;
## a placa a preenche com cor clara.
static func _socket(at: Vector2i, socket: int, filled: bool) -> void:
	var rim := GOLD.lightened(.12)
	match socket:
		0:
			_disc(at, 8, 9, 7.4, rim)
			_disc(at, 8, 9, 5.8, DARK)
			if filled:
				_disc(at, 8, 9, 5.8, GOLD.lightened(.55))
				_disc(at, 8, 9, 3.2, RED)
		1:
			_box(at, 0, 4, 16, 10, rim)
			_box(at, 1, 5, 14, 8, DARK)
			if filled:
				_box(at, 1, 5, 14, 8, PALE.lightened(.35))
				_box(at, 1, 11, 14, 2, PALE.darkened(.12))
				_box(at, 7, 5, 2, 8, RED)
				for x in [1, 14]:
					_box(at, x, 5, 1, 8, SAND.darkened(.3))
		2:
			_box(at, 4, 0, 8, 18, rim)
			_box(at, 3, 2, 10, 14, rim)
			_box(at, 5, 2, 6, 14, DARK)
			if filled:
				_box(at, 5, 2, 6, 14, BLUE.lightened(.12))
				for mark in [[6, 4, 4], [7, 8, 2], [6, 12, 4]]:
					_box(at, mark[0], mark[1], mark[2], 2, PALE.lightened(.35))


static func _sealed_wall(at: Vector2i, wide: int) -> void:
	for tile in range(wide / 32):
		var from := at + Vector2i(tile * 32, 0)
		for y in range(DOOR):
			for x in range(32):
				var grain := _noise(x, y, tile)
				_dot(from, x, y, NAVY.lightened(.16) if grain > 95 else NAVY.lightened(.06))
		_box(from, 0, 0, 32, 3, GOLD.darkened(.1))
		_box(from, 0, DOOR - 6, 32, 6, GOLD.darkened(.35))
	# Dois nomes inteiros e, no meio, o reboco raspado.
	for x in [8, 74]:
		_box(at, x, 6, 14, 30, GOLD)
		_box(at, x + 2, 8, 10, 26, BLUE.darkened(.25))
		_script(at, x + 3, 10, 34, x, [GOLD.lightened(.25)])
	_box(at, 36, 6, 24, 31, PLASTER.darkened(.3))
	for stroke in range(8):
		for step in range(18):
			_dot(at, 38 + step + stroke % 3, 11 + stroke * 3 - step / 5, PLASTER.darkened(.08))
	for y in range(6, 37, 3):
		_dot(at, 36, y, Color("9a86e0"))
		_dot(at, 59, y, Color("9a86e0"))


# ---------------------------------------------------------------- colunas

## Coluna de papiro no formato das peças de bairros_3d ({name, image, texture, pivot}).
static func column(name: String) -> Dictionary:
	if _arts.has(name):
		return _arts[name]
	var main := BLUE if name == "coluna_azul" else RED
	var other := RED if name == "coluna_azul" else NAVY.lightened(.1)
	var image := Image.create(42, 104, false, Image.FORMAT_RGBA8)
	var center := 21
	# Base quadrada: losango de 40 × 20 com 5 px de altura.
	for x in range(1, 41):
		var reach := 10.0 - absf(x + .5 - center) * .5
		for y in range(roundi(88 - reach), roundi(88 + reach) + 1):
			image.set_pixel(x, y, PALE.lightened(.04))
		for y in range(roundi(88 + reach), roundi(88 + reach) + 6):
			image.set_pixel(x, y, PALE.darkened(.2 if x < center else .42))
	# Fuste e capitel: a largura muda com a altura, a luz vem da esquerda.
	for y in range(6, 91):
		var half := 8.0
		var tone := PALE
		if y < 12:
			half = 11.0
			tone = SAND.lightened(.12)
		elif y < 28:
			half = lerpf(15.0, 7.5, pow((y - 12) / 16.0, .6))
			tone = main if posmod(y, 2) == 0 or y < 15 else main.lightened(.05)
		elif y < 38:
			half = 7.0
			tone = [GOLD, other, GOLD, main, GOLD][(y - 28) / 2]
		elif y > 80:
			half = 8.0 - (y - 80) * .12
			tone = main if y < 86 else GOLD
		for x in range(center - ceili(half), center + ceili(half)):
			var side := (x + .5 - center) / half
			if absf(side) > 1.0:
				continue
			var drop := roundi((1.0 - side * side) * half * .22)
			var shade := tone
			if y >= 12 and y < 28 and posmod(x - center, 5) == 0:
				shade = GOLD
			if y >= 38 and y <= 80 and posmod(x - center + 1, 5) == 0:
				shade = PALE.darkened(.14)
			shade = shade.lightened(.16) if side < -.35 and side > -.75 else (shade.darkened(.34) if side > .55 else (shade.darkened(.14) if side > .1 else shade))
			image.set_pixel(x, mini(y + drop, 97), shade)
	var saved := _image
	_image = image
	_script(Vector2i.ZERO, center - 6, 44, 80, 5, [main.darkened(.1), INK])
	_image = saved
	_outline(image)
	var used := image.get_used_rect()
	_arts[name] = {"name": name, "image": image, "texture": ImageTexture.create_from_image(image), "pivot": Vector2i(center, used.end.y - 1)}
	return _arts[name]


static func _outline(image: Image) -> void:
	var source := image.duplicate() as Image
	for x in range(image.get_width()):
		for y in range(image.get_height()):
			if source.get_pixel(x, y).a > .5:
				continue
			for near in [Vector2i(x - 1, y), Vector2i(x + 1, y), Vector2i(x, y - 1), Vector2i(x, y + 1)]:
				if Rect2i(Vector2i.ZERO, source.get_size()).has_point(near) and source.get_pixelv(near).a > .5:
					image.set_pixel(x, y, OUTLINE)
					break
