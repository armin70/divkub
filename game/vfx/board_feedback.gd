extends Node2D

# One canvas for all simultaneous awards. World anchors are projected every
# frame so zoom, camera motion and aspect changes do not detach the effects.
const GOLD := Color("ffd362")
const ICE := Color("67efff")
const RED := Color("ff6861")
const MINT := Color("6dffba")
var events: Array[Dictionary] = []
var camera: Camera3D

func emit(kind: String, point: Vector3, tint: Color, life: float, caption := "", target: Node3D = null, delay := 0.0) -> void:
	events.append({"kind":kind, "origin":point, "color":tint, "life":life, "age":-delay,
		"caption":caption, "target":target})
	set_process(true)

func _process(delta: float) -> void:
	for i in range(events.size()-1,-1,-1):
		var e := events[i]
		e.age += delta
		if e.age >= e.life:
			events.remove_at(i)
	queue_redraw()
	if events.is_empty():
		set_process(false)

func _draw() -> void:
	if not is_instance_valid(camera):
		return
	for e in events:
		var pos: Vector3 = e.origin
		if e.age < 0 or camera.is_position_behind(pos):
			continue
		var t: float = e.age / e.life
		var c: Color = e.color
		c.a = 1.0 - smoothstep(0.69,1.0,t)
		var start := camera.unproject_position(pos)
		var unit := clampf(get_viewport_rect().size.y / 900.0,0.53,2.0)
		if DuelFX.exaggerated:
			unit *= 1.06
		if e.kind == "fly":
			if not is_instance_valid(e.target) or not e.target.is_inside_tree():
				continue
			var end := camera.unproject_position(e.target.global_position)
			var mid := (start + end)*0.5 + Vector2(60,-165)*unit
			var u := t*t
			var head := start.bezier_interpolate(mid,mid,end,u)
			for j in 10:
				var v := maxf(0,u-j*0.024)
				var trail := start.bezier_interpolate(mid,mid,end,v)
				draw_circle(trail, (11-j)*unit, Color(GOLD,0.32-j*0.028),true,-1,true)
			if DuelFX.exaggerated:
				for side in [-1,1]:
					var ribbon := PackedVector2Array()
					for k in 10:
						var v := maxf(0, u-0.017*k)
						var offset: Vector2 = Vector2.RIGHT * side * sin(v*TAU*3) * sin(PI*k/10)*16*unit
						ribbon.append(start.bezier_interpolate(mid,mid,end,v) + offset)
					draw_polyline(ribbon, Color(GOLD,0.3), 4*unit, true)
					draw_polyline(ribbon, Color.WHITE, 1.3*unit, true)
			draw_circle(head,7*unit,Color.WHITE,true,-1,true)
			draw_set_transform(head,0,Vector2.ONE*unit)
			_text(e.caption,Vector2(0,-14),GOLD,23)
			draw_set_transform(Vector2.ZERO)
			continue
		if e.kind == "land":
			var size := start.distance_to(camera.unproject_position(pos+camera.global_basis.x))
			draw_set_transform(start,0,Vector2.ONE*size/(90.0 if DuelFX.exaggerated else 100.0))
			_land(c,t,int(e.caption))
		else:
			draw_set_transform(start,0,Vector2.ONE*unit)
			var rise := 1.0-pow(1.0-t,3.0)
			if e.kind == "result":
				var y := -12.0-38.0*rise
				var icon := String(e.caption)
				var shape := PackedVector2Array([Vector2(-41,y),Vector2(-25,y-18),Vector2(25,y-18),Vector2(41,y),Vector2(25,y+18),Vector2(-25,y+18)])
				draw_colored_polygon(shape,Color(0.024,0.04,0.09,0.90*c.a))
				shape.append(shape[0])
				draw_polyline(shape,c,2,true)
				if icon == "✓":
					draw_polyline([Vector2(-12,y),Vector2(-4,y+8),Vector2(13,y-9)],c,5,true)
				elif icon == "=":
					for h in [-4,4]:
						draw_line(Vector2(-11,y+h),Vector2(11,y+h),c,4,true)
				else:
					for h in [-9,9]:
						draw_line(Vector2(-9,y+h),Vector2(9,y-h),c,5,true)
			else:
				_text(e.caption,Vector2(0,10-68*rise),c,37)
		draw_set_transform(Vector2.ZERO)

func _text(value: String, p: Vector2, color: Color, size: int) -> void:
	var font := preload("res://ui/menu/menu_skin.gd").FONT
	value = preload("res://ui/menu/menu_skin.gd").digits(value)
	p.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
	draw_string_outline(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,7,Color(0.02,0.02,0.06,color.a))
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _land(c: Color,t: float,tier: int) -> void:
	var k := 1.0-pow(1.0-t,3.0)
	var r := (54.0+57*k)*(1.0+tier*0.14)
	for i in (8+tier*6):
		var d := Vector2.from_angle(i*2.4)
		var tip := d*(r+absf(sin(23*i))*38*k)
		draw_line(tip-d*(13+tier*8)*(1-t),tip,c,3,true)
		if tier > 0:
			draw_circle(tip,3*(1-t),Color(1,1,1,c.a))
	for side in 4:
		var a := side*PI/2+0.28*k
		draw_arc(Vector2.ZERO,r,a,a+1.34,22,Color(c,c.a*0.17),12,true)
		draw_arc(Vector2.ZERO,r,a,a+1.34,22,c,3,true)
		if tier == 2:
			draw_arc(Vector2.ZERO,r*0.85,-a,-a+1.28,20,c,2,true)
