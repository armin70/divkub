extends CanvasLayer

## One inspector for both revealed heroes. Read loadouts from this match only.
const Skills = preload("res://meta/champion_skill_catalog.gd")
const MenuArt = preload("res://ui/menu/menu_skin.gd")
var _tabs: HBoxContainer
var _selected_id := ""
var _hero_key := ""
var _equipped: Array[String] = []
var _buttons: Dictionary = {}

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
	if not is_instance_valid(card_view) or not card_view.get("is_face_up"):
		return
	if card == null or not card.is_hero() or card.get_hero_definition() == null:
		return
	_card = card
	_controller = _get_match_controller()
	if _controller == null:
		return
	var engine: MatchEngine = _controller.get("engine")
	var player := engine.state.get_player(card.owner_id)
	if player == null or player.hero != card:
		return
	_hero_key = RPSMeta.champion_id_from_hero(card.get_hero_definition())
	_equipped.assign(player.meta_skills)
	if not _controller.tree_exiting.is_connected(hide_popup):
		_controller.tree_exiting.connect(hide_popup, CONNECT_ONE_SHOT)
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
	_portrait.texture = definition.front_texture
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_add_skill("", definition.front_texture)
	for equipped in [true, false]:
		for skill in Skills.get_skills(_hero_key):
			var id := String(skill.id)
			if _equipped.has(id) == equipped:
				_add_skill(id, load("res://assets/menu/champions/skills/%s_normal.png" % id))
	visible = true
	_select_skill("")
	# The tutorial will advance ONLY when the actual Hero is held, not when
	# its speech bubble is clicked. This callback is optional in other modes.
	_notify_tutorial("notify_hero_ability_opened")
	print("[HeroFirstAbility] OPEN | %s" % definition.display_name)

func _add_skill(id: String, icon: Texture2D) -> void:
	var button := Button.new()
	button.name = id if id != "" else "Primary"
	button.icon = icon
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = true
	button.custom_minimum_size = Vector2(124, 146)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_constant_override("icon_max_width", 94)
	button.add_theme_font_size_override("font_size", 22)
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = Color("144658")
	highlight.border_color = Color("73e7e0")
	highlight.set_border_width_all(3)
	highlight.set_corner_radius_all(10)
	button.add_theme_stylebox_override("pressed", highlight)
	button.add_theme_stylebox_override("hover_pressed", highlight)
	button.toggle_mode = true
	button.pressed.connect(_select_skill.bind(id))
	_tabs.add_child(button)
	_buttons[id] = button
	if id == "":
		button.text = "اصلی"
	elif _equipped.has(id):
		button.text = "مجهز"
		button.add_theme_color_override("font_color", Color("73e7e0"))
	else:
		button.text = "معرفی"

func _select_skill(id: String) -> void:
	if _card == null:
		return
	_selected_id = id
	for key in _buttons:
		var button: Button = _buttons[key]
		button.set_pressed_no_signal(key == id)
		button.self_modulate = Color.WHITE if key == id or key == "" or _equipped.has(key) else Color("acabb9")
	var hero := _card.get_hero_definition()
	var side := "قهرمان من" if _card.owner_id == _controller.get("local_player_id") else "قهرمان حریف"
	var info := _ability_text(hero)
	var title := String(info.title)
	_description.text = String(info.description)
	_cost.text = "توانایی اصلی  •  %d مانا" % hero.active_mana_cost
	_activate.visible = true
	_activate.text = "فعال‌کردن توانایی اولیه"
	if id != "":
		var skill := Skills.get_skill(_hero_key, id)
		title = Skills.NAMES_FA[id]
		_description.text = Skills.DESCRIPTIONS_FA[id]
		var kind := "فعال  •  %d مانا" % Skills.ACTIVE_MANA_COST if skill.active else "خودکار"
		_cost.text = "سطح %d  •  %s" % [skill.level, kind]
		_activate.visible = skill.active and _equipped.has(id)
		_activate.text = "فعال‌کردن مهارت"
	_title.text = "%s  /  %s  —  %s" % [side, Skills.HERO_NAMES.get(_hero_key, hero.display_name), title]
	_update_activate_state()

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
	if not is_instance_valid(_controller) or _card == null:
		_activate.disabled = true
		return
	var enemy: bool = _card.owner_id != _controller.get("local_player_id")
	if enemy:
		_activate.hide()
	if not _activate.visible:
		_activate.disabled = true
	if _selected_id != "" and not _equipped.has(_selected_id):
		_status.text = "فقط برای آشنایی با مهارت است. در این مسابقه مجهز نیست."
		return
	if enemy:
		_status.text = "مهارت‌های حریف فقط قابل مشاهده‌اند."
		return
	if not _activate.visible:
		_status.text = "این مهارت به‌صورت خودکار عمل می‌کند."
		return
	var engine: MatchEngine = _controller.get("engine")
	var allowed := engine.can_activate_hero_active(_card.owner_id)
	if _selected_id != "":
		allowed = not _controller.get("online_mode") and engine.can_activate_meta_skill(_card.owner_id, _selected_id)
	_activate.disabled = not allowed or _controller.get("interaction_locked") or _controller.is_showcasing_ability()
	_status.text = "در حال حاضر شرایط استفاده از این توانایی را نداری." if _activate.disabled else ""

func _process(_delta: float) -> void:
	if visible and _card != null and _activate.visible:
		_update_activate_state()

func _on_activate() -> void:
	_update_activate_state()
	if _activate.disabled or not _activate.visible:
		return
	if _selected_id != "":
		_controller.call("_on_meta_skill_requested", _selected_id)
		hide_popup()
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
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1060, 620)
	panel.theme = Theme.new()
	panel.theme.default_font = MenuArt.FONT
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color("202033")
	style.border_color = Color("e2be75")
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
	_title.add_theme_font_size_override("font_size", 38)
	_title.add_theme_color_override("font_color", Color("f6d79a"))
	heading.add_child(_title)

	_tabs = HBoxContainer.new()
	_tabs.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_tabs.add_theme_constant_override("separation", 10)
	column.add_child(_tabs)

	_description = Label.new()
	_description.custom_minimum_size = Vector2(1000, 112)
	_description.text_direction = Control.TEXT_DIRECTION_RTL
	_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.add_theme_font_size_override("font_size", 29)
	_description.add_theme_color_override("font_color", Color("f0e5d7"))
	column.add_child(_description)

	_cost = Label.new()
	_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cost.text_direction = Control.TEXT_DIRECTION_RTL
	_cost.add_theme_font_size_override("font_size", 29)
	_cost.add_theme_color_override("font_color", Color("73e7e0"))
	column.add_child(_cost)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.text_direction = Control.TEXT_DIRECTION_RTL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 25)
	_status.add_theme_color_override("font_color", Color("d4c9e6"))
	column.add_child(_status)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)

	_activate = Button.new()
	_activate.text = "فعال‌کردن توانایی اولیه"
	_activate.custom_minimum_size = Vector2(330, 68)
	_activate.add_theme_font_size_override("font_size", 28)
	_activate.pressed.connect(_on_activate)
	actions.add_child(_activate)

	var close := Button.new()
	close.text = "بستن"
	close.custom_minimum_size = Vector2(170, 68)
	close.add_theme_font_size_override("font_size", 29)
	close.pressed.connect(hide_popup)
	actions.add_child(close)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		hide_popup()
		get_viewport().set_input_as_handled()
