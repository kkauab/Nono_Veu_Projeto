extends RefCounted
## Carta das Margens do caderno v2 (16/12/2026). A base (terra, costa, mar, colinas) vem pronta de
## assets/ui/caderno_v2 (tools/caderno_v2/gerar_carta_base.py); aqui entram só as salas que Senu
## conhece, desenhadas em pixel por cima: chão de papel com a textura do tema, motivos espalhados,
## contorno de tinta tremido e o símbolo próprio de cada sala. A sala atual leva hachura vermelha.
## Salas sabidas pelo mapa da loja e ainda não visitadas aparecem só como contorno tracejado.

const Layout = preload("res://scripts/world/port_layout.gd")
const BASES := {"pagina": "res://assets/ui/caderno_v2/carta_base_pagina.png", "rolo": "res://assets/ui/caderno_v2/carta_base_rolo.png"}
const PROJECTION := "res://assets/ui/caderno_v2/carta_projecao.json"
const INK := Color("3a2a1c")
const INK2 := Color("6b5338")
const FLOOR := Color("e4d3ab")
const SEAL := Color("b5654a")
const SEAL2 := Color("8a3324")
const CURRENT_FLOOR := Color("e8c8a8")
const TEXTURE_INK := {"mosaic": Color("c99868"), "wood": Color("b89a70"), "sand": Color("c8a060"), "stone": Color("c4b494"),
	"crypt": Color("8a7f86"), "garden": Color("8aa05c"), "aqueduct": Color("8ab0c0"), "arena": Color("c8a060")}
const MOTIF_INK := {"k": Color("3a2a1c"), "m": Color("6b5338"), "g": Color("8aa05c"), "G": Color("4f6a34"), "b": Color("6f9ab0"), "B": Color("4f7d98"),
	"o": Color("c8a060"), "O": Color("a87a3a"), "s": Color("a09a94"), "S": Color("6a6460"), "w": Color("b08050"), "W": Color("7a5232"), "r": Color("b5503a"), "t": Color("6f9a92")}
const MOTIFS := {"garden": [".gg.", "gGgg", "ggGg", ".m.."], "crypt": [".SS.", "SssS", "SssS", "SSSS"], "sand": ["..O...", ".OoO..", "OoooO."],
	"wood": ["WwWwW", "wwwww", "W...W"], "stone": ["mmmmm", "m.m.m", "mmmmm"], "aqueduct": ["bb.bb", ".BBB."], "mosaic": ["..o..", ".oto.", "otOto", ".oto.", "..o.."],
	"arena": ["rr.", "rrr", "k..", "k.."], "isle": [".G.G.", "GgGgG", "..m..", "..m.."]}
## Símbolo de cada sala (9 × 9). "." é transparente.
const SPRITE_INK := {"k": Color("3a2a1c"), "m": Color("6b5338"), "p": Color("efe2c0"), "g": Color("7f9a4c"), "G": Color("4f6a34"), "b": Color("6f9ab0"), "B": Color("3f6a80"), "r": Color("b5503a"), "R": Color("7a2a1c"), "o": Color("d09a3c"), "y": Color("f0c850"), "w": Color("a87a4a"), "W": Color("7a5232"), "s": Color("9a9490"), "S": Color("6a6460"), "c": Color("c87a40"), "t": Color("e8d6a8")}
const SPRITES := {
	"hub": ["....o....", "...kok...", "...kok...", "...kmk...", "...kmk...", "...kmk...", "..kkmkk..", ".kmmmmmk.", "kkkkkkkkk"],
	"p1": ["....k....", "....kp...", "....kpp..", "....kppp.", "....k....", "wwwwwwwww", ".WwwwwwW.", "bbbbbbbbb", ".b.b.b.b."],
	"market": [".........", "rprprprpr", "rprprprpr", ".k.....k.", ".k.oow.k.", ".kwwwwwk.", ".k.....k.", "kkkkkkkkk", "........."],
	"p2": [".........", "...www...", "..wWwWw..", "..wwwww..", "wwwk.wwww", "wWwk.wWww", "wwwk.wwww", "kkkkkkkkk", "........."],
	"bridge": [".........", ".........", "kkkkkkkkk", "wWwWwWwWw", "w.......w", "w..bbb..w", "wbbbbbbbw", "bbbbbbbbb", ".b..b..b."],
	"p3": ["....k....", "...kok...", "..k.o.k..", ".kooroook", "kor.r.rok", ".kooroook", "..k.o.k..", "...kok...", "....k...."],
	"secret": ["....y....", "...yoy...", "....k....", "...kpk...", "...kpk...", "...kpk...", "mmmmmmmmm", "mpppppppm", "mmmmmmmmm"],
	"lower_dock": [".........", "....k....", "...kwp...", "..kkwpp..", "....k....", "wwwwwwwww", "W.W.W.W.W", "bbbbbbbbb", ".bb..bb.."],
	"copper_dock": ["....k....", "....kc...", "....kcc..", "....kccc.", "....k....", "wwwwwwwww", ".WwwwwwW.", "bbbbbbbbb", ".b.b.b.b."],
	"garden": ["..GgG....", ".GgggG...", "GgGgGgGgG", "..kGggggG", "..k.Gggg.", "..k...k..", "bbkbbbkbb", ".bbbbbbb.", "b..b..b.."],
	"p4": ["....rr...", "....rrr..", "....k....", "..kkkkk..", "..kmkmk..", "..kmmmk..", "..kmkmk..", "..kmmmk..", "kkkkkkkkk"],
	"b1": ["r.......r", "kr.....rk", ".kr...rk.", "..kr.rk..", "...krk...", "..rk.kr..", ".W.....W.", "W.......W", "........."],
	"a02": ["..kkkkk..", ".kpppppk.", "kppppppk.", "kpkppkpk.", "kppppppk.", ".kpkpkk..", "..kpppk..", "...kkk...", "........."],
	"aqueduct": ["kkkkkkkkk", "bbbbbbbbb", "kkkkkkkkk", "k..k..k..", "k..k..k..", "kbbkbbkbb", "kbbkbbkbb", "kkkkkkkkk", "........."],
	"pilgrim": ["....k....", "...kok...", "..kooom..", ".koooomm.", "kooookmmk", "kook.kmmk", ".........", "..o.o.o..", "........."],
	"bellcourt": ["....k....", "...kok...", "..kooom..", "..kooom..", ".koooomm.", ".koooomm.", "kkkkkkkkk", "....k....", "........."],
	"archive": ["kkkkkkkkk", "krkbkwkgk", "krkbkwkgk", "kkkkkkkkk", "kwkrkgkbk", "kwkrkgkbk", "kkkkkkkkk", ".........", "........."],
	"scriptorium": ["........k", ".......k.", "......kp.", ".....kp..", "....kp...", "...kp....", "kkkk.....", "kpppppppk", "kkkkkkkkk"],
	"caravan": [".........", "..ppppp..", ".ppppppp.", ".pkpkpkp.", "wwwwwwwww", "wWwwwwwWw", ".kk...kk.", ".kk...kk.", "........."],
	"kilns": ["...y.y...", "..yrory..", "..rorrr..", "kkkkkkkkk", "kSsSsSsSk", "kSkkkkSsk", "kSkrrkSsk", "kSkrrkSsk", "kkkkkkkkk"],
	"salt_road": [".........", "...p.....", "..ppp..p.", ".ppppp.pp", ".........", "m.m.m.m.m", ".........", "m.m.m.m.m", "........."],
	"beacon": ["y...y...y", ".y.kkk.y.", "...kyk...", "..kkkkk..", "...kpk...", "...kmk...", "..kkpk...", "..kmpk...", "kkkkkkkkk"],
	"oracle": ["....y....", "....y....", "..yyoyy..", "....y....", "...kkk...", "..kbbbk..", ".kbbbbbk.", "kkkkkkkkk", "k.k.k.k.k"],
	"reservoir": [".kkkkkkk.", "kbbbbbbbk", "kbBbbbBbk", "kbbbBbbbk", "kbBbbbBbk", "kbbbbbbbk", ".kkkkkkk.", ".........", "........."],
	"cistern": ["...kkk...", "..k...k..", "..k...k..", "..kkkkk..", ".kpbbbpk.", ".kbbbbbk.", ".kpbbbpk.", "..kkkkk..", "........."],
	"sluice": ["kk.kk.kk.", "kk.kk.kk.", "kSbkSbkSb", "kSbkSbkSb", "kSbkSbkSb", "bbbbbbbbb", ".b.b.b.b.", "bbbbbbbbb", "........."],
	"buried": [".........", "....k....", "...kok...", "..kooom..", ".koooomm.", "tttttttt.", "ttmtttmtt", "ttttttttt", "........."],
	"echo_descent": ["kkkkkkkkk", "k.......k", "kkkkkkk.k", "......k.k", "kkkkk.k.k", "....k.k.k", "kkk.k.k.k", "..k.k.k.k", "........."],
	"echo_gallery": [".kkkkkkk.", "k.......k", "k.kkkkk.k", "k.k...k.k", "k.k.k.k.k", "k.k.kkk.k", "k.k.....k", "k.kkkkkkk", "........."],
	"isle": ["..GgG....", ".GgGgG...", "..GkG..W.", "...k..WWW", "...k.WWW.", "...k..kk.", "...k..k.k", ".........", "........."],
	"cloister": ["kkkkkkkkk", ".k.k.k.k.", "kpkpkpkpk", "kpkpkpkpk", "kpkpkpkpk", "kpkpkpkpk", "kpkpkpkpk", "kkkkkkkkk", "........."]
}
static var _projection := {}
static var _bases := {}

static func projection(tag: String) -> Dictionary:
	if _projection.is_empty():
		_projection = JSON.parse_string(FileAccess.get_file_as_string(PROJECTION))
	return _projection.get(tag, {})

## Ponto do mapa de salas (tiles) → pixel da carta.
static func project(tag: String, tile: Vector2) -> Vector2:
	var p := projection(tag)
	var u := tile.x - tile.y
	var v := (tile.x + tile.y) * float(p["SQ"])
	return Vector2(float(p["ox"]) + (u - float(p["U0"])) * float(p["sc"]), float(p["oy"]) + (v - float(p["V0"])) * float(p["sc"]))

static func corners(room: Dictionary) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if room.has("outline"):
		for point in room["outline"]: result.append(point)
	else:
		var rect: Rect2i = room["rect"]
		result.assign([Vector2(rect.position), Vector2(rect.end.x, rect.position.y), Vector2(rect.end), Vector2(rect.position.x, rect.end.y)])
	return result

static func polygon(tag: String, room: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in corners(room): result.append(project(tag, point))
	return result

static func _base(tag: String) -> Image:
	if not _bases.has(tag):
		var image := (load(BASES[tag]) as Texture2D).get_image()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		_bases[tag] = image
	return _bases[tag]

static func _put(image: Image, x: float, y: float, color: Color) -> void:
	var px := roundi(x)
	var py := roundi(y)
	if px >= 0 and py >= 0 and px < image.get_width() and py < image.get_height(): image.set_pixel(px, py, color)

static func _textured(theme: String, x: int, y: int) -> bool:
	match theme:
		"mosaic": return posmod(x + y, 6) == 0 and posmod(x - y, 6) == 0
		"wood": return posmod(y, 4) == 0 and posmod(x, 7) != 0
		"sand", "arena": return posmod(x * 7 + y * 13, 17) == 0
		"stone": return posmod(y, 4) == 0
		"crypt": return posmod(x * 5 + y * 11, 13) == 0
		"garden": return posmod(x * 3 + y * 7, 9) == 0
		"aqueduct": return posmod(y, 3) == 0 and posmod(x + y, 5) < 3
	return false

static func _draw_rows(image: Image, rows: Array, palette: Dictionary, at: Vector2i, scale := 1) -> void:
	for j in range(rows.size()):
		var row: String = rows[j]
		for i in range(row.length()):
			var key := row[i]
			if key == ".": continue
			for a in range(scale):
				for b in range(scale): _put(image, at.x + i * scale + a, at.y + j * scale + b, palette[key])

## Desenha a carta com as salas conhecidas. Devolve {"texture", "labels": {id: {x, y, n, label, w, h, current}}}.
## `known`: ids visitados; `hinted`: ids só sabidos (contorno tracejado); `current`: sala de Senu.
static func render(tag: String, known: Array, hinted: Array, current: String) -> Dictionary:
	var image: Image = _base(tag).duplicate()
	var labels := {}
	for index in range(Layout.ROOMS.size()):
		var room: Dictionary = Layout.ROOMS[index]
		var id: String = room["id"]
		var poly := polygon(tag, room)
		if id in hinted and id not in known:
			_dashed_outline(image, poly)
			continue
		if id not in known: continue
		var bounds := Rect2(poly[0], Vector2.ZERO)
		for point in poly: bounds = bounds.expand(point)
		var island := room.has("outline")
		var here := id == current
		var theme := str(room.get("theme", "stone"))
		for y in range(floori(bounds.position.y), ceili(bounds.end.y) + 1):
			for x in range(floori(bounds.position.x), ceili(bounds.end.x) + 1):
				if not Geometry2D.is_point_in_polygon(Vector2(x + .5, y + .5), poly): continue
				var color := FLOOR
				if here: color = SEAL if posmod(x + y, 3) == 0 else CURRENT_FLOOR
				elif island: color = Color("4f6a34") if posmod(x * 5 + y * 3, 13) == 0 else (INK2 if posmod(x + y * 2, 9) == 0 else FLOOR)
				elif _textured(theme, x, y): color = TEXTURE_INK.get(theme, INK2)
				_put(image, x, y, color)
		var center := Vector2.ZERO
		for point in poly: center += point
		center /= poly.size()
		var big := tag == "rolo" and bounds.size.y > 35.0
		var label_y := center.y + (12.0 if big else (5.0 if tag == "pagina" else 7.0))
		# Motivos do tema espalhados pelo chão, longe do símbolo e do nome.
		var motif: Array = MOTIFS.get("isle" if island else theme, [])
		if not motif.is_empty() and not here:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(id + tag)
			var step := 6 if tag == "pagina" else 7
			var gy := floori(bounds.position.y) + 3
			while gy < bounds.end.y - 3:
				var gx := floori(bounds.position.x) + 3 + posmod(floori(float(gy) / step), 2) * (step >> 1)
				while gx < bounds.end.x - 3:
					var clear := true
					if absf(gx - center.x) < (13.0 if big else 9.0) and gy > center.y - (23.0 if big else 14.0) and gy < label_y + 5.0: clear = false
					if absf(gy - label_y) < 6.0 and absf(gx - center.x) < (38.0 if tag == "rolo" else 12.0): clear = false
					for corner in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
						if not Geometry2D.is_point_in_polygon(Vector2(gx, gy) + corner, poly): clear = false
					if clear and rng.randf() >= .25:
						_draw_rows(image, motif, MOTIF_INK, Vector2i(gx - (str(motif[0]).length() >> 1), gy - (motif.size() >> 1)))
					gx += step + 2
				gy += step
		# Contorno de tinta, tremido, passando um pouco das quinas (nas ilhas, rente).
		var edge := SEAL2 if here else INK
		for i in range(poly.size()):
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
			var extra := 0 if island else 2
			for k in range(-extra, n + extra + 1):
				var t := float(k) / n
				var wobble := .5 * sin(k * .9 + i) * .3
				_put(image, a.x + (b.x - a.x) * t + wobble, a.y + (b.y - a.y) * t + wobble, edge)
		if SPRITES.has(id):
			if big: _draw_rows(image, SPRITES[id], SPRITE_INK, Vector2i(int(center.x) - 9, int(center.y) - 21), 2)
			else: _draw_rows(image, SPRITES[id], SPRITE_INK, Vector2i(int(center.x) - 4, int(center.y) - (11 if tag == "pagina" else 12)))
		labels[id] = {"x": center.x, "y": label_y, "n": index + 1, "label": str(room.get("label", room["name"])), "name": str(room["name"]),
			"w": bounds.size.x, "h": bounds.size.y, "current": here}
	return {"texture": ImageTexture.create_from_image(image), "labels": labels, "size": Vector2(image.get_width(), image.get_height())}

static func _dashed_outline(image: Image, poly: PackedVector2Array) -> void:
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
		for k in range(n + 1):
			if posmod(k, 4) < 2: _put(image, lerpf(a.x, b.x, float(k) / n), lerpf(a.y, b.y, float(k) / n), INK2)
