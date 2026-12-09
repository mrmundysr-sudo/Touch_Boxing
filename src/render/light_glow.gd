extends Node2D
## Animated spotlight glow drawn over the baked backdrop (cheap: a few translucent discs).
var t: float = 0.0
var energy: float = 0.0
func _process(_dt: float) -> void:
	queue_redraw()
func _draw() -> void:
	for i in 5:
		var lx := 120.0 + 260.0 * float(i)
		var pulse := 0.5 + 0.5 * sin(t * (1.3 + 0.2 * float(i)) + float(i) * 1.7)
		var a := 0.10 + 0.05 * pulse + 0.10 * energy
		for k in 4:
			var r := 18.0 + 22.0 * float(k) + energy * 6.0 * float(k)
			draw_circle(Vector2(lx, 46), r, Color(1.0, 0.98, 0.9, a * (1.0 - 0.22 * float(k))))
