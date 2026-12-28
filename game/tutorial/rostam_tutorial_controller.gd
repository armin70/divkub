class_name RostamTutorialController
extends CanvasLayer

## ONE tutorial only. Every visible dialogue is an ordered entry in
## rostam_storyboard_frames.gd. No inherited legacy controller, no old steps.
## Yellow annotation notes are excluded. Dialogue is always real Unicode text.

const STORY = preload("res://game/tutorial/rostam_storyboard_frames.gd")
const BUBBLE_LAYOUT = preload("res://game/tutorial/rostam_dialogue_layout.gd")
const PORTRAIT: Texture2D = preload("res://game/tutorial/rostam_bust.png")
const POINTER: Texture2D = preload("res://game/tutorial/rostam_pointer.png")
const HERO_PICTURE_PATH := "res://assets/heroes/rostam.png"
const ROSTAM_DEF_PATH := "res://data/heroes/rostam_hero.tres"
const TAHMINEH_DEF_PATH := "res://data/heroes/tahmineh_hero.tres"
const PAPER_PATH := "res://data/cards/normal_paper.tres"
const ROCK_PATH := "res://data/cards/normal_rock.tres"
const SCISSORS_PATH := "res://data/cards/normal_scissors.tres"
const COLLECTOR_PATH := "res://data/cards/collector_rock.tres"
const DISABLER_PATH := "res://data/cards/disabler_rock.tres"
const BUFFER_PATH := "res://data/cards/buffer_scissors.tres"
const DEALER_SCISSORS_PATH := "res://data/cards/dealer_scissors.tres"
const DEALER_ROCK_PATH := "res://data/cards/dealer_rock.tres"
const DEALER_PAPER_PATH := "res://data/cards/dealer_paper.tres"

const FINISHED_FILE := "user://tutorial_progress.cfg"
const FRAME_COUNT: int = 49

var match_controller  # Untyped to avoid circular class resolution with MatchController3D
var active: bool = false
var frame_index: int = -1
var _frames: Array = []
var _changing_frame: bool = false
var _focus_time: float = 0.0
var _local_scissors_id: int = -1
var _local_paper_id: int = -1
var _local_hero_id: int = -1

var overlay: Control
var dim: ColorRect
var dialogue: Panel
var portrait: TextureRect
var message: Label
var bubble_click: Button
var focus_a: Panel
var focus_b: Panel
var hand_icon: TextureRect
var hero_card_large: TextureRect
var preview_cards: HBoxContainer


func setup(controller) -> void:
	match_controller = controller
	_frames = STORY.all()
	if _frames.size() != FRAME_COUNT:
		push_error("[RostamStoryboard] Expected 49 frames, got " + str(_frames.size()))
	layer = 100
	add_to_group("tutorial_controller")
	_build_ui()
	set_process(true)
	print("[RostamStoryboard] CONTROLLER READY | 49 original frames, one tutorial")


func prepare_match_state() -> void:
	if match_controller == null or match_controller.engine == null or match_controller.state == null:
		return
	var player: PlayerState = _player()
	if player == null:
		return
	# Exactly the three base card types introduced at the opening.
	_replace_hand(player, [PAPER_PATH, ROCK_PATH, SCISSORS_PATH])
	player.mana_capacity = 2
	player.current_mana = 2
	player.board_move_used_turn = -1
	_set_dealer([DEALER_SCISSORS_PATH, DEALER_ROCK_PATH, DEALER_PAPER_PATH, DEALER_ROCK_PATH])


func start() -> void:
	if active:
		return
	active = true
	visible = true
	frame_index = -1
	_go_to(0)
	print("[RostamStoryboard] START | no legacy tutorial loaded")


func is_active() -> bool:
	return active


func can_start_drag(card: CardInstance) -> bool:
	if not active:
		return true
	if card == null or card.definition == null:
		return false
	# Optional actual gameplay on exactly the original action screenshots.
	if frame_index == 14:
		return card.definition.card_id == &"normal_scissors" and card.zone == CardZone.Type.HAND
	if frame_index == 34:
		return card.definition.card_id == &"normal_paper" and card.zone == CardZone.Type.HAND
	if frame_index == 36:
		return card.definition.card_id == &"normal_scissors" and card.zone == CardZone.Type.HAND
	return false


func can_drop(card: CardInstance, place: CardPlace3D) -> bool:
	if not active:
		return true
	if card == null or place == null or match_controller == null:
		return false
	if place.kind != CardPlace3D.Kind.PLAYER_BOARD or place.owner_id != match_controller.local_player_id:
		return false
	if frame_index == 14:
		return can_start_drag(card) and place.logical_id == SlotID.Type.FRONT_MIDDLE_1
	if frame_index == 34 or frame_index == 36:
		return can_start_drag(card) and place.logical_id == SlotID.Type.FRONT_MIDDLE_0
	return false


func can_press_end_turn() -> bool:
	# The battle button becomes available on the two screenshots that ask
	# the player to press it. It is not prematurely enabled on other frames.
	return not active or frame_index in [15, 39]


func can_toggle_keep_card() -> bool:
	return not active


func try_handle_card_tap(card: CardInstance) -> bool:
	if not active or card == null:
		return false
	# A card tap while the reference asks to inspect abilities advances the
	# corresponding explanatory panel; this is intentionally not an old step.
	if frame_index == 27:
		_go_to(frame_index + 1)
		return true
	if frame_index in [11, 30, 37] and card.is_hero():
		_go_to(frame_index + 1)
		return true
	return false


func notify_drag_started(_card: CardInstance) -> void:
	pass


func notify_successful_drop(card: CardInstance, _original_zone: CardZone.Type, _slot_id: int) -> void:
	if not active or card == null:
		return
	if frame_index in [14, 34, 36]:
		_go_to(frame_index + 1)


func notify_wrong_action() -> void:
	if not active:
		return
	# Do not change the supplied dialogue text on an invalid move.
	_focus_time = 0.0


func notify_end_turn_pressed() -> void:
	if active and frame_index in [15, 39]:
		_go_to(frame_index + 1)


func execute_scripted_bot_turn() -> bool:
	# The tutorial state is authored explicitly below; the regular bot must
	# not inject unrelated actions from the old training scenario.
	return active


func wait_before_combat() -> void:
	return


func prepare_next_dealer_before_finish_combat() -> void:
	return


func prepare_new_turn_state() -> void:
	return


func notify_combat_finished() -> void:
	# No auto-skip: each uploaded screenshot has exactly one frame in order.
	return


func sync_visual_visibility() -> void:
	return


func skip() -> void:
	_finish()


func _process(delta: float) -> void:
	if not active:
		return
	_focus_time += delta
	# Very subtle highlight pulse, without changing its location or adding
	# any explanatory yellow sticky notes.
	if focus_a.visible:
		focus_a.modulate.a = 0.85 + 0.15 * sin(_focus_time * 2.4)
	if focus_b.visible:
		focus_b.modulate.a = focus_a.modulate.a
	# Hero can move to another slot later in the tutorial. Follow the actual
	# 3D card and wait for its view to appear after _refresh_visuals().
	if frame_index in [10, 39]:
		_draw_focus("hero_hold_card", get_viewport().get_visible_rect().size, true)


func _unhandled_key_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_SPACE, KEY_RIGHT]:
			if frame_index not in [10, 39]:
				_go_to(frame_index + 1)
			get_viewport().set_input_as_handled()


func _go_to(new_index: int) -> void:
	if not active or _changing_frame:
		return
	if new_index >= _frames.size():
		_finish()
		return
	if new_index < 0:
		return
	_changing_frame = true
	frame_index = new_index
	_apply_scripted_state(new_index)
	_show_frame(_frames[new_index])
	print("[RostamStoryboard] FRAME %02d/%02d | upload %02d" % [
		new_index + 1, _frames.size(),
		mini(17, int(new_index / 3) + 1),
	])
	_changing_frame = false


func _show_frame(data: Dictionary) -> void:
	if dialogue == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var side: String = str(data.get("side", "left"))
	var text_body: String = str(data.get("text", ""))
	dim.color = Color(0.0, 0.0, 0.0, 0.58 if bool(data.get("dim", false)) else 0.06)

	var width: float = clampf(size.x * 0.31, 310.0, 470.0)
	if side == "center":
		width = minf(560.0, size.x * 0.75)
	var lines: int = text_body.split("\n").size()
	var height: float = clampf(85.0 + text_body.length() * 0.43 + lines * 14.0, 116.0, size.y * 0.72)
	if side == "center":
		height = clampf(height, 260.0, size.y * 0.78)
	var x: float = 20.0 if side == "left" else size.x - width - 25.0
	var y: float = clampf(size.y * 0.29, 160.0, size.y - height - 20.0)
	if side == "center":
		x = (size.x - width) / 2.0
		y = (size.y - height) / 2.0

	# All dialogues are real editable Persian text. Never load a cropped image.
	# Match the authored bubble position while allowing dynamic text height.
	if frame_index < BUBBLE_LAYOUT.RECTS.size():
		var bubble_rect: Vector4 = BUBBLE_LAYOUT.RECTS[frame_index]
		x = bubble_rect.x * size.x
		y = bubble_rect.y * size.y
		width = maxf(260.0, bubble_rect.z * size.x)
		height = maxf(108.0, bubble_rect.w * size.y)

	width = minf(width, size.x - 20.0)
	x = clampf(x, 8.0, size.x - width - 8.0)

	# Use smaller live font for long speech while keeping the box readable.
	var font_size: int = 20
	if text_body.length() > 270:
		font_size = 14
	elif text_body.length() > 195:
		font_size = 15
	elif text_body.length() > 120:
		font_size = 17
	elif text_body.length() > 75:
		font_size = 18
	var approx_chars: float = maxf(14.0, (width - 30.0) / (float(font_size) * 0.55))
	var estimated_lines: int = 0
	for explicit_line: String in text_body.split("\n"):
		estimated_lines += maxi(1, int(ceil(float(explicit_line.length()) / approx_chars)))
	var required_height: float = 25.0 + float(estimated_lines) * float(font_size) * 1.65
	height = minf(maxf(height, required_height), size.y * 0.74)
	y = clampf(y, 8.0, maxf(8.0, size.y - height - 8.0))
	dialogue.position = Vector2(x, y)
	dialogue.size = Vector2(width, height)

	message.text = text_body
	message.add_theme_font_size_override("font_size", font_size)
	message.text_direction = Control.TEXT_DIRECTION_RTL
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	message.visible = true
	var portrait_width: float = clampf(size.x * 0.135, 115.0, 240.0)
	var portrait_height: float = portrait_width * 305.0 / 397.0
	portrait.position = Vector2(x + (width - portrait_width if side == "right" else 0.0), y - portrait_height)
	portrait.size = Vector2(portrait_width, portrait_height)
	if side == "center":
		portrait.position = Vector2(x - portrait_width, y - portrait_height * 0.25)

	var focus_key: String = str(data.get("focus", ""))
	_draw_focus(focus_key, size, bool(data.get("pointer", false)))
	_show_preview(str(data.get("preview", "")), size)


func _focus_rect_for(key: String) -> Rect2:
	# Normalized areas follow the *uploaded image geometry* (wide board).
	# The rectangle outline is red. Every yellow author note is excluded.
	match key:
		"board": return Rect2(0.26, 0.08, 0.45, 0.82)
		"player_rows": return Rect2(0.57, 0.14, 0.18, 0.71)
		"dealer": return Rect2(0.455, 0.10, 0.105, 0.79)
		"middle": return Rect2(0.36, 0.10, 0.35, 0.79)
		"hero_slot": return Rect2(0.565, 0.29, 0.095, 0.30)
		"hero_hold_card": return Rect2(0.565, 0.29, 0.095, 0.30) # Fallback until HeroCard3D is available.
		"hero_health": return Rect2(0.535, 0.30, 0.070, 0.11)
		"hero_type": return Rect2(0.56, 0.35, 0.105, 0.14)
		"hero_power": return Rect2(0.57, 0.22, 0.11, 0.19)
		"hand": return Rect2(0.745, 0.71, 0.240, 0.27)
		"paper": return Rect2(0.73, 0.71, 0.09, 0.27)
		"scissors": return Rect2(0.84, 0.71, 0.09, 0.27)
		"mana": return Rect2(0.71, 0.48, 0.14, 0.19)
		"enemy": return Rect2(0.34, 0.32, 0.12, 0.37)
		"score": return Rect2(0.075, 0.69, 0.12, 0.23)
		"stack": return Rect2(0.59, 0.52, 0.10, 0.24)
		_: return Rect2()


func _active_local_hero_view() -> Node3D:
	if match_controller == null:
		return null
	var player: PlayerState = _player()
	if player == null or player.hero == null:
		return null
	var views: Dictionary = match_controller.card_views
	var candidate: Variant = views.get(player.hero.instance_id, null)
	if candidate is Node3D and is_instance_valid(candidate):
		return candidate as Node3D
	return null


func _hero_card_screen_rect(viewport_size: Vector2) -> Rect2:
	# Use the actual HeroCard3D placed on the board, never a fixed screenshot
	# coordinate and never a giant preview TextureRect.
	var hero_view: Node3D = _active_local_hero_view()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if hero_view == null or camera == null or not hero_view.is_visible_in_tree():
		return Rect2()

	# The HeroCard3D scene has a 1.6 x 2.4 collision card on its local X/Z plane.
	# project the four corners to follow whatever slot/viewport the Hero occupies.
	var corners: Array[Vector3] = [
		Vector3(-0.80, 0.05, -1.20),
		Vector3(0.80, 0.05, -1.20),
		Vector3(-0.80, 0.05, 1.20),
		Vector3(0.80, 0.05, 1.20),
	]
	var min_pos := Vector2(INF, INF)
	var max_pos := Vector2(-INF, -INF)
	for local_corner: Vector3 in corners:
		var world_corner: Vector3 = hero_view.to_global(local_corner)
		if camera.is_position_behind(world_corner):
			return Rect2()
		var projected: Vector2 = camera.unproject_position(world_corner)
		min_pos.x = minf(min_pos.x, projected.x)
		min_pos.y = minf(min_pos.y, projected.y)
		max_pos.x = maxf(max_pos.x, projected.x)
		max_pos.y = maxf(max_pos.y, projected.y)
	var pad := 11.0
	min_pos -= Vector2(pad, pad)
	max_pos += Vector2(pad, pad)
	min_pos = min_pos.clamp(Vector2.ZERO, viewport_size)
	max_pos = max_pos.clamp(Vector2.ZERO, viewport_size)
	if max_pos.x <= min_pos.x or max_pos.y <= min_pos.y:
		return Rect2()
	return Rect2(min_pos, max_pos - min_pos)


func _place_pointer(rect: Rect2, viewport_size: Vector2) -> void:
	# Small pointer, offset from the middle so it doesn't cover Rostam's face.
	var pointer_size: Vector2 = hand_icon.size
	var x := rect.position.x + rect.size.x * 0.64 - pointer_size.x * 0.28
	var y := rect.position.y - pointer_size.y * 0.55
	hand_icon.position = Vector2(
		clampf(x, 0.0, maxf(0.0, viewport_size.x - pointer_size.x)),
		clampf(y, 0.0, maxf(0.0, viewport_size.y - pointer_size.y))
	)


func _draw_focus(key: String, size: Vector2, show_pointer: bool) -> void:
	var norm: Rect2 = _focus_rect_for(key)
	var rect: Rect2 = Rect2(norm.position * size, norm.size * size)
	if key == "hero_hold_card":
		var live_rect: Rect2 = _hero_card_screen_rect(size)
		if live_rect.size != Vector2.ZERO:
			rect = live_rect
		else:
			# The 3D view can be created one frame later. Don't draw a false
			# red box over another card in the meantime.
			focus_a.visible = false
			focus_b.visible = false
			hand_icon.visible = false
			return
	focus_a.visible = rect.size != Vector2.ZERO
	focus_b.visible = false
	hand_icon.visible = focus_a.visible and show_pointer
	if not focus_a.visible:
		return
	focus_a.position = rect.position
	focus_a.size = rect.size
	if key in ["player_rows", "middle"]:
		focus_b.visible = true
		focus_b.position = rect.position + Vector2(rect.size.x * 0.52, 0)
		focus_b.size = Vector2(rect.size.x * 0.48, rect.size.y)
		focus_a.size.x *= 0.47
	if hand_icon.visible:
		_place_pointer(rect, size)

func _show_preview(mode: String, size: Vector2) -> void:
	hero_card_large.visible = mode == "hero"
	preview_cards.visible = mode in ["basic", "special"]
	if hero_card_large.visible:
		hero_card_large.position = Vector2(size.x * 0.31, size.y * 0.20)
		hero_card_large.size = Vector2(size.x * 0.29, size.y * 0.63)
		if hero_card_large.texture == null:
			hero_card_large.texture = load(HERO_PICTURE_PATH) as Texture2D
	if preview_cards.visible:
		var paths: Array[String] = [PAPER_PATH, ROCK_PATH, SCISSORS_PATH]
		if mode == "special":
			paths = [COLLECTOR_PATH, DISABLER_PATH, BUFFER_PATH]
		_fill_previews(paths)
		preview_cards.position = Vector2(size.x * 0.29 if mode == "basic" else size.x * 0.59, size.y * 0.56)
		preview_cards.size = Vector2(size.x * 0.49 if mode == "basic" else size.x * 0.39, size.y * 0.31)


func _fill_previews(paths: Array[String]) -> void:
	for child in preview_cards.get_children():
		preview_cards.remove_child(child)
		child.queue_free()
	for card_path: String in paths:
		var definition: CardDefinition = load(card_path) as CardDefinition
		if definition == null:
			continue
		var view := TextureRect.new()
		view.texture = definition.front_texture
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_cards.add_child(view)


func _build_ui() -> void:
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	dim = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)

	var red_border := StyleBoxFlat.new()
	red_border.bg_color = Color(0, 0, 0, 0)
	red_border.border_color = Color(0.93, 0.06, 0.045, 1)
	red_border.set_border_width_all(5)
	for i in 2:
		var p := Panel.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.visible = false
		p.add_theme_stylebox_override("panel", red_border)
		overlay.add_child(p)
		if i == 0:
			focus_a = p
		else:
			focus_b = p

	preview_cards = HBoxContainer.new()
	preview_cards.visible = false
	preview_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_cards.add_theme_constant_override("separation", 10)
	overlay.add_child(preview_cards)

	hero_card_large = TextureRect.new()
	hero_card_large.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_card_large.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_card_large.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_card_large.visible = false
	overlay.add_child(hero_card_large)

	hand_icon = TextureRect.new()
	hand_icon.texture = POINTER
	hand_icon.size = Vector2(64, 60)
	hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_icon.visible = false
	overlay.add_child(hand_icon)

	portrait = TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(portrait)

	dialogue = Panel.new()
	dialogue.name = "RostamDialogue"
	dialogue.mouse_filter = Control.MOUSE_FILTER_STOP
	var white_box := StyleBoxFlat.new()
	white_box.bg_color = Color(1.0, 0.997, 0.99, 1)
	white_box.border_color = Color(0.58, 0.49, 0.76, 1.0)
	white_box.set_border_width_all(2)
	white_box.set_corner_radius_all(11)
	dialogue.add_theme_stylebox_override("panel", white_box)
	overlay.add_child(dialogue)

	message = Label.new()
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	message.offset_left = 15
	message.offset_right = -15
	message.offset_top = 12
	message.offset_bottom = -13
	message.text_direction = Control.TEXT_DIRECTION_RTL
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_color_override("font_color", Color(0.13, 0.13, 0.12))
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(message)

	# Click the live-text white speech bubble to advance.
	bubble_click = Button.new()
	bubble_click.flat = true
	bubble_click.focus_mode = Control.FOCUS_NONE
	bubble_click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bubble_click.mouse_filter = Control.MOUSE_FILTER_STOP
	bubble_click.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	bubble_click.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	bubble_click.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	bubble_click.pressed.connect(_on_bubble_pressed)
	dialogue.add_child(bubble_click)


func _on_bubble_pressed() -> void:
	# These two screenshot steps explicitly teach press-and-hold on Rostam.
	# Clicking the dialogue must NOT skip them.
	if frame_index in [10, 39]:
		return
	_go_to(frame_index + 1)


func notify_hero_ability_opened(card: CardInstance) -> void:
	if not active or card == null or match_controller == null:
		return
	if card.owner_id != match_controller.local_player_id:
		return
	if frame_index in [10, 39]:
		print("[RostamStoryboard] HERO HOLD accepted | frame=", frame_index + 1)
		_go_to(frame_index + 1)


func notify_hero_ability_activated(card: CardInstance) -> void:
	if not active or card == null or match_controller == null:
		return
	if card.owner_id != match_controller.local_player_id:
		return
	if frame_index == 40:
		print("[RostamStoryboard] HERO ABILITY USED | Fury")
		_go_to(41)


func _apply_scripted_state(index: int) -> void:
	# Board snapshots are performed only when the corresponding supplied
	# screenshots first introduce them. They are NOT old tutorial phases.
	if match_controller == null or match_controller.state == null:
		return
	match index:
		7:
			# The reference already shows Rostam before the first hold lesson.
			_add_hero(match_controller.local_player_id, ROSTAM_DEF_PATH, SlotID.Type.FRONT_MIDDLE_0)
		11:
			_add_hero(match_controller.local_player_id, ROSTAM_DEF_PATH, SlotID.Type.FRONT_MIDDLE_0)
		15:
			# After the screenshot's instruction to play Scissors.
			_force_board(_player(), SCISSORS_PATH, SlotID.Type.FRONT_MIDDLE_1)
			_consume_mana(2)
		16:
			_add_hero(match_controller.bot_player_id, TAHMINEH_DEF_PATH, SlotID.Type.FRONT_MIDDLE_0)
			_force_board(_bot(), ROCK_PATH, SlotID.Type.FRONT_MIDDLE_1)
		28:
			var p_new: PlayerState = _player()
			if p_new != null:
				_replace_hand(p_new, [PAPER_PATH, ROCK_PATH, SCISSORS_PATH, COLLECTOR_PATH, DISABLER_PATH, BUFFER_PATH])
				p_new.mana_capacity = 3
				p_new.current_mana = 3
				_refresh_visuals()
		32:
			# Highlight that the hero was moved, without altering the actual
			# combat engine's hero move rules.
			pass
		35:
			var p_switch: PlayerState = _player()
			if p_switch != null and p_switch.hero != null and p_switch.hero.has_method("set_gesture_override"):
				p_switch.hero.call("set_gesture_override", CardGesture.Type.PAPER)
				_refresh_visuals()
		36:
			var p_four: PlayerState = _player()
			if p_four != null:
				p_four.mana_capacity = 4
				p_four.current_mana = 4
				_refresh_visuals()
		41:
			# The reference's final teaching section adds cards to the board.
			var p_final: PlayerState = _player()
			if p_final != null:
				_force_board(p_final, PAPER_PATH, SlotID.Type.BACK_LEFT)
				_force_board(p_final, ROCK_PATH, SlotID.Type.FRONT_LEFT)
				_refresh_visuals()
		44:
			var p_stack: PlayerState = _player()
			if p_stack != null:
				_force_board(p_stack, SCISSORS_PATH, SlotID.Type.BACK_MIDDLE_1)
				_refresh_visuals()


func _add_hero(player_id: int, path: String, slot_id: int) -> void:
	if match_controller == null or match_controller.engine == null:
		return
	var p: PlayerState = match_controller.state.get_player(player_id)
	if p == null:
		return
	if p.hero != null:
		# The regular match setup may have placed the Hero before tutorial.
		# Revealing it is required for 3D hold input and ability inspection.
		if not p.hero.hero_revealed:
			p.hero.hero_revealed = true
			_refresh_visuals()
		return
	var definition: HeroDefinition = load(path) as HeroDefinition
	if definition == null:
		push_warning("[RostamStoryboard] Hero missing: " + path)
		return
	var hero: CardInstance = match_controller.engine.place_hero(player_id, definition, slot_id)
	if hero != null:
		hero.hero_revealed = true
		if player_id == match_controller.local_player_id:
			_local_hero_id = hero.instance_id
		_refresh_visuals()


func _consume_mana(cost: int) -> void:
	var p: PlayerState = _player()
	if p != null:
		p.current_mana = maxi(0, p.current_mana - cost)
		_refresh_visuals()


func _replace_hand(player: PlayerState, paths: Array[String]) -> void:
	if player == null or match_controller == null:
		return
	for i in range(player.hand.size() - 1, -1, -1):
		var old: CardInstance = player.hand[i]
		player.hand.remove_at(i)
		if old != null:
			old.zone = CardZone.Type.DRAW
			player.draw_pile.append(old)
	for path: String in paths:
		var definition: CardDefinition = load(path) as CardDefinition
		if definition == null:
			continue
		var card: CardInstance = match_controller.engine.card_factory.create_card(definition, player.player_id)
		card.zone = CardZone.Type.HAND
		player.hand.append(card)
		if path == SCISSORS_PATH:
			_local_scissors_id = card.instance_id
		elif path == PAPER_PATH:
			_local_paper_id = card.instance_id


func _force_board(player: PlayerState, card_path: String, slot_id: int) -> void:
	if player == null or match_controller == null:
		return
	var existing: CardInstance = player.board.get_card(slot_id)
	if existing != null:
		return
	var definition: CardDefinition = load(card_path) as CardDefinition
	if definition == null:
		return
	var card: CardInstance = match_controller.engine.card_factory.create_card(definition, player.player_id)
	if player.board.place_card(slot_id, card):
		card.turn_played = match_controller.state.turn_number - 1
		card.reset_for_board_entry()
		_refresh_visuals()


func _set_dealer(paths: Array[String]) -> void:
	if match_controller == null or match_controller.state == null:
		return
	var dealer = match_controller.state.dealer
	if dealer == null:
		return
	var slots: Array[int] = DealerSlotID.all_slots()
	for i in range(mini(paths.size(), slots.size())):
		var old: CardInstance = dealer.slots.get(slots[i], null) as CardInstance
		if old != null:
			old.zone = CardZone.Type.DISCARD
			dealer.discard_pile.append(old)
		var definition: CardDefinition = load(paths[i]) as CardDefinition
		if definition == null:
			continue
		var card: CardInstance = match_controller.engine.card_factory.create_card(definition, 0)
		card.zone = CardZone.Type.DEALER_BOARD
		card.current_slot = slots[i]
		dealer.slots[slots[i]] = card


func _player() -> PlayerState:
	if match_controller == null or match_controller.state == null:
		return null
	return match_controller.state.get_player(match_controller.local_player_id)


func _bot() -> PlayerState:
	if match_controller == null or match_controller.state == null:
		return null
	return match_controller.state.get_player(match_controller.bot_player_id)


func _refresh_visuals() -> void:
	if match_controller != null and match_controller.has_method("refresh_tutorial_visual_state"):
		match_controller.call_deferred("refresh_tutorial_visual_state")


func _finish() -> void:
	active = false
	visible = false
	var cfg := ConfigFile.new()
	cfg.load(FINISHED_FILE)
	cfg.set_value("tutorial", "completed", true)
	cfg.save(FINISHED_FILE)
	if match_controller != null and match_controller.hud != null:
		match_controller.hud.set_interaction_enabled(true)
	print("[RostamStoryboard] FINISHED | 49/49")
	get_tree().reload_current_scene()
