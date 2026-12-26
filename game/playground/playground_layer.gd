extends CanvasLayer
## Standalone TEST mode, reusing the game's real MatchEngine and 3D board.
## No persistent economy state, no bot planning, and no automatic VS triggers.
## Card placement is intentional sandbox fixture injection, not a legal paid move.

const MenuArt = preload("res://ui/menu/menu_skin.gd")
const HEROES: Array[HeroDefinition] = [
	preload("res://data/heroes/rostam_hero.tres"),
	preload("res://data/heroes/tahmineh_hero.tres"),
	preload("res://data/heroes/afrasiab_hero.tres")
]
const SLOT_NAMES: Array[String] = [
	"Front Left", "Front Middle 0", "Front Middle 1", "Front Right",
	"Back Left", "Back Middle 0", "Back Middle 1", "Back Right"
]
const DEALER_NAMES: Array[String] = ["Dealer Left", "Dealer Middle 0", "Dealer Middle 1", "Dealer Right"]

var controller: MatchController3D
var _busy: bool = false
var _stage: Control
var _panel: PanelContainer
var _panel_open: bool = true
var _status: Label
var _phase: Label
var _card_search: LineEdit
var _card_list: OptionButton
var _side_list: OptionButton
var _slot_list: OptionButton
var _self_hero: OptionButton
var _enemy_hero: OptionButton
var _vfx_list: OptionButton
var _manual_list: OptionButton
var _show_vs: CheckBox
var _auto_placed: CheckBox
var _catalog: Array[Dictionary] = []
var _visible_cards: Array[CardDefinition] = []
var _vfx_defs: Array[CardVFXDefinition] = []
var _manual_scenes: Array[String] = []
var _locked_controls: Array[BaseButton] = []

func _ready() -> void:
	if not is_instance_valid(controller):
		controller = get_tree().get_first_node_in_group("match_controller") as MatchController3D
	if not is_instance_valid(controller):
		push_error("Playground needs the active MatchController3D")
		queue_free()
		return
	_build_ui()
	_collect_card_catalog()
	_collect_vfx_catalog()
	_collect_manual_scenes()
	_fill_card_picker("")
	_fill_vfx_picker()
	_fill_manual_picker()
	call_deferred("_new_fixture")

func _exit_tree() -> void:
	# Return normal pause behavior only when navigating back to the main scene.
	pass

func _build_ui() -> void:
	_stage = Control.new()
	_stage.name = "PlaygroundUI"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	MenuArt.fit(_stage)
	get_viewport().size_changed.connect(_fit_stage)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", MenuArt.style(Color(0.06,0.07,0.10,0.91), Color("66c4ca")))
	MenuArt.place(bar, _stage, Rect2(255, 7, 1170, 77))
	_phase = Label.new()
	_phase.text = "PLAYGROUND | Card Selection"
	_phase.add_theme_font_override("font", MenuArt.FONT)
	_phase.add_theme_font_size_override("font_size", 34)
	_phase.add_theme_color_override("font_color", Color("72e1d7"))
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(_phase)

	MenuArt.text_button(_stage, "▶ اجرای فاز حمله", Rect2(1445, 10, 340, 72), _run_attack_phase)
	var fold := MenuArt.text_button(_stage, "☰ VFX", Rect2(1900, 10, 205, 72), _toggle_panel)
	fold.tooltip_text = "باز و بسته کردن ابزار Playground"
	var menu_button := MenuArt.text_button(_stage, "منوی اصلی", Rect2(2130, 10, 245, 72), _leave_to_menu)
	menu_button.tooltip_text = "خروج از تست بدون ذخیره XP یا نتیجه"

	_panel = PanelContainer.new()
	_panel.name = "TestControls"
	_panel.add_theme_stylebox_override("panel", MenuArt.style(Color(0.07,0.07,0.11,0.95), Color("c5a75f")))
	MenuArt.place(_panel, _stage, Rect2(1805, 96, 575, 968))
	var scroller := ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroller)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size = Vector2(525, 1040)
	stack.add_theme_constant_override("separation", 9)
	scroller.add_child(stack)

	_make_heading(stack, "آزمایشگاه کارت و جلوه‌ها", 35)
	_make_heading(stack, "فاز انتخاب کارت: چیدمان آزاد و بدون هزینه مانا", 20)
	_card_search = LineEdit.new()
	_card_search.placeholder_text = "جستجوی نام کارت (فارسی / انگلیسی / ID)"
	_card_search.custom_minimum_size.y = 49
	_style_input(_card_search)
	stack.add_child(_card_search)
	_card_search.text_changed.connect(_fill_card_picker)

	_card_list = OptionButton.new()
	_card_list.custom_minimum_size.y = 53
	_style_input(_card_list)
	stack.add_child(_card_list)
	_side_list = OptionButton.new()
	_side_list.custom_minimum_size.y = 50
	_style_input(_side_list)
	for name: String in ["بازیکن ۱ (سمت راست)", "بازیکن ۲ (سمت چپ)", "Dealer (وسط)"]:
		_side_list.add_item(name)
	stack.add_child(_side_list)
	_side_list.item_selected.connect(_on_side_changed)
	_side_list.select(0)
	_slot_list = OptionButton.new()
	_slot_list.custom_minimum_size.y = 50
	_style_input(_slot_list)
	stack.add_child(_slot_list)
	_update_slot_picker()
	_auto_placed = CheckBox.new()
	_auto_placed.text = "اجرای خودکار VFX ورود کارت به زمین"
	_auto_placed.button_pressed = true
	_auto_placed.add_theme_font_override("font", MenuArt.FONT)
	_auto_placed.add_theme_font_size_override("font_size", 23)
	stack.add_child(_auto_placed)

	_make_button(stack, "+ قرار دادن کارت در اسلات", _place_selected_card)
	_make_button(stack, "حذف کارت از همین اسلات", _remove_selected_card)
	_make_heading(stack, "قهرمان‌های تست (با شروع مجدد اعمال می‌شوند)", 22)
	_self_hero = _make_hero_picker(stack)
	_enemy_hero = _make_hero_picker(stack)
	_make_button(stack, "شروع دوباره با دو قهرمان انتخاب‌شده", _new_fixture)

	_make_heading(stack, "فاز حمله / Combat", 27)
	_make_button(stack, "▶ اجرای فاز حمله و برخورد واقعی", _run_attack_phase)
	_make_heading(stack, "پیش‌نمایش افکت کارت انتخابی", 22)
	_make_button(stack, "افکت Placed / ورود به زمین", _preview_placed)
	_make_button(stack, "افکت Ability / قدرت کارت", _preview_ability)
	_make_button(stack, "افکت Target / برخورد با هدف", _preview_target)
	_make_button(stack, "نمایش یک کارت در هوا (بدون اجرا)", _preview_single_card)

	_make_heading(stack, "همه VFXهای تعریف‌شده در پروژه", 23)
	_vfx_list = OptionButton.new()
	_vfx_list.custom_minimum_size.y = 50
	_style_input(_vfx_list)
	stack.add_child(_vfx_list)
	_make_button(stack, "▶ اجرای VFX انتخاب‌شده روی کارت", _preview_any_vfx)
	_make_heading(stack, "صحنه‌های مستقل Manual VFX", 22)
	_manual_list = OptionButton.new()
	_manual_list.custom_minimum_size.y = 50
	_style_input(_manual_list)
	stack.add_child(_manual_list)
	_make_button(stack, "▶ اجرای صحنه انتخاب‌شده", _preview_manual)
	_show_vs = CheckBox.new()
	_show_vs.text = "نمایش VS فقط در تست دستی Duel"
	_show_vs.button_pressed = false
	_show_vs.add_theme_font_override("font", MenuArt.FONT)
	_show_vs.add_theme_font_size_override("font_size", 24)
	stack.add_child(_show_vs)
	_make_button(stack, "نمایش Duel بین دو کارت روبه‌رو", _preview_duel)

	_status = Label.new()
	_status.text = "انتخاب کارت → انتخاب طرف و اسلات → افزودن → اجرای حمله"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 130
	_status.add_theme_font_override("font", MenuArt.FONT)
	_status.add_theme_font_size_override("font_size", 22)
	_status.add_theme_color_override("font_color", Color("99eade"))
	stack.add_child(_status)

func _fit_stage() -> void:
	if is_instance_valid(_stage):
		MenuArt.fit(_stage)

func _style_input(control: Control) -> void:
	control.add_theme_font_override("font", MenuArt.FONT)
	control.add_theme_font_size_override("font_size", 24)

func _make_heading(parent: VBoxContainer, title: String, size: int) -> void:
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", MenuArt.FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("e8cc8d"))
	parent.add_child(label)

func _make_button(parent: VBoxContainer, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 58
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", MenuArt.FONT)
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_stylebox_override("normal", MenuArt.style(Color("282737")))
	button.add_theme_stylebox_override("hover", MenuArt.style(Color("1c5965")))
	button.add_theme_stylebox_override("pressed", MenuArt.style(Color("143a45")))
	parent.add_child(button)
	button.pressed.connect(callback)
	_locked_controls.append(button)
	return button

func _make_hero_picker(parent: VBoxContainer) -> OptionButton:
	var picker := OptionButton.new()
	for h: HeroDefinition in HEROES:
		picker.add_item(h.display_name)
	picker.custom_minimum_size.y = 46
	picker.select(0)
	_style_input(picker)
	parent.add_child(picker)
	return picker

func _toggle_panel() -> void:
	_panel_open = not _panel_open
	_panel.visible = _panel_open

func _leave_to_menu() -> void:
	if _busy:
		_set_status("در حال اجرای انیمیشن؛ بعد از تمام شدن حمله خارج شو.")
		return
	var tree: SceneTree = get_tree()
	tree.paused = false
	# Playground is attached under /root, not owned by current_scene.
	# Dispose before reloading or the old overlay would survive the reload.
	queue_free()
	tree.call_deferred("reload_current_scene")

func _collect_card_catalog() -> void:
	_catalog.clear()
	for filename: String in DirAccess.get_files_at("res://data/cards"):
		if not filename.ends_with(".tres"):
			continue
		var path: String = "res://data/cards/" + filename
		var definition := load(path) as CardDefinition
		if definition == null or definition is HeroDefinition:
			continue
		_catalog.append({"path": path, "definition": definition, "label": definition.display_name + " · " + filename.get_basename()})
	_catalog.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["label"]).naturalnocasecmp_to(String(b["label"])) < 0)

func _fill_card_picker(text_filter: String) -> void:
	_card_list.clear()
	_visible_cards.clear()
	var needle: String = text_filter.strip_edges().to_lower()
	for item: Dictionary in _catalog:
		var label: String = String(item["label"])
		var definition: CardDefinition = item["definition"]
		if not needle.is_empty() and not (needle in label.to_lower() or needle in String(definition.card_id).to_lower()):
			continue
		_card_list.add_item(label)
		_visible_cards.append(definition)
	if not _visible_cards.is_empty():
		_card_list.select(0)

func _collect_vfx_catalog() -> void:
	_vfx_defs.clear()
	for filename: String in DirAccess.get_files_at("res://data/vfx"):
		if not filename.ends_with(".tres"):
			continue
		var definition := load("res://data/vfx/" + filename) as CardVFXDefinition
		if definition != null and definition.scene != null:
			_vfx_defs.append(definition)

func _fill_vfx_picker() -> void:
	_vfx_list.clear()
	for definition: CardVFXDefinition in _vfx_defs:
		_vfx_list.add_item(definition.resource_path.get_file().get_basename())
	if _vfx_list.item_count > 0:
		_vfx_list.select(0)

func _collect_manual_scenes() -> void:
	_manual_scenes.clear()
	for directory: String in ["card_effects", "extra_effects"]:
		var full: String = "res://manual_vfx/" + directory
		if not DirAccess.dir_exists_absolute(full):
			continue
		for filename: String in DirAccess.get_files_at(full):
			if filename.ends_with(".tscn"):
				_manual_scenes.append(full + "/" + filename)
	_manual_scenes.sort()

func _fill_manual_picker() -> void:
	_manual_list.clear()
	for path: String in _manual_scenes:
		_manual_list.add_item(path.get_file().get_basename())
	if _manual_list.item_count > 0:
		_manual_list.select(0)

func _on_side_changed(_index: int) -> void:
	_update_slot_picker()

func _update_slot_picker() -> void:
	_slot_list.clear()
	var names: Array[String] = DEALER_NAMES if _side_list.selected == 2 else SLOT_NAMES
	for title: String in names:
		_slot_list.add_item(title)
	_slot_list.select(0)

func _side_id() -> int:
	return 0 if _side_list.selected == 2 else _side_list.selected + 1

func _slot_id() -> int:
	return maxi(0, _slot_list.selected)

func _current_card() -> CardInstance:
	if controller.state == null:
		return null
	var side: int = _side_id()
	if side == 0:
		return controller.state.dealer.slots.get(_slot_id(), null) as CardInstance
	var player: PlayerState = controller.state.get_player(side)
	return player.board.get_card(_slot_id()) if player != null else null

func _selected_definition() -> CardDefinition:
	var index: int = _card_list.selected
	return _visible_cards[index] if index >= 0 and index < _visible_cards.size() else null

func _begin_fixture() -> void:
	_new_fixture()

func _new_fixture() -> void:
	if _busy:
		return
	if controller.rules == null or controller.player_one_deck == null or controller.player_two_deck == null or controller.dealer_deck == null:
		_set_status("منابع MatchController ناقص هستند؛ اتصال‌های Deck و Rules را بررسی کن.")
		return
	controller.online_mode = false
	controller.tutorial_enabled = false
	controller.rush_mode_enabled = false
	controller.local_player_id = 1
	controller.bot_player_id = 2
	controller.interaction_locked = true
	controller._offline_meta_test_reward_paid = true
	controller.kept_hand_card_ids.clear()
	# The old automatic full-screen VS pipeline must not be used by the playground.
	_forbid_automatic_cinematics()
	controller.engine = MatchEngine.new()
	controller.state = controller.engine.start_match(
		controller.rules, controller.player_one_deck,
		controller.player_two_deck, controller.dealer_deck, false
	)
	# Deliberately clear randomized hands/Dealer: only explicitly added fixtures remain.
	for side: int in [1, 2]:
		var player: PlayerState = controller.state.get_player(side)
		player.hand.clear()
		player.draw_pile.clear()
		player.pending_hero_rewards.clear()
		player.current_mana = player.mana_capacity
	for slot_id: int in DealerSlotID.all_slots():
		controller.state.dealer.slots[slot_id] = null
	# Full normal battle presentation expects Hero objects on both sides.
	var first: CardInstance = controller.engine.place_hero(1, HEROES[_self_hero.selected], SlotID.Type.FRONT_LEFT)
	var second: CardInstance = controller.engine.place_hero(2, HEROES[_enemy_hero.selected], SlotID.Type.FRONT_LEFT)
	if first != null: first.hero_revealed = true
	if second != null: second.hero_revealed = true
	await controller._sync_visual_state()
	controller.hud.visible = false
	controller.hud.set_interaction_enabled(false)
	controller.interaction_locked = true
	_set_status("زمین آماده است. کارت دلخواه را انتخاب و در اسلات قرار بده؛ سپس فاز حمله را اجرا کن.")
	_refresh_phase()

func _forbid_automatic_cinematics() -> void:
	for property: Dictionary in controller.get_property_list():
		var key: String = String(property.get("name", ""))
		if key in ["enable_artist_cinematics", "enable_combat_cinematics"]:
			controller.set(key, false)

func _can_edit() -> bool:
	return not _busy and controller.state != null and controller.state.phase == MatchPhase.Type.MAIN

func _place_selected_card() -> void:
	if not _can_edit():
		_set_status("ابتدا فاز انتخاب کارت را شروع کن یا زمین را ریست کن.")
		return
	var definition: CardDefinition = _selected_definition()
	if definition == null:
		_set_status("ابتدا یک کارت انتخاب کن.")
		return
	var side: int = _side_id()
	var slot_id: int = _slot_id()
	var card: CardInstance = controller.engine.card_factory.create_card(definition, side)
	card.turn_played = controller.state.turn_number
	if side == 0:
		var old: CardInstance = controller.state.dealer.slots.get(slot_id, null) as CardInstance
		if old != null:
			old.zone = CardZone.Type.REMOVED
			old.current_slot = CardInstance.NO_SLOT
		controller.state.dealer.slots[slot_id] = card
		card.zone = CardZone.Type.DEALER_BOARD
		card.current_slot = slot_id
		if definition.dealer_behavior != null:
			definition.dealer_behavior.on_enter_board(controller.state, card, slot_id)
	else:
		var player: PlayerState = controller.state.get_player(side)
		var previous: CardInstance = player.board.get_card(slot_id)
		if previous != null:
			if previous.is_hero():
				_set_status("این اسلات متعلق به هیرو است؛ برای تغییر هیرو از Reset استفاده کن.")
				return
			player.board.remove_card(slot_id)
			previous.zone = CardZone.Type.RESERVE
			player.reserve_pile.append(previous)
		if not player.board.place_card(slot_id, card):
			_set_status("اسلات نامعتبر یا اشغال‌شده است.")
			return
		card.reset_for_board_entry()
		if definition.behavior != null:
			var context := CardBehaviorContext.new(controller.engine, controller.state, card, side, slot_id, previous)
			definition.behavior.on_played_to_board(context)
	await controller._sync_visual_state()
	controller.hud.visible = false
	if _auto_placed.button_pressed and definition.placed_vfx != null:
		var view: Card3D = controller.card_views.get(card.instance_id, null) as Card3D
		if view != null and controller.vfx_manager != null:
			controller.vfx_manager.play_vfx(definition.placed_vfx, view)
	_set_status("قرار گرفت: " + definition.display_name + " — " + ("Dealer" if side == 0 else "P" + str(side)) + " / " + str(slot_id))

func _remove_selected_card() -> void:
	if not _can_edit(): return
	var card: CardInstance = _current_card()
	if card == null:
		_set_status("این اسلات خالی است.")
		return
	if card.is_hero():
		_set_status("هیرو را با Reset عوض کن؛ حذف مستقیم هیرو مجاز نیست.")
		return
	var side: int = _side_id()
	if side == 0:
		controller.state.dealer.slots[_slot_id()] = null
	else:
		controller.state.get_player(side).board.remove_card(_slot_id())
	card.zone = CardZone.Type.REMOVED
	card.current_slot = CardInstance.NO_SLOT
	await controller._sync_visual_state()
	controller.hud.visible = false
	_set_status("کارت از اسلات حذف شد.")

func _run_attack_phase() -> void:
	if not _can_edit():
		_set_status("برای شروع فاز حمله ابتدا محیط را Reset کن یا صبر کن.")
		return
	_busy = true
	_set_buttons_enabled(false)
	_set_status("فاز ATTACK: اجرای Combat واقعی، شامل قدرت کارت‌ها و انیمیشن‌های اصلی...")
	controller.engine.set_player_ready(1)
	controller.engine.set_player_ready(2)
	_refresh_phase()
	# Never call the bot: the two fixture sides are fully user-controlled.
	await controller._start_animated_combat()
	controller.interaction_locked = true
	controller.hud.hide()
	controller.hud.set_interaction_enabled(false)
	_busy = false
	_set_buttons_enabled(true)
	_refresh_phase()
	if controller.state.phase == MatchPhase.Type.GAME_OVER:
		_set_status("نبرد تمام شد. برای آزمایش بعدی روی شروع دوباره بزن.")
	else:
		_set_status("فاز حمله تمام شد؛ دوباره کارت انتخاب و به میز اضافه کن.")

func _set_buttons_enabled(value: bool) -> void:
	for b: BaseButton in _locked_controls:
		b.disabled = not value

func _refresh_phase() -> void:
	if not is_instance_valid(_phase): return
	if controller.state == null: return
	var current: int = int(controller.state.phase)
	var title: String = "PLAYGROUND • SELECT CARDS"
	if _busy or current == MatchPhase.Type.BATTLE:
		title = "PLAYGROUND • ATTACK / COMBAT"
	elif current == MatchPhase.Type.GAME_OVER:
		title = "PLAYGROUND • RESULT (RESET TO REPLAY)"
	_phase.text = title + "   | Turn " + str(controller.state.turn_number)

func _set_status(message: String) -> void:
	if is_instance_valid(_status):
		_status.text = message

func _selected_view() -> Card3D:
	var card: CardInstance = _current_card()
	if card == null:
		return null
	return controller.card_views.get(card.instance_id, null) as Card3D

func _selected_vfx_slot(kind: String) -> CardVFXDefinition:
	var card: CardInstance = _current_card()
	if card == null or card.definition == null:
		return null
	match kind:
		"placed": return card.definition.placed_vfx
		"ability": return card.definition.ability_vfx
		"target": return card.definition.target_vfx
	return null

func _preview_placed() -> void: _preview_card_vfx("placed")
func _preview_ability() -> void: _preview_card_vfx("ability")
func _preview_target() -> void: _preview_card_vfx("target")

func _preview_card_vfx(kind: String) -> void:
	if _busy: return
	var definition: CardVFXDefinition = _selected_vfx_slot(kind)
	if definition == null:
		_set_status("این کارت افکت " + kind + " تعریف‌شده ندارد؛ از فهرست VFX مستقل هم می‌توانی تست کنی.")
		return
	_play_vfx(definition)

func _preview_any_vfx() -> void:
	if _busy: return
	var index: int = _vfx_list.selected
	if index < 0 or index >= _vfx_defs.size():
		_set_status("هیچ تعریف VFX پیدا نشد.")
		return
	_play_vfx(_vfx_defs[index])

func _play_vfx(definition: CardVFXDefinition) -> void:
	if not is_instance_valid(controller.vfx_manager):
		controller._ensure_vfx_manager()
	if not is_instance_valid(controller.vfx_manager):
		_set_status("CardVFXManager3D در صحنه فعال نیست.")
		return
	var source_view: Card3D = _selected_view()
	if source_view == null:
		_set_status("برای پخش VFX، یک کارت معمولی در اسلات انتخاب‌شده قرار بده.")
		return
	var length: float = controller.vfx_manager.play_vfx(definition, source_view)
	_set_status("VFX: " + definition.resource_path.get_file() + " | ~" + str(snappedf(length, 0.1)) + "s")

func _preview_manual() -> void:
	if _busy: return
	var index: int = _manual_list.selected
	if index < 0 or index >= _manual_scenes.size():
		_set_status("صحنه دستی پیدا نشد؛ بسته manual_vfx را نصب کن.")
		return
	var target: Card3D = _selected_view()
	if target == null:
		_set_status("برای تست، یک کارت معمولی در این اسلات قرار بده.")
		return
	var scene: PackedScene = load(_manual_scenes[index]) as PackedScene
	if scene == null: return
	var instance := scene.instantiate() as Node3D
	if instance == null: return
	controller.runtime_cards.add_child(instance)
	var length: float = float(instance.call("play_at", target.global_transform))
	_set_status("Manual VFX: " + _manual_scenes[index].get_file())
	_cleanup_manual(instance, maxf(length + 0.5, 2.0))

func _cleanup_manual(instance: Node, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	if is_instance_valid(instance): instance.queue_free()

func _preview_single_card() -> void:
	if _busy: return
	var card: CardInstance = _current_card()
	if card == null or card.definition.front_texture == null:
		_set_status("اول یک کارت قابل‌نمایش داخل اسلات قرار بده.")
		return
	var path: String = "res://manual_vfx/single_card/SingleCardPresentation.tscn"
	if not ResourceLoader.exists(path):
		_set_status("صحنه SingleCardPresentation موجود نیست.")
		return
	var scene: PackedScene = load(path) as PackedScene
	var display := scene.instantiate()
	get_tree().root.add_child(display)
	display.call("play_card", card.definition.front_texture, 2.0)
	_cleanup_manual(display, 2.6)

func _preview_duel() -> void:
	if _busy: return
	var side: int = _side_id()
	if side == 0:
		_set_status("برای Duel یک اسلات بازیکن ۱ یا ۲ را انتخاب کن.")
		return
	var card_a: CardInstance = controller.state.get_player(side).board.get_card(_slot_id())
	var card_b: CardInstance = controller.state.get_player(3 - side).board.get_card(_slot_id())
	if card_a == null or card_b == null or card_a.definition.front_texture == null or card_b.definition.front_texture == null:
		_set_status("برای Duel، در همان اسلات هر دو بازیکن کارت قرار بده.")
		return
	var path := "res://manual_vfx/duel/DuelPresentation.tscn"
	if not ResourceLoader.exists(path):
		_set_status("صحنه DuelPresentation موجود نیست.")
		return
	var scene: PackedScene = load(path) as PackedScene
	var duel := scene.instantiate()
	get_tree().root.add_child(duel)
	duel.call("play_duel", card_a.definition.front_texture, card_b.definition.front_texture, _show_vs.button_pressed, 2.5)
	_cleanup_manual(duel, 3.0)
	_set_status("Duel دستی اجرا شد. VS فقط در صورت فعال بودن چک‌باکس نمایش داده می‌شود.")
