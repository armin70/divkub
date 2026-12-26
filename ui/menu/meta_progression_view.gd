class_name MetaProgressionView
extends Control

## Chamrosh Meta UI v2 — reference-art UI with touch timeline and slot-based loadout.
## This view never applies combat effects: RPSMeta saves the build and combat reads it.

const MenuArt = preload("res://ui/menu/menu_skin.gd")
const Skills = preload("res://meta/champion_skill_catalog.gd")
const DebugPanel = preload("res://ui/menu/meta_debug_panel.gd")
const ART := "res://ui/menu/meta_redesign/"
const HERO_KEYS: Array[String] = ["rostam", "tahmineh", "afrasiab"]
const HERO_NAMES := {"rostam": "رستم", "tahmineh": "تهمینه", "afrasiab": "افراسیاب"}
const GOLD := Color("f6d79a")
const CYAN := Color("73e7e0")
const WHITE := Color("f0e5d7")
const MUTED := Color("a9a4b7")
const ERROR := Color("ff909d")
const MAX_VISIBLE_SLOTS := 3
const LEVEL_TRACK_RECT := Rect2(329, 847, 1520, 187)
const LEVEL_MARKER_GAP := 355.0
const LEVEL_MARKER_FIRST := 84.0
const LEVEL_MARKER_SIZE := 144.0
const UNLOCK_LEVELS: Array[int] = [2, 3, 6, 9, 12, 16]

# The skill IDs and mechanics are the original catalog's; this only localizes UI.
const NAMES_FA := {
	"seven_khans": "هفت‌خوان",
	"palangi_armor": "زره پلنگی",
	"naaz_sleep": "خواب ناز",
	"legendary_pahlevoon": "پهلوان افسانه‌ای",
	"rakhsh_active": "محافظت رخش (فعال)",
	"rakhsh_passive": "محافظت رخش (غیرفعال)",
	"vakandan_stone": "سنگ واکاندان",
	"switching_queen": "ملکه جابه‌جایی",
	"motherhood": "مادری",
	"patience": "شکیبایی",
	"guardian_angel": "فرشته نگهبان",
	"motherhood_plus": "مادری پلاس",
	"devils_bargain": "معامله شیطان",
	"hunger": "گرسنگی",
	"trickster": "حقه‌باز",
	"eye_toran": "چشم توران",
	"poison_dagger": "خنجر سمی",
	"thirst_war": "عطش جنگ"
}
const DESCRIPTIONS_FA := {
	"seven_khans": "با تکمیل هر چرخه کامل سنگ، کاغذ و قیچی، ۵ امتیاز به دست می‌آوری.",
	"palangi_armor": "وقتی رستم خواب است، هر برخوردی که در آن شکست بخوری ۵ امتیاز به تو می‌دهد.",
	"naaz_sleep": "مهارت فعال: رستم به انتخاب تو در این نوبت می‌خوابد؛ بعد از خشم بعدی، خوابِ پس از خشم را نخواهد داشت.",
	"legendary_pahlevoon": "وقتی رستم فقط ۱ جان داشته باشد، کارت‌های خودی در هر برخورد سنگ، کاغذ، قیچی ۳ امتیاز اضافه می‌گیرند.",
	"rakhsh_active": "مهارت فعال: نجات رستم را آماده کن. پیش از برخورد بعدی که به شکست او می‌انجامد، رخش او را از آن موقعیت جابه‌جا می‌کند.",
	"rakhsh_passive": "مهارت غیرفعال: یک بار در هر مسابقه، رخش به‌صورت خودکار رستم را از برخوردِ بازنده نجات می‌دهد و جابه‌جا می‌کند.",
	"vakandan_stone": "هر بار سپر تهمینه یک شکست را به مساوی تبدیل کند، ۵ امتیاز دریافت می‌کنی.",
	"switching_queen": "پس از هر چرخه کامل سنگ، کاغذ و قیچی، یک کارت خودی دیگر به‌صورت تصادفی ۱ سپر می‌گیرد؛ حداکثر ۳ سپر.",
	"motherhood": "مهارت فعال: تهمینه در این نوبت ریشه‌دار و نوعش قفل می‌شود، اما جریمه ریشه/قفل نوع از Shield Lock بعدی حذف می‌شود.",
	"patience": "وقتی تهمینه ریشه‌دار است، هر برخورد مساوی یا شکست، ۱۰ امتیاز به تو می‌دهد.",
	"guardian_angel": "مهارت فعال: یکی از سپرهای تهمینه را مصرف کن و به دیگر کارت‌های خودی در همان ستون، هر کدام ۱ سپر بده.",
	"motherhood_plus": "مهارت فعال: تهمینه برای این نوبت ریشه‌دار و نوعش قفل می‌شود؛ همه کارت‌های دیگر خودی روی زمین ۱ سپر می‌گیرند.",
	"devils_bargain": "مهارت فعال: یک کارت سم از دسته کارت‌های کشیدنی حریف حذف کن و ۱۰ امتیاز بگیر.",
	"hunger": "مهارت فعال: ۱ جان قهرمان از دست بده تا ۳ کارت سم به دستت اضافه شود.",
	"trickster": "مهارت فعال: کارت غیرقهرمان حریف که مقابل افراسیاب است به دسته کشیدنی حریف برمی‌گردد و هزینه مانای آن حداقل ۱۰ می‌شود.",
	"eye_toran": "مهارت فعال: اگر دسته کشیدنی حریف دست‌کم ۲ سم داشته باشد، نوع سنگ/کاغذ/قیچی قهرمان حریف را آشکار کن.",
	"poison_dagger": "مهارت فعال: برد بعدی افراسیاب در نبرد قهرمان‌ها، به جای آسیب مستقیم به جان، ۳ کارت سم به دسته حریف اضافه می‌کند.",
	"thirst_war": "مهارت فعال: همه سم‌های دسته کشیدنی حریف را مصرف کن؛ برای هر سم ۵ امتیاز دریافت کن."
}

var _page: String = "champions" # champions / level / skills
var _hero_key: String = "rostam"
var _hero_selection_destination: String = "level"
var _preview_level: int = 1
var _focused_skill_id: String = ""
var _armed_skill_id: String = ""
var _replace_slot: int = -1
var _notice: String = ""
var _countdown: Label
var _last_clock_second: int = -1
var _redraw_queued: bool = false

# Timeline remains a movable continuous strip, rather than prev/next buttons.
var _timeline_strip: Control
var _timeline_badges: Array[Dictionary] = []
var _timeline_scroll: float = 0.0
var _timeline_press_x: float = 0.0
var _timeline_last_x: float = 0.0
var _timeline_press_active: bool = false
var _timeline_moved: bool = false
var _timeline_keep_position: bool = false

# Skill drag/drop and click-to-replace both use the same validated save methods.
var _skill_hit_rects: Dictionary = {}
var _slot_hit_rects: Array[Rect2] = []
# Central pointer handler; one gesture can begin on a grid skill or an equipped slot.
# We intentionally do not attach separate GUI buttons on skill diamonds: they
# previously stole the release event and some levels opened the Level screen.
var _pointer_source: String = "" # mouse / touch
var _pointer_index: int = -1
var _pointer_origin: Vector2 = Vector2.ZERO
var _pointer_dragging: bool = false
var _pointer_skill_id: String = ""
var _pointer_slot_index: int = -1
var _pointer_level: int = -1
var _drag_ghost: TextureRect
var _last_touch_at_ms: int = -10000

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20
	_hero_key = RPSMeta.get_active_champion()
	_preview_level = int(RPSMeta.get_champion_progress(_hero_key).get("level", 1))
	_render()

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(_countdown):
		return
	var now: int = int(Time.get_unix_time_from_system())
	if now != _last_clock_second:
		_last_clock_second = now
		_countdown.text = "%d/%d · %s" % [RPSMeta.get_energy(), RPSMeta.ENERGY_MAX, RPSMeta.get_energy_countdown()]

func refresh() -> void:
	if not is_inside_tree() or _redraw_queued:
		return
	_redraw_queued = true
	call_deferred("_render")

func _render() -> void:
	_redraw_queued = false
	if not is_inside_tree():
		return
	MenuArt.clear(self)
	_countdown = null
	_timeline_strip = null
	_timeline_badges.clear()
	_skill_hit_rects.clear()
	_slot_hit_rects.clear()
	_drag_ghost = null
	_pointer_source = ""
	_pointer_index = -1
	_pointer_skill_id = ""
	_pointer_slot_index = -1
	_pointer_level = -1
	_pointer_dragging = false
	var background: String = "ChampionCard_Select.png"
	if _page == "level":
		background = "ChampLevel.png"
	elif _page == "skills":
		background = "Champ_Skillset.png"
	_texture(self, background, Rect2(0, 0, 2400, 1080), false)
	_top_bar()
	_right_navigation()
	match _page:
		"champions": _render_champions()
		"level": _render_level()
		"skills": _render_skills()

func _texture(parent: Node, name: String, rect: Rect2, aspect: bool = true) -> TextureRect:
	var node := TextureRect.new()
	node.texture = load(ART + name) as Texture2D
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if aspect else TextureRect.STRETCH_SCALE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuArt.place(node, parent, rect)
	return node

func _label(text: String, rect: Rect2, font_size: int = 32, color: Color = WHITE, right: bool = false) -> Label:
	var result: Label = MenuArt.label(self, text, rect, font_size, color)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_CENTER
	result.clip_text = true
	return result

func _click_region(rect: Rect2, handler: Callable, tooltip: String = "") -> Button:
	var node := Button.new()
	node.flat = true
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.tooltip_text = tooltip
	MenuArt.place(node, self, rect)
	node.pressed.connect(handler)
	return node

func _image_button(normal: String, hover: String, pressed: String, rect: Rect2, callback: Callable, tip: String = "") -> void:
	var image := TextureButton.new()
	image.texture_normal = load(ART + normal) as Texture2D
	image.texture_hover = load(ART + hover) as Texture2D
	image.texture_pressed = load(ART + pressed) as Texture2D
	image.ignore_texture_size = true
	image.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	image.tooltip_text = tip
	MenuArt.place(image, self, rect)
	image.pressed.connect(callback)

func _localized_skill_name(skill: Dictionary) -> String:
	return String(NAMES_FA.get(String(skill.get("id", "")), String(skill.get("name", ""))))

func _localized_skill_description(skill: Dictionary) -> String:
	return String(DESCRIPTIONS_FA.get(String(skill.get("id", "")), String(skill.get("description", ""))))

func _bounded_description(text: String, rect: Rect2, font_size: int = 33) -> RichTextLabel:
	# A scrollable, clipped text area means long Persian text NEVER leaks into the frame.
	var box := RichTextLabel.new()
	box.bbcode_enabled = true
	box.text = "[center]%s[/center]" % text
	box.fit_content = false
	box.scroll_active = true
	box.scroll_following = false
	box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.text_direction = Control.TEXT_DIRECTION_RTL
	box.add_theme_font_override("normal_font", MenuArt.FONT)
	box.add_theme_font_size_override("normal_font_size", font_size)
	box.add_theme_color_override("default_color", WHITE)
	box.add_theme_constant_override("line_separation", 12)
	box.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.clip_contents = true
	MenuArt.place(box, self, rect)
	return box

func _top_bar() -> void:
	_label(MenuArt.digits(RPSMeta.get_gold()), Rect2(787, 13, 106, 76), 39, GOLD)
	_label("۰", Rect2(513, 15, 103, 76), 39, Color("c266ff"))
	var info: Dictionary = RPSMeta.get_champion_progress(_hero_key)
	_label(String(HERO_NAMES.get(_hero_key, "")), Rect2(1575, 5, 209, 44), 27, WHITE)
	_label("LV %d" % int(info["level"]), Rect2(1778, 8, 100, 54), 25, CYAN)
	_countdown = _label("", Rect2(1082, 17, 382, 55), 24, CYAN)
	_last_clock_second = -1
	_click_region(Rect2(690, 8, 60, 82), _show_economy, "ذخیره طلا و انرژی")
	# Reuse the gold '+' already painted in the reference; no extra debug button.
	_click_region(Rect2(889, 8, 63, 84), _on_gold_plus, "بخش تست متا (فقط در حالت توسعه)")

func _sub_asset(number: int) -> String:
	return "main pages/btn/Btn Main" + ("" if number < 0 else "-" + str(number)) + ".png"

func _right_navigation() -> void:
	# Champion Meta lives under Collection > Heroes; the original
	# illustrated navigation remains visible in all champion subpages.
	var normal: Array[int] = [91, 90, 89, 88, 87]
	var hover: Array[int] = [92, 93, 94, 95, 96]
	var pressed: Array[int] = [97, 98, 99, 100, 101]
	var pages: Array[String] = ["home", "battle", "collection", "rewards", "shop"]
	for i in range(5):
		MenuArt.button(self,
			"main btn normal/Group %d.png" % normal[i],
			"main btn highlighted/Group %d.png" % hover[i],
			"main btn pressed/Group %d.png" % pressed[i],
			Rect2(2240, 65 + i * 190, 145, 176),
			_go_menu_page.bind(pages[i]))

	_label("اندوخته", Rect2(1923, 153, 280, 95), 55, GOLD)
	# Same collection-button artwork and positions used by MainMenu._build_submenu.
	var sections: Array = [
		["decks", 2, 7, 12], ["cards", -1, 5, 10],
		["boards", 1, 6, 11], ["heroes", 3, 8, 13],
		["emotes", 4, 9, 14]
	]
	for i in range(sections.size()):
		var section: Array = sections[i]
		var key: String = String(section[0])
		var background_number: int = int(section[2]) if key == "heroes" else int(section[1])
		var button: TextureButton = MenuArt.button(self,
			_sub_asset(background_number), _sub_asset(int(section[2])),
			_sub_asset(int(section[3])), Rect2(1913, 273 + i * 113, 294, 105),
			_open_collection_section.bind(key))
		button.tooltip_text = "قهرمانان" if key == "heroes" else "اندوخته"

func _open_collection_section(section: String) -> void:
	if section == "heroes":
		_open_hero_selection("level")
		return
	# Go through the real main menu so the existing collection tabs retain
	# all their functions instead of recreating those pages inside meta.
	var menu: Node = get_parent().get_parent().get_parent()
	if menu != null and menu.has_method("select_page"):
		menu.select_page("collection")
		if menu.has_method("_section"):
			menu.call("_section", section)

func _render_portrait() -> void:
	var portrait: String = "portrait_%s_default.png" % _hero_key
	_texture(self, portrait, Rect2(154, 184, 450, 638))
	var info: Dictionary = RPSMeta.get_champion_progress(_hero_key)
	_label("%s · Level %d" % [HERO_NAMES[_hero_key], int(info["level"])], Rect2(141, 800, 463, 66), 36, GOLD)
	_texture(self, "rank_gold.png", Rect2(104, 139, 102, 102))
	_click_region(Rect2(98, 134, 116, 117), _toggle_level_skills, "جابه‌جایی بین سطح‌ها و قدرت‌ها")
	_image_button("icon_change.png", "icon_change_highlighted.png", "icon_change_highlighted.png",
		Rect2(542, 138, 108, 109), _open_hero_selection.bind("skills"), "تعویض قهرمان")

func _render_champions() -> void:
	_label("انتخاب قهرمان", Rect2(610, 135, 1015, 115), 62, GOLD)
	for i in range(HERO_KEYS.size()):
		var key: String = HERO_KEYS[i]
		var x: float = 197.0 + float(i) * 565.0
		_image_button("portrait_%s_default.png" % key, "portrait_%s_highlighted.png" % key,
			"portrait_%s_pressed.png" % key, Rect2(x, 281, 427, 539),
			_select_hero.bind(key), "نمایش پیشرفت " + HERO_NAMES[key])
		var info: Dictionary = RPSMeta.get_champion_progress(key)
		_label("%s · سطح %d" % [HERO_NAMES[key], int(info["level"])],
			Rect2(x - 9, 826, 445, 64), 38, CYAN if key == _hero_key else WHITE)
	_label("برای دیدن پیشرفت یا چیدمان، روی تصویر قهرمان بزن.", Rect2(303, 929, 1550, 72), 36, MUTED)

func _render_level() -> void:
	_render_portrait()
	var progress: Dictionary = RPSMeta.get_champion_progress(_hero_key)
	var level: int = int(progress["level"])
	_preview_level = clampi(_preview_level, 1, 20)
	_label("%s · سطح %d" % [HERO_NAMES[_hero_key], _preview_level], Rect2(854, 144, 776, 106), 52, GOLD)
	_texture(self, "level_%02d.png" % _preview_level, Rect2(1690, 141, 146, 146))
	_click_region(Rect2(1689, 141, 150, 151), _go_skills, "باز کردن چیدمان ناچ‌ها")
	var info: Dictionary = _level_data(_preview_level)
	_label(String(info["title"]), Rect2(781, 300, 1036, 92), 50, GOLD)
	_bounded_description(String(info["detail"]), Rect2(767, 412, 1045, 332), 39)
	var xp: String = "حداکثر سطح" if int(progress["required_xp"]) == 0 else "%d / %d XP" % [int(progress["current_xp"]), int(progress["required_xp"])]
	_label("سطح فعلی: %d    ·    XP: %s    ·    ظرفیت ناچ: %d" % [level, xp, RPSMeta.get_notch_capacity(_hero_key)],
		Rect2(780, 756, 1050, 62), 31, CYAN)
	_render_touch_timeline(level)

func _level_data(level: int) -> Dictionary:
	for skill: Dictionary in Skills.get_skills(_hero_key):
		if int(skill["level"]) == level:
			var kind: String = "فعال" if bool(skill["active"]) else "غیرفعال"
			return {"title": _localized_skill_name(skill),
				"detail": "%s\n\nمهارت %s · هزینه: %d ناچ" % [
				_localized_skill_description(skill), kind, int(skill["notch"])]}
	if level == 1:
		return {"title": "آغاز ماجراجویی", "detail": "قابلیت اصلی قهرمان به‌صورت پیش‌فرض فعال است. ظرفیت اولیه ۵ ناچ است."}
	if level == 14:
		return {"title": "مجموعه یادگاری‌ها", "detail": "پاداش نمایشی مجموعه یادگاری‌ها برای این سطح پیش‌بینی شده است؛ هنوز به فروشگاه متصل نیست."}
	if level == 18:
		return {"title": "ظاهر افتخاری قهرمان", "detail": "در این سطح پاداش ظاهری ویژه قهرمان آزاد می‌شود. سیستم دریافت آن هنوز فعال نشده است."}
	var old_capacity: int = Skills.capacity(maxi(level - 1, 1))
	var new_capacity: int = Skills.capacity(level)
	if new_capacity > old_capacity:
		return {"title": "افزایش ظرفیت ناچ", "detail": "ظرفیت چیدمان مهارت‌ها از %d به %d ناچ افزایش یافت. حالا ترکیب‌های بیشتری می‌توانی بسازی." % [old_capacity, new_capacity]}
	return {"title": "سطح %d" % level, "detail": "پیشرفت قهرمان در مسیر ارتقا. ظرفیت فعلی: %d ناچ." % new_capacity}

func _render_touch_timeline(current_level: int) -> void:
	_timeline_strip = Control.new()
	_timeline_strip.clip_contents = true
	_timeline_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuArt.place(_timeline_strip, self, LEVEL_TRACK_RECT)
	var track := ColorRect.new()
	track.color = Color("554c62")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuArt.place(track, _timeline_strip, Rect2(0, 96, LEVEL_TRACK_RECT.size.x, 13))
	var fill := ColorRect.new()
	fill.color = Color("40b8e3")
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuArt.place(fill, _timeline_strip,
		Rect2(0, 96, LEVEL_TRACK_RECT.size.x * float(current_level - 1) / 19.0, 13))
	for lvl in range(1, 21):
		var node := _texture(_timeline_strip, "level_%02d.png" % lvl,
			Rect2(0, 14, LEVEL_MARKER_SIZE, LEVEL_MARKER_SIZE))
		var select_glow: TextureRect = null
		if lvl == _preview_level:
			select_glow = _texture(_timeline_strip, "skill_highlight.png",
				Rect2(0, 7, LEVEL_MARKER_SIZE + 12.0, LEVEL_MARKER_SIZE + 12.0))
		_timeline_badges.append({"level": lvl, "node": node, "glow": select_glow})
	if not _timeline_keep_position:
		_center_timeline_at_level(_preview_level)
	_timeline_keep_position = false
	_position_timeline_icons()
	# GUI input on one transparent overlay: touch and drag work even between icons.
	var hit := Control.new()
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuArt.place(hit, _timeline_strip, Rect2(Vector2.ZERO, LEVEL_TRACK_RECT.size))
	hit.gui_input.connect(_on_timeline_input)

func _timeline_max_scroll() -> float:
	return maxf(0.0, LEVEL_MARKER_FIRST + 19.0 * LEVEL_MARKER_GAP + LEVEL_MARKER_SIZE - LEVEL_TRACK_RECT.size.x)

func _center_timeline_at_level(level: int) -> void:
	var marker_center: float = LEVEL_MARKER_FIRST + float(level - 1) * LEVEL_MARKER_GAP + LEVEL_MARKER_SIZE * 0.5
	_timeline_scroll = clampf(marker_center - LEVEL_TRACK_RECT.size.x * 0.5, 0.0, _timeline_max_scroll())

func _position_timeline_icons() -> void:
	for item: Dictionary in _timeline_badges:
		var lvl: int = int(item["level"])
		var x: float = LEVEL_MARKER_FIRST + float(lvl - 1) * LEVEL_MARKER_GAP - _timeline_scroll
		(item["node"] as TextureRect).position = Vector2(x, 14)
		(item["node"] as TextureRect).visible = x > -LEVEL_MARKER_SIZE and x < LEVEL_TRACK_RECT.size.x
		if is_instance_valid(item["glow"]):
			(item["glow"] as TextureRect).position = Vector2(x - 6, 7)
			(item["glow"] as TextureRect).visible = x > -LEVEL_MARKER_SIZE and x < LEVEL_TRACK_RECT.size.x

func _on_timeline_input(event: InputEvent) -> void:
	var is_press: bool = false
	var is_release: bool = false
	var x: float = 0.0
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		is_press = mouse.pressed
		is_release = not mouse.pressed
		x = mouse.position.x
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		is_press = touch.pressed
		is_release = not touch.pressed
		x = touch.position.x
	if is_press or is_release:
		var pressed: bool = is_press
		if pressed:
			_timeline_press_active = true
			_timeline_press_x = x
			_timeline_last_x = x
			_timeline_moved = false
		else:
			if not _timeline_press_active:
				return
			_timeline_press_active = false
			if _timeline_moved:
				var centered: float = _timeline_scroll + LEVEL_TRACK_RECT.size.x * 0.5
				var chosen: int = int(roundf((centered - LEVEL_MARKER_FIRST - LEVEL_MARKER_SIZE * 0.5) / LEVEL_MARKER_GAP)) + 1
				_preview_level = clampi(chosen, 1, 20)
			else:
				var index: int = int(roundf((x + _timeline_scroll - LEVEL_MARKER_FIRST - LEVEL_MARKER_SIZE * 0.5) / LEVEL_MARKER_GAP)) + 1
				_preview_level = clampi(index, 1, 20)
			_timeline_keep_position = _timeline_moved
			refresh()
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _timeline_press_active:
		var drag_x: float = 0.0
		if event is InputEventMouseMotion:
			drag_x = (event as InputEventMouseMotion).position.x
		else:
			drag_x = (event as InputEventScreenDrag).position.x
		x = drag_x
		if absf(x - _timeline_press_x) > 10.0:
			_timeline_moved = true
		_timeline_scroll = clampf(_timeline_scroll + (_timeline_last_x - x), 0.0, _timeline_max_scroll())
		_timeline_last_x = x
		_position_timeline_icons()

func _render_skills() -> void:
	_render_portrait()
	var progress: Dictionary = RPSMeta.get_champion_progress(_hero_key)
	var hero_level: int = int(progress["level"])
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	var used: int = RPSMeta.get_used_notches(_hero_key)
	var capacity: int = RPSMeta.get_notch_capacity(_hero_key)
	# Keep Notch capacity in the same dark panel specified by the reference.
	_label("ظرفیت ناچ: %d / %d" % [used, capacity], Rect2(1422, 320, 385, 47), 31, CYAN)
	for i in range(20):
		var pip := ColorRect.new()
		pip.color = CYAN if i < used else (Color("4b4854") if i < capacity else Color("22212c"))
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MenuArt.place(pip, self,
			Rect2(1429 + (i % 10) * 37.0, 375 + int(i / 10) * 19.0, 30, 11))
	# All twenty level badges belong to Skillset. Clicking any of them MUST
	# remain here; a non-skill level merely shows a localized note.
	for slot in range(20):
		var lvl: int = slot + 1
		var col: int = slot % 4
		var row: int = int(slot / 4)
		var rect := Rect2(709 + col * 152.0, 293 + row * 153.0, 128, 128)
		var skill: Dictionary = _skill_at_level(lvl)
		# Retain the untouched black socket for levels beyond the hero's level.
		if lvl <= hero_level:
			var icon: TextureRect = _texture(self, "level_%02d.png" % lvl, rect)
			if not skill.is_empty():
				var id: String = String(skill["id"])
				_skill_hit_rects[id] = rect
				if equipped.has(id):
					_apply_grayscale(icon)
				if id == _focused_skill_id:
					_texture(self, "skill_highlight.png", rect.grow(10))
		else:
			# Locked skills can still be inspected, but cannot be equipped.
			if not skill.is_empty():
				var locked_icon: TextureRect = _texture(self, "level_%02d.png" % lvl, rect)
				locked_icon.modulate = Color(0.55, 0.55, 0.55, 0.38)
				_skill_hit_rects[String(skill["id"])] = rect
				if String(skill["id"]) == _focused_skill_id:
					_texture(self, "skill_highlight.png", rect.grow(10))
	_render_equipped_slots(equipped)
	_render_skill_details(equipped, hero_level)

func _apply_grayscale(node: TextureRect) -> void:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { vec4 c = texture(TEXTURE, UV); float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)); COLOR = vec4(mix(c.rgb, vec3(g), 0.90) * 0.68, c.a); }"
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material = mat

func _render_equipped_slots(equipped: Array[String]) -> void:
	for i in range(MAX_VISIBLE_SLOTS):
		var x: float = 113.0 + float(i) * 185.0
		var rect := Rect2(x, 873, 128, 127)
		_slot_hit_rects.append(rect)
		if i < equipped.size():
			var id: String = equipped[i]
			var skill: Dictionary = Skills.get_skill(_hero_key, id)
			if not skill.is_empty():
				_texture(self, "level_%02d.png" % int(skill["level"]), rect)
				var name: String = _localized_skill_name(skill)
				_label(name, Rect2(x - 10, 1000, 148, 48), 22, CYAN)
			if i == _replace_slot:
				_texture(self, "skill_edit_highlighted.png", rect.grow(12))
			else:
				_texture(self, "skill_highlight.png", rect.grow(4))
		# Slot taps/drags are received by _input(), not a Button that
		# swallows touch-release events during a drag.

func _render_skill_details(equipped: Array[String], hero_level: int) -> void:
	if Skills.get_skill(_hero_key, _focused_skill_id).is_empty():
		var skills: Array[Dictionary] = Skills.get_skills(_hero_key)
		if not skills.is_empty():
			_focused_skill_id = String(skills[0]["id"])
	var selected: Dictionary = Skills.get_skill(_hero_key, _focused_skill_id)
	if selected.is_empty():
		return
	var id: String = String(selected["id"])
	var equipped_now: bool = equipped.has(id)
	var unlocked: bool = hero_level >= int(selected["level"])
	# Name sits on the top edge of the large dark description panel.
	_label(_localized_skill_name(selected), Rect2(1424, 425, 388, 69), 38, GOLD)
	var mode: String = "فعال" if bool(selected["active"]) else "غیرفعال"
	_label("سطح %d · %d ناچ · %s" % [int(selected["level"]), int(selected["notch"]), mode],
		Rect2(1420, 495, 391, 58), 29, CYAN)
	var state: String = "انتخاب شده" if equipped_now else ("آزاد" if unlocked else "قفل")
	var description: String = _localized_skill_description(selected)
	if not unlocked:
		description = "برای باز شدن این قدرت باید به سطح %d برسی.\n\n%s" % [int(selected["level"]), description]
	elif _replace_slot >= 0:
		description += "\n\nجایگاه %d آماده جایگزینی است؛ قدرت آزاد دیگری را انتخاب کن." % (_replace_slot + 1)
	elif not equipped_now:
		description += "\n\nبرای تجهیز، این قدرت را به یکی از ناچ‌های زیر قهرمان بکش یا روی یک ناچ بزن."
	_bounded_description(description, Rect2(1432, 563, 370, 380), 31)
	_label("وضعیت: %s" % state, Rect2(1443, 948, 362, 42), 25, CYAN if unlocked else MUTED)
	if not _notice.is_empty():
		_label(_notice, Rect2(1416, 1001, 398, 46), 23, ERROR if _notice.begins_with("خطا") else CYAN)

func _skill_at_level(level: int) -> Dictionary:
	for skill: Dictionary in Skills.get_skills(_hero_key):
		if int(skill["level"]) == level:
			return skill
	return {}

func open_for_hero(hero_key: String) -> void:
	# Show the saved progress of the selected hero without altering
	# level, XP, skill/loadout state, or the shared navigation.
	if not HERO_KEYS.has(hero_key):
		return
	_hero_selection_destination = "level"
	_select_hero(hero_key)

func _select_hero(key: String) -> void:
	if not HERO_KEYS.has(key):
		return
	_hero_key = key
	RPSMeta.select_champion(key)
	_preview_level = int(RPSMeta.get_champion_progress(key)["level"])
	_focused_skill_id = ""
	_armed_skill_id = ""
	_replace_slot = -1
	_notice = ""
	_timeline_keep_position = false
	_page = _hero_selection_destination
	refresh()

func _open_hero_selection(destination: String = "level") -> void:
	_hero_selection_destination = destination
	_page = "champions"
	_notice = ""
	_armed_skill_id = ""
	_replace_slot = -1
	refresh()

func _toggle_level_skills() -> void:
	if _page == "skills":
		_go_level()
	else:
		_go_skills()

func _go_level() -> void:
	_page = "level"
	_preview_level = int(RPSMeta.get_champion_progress(_hero_key)["level"])
	_timeline_keep_position = false
	_armed_skill_id = ""
	_replace_slot = -1
	_notice = ""
	refresh()

func _go_skills() -> void:
	_page = "skills"
	_notice = ""
	_armed_skill_id = ""
	_replace_slot = -1
	refresh()

func _on_skill_clicked(id: String) -> void:
	var skill: Dictionary = Skills.get_skill(_hero_key, id)
	if skill.is_empty():
		return
	_focused_skill_id = id
	_notice = ""
	var level: int = int(RPSMeta.get_champion_progress(_hero_key)["level"])
	if int(skill["level"]) > level:
		_notice = "این قدرت در سطح %d آزاد می‌شود." % int(skill["level"])
		_armed_skill_id = ""
		_replace_slot = -1
		refresh()
		return
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	if equipped.has(id):
		var selected_slot: int = equipped.find(id)
		if not _armed_skill_id.is_empty() and not equipped.has(_armed_skill_id):
			_request_replacement(selected_slot, _armed_skill_id)
			return
		_replace_slot = selected_slot if _replace_slot != selected_slot else -1
		_armed_skill_id = ""
	else:
		if _replace_slot >= 0:
			_request_replacement(_replace_slot, id)
			return
		_armed_skill_id = id
	refresh()

func _on_slot_clicked(slot: int) -> void:
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	if slot < equipped.size():
		_focused_skill_id = equipped[slot]
		if not _armed_skill_id.is_empty() and not equipped.has(_armed_skill_id):
			_request_replacement(slot, _armed_skill_id)
			return
		_replace_slot = slot if _replace_slot != slot else -1
		_armed_skill_id = ""
		_notice = ""
		refresh()
		return
	if not _armed_skill_id.is_empty():
		_attempt_add_to_slot(_armed_skill_id, slot)
	else:
		_notice = "برای افزودن، ابتدا یک قدرت آزاد را انتخاب کن."
		refresh()

func _canvas_to_local(screen_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_position

func _pointer_target(local_position: Vector2) -> Dictionary:
	# Equipped sockets have priority if a future art revision overlaps badges.
	for i in range(_slot_hit_rects.size()):
		if _slot_hit_rects[i].grow(8).has_point(local_position):
			return {"kind": "slot", "index": i}
	for id: Variant in _skill_hit_rects:
		var hit_rect: Rect2 = _skill_hit_rects[id]
		if hit_rect.grow(6).has_point(local_position):
			return {"kind": "skill", "id": String(id)}
	# Remaining level diamonds show an explanation in Skillset, not Level page.
	for slot in range(20):
		var rect := Rect2(709 + (slot % 4) * 152.0,
			293 + int(slot / 4) * 153.0, 128, 128)
		if rect.grow(6).has_point(local_position):
			return {"kind": "level", "level": slot + 1}
	return {}

func _meta_dialog_open() -> bool:
	for child in get_children():
		if child is AcceptDialog and (child as AcceptDialog).visible:
			return true
	return false

func _input(event: InputEvent) -> void:
	if not visible or _meta_dialog_open():
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_F9:
			if RPSMeta.is_debug_panel_enabled():
				_open_debug()
				get_viewport().set_input_as_handled()
		return
	if _page != "skills":
		return
	var point: Vector2 = Vector2.ZERO
	var press: bool = false
	var release: bool = false
	var moved: bool = false
	var device: String = ""
	var finger: int = -1
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		device = "touch"
		finger = touch.index
		point = _canvas_to_local(touch.position)
		press = touch.pressed
		release = not touch.pressed
		_last_touch_at_ms = Time.get_ticks_msec()
	elif event is InputEventScreenDrag:
		var screen_drag: InputEventScreenDrag = event as InputEventScreenDrag
		device = "touch"
		finger = screen_drag.index
		point = _canvas_to_local(screen_drag.position)
		moved = true
		_last_touch_at_ms = Time.get_ticks_msec()
	elif event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		# Avoid duplicate gestures on Android when touch also emulates mouse.
		if Time.get_ticks_msec() - _last_touch_at_ms < 350:
			return
		device = "mouse"
		point = _canvas_to_local(mouse.position)
		press = mouse.pressed
		release = not mouse.pressed
	elif event is InputEventMouseMotion:
		if Time.get_ticks_msec() - _last_touch_at_ms < 350:
			return
		device = "mouse"
		point = _canvas_to_local((event as InputEventMouseMotion).position)
		moved = true
	else:
		return

	if press:
		if not _pointer_source.is_empty():
			return
		var target: Dictionary = _pointer_target(point)
		if target.is_empty():
			return
		_pointer_source = device
		_pointer_index = finger
		_pointer_origin = point
		_pointer_dragging = false
		_pointer_skill_id = String(target.get("id", ""))
		_pointer_slot_index = int(target.get("index", -1)) if target.get("kind", "") == "slot" else -1
		_pointer_level = int(target.get("level", -1)) if target.get("kind", "") == "level" else -1
		get_viewport().set_input_as_handled()
		return
	if _pointer_source != device or (device == "touch" and finger != _pointer_index):
		return
	if moved:
		if point.distance_to(_pointer_origin) >= 18.0:
			if not _pointer_dragging:
				_pointer_dragging = true
				var preview_id: String = _pointer_skill_id
				if _pointer_slot_index >= 0:
					var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
					if _pointer_slot_index < equipped.size():
						preview_id = equipped[_pointer_slot_index]
				if not preview_id.is_empty():
					_begin_drag_ghost(preview_id)
			_move_drag_ghost(point)
		get_viewport().set_input_as_handled()
		return
	if not release:
		return
	# Clear state BEFORE any callback emits changed and schedules a redraw.
	var source_id: String = _pointer_skill_id
	var source_slot: int = _pointer_slot_index
	var source_level: int = _pointer_level
	var was_drag: bool = _pointer_dragging
	_pointer_source = ""
	_pointer_index = -1
	_pointer_skill_id = ""
	_pointer_slot_index = -1
	_pointer_level = -1
	_pointer_dragging = false
	if is_instance_valid(_drag_ghost):
		_drag_ghost.queue_free()
	_drag_ghost = null
	if was_drag:
		if not source_id.is_empty():
			_drop_skill(source_id, point)
		elif source_slot >= 0:
			_drop_equipped_slot(source_slot, point)
	else:
		if not source_id.is_empty():
			_on_skill_clicked(source_id)
		elif source_slot >= 0:
			_on_slot_clicked(source_slot)
		elif source_level >= 0:
			_on_empty_level_clicked(source_level)
	get_viewport().set_input_as_handled()

func _on_empty_level_clicked(level: int) -> void:
	var current_level: int = int(RPSMeta.get_champion_progress(_hero_key)["level"])
	_notice = "در سطح %d قدرت تجهیزی تعریف نشده است." % level if level <= current_level else "سطح %d هنوز باز نشده است." % level
	# No page transition from inside the skill grid.
	refresh()

func _begin_drag_ghost(id: String) -> void:
	var skill: Dictionary = Skills.get_skill(_hero_key, id)
	if skill.is_empty():
		return
	_drag_ghost = _texture(self, "level_%02d.png" % int(skill["level"]), Rect2(0, 0, 128, 128))
	_drag_ghost.z_index = 80
	_drag_ghost.modulate.a = 0.85

func _move_drag_ghost(local_point: Vector2) -> void:
	if is_instance_valid(_drag_ghost):
		_drag_ghost.position = local_point - Vector2(64, 64)

func _drop_skill(id: String, local_point: Vector2) -> void:
	for i in range(_slot_hit_rects.size()):
		if _slot_hit_rects[i].grow(22).has_point(local_point):
			_focused_skill_id = id
			var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
			if equipped.has(id):
				_notice = "این قدرت قبلاً مجهز شده است."
				refresh()
				return
			if i < equipped.size():
				_request_replacement(i, id)
			else:
				_attempt_add_to_slot(id, i)
			return
	# Dropping elsewhere still previews the power without equipping it.
	_focused_skill_id = id
	refresh()

func _drop_equipped_slot(slot: int, local_point: Vector2) -> void:
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	if slot >= equipped.size():
		return
	var target: Dictionary = _pointer_target(local_point)
	if target.get("kind", "") == "skill":
		var candidate_id: String = String(target["id"])
		if not equipped.has(candidate_id):
			_focused_skill_id = candidate_id
			_request_replacement(slot, candidate_id)
			return
	_replace_slot = slot
	_focused_skill_id = equipped[slot]
	refresh()

func _attempt_add_to_slot(id: String, slot: int) -> void:
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	var skill: Dictionary = Skills.get_skill(_hero_key, id)
	if skill.is_empty():
		return
	if equipped.has(id):
		_show_error("این قدرت قبلاً مجهز شده است.")
		return
	if slot != equipped.size() or equipped.size() >= MAX_VISIBLE_SLOTS:
		_show_error("جایگاه انتخاب‌شده خالی نیست؛ یک قدرت را جایگزین کن.")
		return
	if RPSMeta.get_used_notches(_hero_key) + int(skill["notch"]) > RPSMeta.get_notch_capacity(_hero_key):
		_show_error("ناچ کافی نیست. یکی از قدرت‌های دیگر را جایگزین کن.")
		return
	if not RPSMeta.insert_champion_skill_at(_hero_key, id, slot):
		_show_error("این قدرت به‌دلیل سطح یا ظرفیت قابل تجهیز نیست.")
		return
	_armed_skill_id = ""
	_replace_slot = -1
	_notice = "مهارت انتخاب و ذخیره شد."
	refresh()

# Tapping an equipped socket twice lets players unequip it without adding
# an extra button to the artist's layout.
func _request_unequip(slot: int) -> void:
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	if slot < 0 or slot >= equipped.size():
		return
	var id: String = equipped[slot]
	var name: String = _localized_skill_name(Skills.get_skill(_hero_key, id))
	var dialog := ConfirmationDialog.new()
	dialog.title = "حذف از ناچ"
	dialog.dialog_text = "می‌خواهی «%s» را از جایگاه قهرمان برداری؟" % name
	dialog.ok_button_text = "حذف مهارت"
	dialog.cancel_button_text = "انصراف"
	dialog.get_label().add_theme_font_override("font", MenuArt.FONT)
	add_child(dialog)
	dialog.confirmed.connect(_commit_unequip.bind(_hero_key, id))
	dialog.confirmed.connect(dialog.queue_free, CONNECT_DEFERRED)
	dialog.canceled.connect(dialog.queue_free, CONNECT_DEFERRED)
	dialog.popup_centered(Vector2i(700, 210))

func _commit_unequip(hero_key: String, id: String) -> void:
	if hero_key != _hero_key:
		return
	if RPSMeta.set_champion_skill_equipped(hero_key, id, false):
		_replace_slot = -1
		_armed_skill_id = ""
		_notice = "قدرت از چیدمان حذف شد."
		refresh()

func _request_replacement(slot: int, new_id: String) -> void:
	var equipped: Array[String] = RPSMeta.get_champion_loadout(_hero_key)
	if slot < 0 or slot >= equipped.size():
		_show_error("جایگاه نامعتبر است.")
		return
	var old_id: String = equipped[slot]
	if new_id == old_id:
		return
	if equipped.has(new_id):
		_show_error("جابه‌جایی فقط بین قدرت استفاده‌شده و قدرت آزاد امکان‌پذیر است.")
		return
	var candidate: Dictionary = Skills.get_skill(_hero_key, new_id)
	if candidate.is_empty() or int(candidate["level"]) > int(RPSMeta.get_champion_progress(_hero_key)["level"]):
		_show_error("این قدرت هنوز باز نشده است.")
		return
	var old_cost: int = int(Skills.get_skill(_hero_key, old_id)["notch"])
	var used_after: int = RPSMeta.get_used_notches(_hero_key) - old_cost + int(candidate["notch"])
	if used_after > RPSMeta.get_notch_capacity(_hero_key):
		_show_error("ناچ کافی نیست: %d از %d لازم است." % [used_after, RPSMeta.get_notch_capacity(_hero_key)])
		return
	var old_name: String = _localized_skill_name(Skills.get_skill(_hero_key, old_id))
	var new_name: String = _localized_skill_name(candidate)
	var dialog := ConfirmationDialog.new()
	dialog.title = "تأیید جایگزینی قدرت"
	dialog.dialog_text = "می‌خواهی «%s» را با «%s» جایگزین کنی؟\nظرفیت پس از تعویض: %d/%d ناچ" % [
		old_name, new_name, used_after, RPSMeta.get_notch_capacity(_hero_key)]
	dialog.ok_button_text = "بله، جایگزین کن"
	dialog.cancel_button_text = "انصراف"
	dialog.get_label().add_theme_font_override("font", MenuArt.FONT)
	dialog.get_label().add_theme_font_size_override("font_size", 29)
	add_child(dialog)
	dialog.confirmed.connect(_commit_replacement.bind(_hero_key, old_id, new_id))
	dialog.confirmed.connect(dialog.queue_free, CONNECT_DEFERRED)
	dialog.canceled.connect(dialog.queue_free, CONNECT_DEFERRED)
	dialog.popup_centered(Vector2i(850, 300))

func _commit_replacement(hero_key: String, old_id: String, new_id: String) -> void:
	if hero_key != _hero_key:
		return
	if RPSMeta.replace_champion_loadout_skill(hero_key, old_id, new_id):
		_focused_skill_id = new_id
		_armed_skill_id = ""
		_replace_slot = -1
		_notice = "قدرت با موفقیت جایگزین شد."
		refresh()
	else:
		_show_error("شرایط سطح یا ناچ تغییر کرده؛ جایگزینی انجام نشد.")

func _show_error(text: String) -> void:
	_notice = "خطا: " + text
	var popup := AcceptDialog.new()
	popup.title = "امکان انجام این کار نیست"
	popup.dialog_text = text
	popup.ok_button_text = "متوجه شدم"
	popup.get_label().add_theme_font_override("font", MenuArt.FONT)
	popup.get_label().add_theme_font_size_override("font_size", 28)
	add_child(popup)
	popup.confirmed.connect(popup.queue_free, CONNECT_DEFERRED)
	popup.confirmed.connect(refresh, CONNECT_DEFERRED)
	popup.popup_centered(Vector2i(740, 220))

func _on_gold_plus() -> void:
	if RPSMeta.is_debug_panel_enabled():
		_open_debug()
	else:
		_show_economy()

func _show_economy() -> void:
	var popup := AcceptDialog.new()
	popup.title = "اندوخته"
	popup.dialog_text = "طلا: %d\nانرژی: %d / %d" % [RPSMeta.get_gold(), RPSMeta.get_energy(), RPSMeta.ENERGY_MAX]
	popup.ok_button_text = "بستن"
	popup.get_label().add_theme_font_override("font", MenuArt.FONT)
	popup.get_label().add_theme_font_size_override("font_size", 28)
	add_child(popup)
	popup.confirmed.connect(popup.queue_free, CONNECT_DEFERRED)
	popup.popup_centered(Vector2i(650, 200))

func _open_debug() -> void:
	if not RPSMeta.is_debug_panel_enabled():
		return
	var parent: Node = get_parent()
	if parent == null or parent.has_node("MetaDebugPanel"):
		return
	var debug: Control = DebugPanel.new() as Control
	debug.name = "MetaDebugPanel"
	debug.size = Vector2(2400, 1080)
	debug.z_index = 30
	parent.add_child(debug)

func _go_menu_page(page: String) -> void:
	# Rewards is an independent page; it must not open the hero selector.
	var menu: Node = get_parent().get_parent().get_parent()
	if menu != null and menu.has_method("select_page"):
		menu.select_page(page)
