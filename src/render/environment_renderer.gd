class_name EnvironmentRenderer
extends Node2D
## Procedural arena: spotlights, hatched audience, ring posts, ropes and canvas floor.
## Drawn ONCE into a SubViewport (UPDATE_ONCE) and shown as a single sprite; only the light glow, a
## few waving fans and a subtle "paper boil" shimmer are animated. Layout is in 1280x720 logical px,
## extended horizontally (BAKE_X0..BAKE_X1) so wide phone screens never see an edge.

const BAKE_X0 := -380.0
const BAKE_X1 := 1660.0
const BAKE_SCALE := 1.35

var _vp: SubViewport
var _sprite: Sprite2D
var _glow: Node2D
var _fans: Node2D
var _t: float = 0.0
var crowd_energy: float = 0.0          # 0..1 set by the presentation layer (cheers on hits / knockdowns)
var crowd_pulse: float = 0.0

class Painter extends Node2D:
	var outer: EnvironmentRenderer
	func _ready() -> void:
		material = Pencil.material()
	func _draw() -> void:
		outer._paint(self)

func build() -> void:
	var w := int((BAKE_X1 - BAKE_X0) * BAKE_SCALE)
	var h := int(740.0 * BAKE_SCALE)
	_vp = SubViewport.new()
	_vp.size = Vector2i(w, h)
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(_vp)
	var painter := Painter.new()
	painter.outer = self
	painter.scale = Vector2(BAKE_SCALE, BAKE_SCALE)
	painter.position = Vector2(-BAKE_X0 * BAKE_SCALE, 10.0 * BAKE_SCALE)
	_vp.add_child(painter)
	_sprite = Sprite2D.new()
	_sprite.texture = _vp.get_texture()
	_sprite.centered = false
	_sprite.scale = Vector2(1.0 / BAKE_SCALE, 1.0 / BAKE_SCALE)
	_sprite.position = Vector2(BAKE_X0, -10.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)
	_glow = Node2D.new()
	_glow.set_script(preload("res://src/render/light_glow.gd"))
	add_child(_glow)
	_fans = Node2D.new()
	_fans.set_script(preload("res://src/render/crowd_fans.gd"))
	add_child(_fans)

func _process(dt: float) -> void:
	_t += dt
	# paper-boil shimmer: the whole backdrop trembles a hair, like a redrawn pencil sketch
	var f := int(_t * 8.0)
	_sprite.position = Vector2(BAKE_X0, -10.0) + Pencil.jit(1, float(f) * 0.37, 1.4)
	crowd_energy = move_toward(crowd_energy, 0.0, dt * 0.35)
	crowd_pulse = move_toward(crowd_pulse, 0.0, dt * 1.2)
	_glow.set("energy", crowd_energy)
	_fans.set("energy", crowd_energy)
	_glow.set("t", _t)
	_fans.set("t", _t)

func cheer(amount: float) -> void:
	crowd_energy = clampf(crowd_energy + amount, 0.0, 1.0)

# ------------------------------------------------------------------ the picture

func _paint(c: CanvasItem) -> void:
	var o := Vector2.ZERO
	var ax := Vector2(1, 0)
	# paper
	c.draw_rect(Rect2(BAKE_X0 - 20, -40, BAKE_X1 - BAKE_X0 + 40, 800), Pencil.PAPER)
	# dark arena behind the crowd (graphite wash) with a vignette toward the corners
	var back := PackedVector2Array([Vector2(BAKE_X0, -40), Vector2(BAKE_X1, -40), Vector2(BAKE_X1, 520), Vector2(BAKE_X0, 520)])
	Pencil.fill(c, back, 0.78, 0.21, o, ax)
	# crowd (3 rows, back to front)
	_crowd(c)
	# spotlight cones (paper-white translucent wedges on the dark)
	for lx in [120.0, 380.0, 640.0, 900.0, 1160.0]:
		var cone := PackedVector2Array([Vector2(lx - 18, 30), Vector2(lx + 18, 30), Vector2(lx + 150, 470), Vector2(lx - 150, 470)])
		c.draw_colored_polygon(cone, Color(Pencil.PAPER.r, Pencil.PAPER.g, Pencil.PAPER.b, 0.10))
		var cone2 := PackedVector2Array([Vector2(lx - 10, 30), Vector2(lx + 10, 30), Vector2(lx + 70, 440), Vector2(lx - 70, 440)])
		c.draw_colored_polygon(cone2, Color(Pencil.PAPER.r, Pencil.PAPER.g, Pencil.PAPER.b, 0.12))
	# rig bar + lamps
	c.draw_line(Vector2(BAKE_X0, 36), Vector2(BAKE_X1, 36), Pencil.GRAPHITE, 5.0)
	for lx in [120.0, 380.0, 640.0, 900.0, 1160.0]:
		var lamp := Pencil.ellipse(Vector2(lx, 44), 30, 18, 0.0, 14)
		Pencil.part(c, lamp, 0.05, 0.3, lx * 0.01, Vector2(lx, 44), ax, Vector2(-0.5, -0.5), 5.0, 2.4)
	# ring: floor first
	_floor(c)
	_ring(c)
	# vignette
	for i in 3:
		var edge := PackedVector2Array([Vector2(BAKE_X0, -40), Vector2(BAKE_X0 + 220 - i * 60, -40), Vector2(BAKE_X0 + 160 - i * 50, 760), Vector2(BAKE_X0, 760)])
		Pencil.fill(c, edge, 0.5 + 0.12 * i, 0.5 + i * 0.1, o, ax, false, 0.18)
		var edge2 := PackedVector2Array([Vector2(BAKE_X1, -40), Vector2(BAKE_X1 - 220 + i * 60, -40), Vector2(BAKE_X1 - 160 + i * 50, 760), Vector2(BAKE_X1, 760)])
		Pencil.fill(c, edge2, 0.5 + 0.12 * i, 0.7 + i * 0.1, o, ax, false, 0.18)

func _crowd(c: CanvasItem) -> void:
	var rows := [
		{"y": 250.0, "r": 34.0, "step": 62.0, "tone": 0.74},
		{"y": 330.0, "r": 40.0, "step": 70.0, "tone": 0.62},
		{"y": 420.0, "r": 48.0, "step": 82.0, "tone": 0.50},
	]
	var ri := 0
	for row in rows:
		var x: float = BAKE_X0 + 20.0 + float(ri) * 23.0
		var i := 0
		while x < BAKE_X1:
			var sd := float(ri) * 7.7 + float(i) * 1.31
			var jx := (Pencil.hash01(sd * 3.0) - 0.5) * 16.0
			var jy := (Pencil.hash01(sd * 5.0) - 0.5) * 18.0
			var r: float = float(row.r) * (0.85 + 0.3 * Pencil.hash01(sd))
			var p := Vector2(x + jx, float(row.y) + jy)
			# shoulders / torso
			var body := PackedVector2Array([p + Vector2(-r * 1.5, r * 3.0), p + Vector2(-r * 1.3, r * 1.1), p + Vector2(-r * 0.5, r * 0.8), p + Vector2(r * 0.5, r * 0.8), p + Vector2(r * 1.3, r * 1.1), p + Vector2(r * 1.5, r * 3.0)])
			Pencil.part(c, Pencil.smooth(body, 3, true), float(row.tone) + 0.15, 0.7, sd, p, Vector2(1, 0), Vector2(-0.6, -0.6), 8.0, 1.8)
			# head
			var head := Pencil.ellipse(p, r * 0.82, r, 0.0, 12)
			Pencil.part(c, head, float(row.tone) * 0.55 + Pencil.hash01(sd * 9.0) * 0.12, 0.6, sd + 0.2, p, Vector2(1, 0), Vector2(-0.7, -0.6), 7.0, 1.7)
			if Pencil.hash01(sd * 4.0) > 0.45:            # hair
				Pencil.fill(c, PackedVector2Array([p + Vector2(-r * 0.85, -r * 0.1), p + Vector2(-r * 0.6, -r * 1.05), p + Vector2(r * 0.6, -r * 1.05), p + Vector2(r * 0.85, -r * 0.1), p + Vector2(0, -r * 0.5)]), 0.85, sd, p, Vector2(1, 0), true)
			# no cartoon faces: soft eye-socket / mouth shadows only (crowd is atmosphere, not characters)
			var look := (Pencil.hash01(sd * 8.0) - 0.5) * r * 0.25
			Pencil.soft_shadow(c, p + Vector2(-r * 0.30 + look, -r * 0.05), r * 0.24, r * 0.15, 0.0, 0.75, 0.95, sd + 1.0, p, Vector2(1, 0))
			Pencil.soft_shadow(c, p + Vector2(r * 0.30 + look, -r * 0.05), r * 0.24, r * 0.15, 0.0, 0.75, 0.95, sd + 2.0, p, Vector2(1, 0))
			if Pencil.hash01(sd * 6.0) > 0.55:                                   # shouting: dark open mouth
				Pencil.soft_shadow(c, p + Vector2(look, r * 0.45), r * 0.2, r * 0.22, 0.0, 0.9, 0.95, sd + 3.0, p, Vector2(1, 0))
			if Pencil.hash01(sd * 11.0) > 0.78:                                  # a raised fist / arm, silhouetted
				var arm := Pencil.capsule(p + Vector2(r * 1.2, r * 1.4), p + Vector2(r * 1.6, -r * 1.2), r * 0.32, r * 0.30, 5)
				Pencil.part(c, arm, float(row.tone) + 0.2, 0.5, sd + 4.0, p, Vector2(0, -1), Vector2(-0.6, -0.8), 6.0, 1.6)
				Pencil.part(c, Pencil.ellipse(p + Vector2(r * 1.62, -r * 1.35), r * 0.42, r * 0.42, 0.0, 10), float(row.tone) + 0.25, 0.5, sd + 5.0, p, Vector2(1, 0), Vector2(-0.6, -0.8), 6.0, 1.6)
			x += float(row.step) * (0.9 + 0.2 * Pencil.hash01(sd * 2.0))
			i += 1
		ri += 1

func _floor(c: CanvasItem) -> void:
	var ax := Vector2(1, 0)
	# apron / canvas: a big trapezoid in perspective
	var canvas := PackedVector2Array([Vector2(60, 470), Vector2(1220, 470), Vector2(BAKE_X1 + 200, 800), Vector2(BAKE_X0 - 200, 800)])
	Pencil.fill(c, canvas, 0.10, 0.9, Vector2(640, 600), ax)
	# plank seams radiating from the vanishing point
	for i in 17:
		var u := float(i) / 16.0
		var bx := lerpf(BAKE_X0 - 200.0, BAKE_X1 + 200.0, u)
		var tx := lerpf(60.0, 1220.0, u)
		Pencil.stroke(c, Vector2(tx, 470), Vector2(bx, 800), 1.3, 3.0 + u, 0.22, 0.8)
	for i in 6:
		var yy := 470.0 + 20.0 * pow(float(i), 1.55) + 14.0
		Pencil.stroke(c, Vector2(BAKE_X0 + 100, yy), Vector2(BAKE_X1 - 100, yy), 1.1, 9.0 + i, 0.18, 1.0)
	# shadow pools under each fighter position
	Pencil.fill(c, Pencil.ellipse(Vector2(470, 640), 250, 48, 0.0, 20), 0.6, 0.31, Vector2(470, 640), ax, false, 0.35)
	Pencil.fill(c, Pencil.ellipse(Vector2(820, 600), 330, 55, 0.0, 20), 0.6, 0.41, Vector2(820, 600), ax, false, 0.4)
	# ring apron edge
	Pencil.stroke(c, Vector2(60, 470), Vector2(1220, 470), 3.0, 1.0, 0.9, 0.8)

func _ring(c: CanvasItem) -> void:
	var ax := Vector2(1, 0)
	# far ropes (behind the fighters), three strands with a gentle sag
	var yl := [372.0, 414.0, 456.0]
	for k in 3:
		var y: float = yl[k]
		var pts := PackedVector2Array()
		for i in 17:
			var u := float(i) / 16.0
			pts.append(Vector2(lerpf(150.0, 1130.0, u), y + sin(u * PI) * 9.0))
		_rope(c, pts, float(k))
	# corner posts (left, right)
	for sgn in [0, 1]:
		var px := 150.0 if sgn == 0 else 1130.0
		var post := PackedVector2Array([Vector2(px - 17, 262), Vector2(px + 17, 262), Vector2(px + 21, 520), Vector2(px - 21, 520)])
		Pencil.part(c, post, 0.45, 0.8, 0.3 + sgn, Vector2(px, 390), Vector2(0, 1), Vector2(-0.8, 0), 9.0, 2.8)
		# turnbuckle pads
		for k in 3:
			var py: float = float(yl[k]) - 2.0
			Pencil.part(c, Pencil.ellipse(Vector2(px, py), 25, 17, 0.0, 12), 0.7, 0.8, 0.6 + k * 0.1, Vector2(px, py), ax, Vector2(-0.7, -0.6), 6.0, 2.4)
		Pencil.part(c, Pencil.ellipse(Vector2(px, 262), 22, 11, 0.0, 12), 0.5, 0.6, 0.9, Vector2(px, 262), ax, Vector2(-0.6, -0.6), 5.0, 2.4)
		# side ropes running toward the viewer
		for k in 3:
			var sx := 1.0 if sgn == 0 else -1.0
			var start := Vector2(px, float(yl[k]))
			var end := Vector2(px - sx * 260.0 - sx * 80.0 * float(k), 560.0 + 70.0 * float(k))
			var pts2 := PackedVector2Array()
			for i in 9:
				var u := float(i) / 8.0
				pts2.append(start.lerp(end, u) + Vector2(0, sin(u * PI) * 6.0))
			_rope(c, pts2, float(k) + 5.0 * float(sgn))

func _rope(c: CanvasItem, pts: PackedVector2Array, sd: float) -> void:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in pts.size():
		top.append(pts[i] + Vector2(0, -6))
		bot.append(pts[i] + Vector2(0, 6))
	var poly := top.duplicate()
	for i in range(bot.size() - 1, -1, -1):
		poly.append(bot[i])
	Pencil.part(c, poly, 0.35, 0.8, 0.2 + sd * 0.1, pts[0], (pts[pts.size() - 1] - pts[0]).normalized(), Vector2(0, -1), 5.0, 2.4)
	# twisted-rope ticks
	for i in range(1, pts.size() - 1, 1):
		var p := pts[i]
		Pencil.stroke(c, p + Vector2(-5, -6), p + Vector2(5, 6), 1.2, sd + float(i), 0.5, 0.5)
