extends Node2D

signal impact
signal finished
var source: Vector2
var target: Vector2
var emblem: Texture2D
var time := 0.0
const CONTACT := 0.64

func launch(start: Vector2, end: Vector2, icon: Texture2D) -> void:
	source = start
	target = end
	emblem = icon
	DuelFX.play("launch", source)

func _process(delta: float) -> void:
	var previous := time
	time += delta
	if previous < CONTACT and time >= CONTACT:
		DuelFX.play("strike", target)
		impact.emit()
	if time >= 1.32:
		set_process(false)
		finished.emit()
	queue_redraw()

func _point(t: float) -> Vector2:
	var u := clampf((t-0.18)/(CONTACT-0.18),0,1)
	u *= u
	return source.lerp(target,u) + Vector2.UP * sin(u*PI)*source.distance_to(target)*0.19

func _draw() -> void:
	var r := get_viewport_rect().size.y * (0.091 if DuelFX.exaggerated else 0.058)
	var gold := Color("ffb032")
	var hot := Color("fff6bf")
	var age := (time-CONTACT)/0.68
	if age < 0.24:
		for i in range(18,0,-1):
			var strength := 1.0-i/19.0
			var point := _point(time-i*(0.019 if DuelFX.exaggerated else 0.012))
			draw_circle(point,r*strength*0.82,Color(Color.ORANGE_RED,0.15*strength))
			draw_circle(point,r*strength*0.34,Color(gold,0.52))
		var center := _point(time)
		var radius := r*(0.65+0.55*smoothstep(0,0.18,time))*(1-smoothstep(0,0.24,age))
		draw_circle(center,radius,Color("762205"))
		draw_arc(center,radius,0,TAU,64,hot,4,true)
		if emblem: draw_texture_rect(emblem,Rect2(center-Vector2.ONE*radius,Vector2.ONE*2*radius),false)
	if age < 0: return
	var fade := 1.0-clampf(age,0,1)
	draw_circle(target,2*r*fade,Color(hot,0.66*fade*fade))
	for ring in [1.0,1.34]:
		draw_arc(target,r*(0.3+2.1*(1-fade*fade))*ring,0,TAU,72,Color(gold,fade),maxf(1,r*0.12*fade),true)
	for i in 24:
		var ray := Vector2.from_angle(i*TAU/24)
		var tip := target+ray*r*(1+(2.2+sin(i*17.0))*(1-fade*fade))
		draw_line(tip-ray*r*fade,tip,Color(hot if i%2 else gold,fade),maxf(1,r*0.065*fade),true)
