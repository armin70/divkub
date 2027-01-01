extends CanvasLayer

const MenuArt = preload("res://ui/menu/menu_skin.gd")
const DeckScreen = preload("res://game/deck_builder/deck_selection_screen.gd")
const SeasonView = preload("res://ui/menu/season_view.gd")
var season_view: Control
const MetaScreen = preload("res://ui/menu/meta_progression_view.gd")

# One-time tutorial state is saved per player device/profile in user://
const TUTORIAL_PROGRESS_PATH: String = "user://tutorial_progress.cfg"
const TUTORIAL_PROGRESS_SECTION: String = "tutorial"
const TUTORIAL_PROGRESS_KEY: String = "completed"

@export var auto_tutorial_for_new_players: bool = true
@export var match_controller: MatchController3D
@export var intro_camera: Node
@export var cloud_controller: Node
# Legacy profile preview exports intentionally removed: profile now reads RPSMeta.
var root_control: Control
var background: TextureRect
var content: Control
var profile: Control
var submenu: Control
var selection: TextureRect
var nav_buttons: Array[TextureButton] = []
var deck_screen: DeckSelectionScreen
var active_page := "home"
var active_section := "decks"
var transitioning := false
var sub_tween: Tween
var notice: Control
var meta_screen: MetaProgressionView
var _gold_display: Label
var _energy_display: Label
var _energy_display_last_second: int = -1

func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	if match_controller == null:
		match_controller = get_tree().get_first_node_in_group("match_controller") as MatchController3D
	root_control = $MenuRoot
	background = $MenuRoot/Background
	content = $MenuRoot/Content
	profile = $MenuRoot/Profile
	submenu = $MenuRoot/Submenu
	selection = $MenuRoot/Selection
	get_viewport().size_changed.connect(_resize)
	_resize()
	_build_navigation()
	_build_toolbar()
	RPSMeta.changed.connect(_on_meta_changed)
	select_page("home")
	var music := get_node_or_null("/root/MusicManager")
	if music: music.play_menu_music()
	# Only the menu continues processing until a real game mode is chosen.
	get_tree().paused = true

	# The active menu is ui/menu/main_menu.tscn; the old transparent menu
	# has separate first-run logic but is not instantiated in main_game.tscn.
	if auto_tutorial_for_new_players and not _tutorial_has_been_completed():
		_start_first_run_tutorial.call_deferred()

func _tutorial_has_been_completed() -> bool:
	var config := ConfigFile.new()
	if config.load(TUTORIAL_PROGRESS_PATH) != OK:
		return false
	return bool(config.get_value(
		TUTORIAL_PROGRESS_SECTION,
		TUTORIAL_PROGRESS_KEY,
		false
	))

func _start_first_run_tutorial() -> void:
	if not is_inside_tree() or transitioning:
		return
	if match_controller == null:
		push_warning("First-run tutorial was not launched: MatchController3D missing.")
		return
	_start_game("tutorial")

func _resize() -> void:
	MenuArt.fit(root_control)

func _process(_delta: float) -> void:
	if not is_instance_valid(_energy_display):
		return
	var now: int = int(Time.get_unix_time_from_system())
	if now == _energy_display_last_second:
		return
	_energy_display_last_second = now
	_energy_display.text = MenuArt.digits("%d/%d  %s" % [RPSMeta.get_energy(), RPSMeta.ENERGY_MAX, RPSMeta.get_energy_countdown()])

func _on_meta_changed() -> void:
	if is_instance_valid(_gold_display):
		_gold_display.text = MenuArt.digits(RPSMeta.get_gold())
	_energy_display_last_second = -1
	_build_profile(active_page == "home")
	if is_instance_valid(meta_screen):
		meta_screen.refresh()

func _exit_tree() -> void:
	if is_instance_valid(deck_screen): deck_screen.queue_free()
	if get_tree() != null: get_tree().paused = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not transitioning:
		if is_instance_valid(season_view) and season_view.back(): pass
		elif is_instance_valid(notice): notice.queue_free(); notice = null
		elif not is_instance_valid(deck_screen) or not deck_screen.editing: select_page("home")
		get_viewport().set_input_as_handled()

func _build_navigation() -> void:
	var normal := [91,90,89,88,87]
	var hover := [92,93,94,95,96]
	var pressed := [97,98,99,100,101]
	var ids := ["home","battle","collection","rewards","shop"]
	for i in range(5):
		var b := MenuArt.button(root_control,"main btn normal/Group %d.png"%normal[i],"main btn highlighted/Group %d.png"%hover[i],"main btn pressed/Group %d.png"%pressed[i],Rect2(2240,65+i*190,145,176),select_page.bind(ids[i]))
		b.name = ["HomeButton","BattleButton","CollectionButton","RewardsButton","ShopButton"][i]
		nav_buttons.append(b)

func _build_toolbar() -> void:
	MenuArt.button(root_control,"Group 34/Default.png","Group 34/highlighted.png","Group 34/pressed.png",Rect2(55,15,90,90),_settings).tooltip_text = "تنظیمات"
	MenuArt.button(root_control,"bell/Default.png","bell/highlighted.png","bell/pressed.png",Rect2(180,15,58,91),_message.bind("اعلان‌ها","اعلان تازه‌ای ندارید."))
	MenuArt.button(root_control,"notificationbird/Default.png","notificationbird/highlited.png","notificationbird/pressed.png",Rect2(275,19,130,91),_message.bind("پیام‌ها","پیام تازه‌ای ندارید."))
	# Demo credits are independent of gold and gems.
	MenuArt.label(root_control,MenuArt.digits(0),Rect2(511,15,97,90),52,Color("982aff"))
	_gold_display = MenuArt.label(root_control,MenuArt.digits(RPSMeta.get_gold()),Rect2(778,15,106,90),52,Color("ffd33e"))
	_energy_display = MenuArt.label(root_control,"",Rect2(1030,28,465,65),32,Color("6ee1d4"))
	for x in [620,880]:
		var b := Button.new()
		b.flat = true
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		MenuArt.place(b,root_control,Rect2(x,15,55,88))
		if x == 880:
			b.pressed.connect(_toolbar_gold_plus)
		else:
			b.pressed.connect(select_page.bind("shop"))

func _toolbar_gold_plus() -> void:
	if is_instance_valid(meta_screen) and RPSMeta.is_debug_panel_enabled():
		meta_screen._on_gold_plus()
	else:
		select_page("rewards")

func select_page(id: String) -> void:
	if transitioning: return
	if is_instance_valid(deck_screen):
		deck_screen.queue_free()
		deck_screen = null
	meta_screen = null
	# The standard menu layers become visible again after leaving Meta.
	profile.show()
	selection.show()
	for button: TextureButton in nav_buttons:
		button.show()
	var previous := active_page
	active_page = id
	MenuArt.clear(content)
	MenuArt.clear(submenu)
	var expanded := id == "battle" or id == "collection"
	background.texture = MenuArt.tex("main pages/Base-Expand.png" if expanded else "main pages/Base-Minimized.png")
	selection.position = Vector2(2224,42+["home","battle","collection","rewards","shop"].find(id)*190)
	_build_profile(id == "home")
	submenu.visible = expanded
	if sub_tween != null: sub_tween.kill()
	submenu.position = Vector2(1893,0)
	if expanded:
		_build_submenu(id)
		if previous != id:
			submenu.modulate.a = 0.0
			submenu.position.x += 30
			sub_tween = create_tween().set_parallel(true)
			sub_tween.tween_property(submenu,"modulate:a",1.0,0.18)
			sub_tween.tween_property(submenu,"position:x",1893.0,0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		if id in ["shop","rewards"]: _season(id)
	if id == "collection": _section("decks")

func _build_profile(big: bool) -> void:
	# Draw the whole profile from the saved Hero progression. The previous
	# composite PNG has LV 10 / XP 500 baked into its pixels; do not display
	# those misleading values once actual account data is connected.
	MenuArt.clear(profile)
	profile.scale = Vector2.ONE
	profile.position = Vector2(1515, 28) if big else Vector2(1568, 18)
	var w: float = 641.0 if big else 313.0
	var h: float = 214.0 if big else 105.0
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", MenuArt.style(Color("1a142a"), Color("b69243"), 12))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuArt.place(panel, profile, Rect2(0, 0, w, h))

	var hero_key: String = RPSMeta.get_active_champion()
	var info: Dictionary = RPSMeta.get_champion_progress(hero_key)
	var names: Dictionary = {"rostam": "رستم", "tahmineh": "تهمینه", "afrasiab": "افراسیاب"}
	var portrait_width: float = 198.0 if big else 101.0
	var portrait_x: float = w - portrait_width
	var portrait_tex: Texture2D = null
	var hero_path: String = "res://assets/heroes/%s.png" % hero_key
	if hero_key == "tahmineh":
		hero_path = HeroDefinition.portrait_path(hero_key)
	if ResourceLoader.exists(hero_path):
		portrait_tex = load(hero_path) as Texture2D
	elif hero_key == "rostam":
		var cutout := AtlasTexture.new()
		cutout.atlas = MenuArt.tex("Profile Custom/Group 54.png")
		cutout.region = Rect2(434, 0, 207, 214)
		portrait_tex = cutout
	if portrait_tex != null:
		var portrait := MenuArt.texture(profile, portrait_tex, Rect2(portrait_x, 0, portrait_width, h))
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var text_width: float = w - portrait_width - 12.0
	MenuArt.label(profile, String(names.get(hero_key, hero_key)), Rect2(5, 0, text_width, 51 if big else 35), 45 if big else 24, Color("ffecc6"))
	MenuArt.label(profile, MenuArt.digits("سطح %d / %d" % [int(info["level"]), RPSMeta.MAX_CHAMPION_LEVEL]), Rect2(10, 56 if big else 36, text_width, 52 if big else 25), 38 if big else 21, Color("9ee9e0"))
	var progress_text: String = "MAX LEVEL" if int(info["required_xp"]) == 0 else "%d / %d XP" % [int(info["current_xp"]), int(info["required_xp"])]
	MenuArt.label(profile, MenuArt.digits(progress_text), Rect2(10, 125 if big else 65, text_width, 43 if big else 23), 29 if big else 17)
	var ratio: float = 1.0 if int(info["required_xp"]) == 0 else float(info["current_xp"]) / float(info["required_xp"])
	var track := ColorRect.new()
	track.color = Color("554456")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuArt.place(track, profile, Rect2(22, 177 if big else 92, text_width - 36, 18 if big else 8))
	var filled := ColorRect.new()
	filled.color = Color("4cdccf")
	filled.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuArt.place(filled, profile, Rect2(22, 177 if big else 92, (text_width - 36) * clampf(ratio, 0.0, 1.0), 18 if big else 8))

func _sub_asset(number: int) -> String:
	return "main pages/btn/Btn Main"+("" if number < 0 else "-"+str(number))+".png"

func _build_submenu(id: String) -> void:
	# Each group contains exported normal/selected/pressed artwork.
	var specs: Array = [["decks",2,7,12],["cards",-1,5,10],["boards",1,6,11],["heroes",3,8,13],["emotes",4,9,14]]
	if id == "battle": specs = [["online",15,16,17],["rush",21,22,23],["bot",18,19,20]]
	for i in range(specs.size()):
		var item: Array = specs[i]
		var b := MenuArt.button(submenu,_sub_asset(item[1]),_sub_asset(item[2]),_sub_asset(item[3]),Rect2(18,265+i*102,295,100),_section.bind(item[0]))
		b.name = "Section_"+str(item[0])
		b.set_meta("normal",item[1])
		b.set_meta("selected",item[2])
	if id == "battle":
		# Uploaded custom 3-state battle buttons.
		MenuArt.button(
			submenu,
			"Battle Extra Buttons/Btn Main.png",
			"Battle Extra Buttons/Btn Main-1.png",
			"Battle Extra Buttons/Btn Main-2.png",
			Rect2(18,600,283,104),
			_start_game.bind("tutorial")
		)

		MenuArt.button(
			submenu,
			"Battle Extra Buttons/Btn Main-3.png",
			"Battle Extra Buttons/Btn Main-4.png",
			"Battle Extra Buttons/Btn Main-5.png",
			Rect2(18,710,283,104),
			_open_deck_editor_from_battle
		)

		MenuArt.button(
			submenu,
			"Battle Extra Buttons/Btn Main-6.png",
			"Battle Extra Buttons/Btn Main-7.png",
			"Battle Extra Buttons/Btn Main-8.png",
			Rect2(18,820,283,104),
			_start_game.bind("hardcore")
		)

		if RPSMeta.is_test_mode():
			# Developer VFX Playground: isolated manual test match, no bot/XP rewards.
			MenuArt.text_button(
				submenu,
				"آزمایشگاه VFX / Playground",
				Rect2(15,932,307,76),
				_start_game.bind("playground")
			)

func _open_deck_editor_from_battle() -> void:
	select_page("collection")
	_section("decks")

func _section(id: String) -> void:
	active_section = id
	if id != "heroes":
		profile.show()
		selection.show()
		for button: TextureButton in nav_buttons:
			button.show()
		submenu.show()
	for n in submenu.get_children():
		if n is TextureButton and n.has_meta("selected"):
			n.texture_normal = MenuArt.tex(_sub_asset(n.get_meta("selected") if n.name == "Section_"+id else n.get_meta("normal")))
	if is_instance_valid(deck_screen):
		deck_screen.queue_free()
		deck_screen = null
	# The previous MetaProgressionView is removed with content children.
	meta_screen = null
	MenuArt.clear(content)
	match id:
		"decks", "cards": _open_collection(id == "cards")
		"online":
			var online := get_node_or_null("/root/OnlineBootstrap")
			if online: online.open_lobby()
			else: _message("نبرد آنلاین","سرویس آنلاین در دسترس نیست.")
		"rush": _start_game("rush")
		"bot": _start_game("bot")
		"heroes":
			# Champion progression belongs to Collection > Heroes, not Rewards.
			# The meta screen opens its three-hero selector first; selecting
			# a portrait opens that hero's Level Progression page.
			_open_meta_progression()
		"boards":
			_season("boards")
		"emotes": _empty_page("ادا و اشاره","این بخش هنوز فعال نشده است.")

func _season(page: String) -> void:
	season_view = SeasonView.new()
	content.add_child(season_view)
	season_view.show_page(self,page)

func _open_meta_progression() -> void:
	# The Meta screen includes its own illustrated Collection sidebar and
	# top header. Hide duplicate base-menu layers only while inside Heroes.
	profile.hide()
	submenu.hide()
	selection.hide()
	for button: TextureButton in nav_buttons:
		button.hide()
	meta_screen = MetaScreen.new() as MetaProgressionView
	meta_screen.name = "MetaProgressionView"
	meta_screen.size = Vector2(2400, 1080)
	content.add_child(meta_screen)

func _choose_profile_hero(hero_key: String) -> void:
	# Kept for older callers: entering a hero always opens Progress.
	RPSMeta.select_champion(hero_key)
	select_page("collection")
	_section("heroes")
	if is_instance_valid(meta_screen):
		meta_screen.open_for_hero(hero_key)

func _open_collection(cards_only: bool) -> void:
	if match_controller == null: return
	deck_screen = DeckScreen.new()
	deck_screen.management_mode = true
	deck_screen.read_only = cards_only
	var decks: Array[DeckDefinition] = [match_controller.player_one_deck,match_controller.player_one_deck_2,match_controller.player_one_deck_3]
	var previews: Array[CardDefinition] = [match_controller.deck_one_preview_card,match_controller.deck_two_preview_card,match_controller.deck_three_preview_card]
	deck_screen.configure(match_controller.deck_builder_settings,decks,previews)
	deck_screen.close_requested.connect(func(): deck_screen = null; _section("decks"))
	add_child(deck_screen)

func _start_game(mode: String) -> void:
	if mode == "playground" and not RPSMeta.is_test_mode(): return
	if transitioning or match_controller == null: return
	transitioning = true
	ProjectSettings.set_setting("gameplay/hardcore_bot",mode == "hardcore")
	match_controller.tutorial_enabled = mode == "tutorial"
	match_controller.rush_mode_enabled = mode == "rush"
	root_control.hide()
	get_tree().paused = false
	var music := get_node_or_null("/root/MusicManager")
	if music: music.play_game_music()
	if mode == "playground":
		# Reuse the real table and MatchController, but own the test-only MatchState.
		var playground_scene: PackedScene = load("res://game/playground/playground_layer.tscn")
		var playground = playground_scene.instantiate()
		playground.set("controller", match_controller)
		get_tree().root.add_child(playground)
	elif mode == "tutorial": await match_controller.begin_tutorial_match()
	elif mode == "rush": await match_controller.begin_rush_match()
	else: match_controller.begin_deck_selection()
	queue_free()

func _empty_page(title: String, text: String) -> void:
	MenuArt.label(content,title,Rect2(390,325,1150,120),70,Color("edcb71"))
	MenuArt.label(content,text,Rect2(260,470,1420,120),39)

func _message(title: String, text: String) -> void:
	if is_instance_valid(notice): notice.queue_free()
	var veil := ColorRect.new()
	veil.color = Color(0.01,0.01,0.03,0.82)
	MenuArt.place(veil,root_control,Rect2(0,0,2400,1080))
	notice = veil
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",MenuArt.style(Color("302d41")))
	MenuArt.place(panel,veil,Rect2(600,290,1200,480))
	MenuArt.label(panel,title,Rect2(60,30,1080,100),58,Color("e9c670"))
	MenuArt.label(panel,text,Rect2(60,135,1080,180),36)
	MenuArt.text_button(panel,"بستن",Rect2(440,350,320,80),func(): veil.queue_free(); notice = null)

func _settings() -> void:
	if is_instance_valid(notice):
		notice.queue_free()
	var veil := ColorRect.new()
	veil.color = Color("05040ce0")
	MenuArt.place(veil, root_control, Rect2(0,0,2400,1080))
	notice = veil
	var panel := Panel.new()
	panel.name = "Settings"
	panel.add_theme_stylebox_override("panel", MenuArt.style(Color("211f32"), Color("d0a958"), 32))
	MenuArt.place(panel, veil, Rect2(630,146,1140,788))
	MenuArt.label(panel,"تنظیمات",Rect2(40,28,1060,85),56,Color("ffdb88"))
	var music := get_node_or_null("/root/MusicManager")
	var rows := [
		["Exaggerated", "جلوه‌های اغراق‌آمیز", "جلوه‌های بزرگ برای قدرت‌ها، کلش و انفجار", DuelFX.exaggerated],
		["Sound", "صدای افکت‌ها", "کارت‌ها، قدرت‌ها و دکمه‌ها", DuelFX.sound_enabled],
		["Music", "موسیقی", "موسیقی منو و میدان نبرد", music != null and not music.is_music_paused()]
	]
	var preview := MenuArt.text_button(panel, "پیش‌نمایش", Rect2(130,645,410,90), Callable())
	preview.name = "Preview"
	preview.disabled = not DuelFX.exaggerated
	preview.add_theme_stylebox_override("disabled", MenuArt.style(Color("191824"), Color("393543")))
	preview.set_meta("index", 0)
	preview.pressed.connect(func():
		var examples := DuelFX.SPECIAL
		var index: int = preview.get_meta("index")
		DuelFX.play(examples[index], root_control.get_global_transform() * Vector2(330,540))
		preview.set_meta("index", (index + 1) % examples.size())
	)
	for i in rows.size():
		var row: Array = rows[i]
		var y := 135 + 156*i
		var bg := Panel.new()
		bg.add_theme_stylebox_override("panel", MenuArt.style(Color("171626"), Color("433b55"), 20))
		MenuArt.place(bg,panel,Rect2(55,y,1030,138))
		MenuArt.label(bg,row[1],Rect2(350,9,630,65),40).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		MenuArt.label(bg,row[2],Rect2(350,74,630,48),28,Color("bab4ce")).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var toggle := MenuArt.text_button(bg,"",Rect2(39,26,250,86),Callable())
		toggle.name = row[0]
		toggle.toggle_mode = true
		toggle.button_pressed = row[3]
		toggle.disabled = i == 2 and music == null
		toggle.add_theme_stylebox_override("pressed",MenuArt.style(Color("074958"),Color("53eff0"),32))
		toggle.add_theme_stylebox_override("hover_pressed",MenuArt.style(Color("116477"),Color("aafffe"),32))
		toggle.add_theme_stylebox_override("normal",MenuArt.style(Color("2e293b"),Color("756d84"),32))
		toggle.text = "روشن" if toggle.button_pressed else "خاموش"
		toggle.toggled.connect(func(on: bool):
			toggle.text = "روشن" if on else "خاموش"
			match toggle.name:
				&"Exaggerated":
					DuelFX.configure(on, DuelFX.sound_enabled)
					preview.disabled = not on
				&"Sound": DuelFX.configure(DuelFX.exaggerated, on)
				&"Music":
					if on: music.resume_music()
					else: music.pause_music()
			DuelFX.play("tap", toggle.get_global_rect().get_center())
		)
	MenuArt.text_button(panel, "بستن", Rect2(600,645,410,90), func():
		veil.queue_free()
		notice = null
	)
