extends Control

# Internal developer controls only. All writes go through RPSMeta so save,
# XP/level calculations, energy timers and menu signal refresh stay in sync.
const MenuArt = preload("res://ui/menu/menu_skin.gd")
const HEROES: Array[String] = ["rostam", "tahmineh", "afrasiab"]
const HERO_NAMES = {"rostam": "رستم", "tahmineh": "تهمینه", "afrasiab": "افراسیاب"}
var _confirm_dialog: ConfirmationDialog

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().size_changed.connect(_resize)
	_resize()
	RPSMeta.changed.connect(_refresh, CONNECT_DEFERRED)
	_refresh()

func _refresh() -> void:
	if not is_inside_tree():
		return
	MenuArt.clear(self)
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.01, 0.025, 0.96)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuArt.place(veil, self, Rect2(0, 0, 2400, 1080))
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", MenuArt.style(Color("211c30"), Color("5ad9cf"), 20))
	MenuArt.place(panel, self, Rect2(260, 125, 1650, 920))
	MenuArt.label(self, "آزمایشگاه متا — فقط برای توسعه", Rect2(380, 145, 1340, 88), 59, Color("efce85"))
	MenuArt.label(self, "تغییر سطح و تجربه فقط روی همین دستگاه اعمال می‌شود و در نبرد آنلاین اثری ندارد." if RPSMeta.windows_practice() else "تمام تغییرات فوراً در ذخیره تست اعمال می‌شوند؛ ذخیره عادی بازی دست‌نخورده می‌ماند.", Rect2(370, 230, 1400, 54), 29, Color("b2f1e6"))
	MenuArt.text_button(self, "× بستن", Rect2(1640, 155, 210, 66), _close)

	var active_hero: String = RPSMeta.get_active_champion()
	for i: int in range(HEROES.size()):
		var hero: String = HEROES[i]
		var title: String = String(HERO_NAMES[hero]) + (" ★" if hero == active_hero else "")
		MenuArt.text_button(self, title, Rect2(345 + i * 495, 305, 450, 67), RPSMeta.select_champion.bind(hero))
	var info: Dictionary = RPSMeta.get_champion_progress(active_hero)
	MenuArt.label(self, "قهرمان: %s   |   Level %d   |   XP کل: %d" % [
		HERO_NAMES[active_hero], int(info["level"]), int(info["total_xp"])
	], Rect2(355, 383, 1415, 65), 39, Color("ffffff"))

	MenuArt.label(self, "افزایش XP قهرمان انتخاب‌شده", Rect2(365, 456, 1300, 58), 34, Color("70e0d8"))
	for i: int in range(3):
		var amount: int = [30, 100, 1000][i]
		MenuArt.text_button(self, "+%d XP" % amount, Rect2(365 + i * 485, 516, 425, 66), _add_xp.bind(amount))
	MenuArt.label(self, "انتخاب سریع سطح", Rect2(365, 601, 500, 50), 30, Color("c6c9df"))
	for i: int in range(4):
		var level: int = [1, 5, 10, 20][i]
		MenuArt.text_button(self, "Level %d" % level, Rect2(775 + i * 264, 595, 238, 64), _set_level.bind(level))

	if RPSMeta.windows_practice(): return
	MenuArt.label(self, "طلا: %d" % RPSMeta.get_gold(), Rect2(350, 685, 680, 64), 40, Color("ffd66a"))
	MenuArt.label(self, "انرژی: %d / %d" % [RPSMeta.get_energy(), RPSMeta.ENERGY_MAX], Rect2(1070, 685, 720, 64), 40, Color("64e0d5"))
	MenuArt.text_button(self, "+100 Gold", Rect2(355, 761, 300, 63), _add_gold.bind(100))
	MenuArt.text_button(self, "+1000 Gold", Rect2(677, 761, 315, 63), _add_gold.bind(1000))
	MenuArt.text_button(self, "-100 Gold", Rect2(355, 839, 300, 63), _add_gold.bind(-100))
	MenuArt.text_button(self, "صفر کردن طلا", Rect2(677, 839, 315, 63), _zero_gold)

	MenuArt.text_button(self, "+5 Energy", Rect2(1080, 761, 300, 63), _add_energy.bind(5))
	MenuArt.text_button(self, "Full Energy", Rect2(1400, 761, 310, 63), _set_energy.bind(RPSMeta.ENERGY_MAX))
	MenuArt.text_button(self, "-5 Energy", Rect2(1080, 839, 300, 63), _add_energy.bind(-5))
	MenuArt.text_button(self, "Zero Energy", Rect2(1400, 839, 310, 63), _set_energy.bind(0))

	MenuArt.text_button(self, "ریست داده‌های تست", Rect2(340, 943, 475, 67), _request_reset)
	var offline_record: Dictionary = RPSMeta.get_offline_record()
	MenuArt.label(self, "آفلاین: %d برد / %d باخت" % [int(offline_record["wins"]), int(offline_record["losses"])], Rect2(920, 944, 860, 60), 31, Color("d9c7af"))

func _resize() -> void:
	MenuArt.fit(self)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_F9]:
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	get_parent().queue_free()

func _add_xp(amount: int) -> void:
	RPSMeta.debug_adjust_champion_xp(RPSMeta.get_active_champion(), amount)

func _set_level(level: int) -> void:
	RPSMeta.debug_set_champion_level(RPSMeta.get_active_champion(), level)

func _add_gold(amount: int) -> void:
	RPSMeta.debug_adjust_gold(amount)

func _zero_gold() -> void:
	RPSMeta.debug_adjust_gold(-RPSMeta.get_gold())

func _add_energy(delta: int) -> void:
	_set_energy(RPSMeta.get_energy() + delta)

func _set_energy(value: int) -> void:
	RPSMeta.debug_set_energy(value)

func _request_reset() -> void:
	if is_instance_valid(_confirm_dialog):
		return
	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.title = "بازنشانی پیشرفت تست"
	_confirm_dialog.dialog_text = "همه XPها، طلا، انرژی و آمار تست آفلاین به حالت اولیه برگردند؟ این عمل فقط ذخیره TEST را تغییر می‌دهد."
	_confirm_dialog.confirmed.connect(RPSMeta.debug_reset_test_profile)
	_confirm_dialog.close_requested.connect(_dismiss_dialog)
	_confirm_dialog.canceled.connect(_dismiss_dialog)
	_confirm_dialog.confirmed.connect(_dismiss_dialog)
	add_child(_confirm_dialog)
	_confirm_dialog.popup_centered()

func _dismiss_dialog() -> void:
	if is_instance_valid(_confirm_dialog):
		_confirm_dialog.queue_free()
	_confirm_dialog = null
