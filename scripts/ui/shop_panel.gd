extends RefCounted

## Painel de loja do HUD v6 (overlay "shop"). Monta e desenha com os ajudantes do
## próprio HUD (_label, _button, _frame, _text); as regras ficam em shop_catalog.gd.

const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Inventory = preload("res://scripts/ui/inventory_book_page.gd")
const InventoryCatalog = preload("res://scripts/economy/inventory_catalog.gd")
const FIRST_ROW := 182.0
const ROW_STEP := 88.0
const ROW_HEIGHT := 80.0
const WARN := Color("d9ad8a")
## Com o ícone v1 do item (15/12/2026), o texto da linha começa depois dele.
const TEXT_X := 156.0
const ICON_CENTER := Vector2(120, 40)

static func item_icon(id: String) -> Texture2D:
	return Inventory.icon_texture(str(InventoryCatalog.ITEM_ICONS.get(id, id)))

static func build(hud: Control, game: Node) -> void:
	var data: Dictionary = game.store.data
	if game.has_method("talk_to_resident"):
		hud._button("Conversar · missão", Rect2(86, 449, 242, 32), func():
			game.talk_to_resident(str(Shop.PAGE_OWNER.get(hud.shop_id, hud.shop_id))), "dialog", "", true)
	# Lojas com mais de uma página (fase 4: os glifos de Nakht).
	if Shop.PAGES.has(hud.shop_id):
		var link: Array = Shop.PAGES[hud.shop_id]
		var page_button: Button = hud._button(str(link[1]), Rect2(650, 449, 204, 32), func():
			hud.shop_id = str(link[0])
			hud._build_controls(), "diamond", "", true)
		page_button.name = "ShopPage"
	hud._label(hud.shop_greeting, Rect2(86, 130, 560, 48), 15, hud.MUTED)
	var items: Array = Shop.SHOPS.get(hud.shop_id, [])
	for index in range(items.size()):
		var id: String = items[index]
		var item: Dictionary = Shop.ITEMS[id]
		var top := FIRST_ROW + index * ROW_STEP
		var text_x := TEXT_X if item_icon(id) != null else 106.0
		hud._label(item["description"], Rect2(text_x, top + 32, 626 - text_x, 44), 14, hud.MUTED)
		var blocker := Shop.blocker(data, id)
		var caption := "Esgotado" if blocker == "Esgotado" else "Comprar · %d" % int(item["price"])
		var button: Button = hud._button(caption, Rect2(650, top + 16, 204, 40), func():
			game.buy_item(id)
			hud._build_controls(), "diamond", "", true)
		button.disabled = blocker != ""
		if blocker != "" and blocker != "Esgotado":
			hud._label(blocker, Rect2(650, top + 58, 220, 20), 13, WARN)

static func draw(hud: Control, game: Node) -> void:
	var data: Dictionary = game.store.data
	if not hud._pixel_icon("obolo", Vector2(714, 146), 10.5):
		hud.draw_circle(Vector2(714, 146), 6, hud.LOOT_COIN.darkened(.35))
		hud.draw_circle(Vector2(714, 146), 4, hud.LOOT_COIN)
	hud._text("%d %s" % [Economy.coins(data), Economy.CURRENCY], Vector2(728, 152), 17, hud.LOOT_COIN)
	var items: Array = Shop.SHOPS.get(hud.shop_id, [])
	for index in range(items.size()):
		var id: String = items[index]
		var item: Dictionary = Shop.ITEMS[id]
		var top := FIRST_ROW + index * ROW_STEP
		hud._frame(Rect2(86, top, 788, ROW_HEIGHT), true, .65)
		var icon := item_icon(id)
		if icon != null: hud._pixel_texture(icon, Vector2(0, top) + ICON_CENTER, 48)
		var text_x := TEXT_X if icon != null else 106.0
		hud._fit_text(item["name"], Vector2(text_x, top + 26), 556 - text_x, 20, hud.IVORY, true)
		hud._text("%d/%d" % [Shop.owned(data, id), int(item["limit"])], Vector2(580, top + 26), 14, hud.GOLD)
