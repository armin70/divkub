extends CanvasLayer

## One inspector for both revealed heroes. Read loadouts from this match only.
const Skills = preload("res://meta/champion_skill_catalog.gd")
const MenuArt = preload("res://ui/menu/menu_skin.gd")
var _stage: Control
var _panel: PanelContainer
var _hint: Label
var _hero_art: TextureRect
var _tutorial: Node
var _lesson := -1
var _selected_id := ""
var _hero_key := ""
var _equipped: Array[String] = []
var _buttons: Dictionary = {}

var _card: CardInstance
var _controller: Node
var _shield: Button
var _title: Label
var _description: Label
var _cost: Label
var _activate: Button
var _close: Button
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
	_controller = _get_match_controller()
	if _controller == null or _controller.interaction_locked or _controller.inspection_open():
		return
	var engine: MatchEngine = _controller.get("engine")
	var player := engine.state.get_player(card.owner_id)
	if player == null or player.hero != card:
		return
	_hero_key = RPSMeta.champion_id_from_hero(card.get_hero_definition())
	_tutorial = _controller.get("tutorial_controller")
	_lesson = int(_tutorial.frame_index) if is_instance_valid(_tutorial) and _tutorial.active else -1
	if _lesson >= 0 and (_lesson not in [10,11,39,40] or card.owner_id != _controller.local_player_id):
		return
	_card = card
	_equipped.clear()
	if _lesson < 0:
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
	_hero_art.texture = load(HeroDefinition.portrait_path(_hero_key))
	for child in _buttons.values():
		_stage.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_add_skill("")
	for id in _equipped:
		_add_skill(id)
	_hint.text = "روی خشم بزن تا ببینی چه کار می‌کنه" if _lesson in [10,11] else ("روی خشم بزن و بعد فعالش کن" if _lesson >= 0 else "برای دیدن توضیحات، روی توانایی بزن")
	_close.visible = _lesson not in [39,40]
	_close.text = "بعدی" if _lesson >= 0 else "بستن"
	_panel.hide()
	_hint.show()
	visible = true
	DuelFX.sound("inspect")
	_layout()
	_notify_tutorial("notify_hero_ability_opened")

func _layout() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(viewport.x / 1600.0, viewport.y / 900.0)
	_stage.scale = Vector2.ONE * factor
	_stage.position = viewport * 0.5 - Vector2(800,450) * factor
	_hero_art.position = Vector2(545,191) if not _panel.visible else Vector2(1020,191)
	_hint.position = Vector2(425,817)
	var i := 0
	for button: Control in _buttons.values():
		var offset := i - (_buttons.size() - 1) * 0.5
		button.position = Vector2(_hero_art.position.x + 201 + offset * 110, 50 + offset * offset * 18)
		i += 1

func _add_skill(id: String) -> void:
	var button := TextureButton.new()
	button.name = id if id != "" else "Primary"
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.size = Vector2(108,108)
	if id != "":
		var path := "res://assets/menu/champions/skills/" + id
		button.texture_normal = load(path + "_normal.png")
		button.texture_hover = load(path + "_focus.png")
		button.texture_pressed = load(path + "_pressed.png")
	else:
		button.draw.connect(draw_primary.bind(button, _hero_key))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
	button.pressed.connect(_select_skill.bind(id))
	_stage.add_child(button)
	_buttons[id] = button
	button.pivot_offset = button.size / 2
	button.scale = Vector2.ONE * 0.65
	button.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(button,"scale",Vector2.ONE,0.22)

static func draw_primary(button: TextureButton, hero_key: String) -> void:
	var accent: Color = {"rostam":Color("ff6931"), "tahmineh":Color("57ceff"), "afrasiab":Color("97e745")}[hero_key]
	var c := Vector2(54,54)
	for radius in [54,50,45,41]:
		var points := PackedVector2Array()
		for i in 8:
			points.append(c + Vector2.UP.rotated(i * PI/4.0) * radius)
		var ink: Color = {54:Color("191320"),50:Color("ffd582"),45:accent,41:accent.darkened(0.75)}[radius]
		button.draw_colored_polygon(points,ink)
	var shapes := {
		"rostam":[[59,17],[29,58],[49,58],[42,91],[80,46],[60,46],[72,24]],
		"tahmineh":[[54,22],[82,32],[77,65],[54,87],[31,65],[26,32]],
		"afrasiab":[[54,19],[78,57],[74,74],[54,86],[34,74],[30,57]]}
	var symbol := PackedVector2Array()
	for point in shapes[hero_key]:
		symbol.append(Vector2(point[0],point[1]))
	button.draw_colored_polygon(symbol, Color.WHITE if button.is_hovered() else Color("fff3bc"))
	if hero_key != "rostam":
		button.draw_circle(Vector2(54,55),11,accent.darkened(0.4))

func _select_skill(id: String) -> void:
	if _card == null:
		return
	_selected_id = id
	_panel.show()
	DuelFX.sound("tap")
	_hint.hide()
	_layout()
	for key in _buttons:
		_buttons[key].modulate = Color.WHITE if key == id else Color("b0a7b6")
	var hero := _card.get_hero_definition()
	var side := "قهرمان من" if _card.owner_id == _controller.get("local_player_id") else "قهرمان حریف"
	var info := ability_text(hero)
	var title := String(info.title)
	_description.text = String(info.description)
	_cost.text = MenuArt.digits("توانایی اصلی  •  %d مانا" % hero.active_mana_cost)
	_activate.visible = _lesson < 0 or _lesson in [39,40]
	_activate.text = "فعال‌کردن توانایی اولیه"
	if id != "":
		var skill := Skills.get_skill(_hero_key, id)
		title = Skills.NAMES_FA[id]
		_description.text = Skills.DESCRIPTIONS_FA[id]
		var kind := "فعال  •  %d مانا" % Skills.ACTIVE_MANA_COST if skill.active else "خودکار"
		_cost.text = MenuArt.digits("سطح %d  •  %s" % [skill.level, kind])
		_activate.visible = skill.active and _equipped.has(id)
		_activate.text = "فعال‌کردن مهارت"
	_title.text = "%s  /  %s  —  %s" % [side, Skills.HERO_NAMES.get(_hero_key, hero.display_name), title]
	_update_activate_state()

static func ability_text(hero: HeroDefinition) -> Dictionary:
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
	if _lesson in [10,11]:
		_status.text = "فعلاً فقط خشم رو بشناس. کمی جلوتر با هم فعالش می‌کنیم."
		return
	if not _activate.visible:
		_status.text = "این مهارت به‌صورت خودکار عمل می‌کند."
		return
	var engine: MatchEngine = _controller.get("engine")
	var allowed := engine.can_activate_hero_active(_card.owner_id)
	if _selected_id != "":
		allowed = engine.can_activate_meta_skill(_card.owner_id, _selected_id)
	_activate.disabled = not allowed or _controller.get("interaction_locked") or _controller.is_showcasing_ability()
	_status.text = "در حال حاضر شرایط استفاده از این توانایی را نداری." if _activate.disabled else ""

func _process(_delta: float) -> void:
	if visible and _panel.visible and _card != null and _activate.visible:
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

func _dismiss_free_inspection() -> void:
	if _lesson < 0:
		hide_popup()

func hide_popup() -> void:
	if visible: DuelFX.sound("close")
	if visible and _lesson in [10,11] and _panel.visible and is_instance_valid(_tutorial) and _tutorial.frame_index == 11:
		_notify_tutorial("notify_hero_details_closed")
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
	_shield.pressed.connect(_dismiss_free_inspection)
	root.add_child(_shield)

	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stage)
	_hero_art = TextureRect.new()
	_hero_art.size = Vector2(510,620)
	_hero_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hero_art.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.add_child(_hero_art)
	_hint = Label.new()
	_hint.size = Vector2(750,60)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_override("font",MenuArt.FONT)
	_hint.add_theme_font_size_override("font_size",31)
	_stage.add_child(_hint)
	get_viewport().size_changed.connect(_layout)
	var panel := PanelContainer.new()
	_panel = panel
	panel.position = Vector2(68,238)
	panel.custom_minimum_size = Vector2(850,450)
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
	_stage.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 16)
	column.add_child(heading)

	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_direction = Control.TEXT_DIRECTION_RTL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 29)
	_title.add_theme_color_override("font_color", Color("f6d79a"))
	heading.add_child(_title)

	_description = Label.new()
	_description.custom_minimum_size = Vector2(800, 112)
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
	preload("res://game/ui/battle_skin.gd").button(_activate)
	_activate.text = "فعال‌کردن توانایی اولیه"
	_activate.custom_minimum_size = Vector2(330, 68)
	_activate.add_theme_font_size_override("font_size", 28)
	_activate.pressed.connect(_on_activate)
	actions.add_child(_activate)

	_close = Button.new()
	preload("res://game/ui/battle_skin.gd").button(_close,Color("482f59"),27)
	_close.focus_mode = Control.FOCUS_NONE
	_close.text = "بستن"
	_close.custom_minimum_size = Vector2(170, 68)
	_close.add_theme_font_size_override("font_size", 29)
	_close.pressed.connect(hide_popup)
	actions.add_child(_close)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_dismiss_free_inspection()
		get_viewport().set_input_as_handled()
