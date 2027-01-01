class_name HeroPowerControl
extends Control

signal active_power_requested
signal skill_requested(skill_id: String)

const BattleSkin = preload("res://game/ui/battle_skin.gd")
const SkillPopup = preload("res://game/ui/hero_first_ability_popup.gd")
const Art = BattleSkin.Art
var _hero_key := "rostam"
var _crest: TextureButton
var _title: Label
var _cost: Label
var _status_serial := 0

var engine: MatchEngine
var player_id: int = 1
var active_button: Button
var skills_button: Button
var status_label: Label
var last_signature: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	set_process(true)

func bind_match(new_engine: MatchEngine, new_player_id: int) -> void:
	engine = new_engine
	player_id = new_player_id
	last_signature = ""
	_refresh_now()

func _process(_delta: float) -> void:
	_refresh_now()

func _build_ui() -> void:
	active_button = Button.new()
	active_button.name = "HeroAbility"
	BattleSkin.button(active_button)
	Art.place(active_button,self,Rect2(0,0,289,106))
	active_button.pressed.connect(func(): active_power_requested.emit())
	_crest = TextureButton.new()
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest.focus_mode = Control.FOCUS_NONE
	Art.place(_crest,active_button,Rect2(12,11,108,108))
	_crest.scale = Vector2.ONE*0.76
	_crest.draw.connect(func(): SkillPopup.draw_primary(_crest,_hero_key))
	_title = Art.label(active_button,"",Rect2(94,2,184,52),33,BattleSkin.CREAM)
	_cost = Art.label(active_button,"",Rect2(95,50,182,41),24,Color("8ff5ed"))
	skills_button = Button.new()
	skills_button.name = "HeroSkills"
	BattleSkin.button(skills_button,Color("432d61"))
	Art.place(skills_button,self,Rect2(307,0,219,106))
	BattleSkin.crest(skills_button,Rect2(11,18,68,68),preload("res://assets/menu/champions/skills/seven_khans_normal.png"))
	Art.label(skills_button,"مهارت‌ها",Rect2(82,14,126,74),32)
	skills_button.pressed.connect(_toggle_skills)
	status_label = Art.label(self,"",Rect2(0,-53,526,49),26,BattleSkin.GOLD)
	status_label.add_theme_stylebox_override("normal",Art.style(Color("161226ed"),BattleSkin.GOLD,16))
	status_label.hide()
	get_viewport().size_changed.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	var area := get_viewport_rect().size
	position = Vector2(area.x*0.024,area.y*0.613)
	scale = Vector2.ONE * minf(area.x/2400,area.y/1080)

func _toggle_skills() -> void:
	var controller := get_tree().get_first_node_in_group("match_controller")
	if controller == null or engine == null or engine.state == null:
		return
	var player := engine.state.get_player(player_id)
	if player == null or player.hero == null:
		return
	var view: Node = controller.card_views.get(player.hero.instance_id)
	if is_instance_valid(view) and view.has_method("_open_first_ability_popup"):
		view.call("_open_first_ability_popup")

func show_meta_feedback(id: String, detail: String) -> void:
	var text: String = ChampionSkillCatalog.NAMES_FA.get(id,id)
	match id:
		"eye_toran":
			var gesture: String = detail.get_slice(": ",1)
			text += "  •  " + str({"ROCK":"سنگ","PAPER":"کاغذ","SCISSORS":"قیچی"}.get(gesture,gesture))
		"thirst_war":
			text += Art.digits("  •  %s امتیاز" % detail.get_slice(" ",0))
		"seven_khans": text += "  •  ۵ امتیاز"
		"switching_queen": text += "  •  یک سپر"
		"naaz_sleep": text = "خشم بعدی بدون خواب"
		"rakhsh_active": text = "رخش آمادهٔ نجات است"
		"rakhsh_protect": text = "رخش رستم را نجات داد"
		"motherhood": text = "سپر بعدی بدون قفل"
		"guardian_angel": text = "سپر قهرمان به هم‌ستونی‌ها رسید"
		"motherhood_plus": text = "یک سپر برای هر کارت دیگر"
		"hunger": text = "یک جان از دست دادی و ۳ سم گرفتی"
		"trickster": text = "کارت حریف با هزینهٔ بیشتر به دسته برگشت"
		"devils_bargain": text = "یک سم حریف مصرف شد و ۱۰ امتیاز گرفتی"
		"poison_dagger":
			text = "۳ سم برای حریف به جای ضربه" if detail.begins_with("3 ") else "خنجر زهرآلود آماده است"
	status_label.text = text
	status_label.show()
	_status_serial += 1
	var serial := _status_serial
	await get_tree().create_timer(1.8).timeout
	if serial == _status_serial:
		status_label.hide()

func _refresh_now() -> void:
	if engine == null or engine.state == null:
		visible = false
		return
	var player: PlayerState = engine.state.get_player(player_id)
	if player == null or player.hero == null or not player.hero.hero_revealed:
		visible = false
		return
	visible = true
	var hero_def: HeroDefinition = player.hero.get_hero_definition()
	if hero_def == null:
		return
	var controller := get_tree().get_first_node_in_group("match_controller")
	var busy: bool = controller != null and (controller.interaction_locked or controller.is_showcasing_ability() or controller.inspection_open())
	var available := not busy and engine.can_activate_hero_active(player_id)
	var used := player.hero.hero_active_used_turn == engine.state.turn_number
	var signature := str([player.current_mana, used, available, busy, hero_def.hero_kind, hero_def.active_mana_cost])
	if signature == last_signature:
		return
	last_signature = signature
	_hero_key = RPSMeta.champion_id_from_hero(hero_def)
	_title.text = SkillPopup.ability_text(hero_def).title
	active_button.disabled = not available
	skills_button.disabled = busy
	_cost.text = "استفاده شد" if used else Art.digits("%d مانا" % hero_def.active_mana_cost)
	_cost.add_theme_color_override("font_color", Color("91fff4") if available else Color("e3c3ae"))
	_crest.modulate = Color.WHITE if available else Color("988e9b")
	_crest.queue_redraw()
