class_name RostamTutorialController
extends CanvasLayer

## ONE tutorial only. Every visible dialogue is an ordered entry in
## rostam_storyboard_frames.gd. No inherited legacy controller, no old steps.
## Yellow annotation notes are excluded. Dialogue is always real Unicode text.

const STORY = preload("res://game/tutorial/rostam_storyboard_frames.gd")
const BUBBLE_LAYOUT = preload("res://game/tutorial/rostam_dialogue_layout.gd")
const POINTER: Texture2D = preload("res://game/tutorial/rostam_pointer.png")
const HERO_PICTURE_PATH := "res://assets/heroes/rostam.png"
const ROSTAM_DEF_PATH := "res://data/heroes/rostam_hero.tres"
const TAHMINEH_DEF_PATH := "res://data/heroes/tahmineh_hero.tres"
const PAPER_PATH := "res://data/cards/normal_paper.tres"
const ROCK_PATH := "res://data/cards/normal_rock.tres"
const SCISSORS_PATH := "res://data/cards/normal_scissors.tres"
const COLLECTOR_PATH := "res://data/cards/collector_paper.tres"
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
var _mouth: Polygon2D
var _speech: Tween
var _refresh_pending := false
var _last_size := Vector2.ZERO
var _focus_time: float = 0.0
var _local_scissors_id: int = -1
var _local_paper_id: int = -1
var _local_hero_id: int = -1

var overlay: Control
var dim: ColorRect
var dialogue: Panel
var portrait: TextureRect
var message: Label
const ACTIONS := [10,11,16,26,29,32,36,38,39,40,44]
var bubble_click: Button
var _casting := false
var _attack: Button
var focus_a: Panel
var focus_b: Panel
var hand_icon: TextureRect
var second_hand: TextureRect
var skill_hand: TextureRect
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
	_set_dealer(["", "", DEALER_ROCK_PATH, DEALER_SCISSORS_PATH])


func start() -> void:
	if active:
		return
	active = true
	match_controller.hero_power_control.set_process(false)
	match_controller.hero_power_control.hide()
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
	if frame_index == 32: return card == _player().hero
	if frame_index == 44: return card == _player().board.get_card(SlotID.Type.FRONT_MIDDLE_0)
	if frame_index == 16:
		return card.definition.card_id == &"normal_scissors" and card.zone == CardZone.Type.HAND
	if frame_index == 36:
		return card.definition.card_id == &"normal_paper" and card.zone == CardZone.Type.HAND
	if frame_index == 38:
		return card.definition.card_id == &"normal_scissors" and card.zone == CardZone.Type.HAND
	return false


func can_drop(card: CardInstance, place: CardPlace3D) -> bool:
	if not active:
		return true
	if card == null or place == null or match_controller == null:
		return false
	if place.kind != CardPlace3D.Kind.PLAYER_BOARD or place.owner_id != match_controller.local_player_id:
		return false
	if frame_index in [32,44]: return can_start_drag(card) and place.logical_id == SlotID.Type.FRONT_LEFT
	if frame_index == 16:
		return can_start_drag(card) and place.logical_id == SlotID.Type.FRONT_MIDDLE_0
	if frame_index == 36 or frame_index == 38:
		return can_start_drag(card) and place.logical_id == _player().hero.current_slot
	return false


func can_press_end_turn() -> bool:
	# The battle button becomes available on the two screenshots that ask
	# the player to press it. It is not prematurely enabled on other frames.
	return not active


func can_toggle_keep_card() -> bool:
	return not active


func try_handle_card_tap(_card: CardInstance) -> bool:
	return false

func notify_drag_started(_card: CardInstance) -> void:
	pass


func notify_successful_drop(card: CardInstance, _original_zone: CardZone.Type, _slot_id: int) -> void:
	if not active or card == null:
		return
	if frame_index in [16,32,36,38,44]:
		_go_to(frame_index + 1)


func notify_wrong_action() -> void:
	if not active:
		return
	# Do not change the supplied dialogue text on an invalid move.
	_focus_time = 0.0


func notify_end_turn_pressed() -> void:
	pass


func execute_scripted_bot_turn() -> bool:
	# The tutorial state is authored explicitly below; the regular bot must
	# not inject unrelated actions from the old training scenario.
	return active


func wait_before_combat() -> void:
	return


func prepare_next_dealer_before_finish_combat() -> void:
	# DealerMover draws from the end. Keep random dealer abilities out of the lesson.
	for path in [DEALER_SCISSORS_PATH, DEALER_ROCK_PATH, DEALER_PAPER_PATH, DEALER_ROCK_PATH]:
		var card: CardInstance = match_controller.engine.card_factory.create_card(load(path), 0)
		card.zone = CardZone.Type.DRAW
		match_controller.state.dealer.draw_pile.append(card)


func prepare_new_turn_state() -> void:
	if frame_index == 23:
		_replace_hand(_player(), [PAPER_PATH,ROCK_PATH])


func notify_combat_finished() -> void:
	# No auto-skip: each uploaded screenshot has exactly one frame in order.
	return


func sync_visual_visibility() -> void:
	if not active: return
	for card in _player().hand:
		var view = match_controller.card_views.get(card.instance_id)
		if view and view.is_face_up != (frame_index >= 3): view.set_face_up(frame_index >= 3)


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
	var size := get_viewport().get_visible_rect().size
	if size != _last_size:
		_show_frame(_frames[frame_index])
	var data: Dictionary = _frames[frame_index]
	_draw_focus(data.get("focus",""),size,data.get("pointer",false))

func _unhandled_key_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_SPACE, KEY_RIGHT]:
			_on_bubble_pressed()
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
	bubble_click.visible = frame_index not in ACTIONS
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
	_last_size = size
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

	if frame_index == 28:
		x = size.x * 0.73
		width = size.x * 0.25
	width = minf(width, size.x - 20.0)
	x = clampf(x, 8.0, size.x - width - 8.0)

	var font_size := clampi(int(size.y * 0.029), 22, 34)
	if text_body.length() > 135:
		font_size -= 3
	var approx_chars: float = maxf(14.0, (width - 30.0) / (float(font_size) * 0.55))
	var estimated_lines: int = 0
	for explicit_line: String in text_body.split("\n"):
		estimated_lines += maxi(1, int(ceil(float(explicit_line.length()) / approx_chars)))
	var required_height: float = 25.0 + float(estimated_lines) * float(font_size) * 1.65
	height = minf(maxf(115, required_height), size.y * 0.74)
	y = clampf(y, 8.0, maxf(8.0, size.y - height - 8.0))
	dialogue.position = Vector2(x, y)
	dialogue.size = Vector2(width, height)

	message.text = text_body
	message.add_theme_font_size_override("font_size", font_size)
	message.text_direction = Control.TEXT_DIRECTION_RTL
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	message.visible = true
	var w := minf(320, minf(width * 0.55, (y - 10) * 1.28))
	portrait.size = Vector2(w,w*0.77)
	portrait.position = Vector2(x + (width-w if side != "left" else 0.0),y-portrait.size.y+2)
	portrait.pivot_offset = Vector2(w*0.5,portrait.size.y)
	# Coordinates relative to the cropped champion illustration.
	_mouth.position = portrait.size * Vector2(217.5/414.0,89.0/319.0)
	_mouth.scale = Vector2(w/414.0,0.0)
	if _speech:
		_speech.kill()
	portrait.rotation = 0
	portrait.scale = Vector2.ONE
	message.visible_ratio = 0.0
	var duration := clampf(text_body.length()/48.0,0.65,3.8)
	_speech = create_tween()
	_speech.tween_property(message,"visible_ratio",1.0,duration)
	_speech.parallel().tween_method(_speak,0.0,1.0,duration)

	var focus_key: String = str(data.get("focus", ""))
	_draw_focus(focus_key, size, bool(data.get("pointer", false)))
	_show_preview(str(data.get("preview", "")), size)


func _speak(t: float) -> void:
	var beat := sin(t*PI) * sin(t*TAU*4)
	var index := clampi(int(t*message.text.length()),0,maxi(0,message.text.length()-1))
	var speaking := not message.text.is_empty() and not message.text[index] in " ،.؟!\n"
	_mouth.scale.y = _mouth.scale.x * absf(sin(t * PI * message.text.length()/4.0)) if speaking and t < 1 else 0.0
	portrait.rotation = beat*0.024
	portrait.scale = Vector2.ONE * (1.0 + beat*0.018)

func _join(a: Rect2,b: Rect2) -> Rect2:
	if not b.has_area(): return a
	return a.merge(b) if a.has_area() else b

func _slot(player: int, slot: int) -> Rect2:
	var layout = match_controller.game_layout
	var anchor: Node3D
	if player == 0:
		anchor = layout.get_dealer_anchor(slot)
	else:
		var place = layout.get_board_place(player,slot)
		if place: anchor = place.card_anchor
	return _card_rect(anchor)

func _focus_rect_for(key: String) -> Rect2:
	var result := Rect2()
	var local: int = match_controller.local_player_id
	var hero := _active_local_hero_view()
	var camera := get_viewport().get_camera_3d()
	if camera == null: return result
	match key:
		"hero_health","hero_type":
			if hero:
				var badge: Node3D = hero.get("hero_hp_label" if key=="hero_health" else "hero_type_icon")
				if badge and badge.is_visible_in_tree():
					var r := clampf(_card_rect(hero).size.x*0.18,26,54)
					return Rect2(camera.unproject_position(badge.global_position)-Vector2.ONE*r,Vector2.ONE*r*2)
		"hero_hold_card","hero_slot","hero_power": return _card_rect(hero)
		"enemy":
			if _bot().hero: return _card_rect(match_controller.card_views.get(_bot().hero.instance_id))
		"switch": return _slot(local,SlotID.Type.FRONT_MIDDLE_0)
		"bottom": return _slot(local,SlotID.Type.FRONT_LEFT)
		"dealer_middle": return _slot(0,1).merge(_slot(0,2))
		"board","middle","dealer","player_rows":
			if key not in ["player_rows","middle"]:
				for slot in DealerSlotID.all_slots():
					result = _join(result,_slot(0,slot))
			if key != "dealer":
				for player in [1,2]:
					if key == "player_rows" and player != local: continue
					for slot in SlotID.all_slots():
						if key == "middle" and slot % 4 not in [1,2]: continue
						result = _join(result,_slot(player,slot))
		"hand","paper","scissors","special":
			for card: CardInstance in _player().hand:
				if key == "special" and card.definition.resource_path not in [COLLECTOR_PATH,DISABLER_PATH,BUFFER_PATH]: continue
				if key not in ["hand","special"] and card.definition.card_id != StringName("normal_"+key): continue
				result = _join(result,_card_rect(match_controller.card_views.get(card.instance_id)))
		"score":
			var button: Node3D = match_controller.get_parent().find_child("SpecialButton",true,false)
			if button:
				var pos := camera.unproject_position(button.global_position)
				var edge := camera.unproject_position(button.to_global(Vector3.RIGHT * 1.65))
				return Rect2(pos,Vector2.ZERO).grow(maxf(pos.distance_to(edge),54))
		"mana":
			var pool: ManaPool3D = match_controller._get_mana_pool()
			if pool:
				for orb in pool.mana_icons:
					if orb and orb.is_visible_in_tree():
						var point := camera.unproject_position(orb.global_position)
						result = _join(result,Rect2(point,Vector2.ZERO).grow(48))

	return result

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


func _card_rect(hero_view: Node3D) -> Rect2:
	var viewport_size := get_viewport().get_visible_rect().size
	# Use the actual HeroCard3D placed on the board, never a fixed screenshot
	# coordinate and never a giant preview TextureRect.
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


func _place_pointer(rect: Rect2, viewport_size: Vector2, icon: TextureRect, preferred := Vector2(1,-1)) -> void:
	# The original fingertip is at (543, 20) in the hand sprite.
	var width := clampf(viewport_size.y * 0.079, 56.0, 94.0)
	icon.size = Vector2(width, width * 584.0 / 564.0)
	var safe := Rect2(Vector2.ZERO, viewport_size).grow(-3)
	var best := INF
	var origin := Vector2.ZERO
	var flip := Vector2.ZERO
	for direction in [Vector2(1,1), Vector2(-1,1), Vector2(1,-1), Vector2(-1,-1)]:
		var mirror: Vector2 = (Vector2.ONE + direction) * 0.5
		var tip: Vector2 = rect.get_center() + rect.size * Vector2(0.33,0.22) * direction
		var hotspot: Vector2 = Vector2(543.0/564.0,20.0/584.0)
		if mirror.x > 0: hotspot.x = 1.0-hotspot.x
		if mirror.y == 0: hotspot.y = 1.0-hotspot.y
		var pos: Vector2 = tip - hotspot * icon.size
		var bounds := Rect2(pos,icon.size)
		var penalty := 0.0 if safe.encloses(bounds) else 100000.0
		penalty += direction.distance_squared_to(preferred)
		penalty += bounds.intersection(dialogue.get_rect()).get_area()
		penalty += bounds.intersection(portrait.get_rect()).get_area()
		if penalty < best:
			best = penalty
			origin = pos
			flip = mirror
	icon.flip_h = flip.x > 0
	icon.flip_v = flip.y == 0
	icon.position = origin.clamp(safe.position,safe.end-icon.size)

func _draw_focus(key: String, size: Vector2, show_pointer: bool) -> void:
	var rect := _focus_rect_for(key).intersection(Rect2(Vector2.ZERO,size))
	_attack.visible = frame_index == 26 and not rect.has_area()
	if _attack.visible:
		_attack.position = Vector2(40,size.y-150)
	if frame_index not in [3,4,5,6] and rect.has_area() and dialogue.get_rect().intersects(rect) and rect.size.x < size.x * 0.65:
		var old_x := dialogue.position.x
		dialogue.position.x = 24 if rect.get_center().x > size.x*0.5 else size.x-dialogue.size.x-24
		portrait.position.x += dialogue.position.x-old_x
	focus_a.visible = rect.size != Vector2.ZERO
	focus_b.visible = false
	second_hand.hide()
	skill_hand.hide()
	if frame_index in [11,40]:
		var popup = get_tree().root.get_node_or_null("HeroFirstAbilityPopup")
		if popup and popup.visible:
			var control: Control = popup._activate if popup._panel.visible else popup._buttons[""]
			hand_icon.hide()
			if control.is_visible_in_tree():
				skill_hand.show()
				_place_pointer(control.get_global_rect(),size,skill_hand,Vector2(-1,1))
			return
		show_pointer = true
	hand_icon.visible = focus_a.visible and show_pointer
	if not focus_a.visible:
		return
	focus_a.position = rect.position
	focus_a.size = rect.size
	if frame_index in [16,36,38]:
		var target := _slot(match_controller.local_player_id,SlotID.Type.FRONT_MIDDLE_0) if frame_index == 16 else _card_rect(_active_local_hero_view())
		focus_b.visible = target.has_area()
		focus_b.position = target.position
		focus_b.size = target.size
		if match_controller.dragged_card != null: rect = target
	if hand_icon.visible:
		var local: int = match_controller.local_player_id
		var preferred := Vector2(1,-1)
		match frame_index:
			3: rect = _slot(local,SlotID.Type.BACK_LEFT)
			4: rect = _slot(0,DealerSlotID.Type.LEFT)
			6,22,23:
				var rows := frame_index == 6
				rect = _slot(local,SlotID.Type.FRONT_MIDDLE_1) if rows else _slot(0,2)
				var other := _slot(local,SlotID.Type.BACK_MIDDLE_0) if rows else _slot(0,1)
				second_hand.visible = other.has_area()
				_place_pointer(other,size,second_hand)
			9,10: preferred = Vector2(-1,-1)
			16,35,36,38,47:
				if match_controller.dragged_card == null:
					# Point within the exposed strip of an overlapping hand card.
					rect.size.x = minf(rect.size.x,size.y*0.085)
		_place_pointer(rect, size, hand_icon, preferred)
	if frame_index in [32,44,47]:
		var extra := _slot(match_controller.local_player_id,SlotID.Type.FRONT_LEFT if frame_index in [32,44] else SlotID.Type.FRONT_MIDDLE_1)
		focus_b.visible = extra.has_area()
		focus_b.position = extra.position
		focus_b.size = extra.size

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
		preview_cards.position = size * (Vector2(0.255,maxf(0.42,dialogue.get_rect().end.y/size.y+0.01)) if mode == "basic" else Vector2(0.15,0.26))
		preview_cards.size = size * (Vector2(0.49,0.36) if mode == "basic" else Vector2(0.56,0.49))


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
	red_border.border_color = Color("ffcf56")
	red_border.set_corner_radius_all(15)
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
	preview_cards.layout_direction = Control.LAYOUT_DIRECTION_LTR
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
	hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var sprite := AtlasTexture.new()
	sprite.atlas = POINTER
	sprite.region = Rect2(0,0,564,584)
	hand_icon.texture = sprite
	hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_icon.visible = false
	overlay.add_child(hand_icon)
	second_hand = hand_icon.duplicate() as TextureRect
	overlay.add_child(second_hand)
	var skill_layer := CanvasLayer.new()
	skill_layer.layer = 151
	add_child(skill_layer)
	skill_hand = hand_icon.duplicate() as TextureRect
	skill_layer.add_child(skill_hand)

	portrait = TextureRect.new()
	var crop := AtlasTexture.new()
	crop.atlas = preload("res://assets/menu/champions/portrait_rostam_default.png")
	crop.region = Rect2(85,62,414,319)
	portrait.texture = crop
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(portrait)
	_mouth = Polygon2D.new()
	_mouth.polygon = PackedVector2Array([Vector2(-7,0),Vector2(-2,-1),Vector2(7,0),Vector2(3,3),Vector2(-2,3)])
	_mouth.rotation = 0.16
	_mouth.color = Color("371714")
	portrait.add_child(_mouth)

	dialogue = Panel.new()
	dialogue.name = "RostamDialogue"
	dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var white_box := StyleBoxFlat.new()
	white_box.bg_color = Color(1.0, 0.997, 0.99, 1)
	white_box.border_color = Color(0.58, 0.49, 0.76, 1.0)
	white_box.set_border_width_all(2)
	white_box.set_corner_radius_all(11)
	dialogue.add_theme_stylebox_override("panel", white_box)
	overlay.add_child(dialogue)

	message = Label.new()
	message.add_theme_font_override("font",preload("res://ui/menu/menu_skin.gd").FONT)
	message.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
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

	# Catch taps anywhere only during narration.
	bubble_click = Button.new()
	bubble_click.flat = true
	bubble_click.focus_mode = Control.FOCUS_NONE
	bubble_click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bubble_click.mouse_filter = Control.MOUSE_FILTER_STOP
	bubble_click.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	bubble_click.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	bubble_click.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	bubble_click.pressed.connect(_on_bubble_pressed)
	overlay.add_child(bubble_click)
	_attack = Button.new()
	_attack.text = "حملهٔ ویژه"
	_attack.size = Vector2(260,100)
	_attack.pressed.connect(match_controller._on_special_attack_requested)
	overlay.add_child(_attack)


func _on_bubble_pressed() -> void:
	if active and not _casting and frame_index not in ACTIONS:
		if frame_index in [23,37,42]:
			await _play_round()
		else:
			_go_to(frame_index + 1)


func _play_round() -> void:
	var engine: MatchEngine = match_controller.engine
	if match_controller.interaction_locked or match_controller.state.phase != MatchPhase.Type.MAIN:
		return
	_casting = true
	hide()
	engine.set_player_ready(match_controller.local_player_id)
	engine.set_player_ready(match_controller.bot_player_id)
	match_controller.pending_local_cards.clear()
	await match_controller._start_animated_combat()
	if not active or match_controller.state.is_game_over(): return
	_casting = false
	show()
	_go_to(frame_index + 1)


func play_special() -> void:
	_casting = true
	hide()
	match_controller.interaction_locked = true
	await match_controller._play_special_attack_feedback(match_controller.local_player_id)
	match_controller.interaction_locked = false
	_casting = false
	if active:
		show()
		_go_to(27)


func inspected(card: CardInstance) -> void:
	if active and frame_index == 29 and card in _player().hand and card.definition.resource_path in [COLLECTOR_PATH,DISABLER_PATH,BUFFER_PATH]:
		match_controller.card_detail_overlay.closed.connect(_inspection_closed, CONNECT_ONE_SHOT)


func _inspection_closed() -> void:
	if active and frame_index == 29:
		_go_to(30)


func _show_cast(player: PlayerState) -> void:
	_casting = true
	hide()
	# The deferred board rebuild replaces every card view. Bind to the new hero.
	await get_tree().process_frame
	if not active:
		_casting = false
		return
	await match_controller._play_hero_active_ground_feedback(player.player_id)
	_casting = false
	if active: show()


func notify_hero_ability_opened(card: CardInstance) -> void:
	if not active or card == null or match_controller == null:
		return
	if card.owner_id != match_controller.local_player_id:
		return
	if frame_index in [10, 39]:
		print("[RostamStoryboard] HERO HOLD accepted | frame=", frame_index + 1)
		_go_to(frame_index + 1)


func notify_hero_details_closed(card: CardInstance) -> void:
	if active and frame_index == 11 and card == _player().hero:
		_go_to(12)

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
		0,3:
			sync_visual_visibility()
		7:
			# The reference already shows Rostam before the first hold lesson.
			_add_hero(match_controller.local_player_id, ROSTAM_DEF_PATH, SlotID.Type.FRONT_MIDDLE_1)
		18:
			_add_hero(match_controller.bot_player_id, TAHMINEH_DEF_PATH, SlotID.Type.FRONT_MIDDLE_1)
			_force_board(_bot(), ROCK_PATH, SlotID.Type.FRONT_RIGHT)
		22:
			_set_dealer(["", DEALER_PAPER_PATH, DEALER_ROCK_PATH, DEALER_SCISSORS_PATH])
			_refresh_visuals()
		25:
			_player().energy_points = HeroEnergyControl.MAX_ENERGY
		27:
			_replace_hand(_player(), [PAPER_PATH, ROCK_PATH, COLLECTOR_PATH, DISABLER_PATH, BUFFER_PATH])
			_refresh_visuals()
		30:
			_player().mana_capacity = 3
			_player().current_mana = 3
			_refresh_visuals()

		38:
			_replace_hand(_player(), [SCISSORS_PATH, ROCK_PATH, COLLECTOR_PATH, DISABLER_PATH, BUFFER_PATH])
			_player().mana_capacity = 4
			_player().current_mana = 4
			_refresh_visuals()
		41:
			_player().board.move_card(_player().hero.current_slot, SlotID.Type.FRONT_MIDDLE_1)
			_refresh_visuals()
			_show_cast(_player())
		42:
			var enemy := _bot()
			enemy.current_mana = 2
			if match_controller.engine.activate_hero_active(enemy.player_id):
				match_controller._refresh_board_shield_visuals(true)
				_show_cast(enemy)
		43:
			var p := _player()
			p.current_mana = 2
			_force_board(p, PAPER_PATH, SlotID.Type.FRONT_LEFT)
			_force_board(p, ROCK_PATH, SlotID.Type.BACK_MIDDLE_1)
			_force_board(p, SCISSORS_PATH, SlotID.Type.FRONT_RIGHT)
			_replace_hand(p,[PAPER_PATH,COLLECTOR_PATH,DISABLER_PATH,BUFFER_PATH])
			_refresh_visuals()
		46:
			var p := _player()
			p.board.move_card(p.hero.current_slot, SlotID.Type.FRONT_RIGHT)
			_retire(p, SlotID.Type.FRONT_MIDDLE_1)
			p.board.move_card(SlotID.Type.FRONT_MIDDLE_0, SlotID.Type.FRONT_MIDDLE_1)
			p.board.get_card(SlotID.Type.FRONT_MIDDLE_1).turn_played = match_controller.state.turn_number
			_refresh_visuals()


func _retire(player: PlayerState, slot: int) -> void:
	var card := player.board.remove_card(slot)
	if card:
		card.zone = CardZone.Type.DISCARD
		player.discard_pile.append(card)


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
		dealer.slots[slots[i]] = null
		if paths[i].is_empty(): continue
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
	if not _refresh_pending:
		_refresh_pending = true
		_flush_visuals.call_deferred()

func _flush_visuals() -> void:
	_refresh_pending = false
	if active and is_instance_valid(match_controller):
		match_controller.refresh_tutorial_visual_state()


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
