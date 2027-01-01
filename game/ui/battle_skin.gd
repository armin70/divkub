extends RefCounted

const Art = preload("res://ui/menu/menu_skin.gd")
const GOLD := Color("eac477")
const INK := Color("1a1829")
const CREAM := Color("fff0d0")
const TEAL := Color("075362")
const RED := Color("7f2b38")
const FONT := Art.FONT

static func plate(col := INK, rim := GOLD, radius := 23) -> StyleBoxFlat:
	var skin := Art.style(col,rim,radius)
	skin.set_border_width_all(3)
	skin.border_width_bottom = 5
	skin.shadow_color = Color("06041199")
	skin.shadow_size = 7
	skin.shadow_offset = Vector2(0,5)
	return skin

static func inset(col := INK) -> StyleBoxFlat:
	var skin := plate(col)
	skin.set_content_margin_all(18)
	return skin

static func popup() -> StyleBoxFlat:
	var skin := plate(Color("262338"))
	skin.content_margin_left = 42
	skin.content_margin_right = 42
	skin.content_margin_top = 32
	skin.content_margin_bottom = 36
	return skin

static func label(node: Label, px: int, color := CREAM) -> void:
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_outline_color", Color("0d0a1c"))
	node.add_theme_constant_override("outline_size", 5)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func button(node: Button, base := TEAL, px := 32) -> void:
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", CREAM)
	node.add_theme_color_override("font_disabled_color", Color("c8bdc4"))
	node.add_theme_color_override("font_outline_color", Color("110c20"))
	node.add_theme_constant_override("outline_size", 5)
	node.add_theme_stylebox_override("normal",plate(base))
	node.add_theme_stylebox_override("hover",plate(base.lightened(0.14),Color("fff0ab")))
	node.add_theme_stylebox_override("pressed",plate(base.darkened(0.3),Color("ffde8d")))
	node.add_theme_stylebox_override("disabled",plate(Color("302d3c"),Color("776a67")))
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.focus_mode = Control.FOCUS_NONE
	node.pressed.connect(func(): DuelFX.sound("tap"))

static func crest(parent: Node, rect: Rect2, texture: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	Art.place(icon,parent,rect)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = texture
	return icon
