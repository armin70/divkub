class_name ChampionSkillLoadoutPanel
extends Control

const MenuArt = preload("res://ui/menu/menu_skin.gd")
const SKILLS = preload("res://meta/champion_skill_catalog.gd")
const NAMES = {"rostam": "رستم", "tahmineh": "تهمینه", "afrasiab": "افراسیاب"}

var hero_key: String = "rostam"
var _status: Label
var _list: VBoxContainer
var _summary: Label
var _rebuild_requested: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	RPSMeta.changed.connect(_schedule_refresh)
	_create_ui()
	_refresh()

func _exit_tree() -> void:
	if RPSMeta.changed.is_connected(_schedule_refresh):
		RPSMeta.changed.disconnect(_schedule_refresh)

func _create_ui() -> void:
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.02, 0.04, 0.97)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuArt.place(veil, self, Rect2(0, 0, 2400, 1080))

	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", MenuArt.style(Color("211c30"), Color("5ad9cf"), 20))
	MenuArt.place(panel, self, Rect2(230, 75, 1920, 945))
	MenuArt.label(self, "Skill Loadout / چیدمان مهارت‌ها", Rect2(315, 97, 1470, 80), 53, Color("efce85"))
	MenuArt.text_button(self, "× بستن", Rect2(1840, 108, 215, 65), _close)
	for i: int in range(3):
		var id: String = ["rostam", "tahmineh", "afrasiab"][i]
		MenuArt.text_button(self, String(NAMES[id]), Rect2(345 + i * 500, 200, 455, 64), _select.bind(id))
	_summary = MenuArt.label(self, "", Rect2(310, 275, 1680, 65), 37, Color("64e0d5"))
	MenuArt.label(self, "مهارت‌های قهرمان اصلی رایگان‌اند. مهارت‌های زیر فقط با لول و Notch باز می‌شوند.", Rect2(315, 339, 1700, 57), 29)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MenuArt.place(scroll, self, Rect2(350, 414, 1680, 520))
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 11)
	scroll.add_child(_list)
	_status = MenuArt.label(self, "برای فعال کردن روی EQUIP بزن؛ ظرفیت را نمی‌توان رد کرد.", Rect2(315, 943, 1730, 55), 24, Color("d7c8d4"))

func _schedule_refresh() -> void:
	if _rebuild_requested:
		return
	_rebuild_requested = true
	call_deferred("_refresh")

func _refresh() -> void:
	_rebuild_requested = false
	if not is_inside_tree() or not is_instance_valid(_list):
		return
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var level: int = int(RPSMeta.get_champion_progress(hero_key)["level"])
	var selected: Array[String] = RPSMeta.get_champion_loadout(hero_key)
	_summary.text = "%s | Level %d | Notch %d / %d" % [
		NAMES[hero_key], level, RPSMeta.get_used_notches(hero_key), RPSMeta.get_notch_capacity(hero_key)]
	for skill: Dictionary in SKILLS.get_skills(hero_key):
		var skill_id: String = String(skill["id"])
		var unlocked: bool = level >= int(skill["level"])
		var equipped: bool = selected.has(skill_id)
		var frame := PanelContainer.new()
		frame.custom_minimum_size = Vector2(1580, 97)
		frame.add_theme_stylebox_override("panel", MenuArt.style(Color("323047"), Color("659c9b") if equipped else Color("65576b"), 9))
		_list.add_child(frame)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		frame.add_child(row)
		var description := Label.new()
		description.text = "%s  |  %s  |  LV %d  |  %d Notch\n%s" % [
			skill["name"], "ACTIVE" if skill["active"] else "PASSIVE",
			int(skill["level"]), int(skill["notch"]), skill["description"]]
		description.add_theme_font_size_override("font_size", 22)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		var button := Button.new()
		button.custom_minimum_size = Vector2(205, 75)
		button.add_theme_font_size_override("font_size", 27)
		button.text = "UNEQUIP" if equipped else ("EQUIP" if unlocked else "LOCKED")
		button.disabled = not unlocked
		if unlocked:
			button.disabled = not equipped and RPSMeta.get_used_notches(hero_key) + int(skill["notch"]) > RPSMeta.get_notch_capacity(hero_key)
		button.pressed.connect(_toggle.bind(skill_id, not equipped))
		row.add_child(button)

func _select(id: String) -> void:
	hero_key = id
	_refresh()

func _toggle(id: String, equip: bool) -> void:
	if not RPSMeta.set_champion_skill_equipped(hero_key, id, equip):
		_status.text = "Level یا Notch کافی نیست."
	else:
		_status.text = "Loadout ذخیره شد؛ در نبرد آفلاین بعدی اعمال می‌شود."
	_schedule_refresh()

func _close() -> void:
	queue_free()
