extends Node2D

# Screen-space strokes anchored to the perspective board. No gameplay RNG.
const HIT := 3
const CLASH := 4
var kind: int
var elapsed := 0.0
var duration: float
var follow: Node3D
var fixed_point: Vector3
static var halo: GradientTexture2D

func start(style: int, point: Vector3, anchor: Node3D = null) -> void:
	kind = style
	duration = [0.95, 0.95, 1.35, 0.32, 0.59][kind]
	follow = anchor
	fixed_point = point
	if halo == null:
		halo = GradientTexture2D.new()
		halo.width = 64
		halo.height = 64
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5, 0.5)
		halo.fill_to = Vector2(1, 0.5)
		halo.gradient = Gradient.new()
		halo.gradient.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
		halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.44), Color(1,1,1,0)])
	_process(0.0)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration or (kind < HIT and (not is_instance_valid(follow) or not follow.is_visible_in_tree() or not follow.get("is_face_up"))):
		get_parent().queue_free()
		set_process(false)
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var world := follow.global_position if is_instance_valid(follow) else fixed_point
	position = camera.unproject_position(world)
	scale = Vector2.ONE * position.distance_to(camera.unproject_position(world + camera.global_basis.x)) / 100.0
	if DuelFX.exaggerated:
		scale *= 1.12 if kind == HIT else 1.54 + 0.25*sin(PI*elapsed/duration)
	queue_redraw()

func _glow(p: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(halo, Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)

func _stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	draw_polyline(points, Color(color, 0.2), width * 3.5, true)
	draw_polyline(points, color, width, true)
	draw_polyline(points, color.lightened(0.78), width * 0.36, true)

func _star(p: Vector2, r: float, color: Color) -> void:
	if r < 0.75:
		return
	_glow(p, r * 2.2, color)
	var points := PackedVector2Array()
	for i in 8:
		points.append(p + Vector2.from_angle(i * PI / 4) * r * (1.0 if i % 2 == 0 else 0.2))
	draw_colored_polygon(points, Color.WHITE)

func _draw() -> void:
	var t := elapsed / duration
	modulate.a = 1.0 - smoothstep(0.62, 1.0, t)
	if modulate.a < 0.01:
		return
	match kind:
		HeroDefinition.HeroKind.ROSTAM:
			_fury(t)
		HeroDefinition.HeroKind.TAHMINEH:
			_ward(t)
		HeroDefinition.HeroKind.AFRASIAB:
			_venom(t)
		_:
			_impact(t)

func _fury(t: float) -> void:
	for side in [-1.0, 1.0]:
		var phase := clampf((t - (0.19 if side > 0 else 0.0)) * 2.15, 0, 1)
		if phase <= 0 or phase >= 1:
			continue
		var last := Vector2.ZERO
		for i in 25:
			var u := clampf(phase * 1.65 - 0.65 + i * 0.65 / 24, 0, 1)
			var pos := Vector2(side * lerpf(-124, 124, u), lerpf(-136, 136, u) - sin(u * PI) * 55)
			if i > 0 and last != pos:
				var w := sin(i * PI / 26) * 18
				if DuelFX.exaggerated:
					for trail in [1,2]:
						var offset: Vector2 = Vector2(-side*19,10)*trail
						draw_line(last+offset,pos+offset,Color(1,0.5,0.09,0.49/trail),w,true)
				draw_line(last, pos, Color("be2518"), w * 1.6, true)
				draw_line(last, pos, Color("ffac26"), w, true)
				draw_line(last, pos, Color("fffbd3"), w * 0.45, true)
				_glow(pos, w * 2.6, Color(1, 0.34, 0.03, 0.38))
			last = pos
		_star(last, 24 * sin(phase * PI), Color("ff8416"))
	for i in 24:
		var age := fmod(t + i * 0.618, 1.0)
		var p := Vector2(sin(i * 35.1) * 105, 117 - 275 * age)
		draw_line(p, p + Vector2(-4, 17) * sin(age * PI), Color("ff922c"), 4, true)

func _ward(t: float) -> void:
	var k := 0.25 + 0.75 * ease(minf(1, t * 3.8), 0.3) + sin(t * PI) * 0.1
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * k)
	var shield := PackedVector2Array([Vector2(0,-95),Vector2(84,-62),Vector2(75,24),Vector2(49,68),Vector2(0,104),Vector2(-49,68),Vector2(-75,24),Vector2(-84,-62),Vector2(0,-95)])
	draw_colored_polygon(shield.slice(0,8), Color(0.01,0.27,0.45,0.69))
	_stroke(shield, Color("ffbf43"), 7)
	for i in 8:
		draw_line(Vector2.ZERO, shield[i], Color(0.45,1,1,0.45), 2, true)
		if i % 2 == 0:
			_star(shield[i], 11, Color("70fcff"))
	for d in [-1,1]:
		for i in 3:
			var a := Vector2(d * 80, -24 + 28*i)
			_stroke([a, a + Vector2(d * (54 - i*11), -42)], Color("55e4ff"), 7)
	_stroke([Vector2(0,-63),Vector2(34,-4),Vector2(0,64),Vector2(-34,-4),Vector2(0,-63)],Color("41ffff"),6)
	_star(Vector2.ZERO, 24 + 9 * sin(t*TAU), Color("42f7ff"))

func _venom(t: float) -> void:
	var green := Color("9cff35")
	var purple := Color("ac46ff")
	for d in [-1,1]:
		var arc := PackedVector2Array()
		for i in 32:
			var a := t * TAU + i * 0.084 + (PI if d < 0 else 0.0)
			arc.append(Vector2(cos(a)*96, sin(a)*117))
		_stroke(arc, purple, 7)
		_star(arc[-1], 12, green)
		var fang := Vector2(d * (64 - 17 * sin(t * PI)), -117 + smoothstep(0, 0.3, t)*48)
		draw_colored_polygon([fang + Vector2(-21*d,0), fang + Vector2(19*d,-12), fang + Vector2(9*d,38), fang + Vector2(-14*d,75)], Color("e4ffae"))
		_stroke([fang + Vector2(19*d,-12), fang + Vector2(9*d,38), fang + Vector2(-14*d,75)], green, 4)
		for j in 6:
			var age := fmod(t + j * 0.17, 1)
			draw_arc(Vector2(d*(53+sin(j*3.4+age*7)*27),95-170*age), 3+j, 0, TAU, 14, green, 2, true)
	var drop := Vector2(0, 12 + 73 * smoothstep(0.28, 0.69, t))
	_glow(drop, 62, green)
	draw_colored_polygon([drop+Vector2(-21,0),drop+Vector2(0,-49),drop+Vector2(21,0)],green)
	draw_circle(drop, 21, green)
	draw_circle(drop+Vector2(-7,-5),6,Color.WHITE)

func _impact(t: float) -> void:
	var big := kind == CLASH
	var radius := 295.0 if big else 82.0
	var u := 1.0 - pow(1.0-t, 3)
	var gold := Color("ffb336")
	var cyan := Color("64eeff")
	for i in (38 if big else 13):
		var ray := Vector2.from_angle(i*2.4 + 0.3)
		var length := radius * (0.57 + 0.5 * absf(sin(i*12.23)))
		var end := ray * (0.12 + u) * length
		var color := cyan if big and ray.x < 0 else gold
		var width := ray.orthogonal() * radius * 0.024 * (1-t)
		var base := end * (0.26+0.69*t)
		if width.length_squared() > 0.04:
			draw_colored_polygon([base-width,end,base+width],color)
		draw_line(base,end,Color.WHITE,2,true)
	if not big:
		draw_arc(Vector2.ZERO, radius*u, 0, TAU, 32, Color(1,0.78,0.28,1-t), 4, true)
	if big:
		draw_arc(Vector2.ZERO, radius * (u+0.04),0,TAU,64,Color(1,0.87,0.53,1-t),9*(1-t),true)
		draw_line(Vector2.LEFT*radius,Vector2.RIGHT*radius,Color(1,1,1,1-t),6*(1-t),true)
	_star(Vector2.ZERO, radius * 0.6 * (1-t), gold)
