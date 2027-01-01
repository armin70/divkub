extends Control

const Art = preload("res://ui/menu/menu_skin.gd")
const BattleSkin = preload("res://game/ui/battle_skin.gd")
const Wrapper = preload("res://ui/menu/pack_art.gd")
const BACK = preload("res://assets/cards/base/CardBack.png")
const GOLD := Color("ffce77")
const MINT := Color("79f1da")
const PALE := Color("dad5ee")
const INK := Color("191727")
var menu: CanvasLayer
var overlay: ColorRect
var pass_page := 0
var side := 1
var _opened := 0
var _flipping := false
var _dealing := false
var _cards: Array[Button] = []
var _hint: Label
var _action: Button
var _toast: Label

func show_page(owner_menu: CanvasLayer, page: String) -> void:
	menu = owner_menu
	name = "SeasonView"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Art.DESIGN
	match page:
		"shop": shop()
		"rewards":
			pass_page = 1 if Season.level() > 5 else 0
			battle_pass()
		"boards": boards()

func _panel(parent: Node, rect: Rect2, edge := Color("67587c"), fill := INK) -> Panel:
	var box := Panel.new()
	box.add_theme_stylebox_override("panel",BattleSkin.plate(fill,edge,26))
	Art.place(box,parent,rect)
	return box

func _button(parent: Node, id: String, title: String, rect: Rect2, action: Callable, color := BattleSkin.TEAL, px := 32) -> Button:
	var b := Button.new()
	b.name = id
	b.text = Art.digits(title)
	BattleSkin.button(b,color,px)
	Art.place(b,parent,rect)
	if action.is_valid(): b.pressed.connect(action)
	return b

func _text(parent: Node, title: String, rect: Rect2, px := 30, ink := PALE) -> Label:
	return Art.label(parent,Art.digits(title),rect,px,ink)

func _header(title: String, subtitle: String) -> void:
	_text(self,title,Rect2(1620,150,510,84),56,GOLD)
	_text(self,subtitle,Rect2(435,164,1180,62),30)
	_text(self,"اعتبار نمونه   %d" % Season.data.credits,Rect2(70,146,350,67),37,MINT)
	_button(self,"Refill","شارژ تا ۹۰۰",Rect2(117,217,256,60),_refill,Color("48305c"),25).disabled = Season.data.credits >= 900
	_toast = _text(self,Season.problem,Rect2(380,226,1400,62),30,GOLD)

func _refill() -> void:
	if not Season.refill_demo(): return _error()
	_refresh("اعتبار نمونه شارژ شد")

func _refresh(message := "") -> void:
	if menu.active_page == "shop": shop()
	else: battle_pass()
	_toast.text = Art.digits(message)

func _error() -> void:
	_toast.text = "ذخیره انجام نشد. فضای دستگاه را بررسی کن."

func _wrapper(parent: Node, key: String, rect: Rect2) -> Control:
	var wrap := Wrapper.new()
	Art.place(wrap,parent,rect)
	wrap.setup(key)
	return wrap

func shop() -> void:
	Art.clear(self)
	_header("دکان","هر پک ۳ کارت دارد. کارت‌ها می‌توانند تکراری باشند.")
	for i in Season.PACKS.size():
		var key: String = Season.PACKS.keys()[i]
		var pack: Dictionary = Season.PACKS[key]
		var tint := Color(pack.color)
		var box := _panel(self,Rect2(1490-i*690,303,610,601),tint,INK.lerp(tint,0.06))
		_text(box,pack.title,Rect2(0,10,610,73),46,tint)
		var wrap := _wrapper(box,key,Rect2(208,95,194,268))
		wrap.rotation = -0.065
		var desc: String = ["شانس بیشتر برای کارت‌های کم‌مانا","ترکیب متعادل‌تر","بیشترین شانس برای کارت‌های پرمانا"][i]
		_text(box,desc,Rect2(15,370,580,63),30)
		var count := int(Season.data.packs.get(key,0))
		var title: String = "باز کردن جایزه  × %d" % count if count > 0 else "خرید و باز کردن   •   %d اعتبار" % pack.price
		var buy := _button(box,"Buy_"+key,title,Rect2(56,444,498,81),_buy.bind(key),tint.darkened(0.69))
		buy.disabled = count == 0 and Season.data.credits < pack.price
		if buy.disabled: buy.text = Art.digits("اعتبار کافی نیست   •   %d" % pack.price)
		_button(box,"Odds_"+key,"مشاهدهٔ شانس‌ها",Rect2(136,541,338,45),_gallery.bind(key),INK,24)
	_button(self,"Inventory","کارت‌های من",Rect2(130,944,420,84),_gallery.bind(""))
	_text(self,"خریدها آزمایشی‌اند و از طلای حساب کم نمی‌شود.",Rect2(554,945,1100,79),31)
	_button(self,"ToPass","بتل‌پس",Rect2(1660,944,410,84),menu.select_page.bind("rewards"),Color("583267"))
	if not Season.data.pending.is_empty(): _pack_stage()

func _modal() -> ColorRect:
	overlay = ColorRect.new()
	overlay.name = "SeasonOverlay"
	overlay.color = Color("080717f6")
	overlay.mouse_filter = MOUSE_FILTER_STOP
	Art.place(overlay,menu.root_control,Rect2(Vector2.ZERO,Art.DESIGN))
	return overlay

func _exit_tree() -> void:
	if is_instance_valid(overlay): overlay.queue_free()

func dismiss() -> void:
	if is_instance_valid(overlay):
		overlay.queue_free()
		overlay = null

func back() -> bool:
	if not is_instance_valid(overlay): return false
	if Season.data.pending.is_empty(): dismiss()
	elif _opened == 3 and not _flipping: _finish()
	return true

# The old six Changeling images share very similar artwork and printed costs.
# Label the playable variant using its definition, independent of the illustration.
func _variant_badge(parent: Control, id: String, rect: Rect2) -> void:
	if not id.begins_with("changeling_"): return
	var gesture: String = {"rock":"سنگ","paper":"کاغذ","scissors":"قیچی"}.get(id.get_slice("_",id.count("_")),"")
	var kind := 2 if id.begins_with("changeling_type2_") else 1
	var panel := _panel(parent,rect,GOLD,INK)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	_text(panel,"تغییرشکل %d  •  %s" % [kind,gesture],Rect2(Vector2.ZERO,rect.size),int(rect.size.y*.50))

func _gallery(key: String) -> void:
	var layer := _modal()
	var weights := Season.odds(key)
	var inventory := key.is_empty()
	var title: String = "کارت‌های من" if inventory else "شانس هر کارت در " + Season.PACKS[key].title
	_text(layer,title,Rect2(400,34,1600,86),52,GOLD)
	var note := "کارت‌های دستهٔ معمولی از ابتدا بازند. عدد هر کارت تعداد نسخه‌های گرفته‌شده از پک است." if inventory else "هر کارت مستقل انتخاب می‌شود. درصد زیر هر کارت شانس آن در هر یک از ۳ انتخاب است."
	_text(layer,note,Rect2(220,126,1960,70),32)
	_button(layer,"CloseGallery","بازگشت",Rect2(80,57,265,82),dismiss)
	var scroll := ScrollContainer.new()
	Art.place(scroll,layer,Rect2(140,215,2130,809))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation",24)
	grid.add_theme_constant_override("v_separation",28)
	scroll.add_child(grid)
	var ids := Season.cards.keys()
	ids.sort_custom(func(a,b): return Season.cards[a].mana_cost < Season.cards[b].mana_cost)
	for id in ids:
		var copies := int(Season.data.copies.get(id,0))
		if inventory and copies == 0 and not Season.starter.has(id): continue
		var card: CardDefinition = Season.cards[id]
		var tile := _panel(grid,Rect2(0,0,276,391))
		tile.custom_minimum_size = Vector2(276,391)
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		Art.texture(tile,card.front_texture,Rect2(27,13,222,300))
		_variant_badge(tile,id,Rect2(7,260,262,55))
		var caption := "%.2f%%" % (weights[id]*100) if not inventory else ("پایه" if copies == 0 else "× %d" % copies)
		_text(tile,"%d مانا    •    %s" % [card.mana_cost,caption],Rect2(0,323,276,54),27,MINT)

func _buy(key: String) -> void:
	if is_instance_valid(overlay): return
	if not Season.purchase(key): return _error()
	_pack_stage()

func _pack_stage() -> void:
	var key: String = Season.data.pending.pack
	var layer := _modal()
	_cards.clear()
	_opened = 0
	_flipping = false
	_text(layer,Season.PACKS[key].title,Rect2(500,43,1400,109),68,Color(Season.PACKS[key].color))
	_hint = _text(layer,"برای باز کردن، روی پک بزن",Rect2(300,832,1800,82),42)
	var seal := Button.new()
	seal.name = "Seal"
	seal.flat = true
	seal.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Art.place(seal,layer,Rect2(987,203,426,581))
	var wrap := _wrapper(seal,key,Rect2(Vector2.ZERO,seal.size))
	seal.pressed.connect(_deal.bind(seal,wrap))
	_action = _button(layer,"RevealAll","نمایش همه",Rect2(938,935,524,92),_all_or_finish)
	_action.hide()
	var intro := seal.create_tween()
	seal.pivot_offset = seal.size/2
	intro.tween_property(seal,"scale",Vector2.ONE,.34).from(Vector2.ONE*.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	DuelFX.sound("inspect")

func _deal(seal: Button, wrap: Control) -> void:
	if _dealing: return
	_dealing = true
	seal.disabled = true
	_hint.text = ""
	DuelFX.sound("discard")
	var tween := seal.create_tween()
	tween.tween_method(func(t: float): wrap.seam = t; wrap.queue_redraw(),0.0,1.0,.28)
	tween.tween_property(seal,"scale",Vector2(1.15,1.15),.12)
	tween.tween_property(seal,"modulate:a",0.0,.16)
	await tween.finished
	seal.queue_free()
	for i in 3:
		var card := Button.new()
		card.name = "Drop%d"%i
		card.flat = true
		card.disabled = true
		card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		Art.place(card,overlay,Rect2(1000,220,400,540))
		card.pivot_offset = card.size/2
		Art.texture(card,BACK,Rect2(Vector2.ZERO,card.size))
		_cards.append(card)
		card.pressed.connect(_flip.bind(i))
		var fly := card.create_tween()
		fly.tween_interval(i*.13)
		fly.tween_callback(func(): DuelFX.sound("deal"))
		fly.tween_property(card,"position:x",float(1000+(1-i)*605),.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fly.parallel().tween_property(card,"scale",Vector2.ONE,.34).from(Vector2.ONE*.35)
		fly.parallel().tween_property(card,"rotation",0.0,.34).from(float(i-1)*.55)
	await get_tree().create_timer(.68,true).timeout
	if not is_instance_valid(overlay): return
	for card in _cards: card.disabled = false
	_hint.text = "برای دیدن هر کارت روی آن بزن"
	_action.show()
	_dealing = false

func _flip(index: int) -> void:
	var card := _cards[index]
	if _flipping or card.disabled: return
	_flipping = true
	card.disabled = true
	DuelFX.sound("pick")
	var turn := card.create_tween()
	turn.tween_property(card,"scale:x",0.01,.14)
	await turn.finished
	var drop: Dictionary = Season.data.pending.drops[index]
	var def: CardDefinition = Season.cards[drop.id]
	card.get_child(0).texture = def.front_texture
	_variant_badge(card,drop.id,Rect2(0,455,400,75))
	var tint := GOLD if def.mana_cost >= 6 else MINT
	card.add_theme_stylebox_override("disabled",BattleSkin.plate(INK,tint))
	DuelFX.sound("rare" if def.mana_cost >= 6 else "land")
	var reveal := card.create_tween()
	reveal.tween_property(card,"scale:x",1.0,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await reveal.finished
	_text(overlay,"%s   •   %d مانا   •   × %d" % ["تکراری" if drop["duplicate"] else "جدید",def.mana_cost,drop["count"]],Rect2(card.position.x-80,763,560,68),33,tint)
	_opened += 1
	_flipping = false
	if _opened == 3:
		_hint.text = "هر سه کارت به مجموعه‌ات اضافه شدند"
		_action.text = "بازگشت به دکان"

func _all_or_finish() -> void:
	if _flipping or _dealing: return
	if _opened == 3:
		_finish()
		return
	_action.disabled = true
	for i in 3:
		if not _cards[i].disabled: await _flip(i)
	_action.disabled = false

func _finish() -> void:
	if not Season.finish_opening():
		_hint.text = "ذخیره انجام نشد. دوباره تلاش کن."
		return
	dismiss()
	shop()

func battle_pass() -> void:
	Art.clear(self)
	_header("بتل‌پس البرز","هر ۱۰۰ امتیاز یک سطح   •   برد ۱۰۰، مساوی ۶۰، باخت ۴۰")
	var level := Season.level()
	var strip := _panel(self,Rect2(106,302,2000,144),GOLD)
	_text(strip,"سطح %d از %d" % [level,Season.TIERS.size()],Rect2(1610,31,352,76),40,GOLD)
	var bar := ProgressBar.new()
	bar.max_value = Season.TIERS.size()*Season.STEP
	bar.value = Season.data.xp
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",Art.style(Color("090a1a"),Color("493958"),14))
	bar.add_theme_stylebox_override("fill",Art.style(Color("13adad"),MINT,14))
	Art.place(bar,strip,Rect2(539,41,1041,31))
	var summary := "فصل کامل شد" if level == Season.TIERS.size() else "%d امتیاز تا سطح بعد" % ((level+1)*Season.STEP-Season.data.xp)
	_text(strip,summary,Rect2(520,78,1080,59),27,MINT)
	var plus := _button(strip,"UnlockPlus","ویژه فعال است" if Season.data.plus else "فعال‌سازی ویژه  •  %d اعتبار" % Season.PLUS_PRICE,Rect2(34,30,453,85),_unlock,Color("693452"),30)
	plus.disabled = Season.data.plus
	for track in 2:
		_text(self,["رایگان","ویژه"][track],Rect2(1880,556+183*track,230,132),43,[MINT,GOLD][track])
	for column in 5:
		var tier := pass_page*5+column+1
		if tier > Season.TIERS.size(): break
		var x := 1520-column*351
		_text(self,"سطح %d"%tier,Rect2(x,455,335,72),33,GOLD if tier <= level else PALE)
		for track in 2:
			var color: Color = [MINT,GOLD][track]
			var state := Season.status(tier,track)
			var item: Variant = Season.TIERS[tier-1][track]
			var box := _panel(self,Rect2(x,530+183*track,335,166),color if state == "available" else Color("625575"),Color("212336") if track==0 else Color("372439"))
			if item is String:
				_wrapper(box,item,Rect2(20,12,46,65))
				_text(box,Season.PACKS[item].title,Rect2(72,9,254,64),29,Color(Season.PACKS[item].color))
			else:
				_text(box,"%d اعتبار"%item,Rect2(0,9,335,64),32,color)
			var labels := {"claimed":"دریافت شد","locked":"قفل","premium":"نیاز به ویژه","available":"دریافت"}
			var take := _button(box,"Claim_%d_%d"%[tier,track],labels[state],Rect2(21,86,293,61),_claim.bind(tier,track),BattleSkin.TEAL if track==0 else Color("783852"),27)
			take.disabled = state != "available"
	_button(self,"NextTiers","سطح‌های ۶ تا ۱۰",Rect2(104,931,364,80),_page.bind(1)).disabled = pass_page == 1
	_button(self,"FirstTiers","سطح‌های ۱ تا ۵",Rect2(529,931,364,80),_page.bind(0)).disabled = pass_page == 0
	var remaining := 0
	for amount in Season.data.packs.values(): remaining += int(amount)
	_button(self,"ToShop","دکان  •  %d پک جایزه"%remaining,Rect2(1510,931,547,80),menu.select_page.bind("shop"),Color("583267"))

func _page(page: int) -> void:
	pass_page = page
	battle_pass()

func _unlock() -> void:
	if Season.data.credits < Season.PLUS_PRICE:
		_toast.text = "اول اعتبار نمونه را شارژ کن"
	elif Season.unlock_plus():
		_refresh("جایزه‌های ویژهٔ سطح‌های قبلی هم قابل دریافت‌اند")
	else: _error()

func _claim(tier: int, track: int) -> void:
	if not Season.claim(tier,track): return _error()
	_refresh("پک جایزه در دکان آماده است" if Season.TIERS[tier-1][track] is String else "اعتبار اضافه شد")
	DuelFX.sound("win")

func boards() -> void:
	Art.clear(self)
	var grounds: Node = menu.match_controller.get_parent().get_node("GROUNDS")
	_text(self,"زمین نبرد",Rect2(1330,153,466,89),51,GOLD)
	_text(self,"ظاهر دو طرف زمین فقط روی دستگاه خودت تغییر می‌کند.",Rect2(119,160,1140,78),32)
	for i in 2:
		var key: String = Season.data.boards[i]
		var title: String = ("سمت چپ" if i==0 else "سمت راست") + "    •    " + Season.BOARDS[key]
		_button(self,"Side%d"%i,title,Rect2(155+i*819,268,757,83),_side.bind(i),BattleSkin.TEAL if side==i else INK)
	for i in Season.BOARDS.size():
		var key: String = Season.BOARDS.keys()[i]
		var chosen: bool = Season.data.boards[side] == key
		var mesh := grounds.get_node(key+"_R") as MeshInstance3D
		var mat := mesh.get_active_material(0) as StandardMaterial3D
		var box := _panel(self,Rect2(106+i%5*349,398+i/5*306,315,278),MINT if chosen else Color("625575"))
		if mat:
			var pic := Art.texture(box,mat.albedo_texture,Rect2(13,12,289,183))
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_text(box,Season.BOARDS[key]+("   •   فعال" if chosen else ""),Rect2(0,196,315,78),31,MINT if chosen else PALE)
		var select := Button.new()
		select.name = "Board%d"%i
		select.flat = true
		select.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		Art.place(select,box,Rect2(Vector2.ZERO,box.size))
		select.pressed.connect(_choose_board.bind(key,grounds))
	_toast = _text(self,"",Rect2(250,983,1380,72),26,GOLD)

func _side(index: int) -> void:
	side = index
	boards()

func _choose_board(key: String, grounds: Node) -> void:
	if not Season.set_board(side,key): return _error()
	Season.apply_boards(grounds)
	DuelFX.sound("land")
	boards()
	_toast.text = "انتخاب زمین ذخیره شد"
