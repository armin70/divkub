extends Node2D

# Gold filigree, luminous edges and tapered streaks share the hero flourish palette.
const GOLD := Color("ffc44e")
const ICE := Color("59efff")
const FIRE := Color("ff5322")
const JADE := Color("54ff9c")
const VIOLET := Color("c582ff")
const RED := Color("ff405e")
var kind: String
var anchor: Node3D
var age := 0.0
var life: float
var ink: Color
var special: bool
var power: float
static var halo: GradientTexture2D

func start(id: String, point: Vector2, follow: Node3D, is_special: bool) -> void:
	kind = id
	position = point
	anchor = follow
	special = is_special
	power = 1.48 if special else 0.42
	life = 1.12 if special else 0.36
	match id:
		"ward","shield","break","draw","disabler": ink = ICE
		"defeat","killer","saw": ink = RED
		"fury","bomb","clash","strike","sibil": ink = FIRE
		"venom","collector": ink = JADE
		"rare","div": ink = VIOLET
		_: ink = GOLD
	if id in ["victory","defeat","draw"]:
		power = 0.85
		life = 0.88
	if halo == null:
		halo = GradientTexture2D.new()
		halo.width = 96
		halo.height = 96
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2.ONE * 0.5
		halo.fill_to = Vector2(1,0.5)
		halo.gradient = Gradient.new()
		halo.gradient.offsets = PackedFloat32Array([0,0.32,1])
		halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.31), Color(1,1,1,0)])
	_process(0)

func _process(delta: float) -> void:
	age += delta
	if age >= life:
		queue_free()
		return
	if is_instance_valid(anchor):
		var camera := get_viewport().get_camera_3d()
		if not camera or not anchor.is_visible_in_tree() or camera.is_position_behind(anchor.global_position):
			queue_free()
			return
		position = camera.unproject_position(anchor.global_position)
	scale = Vector2.ONE * power * clampf(get_viewport_rect().size.y / 1000, 0.55, 1.6)
	modulate.a = 1.0 - smoothstep(0.52,1,age/life)
	queue_redraw()

func _glow(p: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(halo, Rect2(p - Vector2.ONE*radius,Vector2.ONE*radius*2), false, color)

func _edge(points: PackedVector2Array, color: Color, width: float) -> void:
	draw_polyline(points, Color(color,0.25), width*3.4, true)
	draw_polyline(points, color, width, true)
	draw_polyline(points, color.lightened(0.8), width*0.32, true)

func _seal(t: float, r: float) -> void:
	# Counter-rotating nested squares and faceted tips.
	for k in 2:
		var points := PackedVector2Array()
		for j in 9:
			var a := PI/4 * j + (t*0.62 if k == 0 else PI/8 - t*0.62)
			points.append(Vector2.from_angle(a)*r*(1.0 if j%2 == 0 else 0.72))
		_edge(points, ink if k == 0 else GOLD, 3.2)
	for j in 8:
		var a := j*PI/4 + t
		draw_arc(Vector2.ZERO, r*1.08, a, a+0.58, 12, ink.lightened(0.45), 3, true)
		var d := Vector2.from_angle(a)
		var side := d.orthogonal()*7
		var p := d*r*1.15
		draw_colored_polygon([p-d*19,p+side,p+d*19,p-side], ink.lightened(0.55))

func _bolts(t: float, r: float) -> void:
	for j in 6:
		var d := Vector2.from_angle(j*TAU/6 + 0.27)
		var points := PackedVector2Array()
		for k in 10:
			var sway := sin(k*31.7+j*24+floor(t*11))*21
			points.append(d*(36+r*k/8.0) + d.orthogonal()*sway)
		_edge(points, ink, 5*(1-t)+1)

func _wings(t: float, r: float) -> void:
	for side in [-1,1]:
		for i in 6:
			var tip := Vector2(side*(r-i*13), r*(-0.62+i*0.17)+35*sin(t*5))
			var base := Vector2(side*42, 12+i*9)
			var mid := base.lerp(tip,0.54)+Vector2(0,37)
			draw_colored_polygon([base, mid+Vector2(0,15),tip,mid-Vector2(0,7)],Color(ink,0.46))
			_edge([base,mid,tip],GOLD,4.0)

func _coils(t: float, r: float) -> void:
	for i in 3:
		var path := PackedVector2Array()
		for j in 24:
			var u := float(j)/23
			var a := 2.094*i+6.6*t+u*2.7
			path.append(Vector2(cos(a),0.66*sin(a))*r*(0.6+u*0.47)+Vector2.UP*(t*115-38))
		_edge(path, ink, 7)
		_glow(path[-1], 48, ink)
		draw_circle(path[-1],7,Color.WHITE)

# Draw from the viewport edges toward the exact point of contact. The center
# remains open for health numbers and the two separate hits of Fury.
func _speed_lines(t: float) -> void:
	var screen := get_viewport_rect().size
	var center := screen * 0.5
	var focus := position.clamp(screen*0.22,screen*0.78)
	var phase := sin(PI * pow(t,0.65))
	draw_set_transform(-position/scale, 0, Vector2.ONE/scale)
	for i in 76:
		var ray := Vector2.from_angle(i*TAU/76.0)
		var border := 0.52 / maxf(absf(ray.x)/screen.x,absf(ray.y)/screen.y)
		var start := center + ray*border
		var strength := 0.21 + 0.47*absf(sin(i*47.3))
		var end := start.lerp(focus, strength*phase)
		if start.distance_squared_to(end) < 1.0: continue
		var w := (end-start).normalized().orthogonal() * (3+12*absf(sin(i*13.4))) * screen.y/1080
		draw_colored_polygon([start+w, end, start-w], Color(ink,0.46*phase))
		draw_line(start,end, Color(ink.lightened(0.7),phase*0.82),2,true)
	draw_set_transform(Vector2.ZERO)


# Staggered waves leave the center clear.
func _shockwaves(t: float) -> void:
	for wave in 3:
		var phase := (t - wave*0.13)*1.37
		if phase <= 0 or phase >= 1:
			continue
		var travel := 1.0 - pow(1.0-phase,2.6)
		var radius := 38 + (326-wave*32)*travel
		var color := ink if wave != 1 else GOLD
		var alpha := sin(PI*pow(phase,0.6))
		draw_arc(Vector2.ZERO,radius,0,TAU,68,Color(color,0.22*alpha),29*(1-phase),true)
		draw_arc(Vector2.ZERO,radius,0,TAU,68,Color(color.lightened(0.64),alpha),5*(1-phase),true)
		for i in 12:
			var a := i*TAU/12.0 + (phase if wave%2 else -phase)
			var dir := Vector2.from_angle(a)
			var p := dir*radius
			var spike := (26 + 65*(1-phase)) if i%3 == 0 else 19.0
			var w := dir.orthogonal()*8
			draw_colored_polygon([p+w,p+dir*spike,p-w,p-dir*13],Color(color,alpha))
			draw_line(p,p+dir*spike*0.88,Color(Color.WHITE,alpha),2.5,true)

# A few sparks along the rim, with no flash across the artwork or HUD.
func _accent(t: float) -> void:
	var radius := 105.0 + 89.0 * (1.0 - pow(1.0-t,2))
	if kind == "victory":
		_wings(t,radius*1.45)
	for i in 8:
		var d := Vector2.from_angle(i * PI/4 + t*0.26)
		var pos := d * radius
		var color := ink if i%2 else ink.lightened(0.72)
		draw_line(pos-d*(22-14*t),pos,color,5.0,true)
		_glow(pos,21.0,Color(color,0.62))

func _draw() -> void:
	var t := age/life
	if not special:
		_accent(t)
		return
	if t > 0.001:
		_speed_lines(t)
	var r := 45+211*(1.0-pow(1-t,3))
	_shockwaves(t)
	_glow(Vector2.ZERO, 270*(1-t), Color(ink, 0.56*(1-t)))
	match kind:
		"ward": _seal(t, r*0.79)
		"venom": _coils(t,r*0.79)
		_: _bolts(t,r)
	# Ballistic embers: a repeatable pattern, independent of online match seeds.
	var count := 62
	for i in count:
		var d := Vector2.from_angle(i*2.39996)
		var p := d*r*(0.62+0.82*absf(sin(i*42.3)))
		p.y += 99*t*t
		var c := ink if i%3 else ink.lightened(0.76)
		var side := d.orthogonal()*(2.5+2*(i%2))
		var tail := d*(18+78*(1-t))
		draw_colored_polygon([p+side,p+d*6,p-side,p-tail],c)
		if i%4 == 0:
			_glow(p,28,c)
