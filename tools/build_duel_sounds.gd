extends SceneTree

# Rebuild offline with godot --headless --script tools/build_duel_sounds.gd
# Original foley, mono PCM16. Only the baked bank is needed at runtime.
const MATERIALS := preload("res://tools/duel_materials.res")
const RATE := 24000
# Material, source offset (s), output length (s), playback rate, gain, optional delay.
const CUES := {
	"tap": [["card",.41,.09,1.24,1],["thud",0,.10,1.6,.46]],
	"inspect": [["card",.03,.28,1.1,.85],["air",.24,.38,1.42,.72]],
	"close": [["air",.39,.25,1.58,.78],["card",.41,.12,.94,.68,.11]],
	"deal": [["card",.36,.23,1.31,1],["air",.31,.21,1.68,.48]],
	"discard": [["card",.39,.32,.81,.95],["air",.35,.38,1,.64]],
	"pick": [["card",.01,.16,1.13,.93],["slap",.01,.12,1.65,.39]],
	"slot": [["card",.42,.09,1.37,.72],["metal",0,.10,1.54,.34]],
	"replace": [["card",.39,.22,.91,.8],["slap",0,.18,1.35,.68,.09]],
	"land": [["slap",.01,.29,.92,1],["card",.41,.17,1,.66],["thud",0,.22,.76,.58]],
	"rare": [["thud",0,.38,.83,.9],["glass",.12,.53,1.08,.55],["air",.37,.43,1.21,.62]],
	"hero": [["boom",.04,.69,1.06,.79],["metal",0,.74,.74,.96],["air",.19,.78,.82,.68]],
	"hit": [["slap",.01,.27,1.14,1],["metal",0,.25,1.22,.54]],
	"clash": [["metal",0,1.13,.94,1],["boom",.03,.65,.93,.83],["glass",.14,.58,.84,.43,.04]],
	"fury": [["air",.31,.29,1.55,.93],["metal",0,.36,1.32,.8,.09],
		["air",.28,.47,1.27,.84,.21],["metal",0,.77,.83,.9,.35],["thud",0,.51,.7,1,.35]],
	"ward": [["metal",0,.92,.89,.81],["glass",0,.95,.8,.49],["air",.19,.82,.9,.68]],
	"venom": [["water",0,1.22,.81,1],["air",.32,.74,.72,.68],["slap",0,.32,.63,.5]],
	"damage": [["thud",0,.36,.85,1],["slap",0,.26,1.21,.58,.024]],
	"shield": [["metal",0,.51,1.31,.92],["glass",.18,.41,1.42,.39]],
	"break": [["thud",0,.41,1.1,.8],["glass",.16,.83,.92,1]],
	"win": [["air",.28,.47,1.28,.8],["metal",.11,.54,1.23,.57],["slap",0,.27,1.04,.62]],
	"tie": [["metal",0,.37,1.19,.71],["metal",0,.38,.87,.65,.091]],
	"lose": [["thud",0,.45,.66,1],["card",.37,.42,.74,.7]],
	"flight": [["air",.23,.43,1.75,.95],["glass",.49,.38,1.47,.47]],
	"charge": [["glass",.17,.31,1.38,.47],["water",.35,.24,1.26,.58]],
	"ready": [["metal",0,.82,1.04,.86],["air",.19,.72,.83,.79],["glass",.1,.84,1.1,.59,.13]],
	"launch": [["air",.21,.72,1.32,1],["boom",.06,.42,1.41,.67]],
	"strike": [["boom",.045,1.02,.83,.92],["metal",0,.78,.61,.76],["glass",.12,.62,1.31,.47,.02]],
	"mana": [["water",.36,.27,1.48,.84],["glass",.19,.37,1.58,.51]],
	"empty": [["thud",0,.18,.9,.97],["card",.42,.14,.88,.68,.10]],
	"turn": [["card",.02,.46,1.21,.77],["air",.3,.54,1.22,.84],["metal",0,.39,1.16,.54,.27]],
	"victory": [["boom",.03,.75,1,.75],["metal",0,1.29,.86,.86],["air",0,1.41,.76,.85],
		["glass",0,1.18,1.24,.44,.34],["glass",.28,.78,1.52,.38,.81]],
	"defeat": [["metal",0,1.08,.58,.79],["boom",.04,1.52,.69,.84],["glass",.08,1.13,.68,.49,.15]],
	"draw": [["metal",0,.86,.78,.87],["metal",0,.82,1.14,.68,.27],["air",.15,.83,.97,.64]],
	"bomb": [["boom",.035,1.54,1,1],["slap",0,.35,.7,.57],["glass",.08,.83,.71,.51,.09]],
	"buffer": [["water",.29,.54,1.11,.57],["air",.28,.79,1.1,.88],["glass",.2,.66,1.21,.52,.16]],
	"collector": [["air",.31,.62,.89,.74],["card",.35,.56,1.46,.76],["thud",0,.32,.84,.64,.36]],
	"credit_card": [["card",.01,.45,1.43,.89],["metal",.01,.54,1.53,.67,.12],["glass",.19,.5,1.58,.52,.22]],
	"disabler": [["metal",0,.52,.74,.84],["thud",0,.36,.8,.83,.15],["air",.4,.45,.89,.7]],
	"div": [["boom",.025,.91,.72,.8],["water",.16,.8,.58,.56],["air",.22,.98,.68,.86]],
	"killer": [["air",.33,.32,1.78,.74],["metal",0,.72,1.21,.89,.07],["slap",0,.48,.77,.84,.12]],
	"saw": [["metal",0,.33,1.41,.79],["metal",0,.33,1.22,.76,.11],["metal",0,.52,.96,.89,.22],["glass",.18,.43,1.08,.46,.24]],
	"sibil": [["air",.25,.64,1.1,.78],["slap",0,.27,1.11,.78,.12],["thud",0,.36,.82,.85,.24]],
	"surge": [["air",.13,1.06,.76,1],["boom",.08,.87,.68,.47]]
}

func _initialize() -> void:
	call_deferred("_bake")

func _mix(layers: Array) -> PackedByteArray:
	var mix := PackedFloat32Array()
	for layer in layers:
		var source: PackedByteArray = MATERIALS.get_meta(layer[0])
		var delay := roundi(layer[5]*RATE) if layer.size() > 5 else 0
		var count := roundi(layer[2]*RATE)
		mix.resize(maxi(mix.size(),delay+count))
		for i in count:
			var pos: float = layer[1]*RATE + i*layer[3]
			var idx := floori(pos)*2
			if idx+3 >= source.size():
				break
			var sample := lerpf(source.decode_s16(idx),source.decode_s16(idx+2),fmod(pos,1.0))
			var envelope := smoothstep(0,20,i)*(1-smoothstep(count*.64,count-1,i))
			mix[delay+i] += sample/32768.0*layer[4]*envelope
	var peak := 0.0
	for value in mix:
		peak = maxf(peak,absf(value))
	assert(peak > 0.001)
	var data := PackedByteArray()
	data.resize(mix.size()*2)
	for i in mix.size():
		data.encode_s16(i*2,roundi(30000*tanh(mix[i]*1.42/peak)/tanh(1.42)))
	return data

func _bake() -> void:
	var bank := Resource.new()
	for id in CUES:
		var stream := AudioStreamWAV.new()
		stream.mix_rate = RATE
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = _mix(CUES[id])
		bank.set_meta(id, stream)
	var err := ResourceSaver.save(bank, "res://audio/duel_sounds.res", ResourceSaver.FLAG_COMPRESS)
	print("Baked ", bank.get_meta_list().size(), " one-shots. ", error_string(err))
	# Let the audio thread release the project autoload before exiting.
	root.get_node("MusicManager").music_player.stop()
	OS.delay_msec(100)
	await process_frame
	quit(err)
