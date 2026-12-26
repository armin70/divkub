extends CanvasLayer

## Read-only hero skill inspection for both sides, on 0.45s press-and-hold.
## The ONLY ability shown is the active ability in HeroDefinition.
## The owner can activate it using the existing MatchController3D handler.
## No old tutorial, no new combat logic, no meta/second/third skills.

var _card: CardInstance
var _controller: Node
var _shield: Button
var _portrait: TextureRect
var _title: Label
var _description: Label
var _cost: Label
var _activate: Button
var _status: Label

func _ready() -> void:
	layer = 150 # Above Rostam tutorial's CanvasLayer(100).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func show_hero(card: CardInstance, card_view: Node3D) -> void:
	if card == null or not card.is_hero() or card.get_hero_definition() == null:
		return
	_card = card
	_controller = _get_match_controller()
	# A hold shares its initial press with the drag handler. Cancel the drag
	# first, or releasing after inspection could place/move the Hero.
	if card_view != null and _controller != null and _controller.get("dragged_card") == card_view:
		if card_view.has_method("return_home"):
			card_view.call("return_home")
		_controller.set("dragged_card", null)
		_controller.set("pointer_has_dragged", false)
		if _controller.has_method("_clear_drop_highlight"):
			_controller.call("_clear_drop_highlight")
	var definition: HeroDefinition = card.get_hero_definition()
	var info: Dictionary = _ability_text(definition)
	_title.text = "%s — %s" % [definition.display_name, info.get("title", definition.active_title)]
	_description.text = String(info.get("description", definition.active_description))
	_cost.text = "هزینه توانایی اولیه: %d مانا" % definition.active_mana_cost
	_portrait.texture = definition.front_texture
	_status.text = ""
	visible = true
	_update_activate_state()
	# The tutorial will advance ONLY when the actual Hero is held, not when
	# its speech bubble is clicked. This callback is optional in other modes.
	_notify_tutorial("notify_hero_ability_opened")
	print("[HeroFirstAbility] OPEN | %s" % definition.display_name)

func _ability_text(hero: HeroDefinition) -> Dictionary:
	match hero.hero_kind:
		HeroDefinition.HeroKind.ROSTAM:
			return {
				"title": "خشم",
				"description": "این نوبت رستم دو بار حمله می‌کند. نوبت بعد خسته می‌شود و می‌خوابد؛ بردهای او به مساوی تبدیل می‌شوند."
			}
		HeroDefinition.HeroKind.TAHMINEH:
			return {
				"title": "سپر و قفل",
				"description": "تهمینه یک سپر می‌گیرد. تا پایان همین نوبت ریشه‌گیر می‌شود و نمی‌تواند جابه‌جا شود یا نوع سنگ، کاغذ، قیچی خود را تغییر بدهد."
			}
		HeroDefinition.HeroKind.AFRASIAB:
			return {
				"title": "تلهٔ سم",
				"description": "اگر افراسیاب این نوبت به قهرمان حریف ببازد، دو کارت سم به دستهٔ کشیدن حریف اضافه می‌شود. سم باقی‌مانده در دست به قهرمان آسیب می‌زند و بازی‌کردن سم ۴ مانا هزینه دارد."
			}
	return {"title": hero.active_title, "description": hero.active_description}

func _get_match_controller() -> Node:
	var matches: Array[Node] = get_tree().get_nodes_in_group("match_controller")
	for match_node: Node in matches:
		if is_instance_valid(match_node) and match_node.get("engine") != null:
			return match_node
	return null

func _update_activate_state() -> void:
	_activate.disabled = true
	if _controller == null or _card == null:
		_status.text = "بازی هنوز آماده نیست."
		return
	if _card.owner_id != int(_controller.get("local_player_id")):
		_status.text = "این کارت حریف است؛ توانایی فقط نمایش داده می‌شود."
		return
	var engine: MatchEngine = _controller.get("engine") as MatchEngine
	if engine == null or not engine.can_activate_hero_active(_card.owner_id):
		_status.text = "در این لحظه امکان فعال‌سازی نیست (مانا، نوبت یا وضعیت قهرمان)."
		return
	_activate.disabled = false
	_activate.text = "فعال‌کردن توانایی اولیه"

func _on_activate() -> void:
	if _controller == null or _card == null:
		return
	if _card.owner_id != int(_controller.get("local_player_id")):
		return
	var engine: MatchEngine = _controller.get("engine") as MatchEngine
	if engine == null or not engine.can_activate_hero_active(_card.owner_id):
		_update_activate_state()
		return
	# The real gameplay handler handles offline and online correctly and
	# keeps effects, mana consumption, shields, poison and Rage unchanged.
	_controller.call("_on_hero_active_power_requested")
	var state: MatchState = _controller.get("state") as MatchState
	if state != null and _card.hero_active_used_turn == state.turn_number:
		print("[HeroFirstAbility] ACTIVATED | " + str(_card.definition.card_id))
		_notify_tutorial("notify_hero_ability_activated")
		hide_popup()
	else:
		_status.text = "فعال‌سازی انجام نشد؛ وضعیت بازی را بررسی کن."
		_update_activate_state()

func _notify_tutorial(method: String) -> void:
	if _controller == null:
		return
	var tutorial: Variant = _controller.get("tutorial_controller")
	if tutorial is Node and is_instance_valid(tutorial) and tutorial.has_method(method):
		tutorial.call(method, _card)

func hide_popup() -> void:
	visible = false
	_card = null

func _build_ui() -> void:
	var root := Control.new()
	root.name = "FirstAbilityRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)

	_shield = Button.new()
	_shield.name = "CloseOnBackdrop"
	_shield.text = ""
	_shield.focus_mode = Control.FOCUS_NONE
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	var black := StyleBoxFlat.new()
	black.bg_color = Color(0.0, 0.0, 0.0, 0.75)
	for theme_name in ["normal", "hover", "pressed"]:
		_shield.add_theme_stylebox_override(theme_name, black)
	_shield.pressed.connect(hide_popup)
	root.add_child(_shield)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(510, 325)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.95, 0.91, 1)
	style.border_color = Color(0.46, 0.40, 0.27, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 16)
	column.add_child(heading)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(94, 110)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(_portrait)

	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_direction = Control.TEXT_DIRECTION_RTL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(0.16, 0.13, 0.10))
	heading.add_child(_title)

	_description = Label.new()
	_description.custom_minimum_size = Vector2(460, 92)
	_description.text_direction = Control.TEXT_DIRECTION_RTL
	_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.add_theme_font_size_override("font_size", 18)
	_description.add_theme_color_override("font_color", Color(0.14, 0.12, 0.10))
	column.add_child(_description)

	_cost = Label.new()
	_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cost.text_direction = Control.TEXT_DIRECTION_RTL
	_cost.add_theme_font_size_override("font_size", 18)
	_cost.add_theme_color_override("font_color", Color(0.15, 0.12, 0.10))
	column.add_child(_cost)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.text_direction = Control.TEXT_DIRECTION_RTL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 15)
	_status.add_theme_color_override("font_color", Color(0.49, 0.16, 0.12))
	column.add_child(_status)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)

	_activate = Button.new()
	_activate.text = "فعال‌کردن توانایی اولیه"
	_activate.custom_minimum_size = Vector2(310, 52)
	_activate.add_theme_font_size_override("font_size", 20)
	_activate.pressed.connect(_on_activate)
	actions.add_child(_activate)

	var close := Button.new()
	close.text = "بستن"
	close.custom_minimum_size = Vector2(110, 52)
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(hide_popup)
	actions.add_child(close)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		hide_popup()
		get_viewport().set_input_as_handled()
