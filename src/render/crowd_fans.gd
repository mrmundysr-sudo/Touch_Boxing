extends Node2D
## A handful of fans whose raised, waving gloves/arms get livelier with crowd energy.
var t: float = 0.0
var energy: float = 0.0
const SPOTS := [Vector2(40, 330), Vector2(200, 300), Vector2(330, 240), Vector2(560, 255), Vector2(760, 245), Vector2(930, 300), Vector2(1090, 252), Vector2(1240, 330), Vector2(-120, 300), Vector2(1380, 300)]
func _process(_dt: float) -> void:
	queue_redraw()
func _draw() -> void:
	var amp := 0.25 + 0.75 * energy
	for i in SPOTS.size():
		var base: Vector2 = SPOTS[i]
		var ph := t * (3.0 + 2.5 * energy) + float(i) * 2.3
		var tip := base + Vector2(sin(ph) * 16.0 * amp, -70.0 - 20.0 * amp - cos(ph * 1.3) * 8.0)
		var arm := PackedVector2Array([base, base.lerp(tip, 0.5) + Vector2(5, 0), tip])
		draw_polyline(Pencil.smooth(arm, 3, false), Color(0.1, 0.1, 0.12, 0.95), 9.0, true)
		draw_polyline(Pencil.smooth(arm, 3, false), Color(0.55, 0.52, 0.48, 0.9), 5.0, true)
		draw_circle(tip, 13.0, Color(0.1, 0.1, 0.12, 0.95))
		draw_circle(tip, 10.5, Color(0.7, 0.68, 0.62, 0.95))
