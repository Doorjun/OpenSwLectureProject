extends CanvasLayer

const ItemData = preload("res://Entity/Items/WeaponItemData.gd")
const NORMAL = preload("res://asset/UI/Augments/card_normal.png")
const HOVER = preload("res://asset/UI/Augments/card_hover.png")

var merchant: Node2D
var player: Player
var gold_label: Label
var status: Label
var grid: GridContainer
var _buttons: Array[Button] = []
var _owns_pause := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60

func open(npc: Node2D, customer: Player) -> void:
	merchant = npc
	player = customer
	name = "ShopWindow"
	_build()
	player.gold_changed.connect(_refresh)
	_owns_pause = true
	get_tree().paused = true
	_refresh()

func _style(texture: Texture2D, tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 6.0)
		style.set_content_margin(side, 12.0)
	return style

func _label(text: String, size: int, tint: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _build() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0.02, 0.025, 0.04, 0.94)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	center.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := _label("여행 상인", 36, Color("#ffdb8c"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	gold_label = _label("", 26, Color("#ffd56c"))
	header.add_child(gold_label)
	content.add_child(_label("무기는 즉시 장착 · 기존 무기는 바닥에 드랍 · 증강은 즉시 적용", 18, Color("#bac4d9")))
	grid = GridContainer.new()
	grid.columns = mini(4, merchant.stock.size())
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	content.add_child(grid)
	for index in range(merchant.stock.size()):
		_build_card(index)
	status = _label("상품은 한 번씩 구매할 수 있습니다. 다시 방문해도 재고는 유지됩니다.", 18, Color("#c4ccdd"))
	content.add_child(status)
	var close_button := Button.new()
	close_button.text = "거래 종료 [E / Esc]"
	close_button.custom_minimum_size.y = 46
	close_button.pressed.connect(close)
	content.add_child(close_button)
	close_button.grab_focus()

func _build_card(index: int) -> void:
	var entry: Dictionary = merchant.stock[index]
	var product: Variant = entry.product
	var tint: Color = ItemData.RARITY_COLORS[entry.rarity]
	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.custom_minimum_size = Vector2(250, 270)
	panel.add_theme_stylebox_override("panel", _style(NORMAL, tint))
	grid.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var kind := "무기" if entry.kind == "weapon" else "증강"
	box.add_child(_label("%s · %s" % [ItemData.RARITY_LABELS[entry.rarity], kind], 18, tint))
	if entry.kind == "weapon":
		var image := TextureRect.new()
		image.texture = product.icon
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size.y = 54
		box.add_child(image)
	else:
		var symbol := _label(product.symbol, 38, product.accent)
		symbol.custom_minimum_size.y = 54
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(symbol)
	var title := _label(product.display_name if entry.kind == "weapon" else product.title, 23)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var description := _label("선택한 무기를 장착합니다." if entry.kind == "weapon" else product.description, 17, Color("#c4ccdd"))
	description.custom_minimum_size = Vector2(220, 70)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.max_lines_visible = 3
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.tooltip_text = description.text
	description.mouse_filter = Control.MOUSE_FILTER_PASS
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var button := Button.new()
	button.custom_minimum_size.y = 42
	button.add_theme_stylebox_override("normal", _style(NORMAL, tint))
	button.add_theme_stylebox_override("hover", _style(HOVER, tint))
	button.pressed.connect(_purchase.bind(index))
	box.add_child(button)
	_buttons.append(button)

func _refresh() -> void:
	gold_label.text = "보유 골드  %d" % player.gold
	for index in range(_buttons.size()):
		var entry: Dictionary = merchant.stock[index]
		var unavailable: bool = merchant.unavailable(entry, player)
		_buttons[index].text = "판매 완료" if entry.sold else ("이미 획득" if unavailable else "%d 골드 · 구매" % entry.price)
		_buttons[index].disabled = unavailable or player.gold < entry.price

func _purchase(index: int) -> void:
	status.text = merchant.purchase(index, player)
	_refresh()

func _input(event: InputEvent) -> void:
	if _owns_pause and (event.is_action_pressed("pause") or event.is_action_pressed("pickup_item")):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if not _owns_pause:
		return
	_owns_pause = false
	get_tree().paused = false
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(player) and player.gold_changed.is_connected(_refresh):
		player.gold_changed.disconnect(_refresh)
	if _owns_pause:
		get_tree().paused = false
