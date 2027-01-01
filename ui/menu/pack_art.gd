extends Control

# Folded foil wrapper, drawn at the current display size.
var tint: Color
var seam := 0.0
var icon: Texture2D

func setup(key: String) -> void:
	tint = Color(Season.PACKS[key].color)
	icon = load("res://assets/hero_type_icons/"+Season.PACKS[key].icon+".png")
	mouse_filter = MOUSE_FILTER_IGNORE
	pivot_offset = size*0.5
	queue_redraw()

func _draw() -> void:
	var ratio := size.x/300.0
	if ratio <= 0: return
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*ratio)
	var w := 300.0
	var h := size.y/ratio
	var center := Vector2(w,h)*0.5
	var dark := tint.darkened(0.79)
	var shine := tint.lightened(0.67)
	draw_rect(Rect2(9,13,w,h),Color("08061988"))
	draw_rect(Rect2(0,0,w,h),dark)
	for side in 2:
		var x := w*side
		var inward := 1-2*side
		draw_colored_polygon([Vector2(x,0),Vector2(x,h),center],tint.darkened(0.58))
		for i in 4:
			var d := (7+i*10)*inward
			draw_polyline([Vector2(x+d,16),center+Vector2(d,0),Vector2(x+d,h-16)],Color(tint,0.53),3,true)
	for i in 5:
		var r := w*(0.215+i*0.064)
		var points := PackedVector2Array()
		for j in 9: points.append(center+Vector2.from_angle(j*PI/4)*r)
		draw_polyline(points,Color(tint,0.68),3,true)
	draw_circle(center,w*0.315,dark)
	draw_arc(center,w*0.315,0,TAU,72,shine,5,true)
	draw_arc(center,w*0.28,0,TAU,72,tint,2,true)
	draw_texture_rect(icon,Rect2(center-Vector2.ONE*w*0.2,Vector2.ONE*w*0.4),false)
	for y in [0.0,h-22.0]:
		draw_rect(Rect2(0,y,w,22),tint)
		for i in 24:
			var x := w*(i+0.5)/24
			draw_line(Vector2(x,y),Vector2(x,y+22),Color(dark,0.56),3)
	draw_rect(Rect2(0,0,w,h),shine,false,3)
	if seam > 0:
		var p := Vector2(w*seam,h*.16)
		draw_line(Vector2(0,p.y),p,tint,12)
		draw_line(Vector2(0,p.y),p,Color.WHITE,4)
		for i in 12:
			draw_line(p,p+Vector2.from_angle(i*TAU/12)*float(24+i%2*22),shine,4,true)
