extends CanvasLayer

# Presentation only. Never advance the fight, alter its clocks or consume its RNG.
const BANK := preload("res://audio/duel_sounds.res")
const Burst := preload("res://game/vfx/legend_burst.gd")
const BUS := &"DuelSFX"
const CONFIG := "user://duel_fx.cfg"
# Audio priority is independent of visual intensity. Ordinary movement already
# has animation, so only selected events get an additional overlay.
const MAX_BURSTS := 6
const MAX_ACCENTS := 3
const SPECIAL := ["fury","ward","venom","clash","strike","bomb"]
const ACCENTS := ["rare","hero","ready","shield","break","buffer","collector","credit_card",
	"disabler","div","killer","saw","sibil","victory","defeat","draw"]
const HEAVY := ["hero","fury","ward","venom","clash","strike","bomb","victory","defeat","ready"]
const LIGHT := ["tap","pick","slot","replace","deal","discard","mana","charge","inspect","close","flight"]
# Per-skill motif and pitch. The same choice plays on every client.
const SKILL_CUES := {
	"seven_khans":["win",1.33], "palangi_armor":["shield",0.76],
	"naaz_sleep":["div",1.26], "legendary_pahlevoon":["hero",1.15],
	"rakhsh_active":["launch",1.32], "rakhsh_passive":["turn",1.4],
	"rakhsh_protect":["turn",1.4], "vakandan_stone":["break",0.84],
	"switching_queen":["replace",1.36], "motherhood":["ward",0.84],
	"patience":["charge",0.72], "guardian_angel":["win",0.78],
	"motherhood_plus":["ward",1.26], "devils_bargain":["credit_card",0.7],
	"hunger":["venom",0.8], "trickster":["discard",0.76],
	"eye_toran":["collector",1.32], "poison_dagger":["killer",0.67],
	"thirst_war":["venom",1.29]
}
var exaggerated := false
var sound_enabled := true
var _voices: Array[AudioStreamPlayer] = []
var _cooldown := {}
var _bursts: Node2D

func _ready() -> void:
	layer = 92 # Below tutorial, inspectors and their pointers.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bursts = Node2D.new()
	add_child(_bursts)
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.add_bus_effect(index, AudioEffectLimiter.new())
	for i in 12:
		var voice := AudioStreamPlayer.new()
		voice.bus = BUS
		add_child(voice)
		_voices.append(voice)
	var config := ConfigFile.new()
	if config.load(CONFIG) == OK:
		exaggerated = config.get_value("effects", "exaggerated", false)
		sound_enabled = config.get_value("effects", "sound", true)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), not sound_enabled)
	get_tree().scene_changed.connect(clear_transients)

func configure(intense: bool, audible: bool) -> void:
	exaggerated = intense
	sound_enabled = audible
	clear_transients()
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), not audible)
	var config := ConfigFile.new()
	config.set_value("effects", "exaggerated", intense)
	config.set_value("effects", "sound", audible)
	if config.save(CONFIG) != OK:
		push_warning("Could not save duel effects settings")

func clear_transients() -> void:
	for fx in _bursts.get_children():
		_bursts.remove_child(fx)
		fx.queue_free()
	for voice in _voices:
		voice.stop()
	_cooldown.clear()

func sound(id: String, pitch := 1.0) -> void:
	if not sound_enabled or not BANK.has_meta(id):
		return
	var now := Time.get_ticks_msec()
	if now < int(_cooldown.get(id, 0)):
		return
	_cooldown[id] = now + (105 if id in LIGHT else 72)
	var voice: AudioStreamPlayer
	for player in _voices:
		if not player.playing:
			voice = player
			break
	if not voice:
		if id not in HEAVY:
			return
		voice = _voices[0]
		for player in _voices:
			if player.volume_db < voice.volume_db:
				voice = player
	voice.pitch_scale = pitch
	voice.stream = BANK.get_meta(id)
	voice.volume_db = -10 if id in HEAVY else (-19 if id in LIGHT or id == "surge" else -15)
	voice.play()

func skill(id: String, view: Node3D) -> void:
	var cue: Array = SKILL_CUES.get(id, ["rare", 1.0])
	world(cue[0], view.global_position, view, cue[1])

func world(id: String, point: Vector3, follow: Node3D = null, pitch := 1.0) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and not camera.is_position_behind(point):
		play(id, camera.unproject_position(point), follow, pitch)

func play(id: String, point: Vector2, follow: Node3D = null, pitch := 1.0) -> void:
	sound(id, pitch)
	if not exaggerated:
		return
	var special := id in SPECIAL
	if not special and (id not in ACCENTS or _bursts.get_child_count() >= MAX_ACCENTS):
		return
	if special:
		sound("surge")
	if _bursts.get_child_count() >= MAX_BURSTS:
		var oldest := _bursts.get_child(0)
		_bursts.remove_child(oldest)
		oldest.queue_free()
	var fx := Burst.new()
	_bursts.add_child(fx)
	fx.start(id, point, follow, special)

func card_effect(instance: Node3D, scene_path: String) -> void:
	# Artist animations retain their own sound tracks and timing.
	for player in instance.find_children("*", "AudioStreamPlayer3D", true, false):
		player.bus = BUS
	for player in instance.find_children("*", "AudioStreamPlayer", true, false):
		player.bus = BUS
	var family := scene_path.get_base_dir().get_file()
	if BANK.has_meta(family):
		var file := scene_path.get_file()
		var pitch := 0.79 if "rock" in file else (1.29 if "scissor" in file else 1.0)
		if instance.get_viewport() == get_viewport():
			world(family, instance.global_position, null, pitch)
		else:
			# The showcase uses its own orthographic SubViewport.
			play(family, instance.get_viewport().get_meta("duel_center", get_viewport().get_visible_rect().size * 0.5), null, pitch)
