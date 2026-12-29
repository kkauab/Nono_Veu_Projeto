extends RefCounted

## O medalhão do nível é o relógio do jogo (ideia do Kauã, 28/12/2026; docs/DIA_E_NOITE.md):
## o sol nasce à direita (leste), passa por cima do número e se põe à esquerda (oeste); a lua
## nasce do lado contrário ao poente e faz o mesmo caminho até o sol voltar. Quadros de
## tools/noite/sol_e_lua.py, que também guarda o sentido. Sem o relógio (-- --sem-dia-noite)
## vale o sol fixo de antes. Número do nível e anel de XP não mudam.

const SHEET := "res://assets/ui/icones_v1/hud/sol_lua.png"
## Um quadro a cada 15 minutos do Porto, a partir da meia-noite.
const FRAMES := 96
const COLUMNS := 12
const SIDE := 64
static var _sheet: Texture2D


static func frame(hour: float) -> int:
	return posmod(int(hour * FRAMES / 24.0), FRAMES)


static func region(index: int) -> Rect2i:
	return Rect2i((index % COLUMNS) * SIDE, (index / COLUMNS) * SIDE, SIDE, SIDE)


## Desenha a face na hora do Porto; falso quando o HUD deve usar o sol fixo.
static func draw(hud: Control, box: Rect2) -> bool:
	var clock: Variant = hud.game.get("day_night") if hud.game != null else null
	if clock == null or not is_instance_valid(clock):
		return false
	if _sheet == null:
		_sheet = load(SHEET) if ResourceLoader.exists(SHEET) else null
	if _sheet == null:
		return false
	hud.draw_texture_rect_region(_sheet, box, Rect2(region(frame(clock.hour))))
	return true
