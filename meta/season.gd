extends Node

# Standalone preview ledger. It cannot mint account gold, unlock online skills
# or spend a real payment. All draws use a separate RNG from the match.
const CATALOG := preload("res://data/deck_builder/default_deck_builder_settings.tres")
const STARTER := preload("res://data/decks/starter_deck.tres")
const SEASON := "alborz_01"
const STEP := 100
const PLUS_PRICE := 400
const PACKS := {
	"bronze": {"title":"پک مسی","price":60,"bias":2.0,"color":"f1a561","icon":"rock"},
	"azure": {"title":"پک فیروزه‌ای","price":120,"bias":1.1,"color":"62f1ec","icon":"paper"},
	"royal": {"title":"پک شاهانه","price":240,"bias":0.35,"color":"d2a0ff","icon":"scissors"}
}
# Integers are sample credits, strings are sealed packs. Each row = free, plus.
const TIERS := [
	["bronze", "azure"], [80, 160], ["bronze","royal"], [100,"azure"],
	["azure","royal"], [120,240], ["bronze","azure"], [160,"royal"],
	["azure",240], ["royal","royal"]
]
const BOARDS := {
	"ground_Grass&Rocks":"چمنزار", "ground_Desert":"کویر", "ground3_Snow":"برف",
	"ground_Lava_Rocks":"گدازه", "ground_GreenPlants":"سبزه‌زار",
	"ground_Stones":"سنگلاخ", "ground_DirtRoot":"ریشه‌ها", "ground_StoneFall":"سنگ‌فرش",
	"ground_Stone_Tiles":"کاشی", "ground_Grass1":"مرتع"
}
const DEFAULTS := ["ground_Desert","ground_Grass&Rocks"]
var data: Dictionary
var cards := {}
var starter := {}
var rng := RandomNumberGenerator.new()
var path: String
var problem := ""

func _ready() -> void:
	path = "user://season_demo%s.json" % ("_test" if RPSMeta.is_test_mode() else "")
	rng.randomize()
	for definition in CATALOG.available_cards:
		if definition and definition.front_texture:
			cards[String(definition.card_id)] = definition
	for entry in STARTER.entries:
		if entry.card:
			var id := String(entry.card.card_id)
			starter[id] = true
			cards[id] = entry.card
	restore()

func initial() -> Dictionary:
	return {"credits":900,"boards":DEFAULTS.duplicate(),"copies":{},"packs":{},
		"pending":{},"receipts":{},"season":SEASON,"xp":0,"plus":false,"claimed":{}}

func restore() -> void:
	data = initial()
	problem = ""
	if not FileAccess.file_exists(path):
		return
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not decoded is Dictionary:
		problem = "ذخیره خوانده نشد"
		return
	for key in data:
		if not decoded.has(key): continue
		if typeof(data[key]) == TYPE_INT:
			data[key] = maxi(0,int(decoded[key]))
		elif typeof(decoded[key]) == typeof(data[key]):
			data[key] = decoded[key]
	if data.season != SEASON:
		for key in ["season","xp","plus","claimed"]:
			data[key] = initial()[key]
	if data.boards.size() != 2 or not BOARDS.has(data.boards[0]) or not BOARDS.has(data.boards[1]):
		data.boards = DEFAULTS.duplicate()

# Persist each purchase and its three outcomes together, before starting the animation.
func _commit(next: Dictionary) -> bool:
	if not problem.is_empty(): return false
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(next))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or DirAccess.rename_absolute(path+".tmp",path) != OK: return false
	data = next
	return true

func odds(pack: String) -> Dictionary:
	var weights := {}
	if not PACKS.has(pack): return weights
	var total := 0.0
	for id in cards:
		var weight := pow(maxi(1,cards[id].mana_cost),-float(PACKS[pack].bias))
		weights[id] = weight
		total += weight
	for id in weights: weights[id] /= total
	return weights

func purchase(pack: String) -> bool:
	if not PACKS.has(pack) or not data.pending.is_empty(): return false
	var next := data.duplicate(true)
	var count := int(next.packs.get(pack,0))
	if count > 0:
		next.packs[pack] = count-1
	elif next.credits >= PACKS[pack].price:
		next.credits -= PACKS[pack].price
	else: return false
	var weights := odds(pack)
	if weights.is_empty(): return false
	var ids := weights.keys()
	var chances := PackedFloat32Array(weights.values())
	var drops := []
	for i in 3:
		var id: String = ids[rng.rand_weighted(chances)]
		var copies := int(next.copies.get(id,0))
		drops.append({"id":id,"duplicate":starter.has(id) or copies > 0,"count":copies+1})
		next.copies[id] = copies+1
	next.pending = {"pack":pack,"drops":drops}
	return _commit(next)

func finish_opening() -> bool:
	var next := data.duplicate(true)
	next.pending = {}
	return _commit(next)

func refill_demo() -> bool:
	if data.credits >= 900: return false
	var next := data.duplicate(true)
	next.credits = 900
	return _commit(next)

func level() -> int:
	return mini(TIERS.size(),int(data.xp)/STEP)

func complete_match(receipt: String, won: bool, draw: bool) -> int:
	if receipt.is_empty() or data.receipts.has(receipt): return 0
	var next := data.duplicate(true)
	var earned := mini(60 if draw else (100 if won else 40),TIERS.size()*STEP-int(next.xp))
	if earned <= 0: return 0
	next.xp += earned
	next.receipts[receipt] = true
	return earned if _commit(next) else 0

func unlock_plus() -> bool:
	if data.plus or data.credits < PLUS_PRICE: return false
	var next := data.duplicate(true)
	next.plus = true
	next.credits -= PLUS_PRICE
	return _commit(next)

func status(tier: int, track: int) -> String:
	if tier < 1 or tier > TIERS.size() or track not in [0,1]: return "invalid"
	if data.claimed.has("%d_%d"%[tier,track]): return "claimed"
	if tier > level(): return "locked"
	if track == 1 and not data.plus: return "premium"
	return "available"

func claim(tier: int, track: int) -> bool:
	if status(tier,track) != "available": return false
	var next := data.duplicate(true)
	next.claimed["%d_%d"%[tier,track]] = true
	var reward: Variant = TIERS[tier-1][track]
	if reward is int:
		next.credits += reward
	elif PACKS.has(reward):
		next.packs[reward] = int(next.packs.get(reward,0))+1
	else: return false
	return _commit(next)

func set_board(side: int, key: String) -> bool:
	if side not in [0,1] or not BOARDS.has(key): return false
	var next := data.duplicate(true)
	next.boards[side] = key
	return _commit(next)

func apply_boards(grounds: Node) -> void:
	if not grounds: return
	for i in 2:
		var suffix := "_L" if i == 0 else "_R"
		if not grounds.has_node(data.boards[i]+suffix): continue
		for key in BOARDS:
			var mesh := grounds.get_node_or_null(key+suffix) as MeshInstance3D
			if mesh: mesh.visible = key == data.boards[i]
