class_name HeroEnergyControl
extends Control

signal special_attack_requested
const BattleSkin = preload("res://game/ui/battle_skin.gd")
const Art = BattleSkin.Art
const EMPTY = preload("res://assets/ui/fixed_battle_hud/ultimate_empty.png")
const READY = preload("res://assets/ui/fixed_battle_hud/ultimate_ready.png")
const MAX_ENERGY := MatchEngine.MAX_ENERGY_POINTS
const MAX_BARS := MatchEngine.MAX_ENERGY_BARS
const ENERGY_PER_BAR := MatchEngine.ENERGY_PER_BAR

var engine: MatchEngine
var local_player_id := 1
var opponent_panel: Panel
var opponent_title: Label
var opponent_bars: Array[ProgressBar] = []
var _emblem: TextureRect
var _health: Label
var _count: Label
var last_signature := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	opponent_panel = Panel.new()
	opponent_panel.name = "OpponentEnergyPanel"
	opponent_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opponent_panel.add_theme_stylebox_override("panel",BattleSkin.plate(Color("211929f5"),Color("c99857"),26))
	Art.place(opponent_panel,self,Rect2(0,0,526,125))
	var medallion := Panel.new()
	medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medallion.add_theme_stylebox_override("panel",BattleSkin.plate(Color("100f1b"),BattleSkin.GOLD,68))
	Art.place(medallion,opponent_panel,Rect2(-10,-5,132,132))
	_emblem = BattleSkin.crest(medallion,Rect2(6,6,120,120),EMPTY)
	opponent_title = Art.label(opponent_panel,"انرژی حریف",Rect2(322,6,185,56),32,BattleSkin.GOLD)
	_count = Art.label(opponent_panel,"",Rect2(218,6,120,56),29)
	_count.text_direction = Control.TEXT_DIRECTION_LTR
	_health = Art.label(opponent_panel,"",Rect2(130,6,95,56),27,Color("ffa6a0"))
	_health.text_direction = Control.TEXT_DIRECTION_LTR
	for i in MAX_BARS:
		var bar := ProgressBar.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.show_percentage = false
		bar.max_value = ENERGY_PER_BAR
		bar.add_theme_stylebox_override("background",Art.style(Color("100f1a"),Color("775039"),8))
		var fill := Art.style(Color("e55531").lerp(Color("ffb52e"),i/3.0),Color("ffd984"),8)
		fill.set_border_width_all(0)
		bar.add_theme_stylebox_override("fill",fill)
		Art.place(bar,opponent_panel,Rect2(136+i*93,73,86,26))
		opponent_bars.append(bar)
	get_viewport().size_changed.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	var area := get_viewport_rect().size
	position = Vector2(area.x*0.024,area.y*0.287)
	scale = Vector2.ONE * minf(area.x/2400,area.y/1080)

func bind_match(new_engine: MatchEngine, new_local_player_id: int) -> void:
	engine = new_engine
	local_player_id = new_local_player_id
	last_signature = ""
	_refresh_now()

func _process(_delta: float) -> void:
	_refresh_now()

func _refresh_now() -> void:
	if not engine or not engine.state or engine.state.rush_mode_enabled:
		hide()
		return
	var local := engine.state.get_player(local_player_id)
	var foe := engine.state.get_player(3-local_player_id)
	if not local or not foe or not local.hero or not foe.hero:
		hide()
		return
	show()
	var energy := clampi(foe.energy_points,0,MAX_ENERGY)
	var signature := "%d/%d/%d" % [energy,foe.hero.hero_health,foe.hero.hero_max_health]
	if signature == last_signature:
		return
	last_signature = signature
	var full := energy == MAX_ENERGY
	_emblem.texture = READY if full else EMPTY
	opponent_title.text = "حمله آماده‌ست" if full else "انرژی حریف"
	_count.text = Art.digits("%d/%d" % [energy, MAX_ENERGY])
	_health.text = Art.digits("♥ %d/%d" % [maxi(0,foe.hero.hero_health),foe.hero.hero_max_health])
	for i in MAX_BARS:
		opponent_bars[i].value = clampi(energy - i*ENERGY_PER_BAR,0,ENERGY_PER_BAR)
