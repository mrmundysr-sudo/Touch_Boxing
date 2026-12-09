class_name CharacterRenderer
extends Node2D
## Draws one fighter from (CharacterParams + CharacterPose + VisualCondition). Pure rendering: it never reads
## combat state. Front-facing (opponent) and rear-facing (player) bodies share the skeleton solve.

var params: CharacterParams
var pose: CharacterPose = CharacterPose.new()
var cond: VisualCondition
var time: float = 0.0

var _o: Vector2                # neck base (current)
var _w0: Vector2               # waist in rest frame
var _xf: Transform2D           # rest frame -> current (lean about waist, crouch squash)
var _sh: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]    # shoulders
var _el: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]    # elbows
var _gl: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]    # glove centres
var _stretch: Array[float] = [1.0, 1.0]
var _head: Vector2
var _trail: Array = [[], []]

func _ready() -> void:
	material = Pencil.material()

func _process(_dt: float) -> void:
	queue_redraw()

# ------------------------------------------------------------------ skeleton

func _solve() -> void:
	var P := params
	var c := cond
	var drop := pose.shoulder_drop
	_o = pose.root + Vector2(0.0, pose.crouch * 70.0)
	_w0 = Vector2(0.0, P.torso_h)
	var ysc := 1.0 - 0.14 * pose.crouch
	var t_o := Transform2D(0.0, _o + _w0)
	var rot := Transform2D(pose.lean, Vector2.ZERO)
	var sc := Transform2D(Vector2(1, 0), Vector2(0, ysc), Vector2.ZERO)
	var t_w := Transform2D(0.0, -_w0)
	_xf = t_o * rot * sc * t_w
	var sx := P.shoulder_w * 0.5 * (1.0 - 0.16 * absf(pose.twist))
	var br := pose.breath * (c.breath_amp if c != null else 0.3)
	var shy := 24.0 + drop - br * 3.5
	var sl := _xf * Vector2(-sx + pose.twist * 12.0, shy)
	var sr := _xf * Vector2(sx + pose.twist * 12.0, shy)
	_sh = [sl, sr]
	var hy := -(P.neck_h + P.head_h * 0.5) + (16.0 if P.front else 4.0)
	_head = _xf * Vector2(pose.twist * 8.0, hy) + pose.head_off
	for i in 2:
		var g: Vector2 = _o + pose.glove_pos[i]
		_gl[i] = g
		_el[i] = (_sh[i] + g) * 0.5 + pose.elbow_bow[i]
		_stretch[i] = clampf((_sh[i].distance_to(_el[i]) + _el[i].distance_to(g)) / (P.upper_arm + P.fore_arm), 1.0, 3.0)

# ------------------------------------------------------------------ main draw

func _draw() -> void:
	if params == null or cond == null:
		return
	_solve()
	if params.front:
		_draw_front()
	else:
		_draw_back()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _tone() -> float:
	return params.skin_tone + cond.tone_add()

## Draw `pts` (defined in a local frame at `pos`, rotated `rot`) as a hatched part.
func _local_part(pts: PackedVector2Array, pos: Vector2, rot: float, tone: float, shade: float, seed_v: float, light: Vector2 = Vector2(-0.7, -0.7), shade_off: float = 14.0, tint: float = 0.0, lw: float = 2.4) -> void:
	draw_set_transform(pos, rot, Vector2.ONE)
	var l := Vector2.from_angle(-rot).rotated(0.0) * 0.0 + light.rotated(-rot)
	Pencil.part(self, pts, tone, shade, seed_v, Vector2.ZERO, Vector2(1, 0), l, shade_off, lw, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _rest_to_world(p: Vector2) -> Vector2:
	return _xf * p

# ------------------------------------------------------------------ legs / trunks

func _draw_lower(front: bool) -> void:
	var P := params
	var sd := P.seed_v
	var th := P.torso_h
	var hw := P.hip_w * 0.5
	var feet_y := th + 560.0
	for sgn in [-1, 1]:
		var hip := _xf * Vector2(sgn * hw * 0.52, th + 40.0)
		var foot := _o + Vector2(0, 0) + Vector2(sgn * (hw * 0.95 + 40.0) + pose.root.x * 0.15, feet_y + 0.0)
		foot.y = _o.y - pose.crouch * 70.0 + feet_y
		var thigh := Pencil.capsule(hip, foot, P.thigh_r, P.thigh_r * 0.72, 7)
		var d := (foot - hip)
		Pencil.part(self, thigh, _tone() * 0.8, 0.5, sd + 50.0 + sgn, hip, d.normalized(), Vector2(-0.7, -0.3), 18.0, P.line_w)
	# trunks
	var pts := PackedVector2Array([
		Vector2(-hw * 1.02, th - 18.0), Vector2(0, th - 10.0), Vector2(hw * 1.02, th - 18.0),
		Vector2(hw * 1.20, th + 120.0), Vector2(hw * 1.14, th + 205.0), Vector2(hw * 0.26, th + 215.0),
		Vector2(0, th + 132.0), Vector2(-hw * 0.26, th + 215.0), Vector2(-hw * 1.14, th + 205.0), Vector2(-hw * 1.20, th + 120.0)])
	var tp := Pencil.transform_poly(Pencil.smooth(pts, 3, true), _xf)
	var tone := P.trunks_tone + cond.wear * 0.1
	Pencil.part(self, tp, tone, 0.7, sd + 60.0, _o + _w0, Vector2(1, 0), Vector2(-0.6, -0.6), 22.0, P.line_w + 0.4)
	# waistband
	var band := PackedVector2Array([Vector2(-hw * 1.04, th - 30.0), Vector2(hw * 1.04, th - 30.0), Vector2(hw * 1.07, th + 6.0), Vector2(-hw * 1.07, th + 6.0)])
	var bp := Pencil.transform_poly(band, _xf)
	Pencil.part(self, bp, P.band_tone, 0.2, sd + 61.0, _o + _w0, Vector2(1, 0), Vector2(-0.6, -0.6), 5.0, P.line_w)
	for i in 5:
		var x := lerpf(-hw * 0.9, hw * 0.9, float(i) / 4.0)
		Pencil.stroke(self, _xf * Vector2(x, th - 26.0), _xf * Vector2(x + 6.0, th + 2.0), 1.4, sd + 62.0 + i, 0.6, 0.4)
	# side stripe
	for sgn in [-1, 1]:
		if P.trunk_stripe:
			var st := PackedVector2Array([Vector2(sgn * hw * 1.00, th + 14.0), Vector2(sgn * hw * 0.84, th + 16.0), Vector2(sgn * hw * 0.90, th + 120.0),
				Vector2(sgn * hw * 0.92, th + 198.0), Vector2(sgn * hw * 1.10, th + 196.0), Vector2(sgn * hw * 1.14, th + 110.0)])
			Pencil.part(self, Pencil.transform_poly(st, _xf), 0.03, 0.0, sd + 64.0 + sgn, _o + _w0, Vector2(1, 0), Vector2(-0.6, -0.6), 3.0, 2.0)
			continue
		Pencil.curve(self, Pencil.transform_poly(PackedVector2Array([Vector2(sgn * hw * 1.02, th + 8.0), Vector2(sgn * hw * 1.12, th + 90.0), Vector2(sgn * hw * 1.1, th + 190.0)]), _xf), 4.0, sd + 63.0 + sgn, 0.7, 0.5)

# ------------------------------------------------------------------ FRONT (opponent)

func _draw_front() -> void:
	var P := params
	var sd := P.seed_v
	var th := P.torso_h
	var cw := P.chest_w * 0.5 * (1.0 + 0.025 * pose.breath * cond.breath_amp)
	var ww := P.waist_w * 0.5 + P.belly * 16.0
	var sw := P.shoulder_w * 0.5
	var nw := P.neck_w * 0.5
	_draw_lower(true)
	# torso silhouette
	var ctrl := PackedVector2Array([
		Vector2(-nw, -6.0), Vector2(-sw * 0.62, 4.0), Vector2(-sw - 20.0, 26.0), Vector2(-cw - 4.0, 80.0),
		Vector2(-cw * 0.96, th * 0.55), Vector2(-ww - 6.0, th * 0.88), Vector2(-ww, th + 6.0),
		Vector2(ww, th + 6.0), Vector2(ww + 6.0, th * 0.88), Vector2(cw * 0.96, th * 0.55), Vector2(cw + 4.0, 80.0),
		Vector2(sw + 20.0, 26.0), Vector2(sw * 0.62, 4.0), Vector2(nw, -6.0)])
	var torso := Pencil.transform_poly(Pencil.smooth(ctrl, 4, true), _xf)
	var tone := _tone()
	Pencil.part(self, torso, tone, P.shade_k, sd + 1.0, _o + Vector2(0, th * 0.4), Vector2(1, 0), Vector2(-0.75, -0.5), 24.0, P.line_w + 0.5)
	_draw_torso_lines_front(tone)
	if P.tattoos:
		_draw_chest_tattoos()
	# neck + traps
	_draw_neck(nw, tone, 28.0)
	for sgn in [-1, 1]:      # trapezius ridges
		Pencil.curve(self, Pencil.transform_poly(PackedVector2Array([Vector2(sgn * nw * 1.1, -6.0), Vector2(sgn * sw * 0.45, 8.0), Vector2(sgn * (sw + 4.0), 26.0)]), _xf), 2.2, sd + 3.0 + sgn, 0.8)
	# head
	FaceRenderer.draw_front(self, P, cond, pose.expr, _head, pose.head_tilt + pose.lean * 0.4, 1.0, time)
	_draw_arms()

func _draw_torso_lines_front(tone: float) -> void:
	var P := params
	var sd := P.seed_v
	var th := P.torso_h
	var m := P.muscle
	var cw := P.chest_w * 0.5
	var br := pose.breath * cond.breath_amp
	var lines: Array = []
	# sternum + pecs
	lines.append([Vector2(0, 22.0), Vector2(1.5, th * 0.30), Vector2(0, th * 0.55)])
	for sgn in [-1, 1]:
		lines.append([Vector2(sgn * 10.0, th * 0.34), Vector2(sgn * cw * 0.45, th * 0.46 + br * 2.0), Vector2(sgn * cw * 0.86, th * 0.30)])     # under-pec
		lines.append([Vector2(sgn * nw_collar(), 6.0), Vector2(sgn * cw * 0.5, 14.0), Vector2(sgn * (cw + 2.0), 38.0)])                        # collar
		for i in 3:                                                                                                                                  # abs
			var yy := th * (0.62 + 0.11 * float(i))
			lines.append([Vector2(sgn * 4.0, yy), Vector2(sgn * 28.0, yy + 4.0), Vector2(sgn * 58.0, yy + 1.0)])
		for i in 3:                                                                                                                                  # ribs
			lines.append([Vector2(sgn * (cw * 0.80 + float(i) * 4.0), th * 0.46 + float(i) * 12.0), Vector2(sgn * (cw * 0.66 + float(i) * 4.0), th * 0.52 + float(i) * 12.0)])
	lines.append([Vector2(0, th * 0.58), Vector2(0, th * 0.98)])
	for ln in lines:
		var pts := PackedVector2Array()
		for p in ln:
			pts.append(_xf * p)
		Pencil.curve(self, pts, 1.7, sd + 5.0, 0.25 + 0.55 * m, 0.7)
	# belly shadow + navel
	Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(0, th * 0.9), P.waist_w * 0.42, th * 0.18, 0.0, 14), _xf), 0.45 + cond.wear * 0.3, sd + 6.0, _o, Vector2(1, 0), false, 0.45)
	# damage on the torso: ribs / chest / belly bruises, scrapes
	for sgn in [-1, 1]:
		var sl := "l" if sgn < 0 else "r"
		var rb := cond.region("rib_" + sl)
		if rb > 0.04:
			Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(sgn * cw * 0.7, th * 0.55), 36.0, 26.0, 0.4 * sgn, 12), _xf), 0.6, sd + 70.0 + sgn, _o, Vector2(1, 0), false, 0.25 + rb * 0.5, 1.0)
		var shb := cond.region("shoulder_" + sl)
		if shb > 0.04:
			Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(sgn * (P.shoulder_w * 0.5 + 4.0), 40.0), 36.0, 30.0, 0.0, 12), _xf), 0.6, sd + 72.0 + sgn, _o, Vector2(1, 0), false, 0.25 + shb * 0.5, 1.0)
	var chb := cond.region("chest")
	var bb := cond.region("belly")
	if chb > 0.04:
		Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(0, th * 0.34), 70.0, 28.0, 0.0, 14), _xf), 0.6, sd + 74.0, _o, Vector2(1, 0), false, 0.25 + chb * 0.5, 1.0)
	if bb > 0.04:
		Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(0, th * 0.82), 64.0, 30.0, 0.0, 14), _xf), 0.6, sd + 75.0, _o, Vector2(1, 0), false, 0.25 + bb * 0.5, 1.0)
	if cond.wear > 0.35:                 # scrapes
		for i in int((cond.wear - 0.3) * 8.0):
			var a := Vector2(Pencil.hash01(sd + float(i) * 4.0) - 0.5, Pencil.hash01(sd + float(i) * 7.0)) * Vector2(cw * 1.4, th * 0.8)
			Pencil.stroke(self, _xf * (a + Vector2(0, 10)), _xf * (a + Vector2(18, 24)), 1.5, sd + 80.0 + i, 0.7, 0.4)
			Pencil.stroke(self, _xf * (a + Vector2(6, 6)), _xf * (a + Vector2(22, 17)), 1.2, sd + 90.0 + i, 0.5, 0.4)

func nw_collar() -> float:
	return params.neck_w * 0.5

# ------------------------------------------------------------------ BACK (player)

func _draw_back() -> void:
	var P := params
	var sd := P.seed_v
	var th := P.torso_h
	var cw := P.chest_w * 0.5 * (1.0 + 0.02 * pose.breath * cond.breath_amp)
	var ww := P.waist_w * 0.5
	var sw := P.shoulder_w * 0.5
	var nw := P.neck_w * 0.5
	_draw_lower(false)
	var ctrl := PackedVector2Array([
		Vector2(-nw, -8.0), Vector2(-sw * 0.62, 6.0), Vector2(-sw - 14.0, 30.0), Vector2(-cw - 10.0, 120.0),
		Vector2(-cw * 0.78, th * 0.55), Vector2(-ww - 4.0, th * 0.86), Vector2(-ww, th + 6.0),
		Vector2(ww, th + 6.0), Vector2(ww + 4.0, th * 0.86), Vector2(cw * 0.78, th * 0.55), Vector2(cw + 10.0, 120.0),
		Vector2(sw + 14.0, 30.0), Vector2(sw * 0.62, 6.0), Vector2(nw, -8.0)])
	var torso := Pencil.transform_poly(Pencil.smooth(ctrl, 4, true), _xf)
	var tone := _tone()
	Pencil.part(self, torso, tone, P.shade_k, sd + 1.0, _o + Vector2(0, th * 0.4), Vector2(1, 0), Vector2(-0.75, -0.5), 26.0, P.line_w + 0.5)
	# back muscle line work: spine, scapulae, lats, traps
	var m := P.muscle
	var L: Array = []
	L.append([Vector2(0, 6.0), Vector2(3.0, th * 0.3), Vector2(-2.0, th * 0.62), Vector2(0, th * 0.98)])
	for sgn in [-1, 1]:
		L.append([Vector2(sgn * 14.0, 34.0), Vector2(sgn * cw * 0.50, 52.0), Vector2(sgn * cw * 0.66, 100.0), Vector2(sgn * cw * 0.44, 138.0)])  # scapula
		L.append([Vector2(sgn * cw * 0.30, 120.0), Vector2(sgn * cw * 0.55, th * 0.52), Vector2(sgn * ww * 0.98, th * 0.84)])                    # lat sweep
		L.append([Vector2(sgn * nw * 1.1, -4.0), Vector2(sgn * sw * 0.5, 14.0), Vector2(sgn * (sw + 4.0), 32.0)])                                 # trap
		L.append([Vector2(sgn * cw * 0.12, th * 0.74), Vector2(sgn * cw * 0.10, th * 0.92)])                                                       # erector
	for ln in L:
		var pts := PackedVector2Array()
		for p in ln:
			pts.append(_xf * p)
		Pencil.curve(self, pts, 1.8, sd + 5.0, 0.25 + 0.55 * m, 0.7)
	# shoulder / back damage overlays
	for sgn in [-1, 1]:
		var sl := "l" if sgn < 0 else "r"
		var shb := cond.region("shoulder_" + sl)
		if shb > 0.04:
			Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(sgn * (sw + 6.0), 48.0), 40.0, 30.0, 0.0, 12), _xf), 0.6, sd + 72.0 + sgn, _o, Vector2(1, 0), false, 0.25 + shb * 0.5, 1.0)
	var bk := cond.region("back")
	if bk > 0.04:
		Pencil.fill(self, Pencil.transform_poly(Pencil.ellipse(Vector2(0, th * 0.5), 74.0, 46.0, 0.0, 14), _xf), 0.6, sd + 74.0, _o, Vector2(1, 0), false, 0.22 + bk * 0.5, 1.0)
	if cond.wear > 0.4:
		for i in int((cond.wear - 0.35) * 8.0):
			var a := Vector2(Pencil.hash01(sd + float(i) * 4.0) - 0.5, Pencil.hash01(sd + float(i) * 7.0)) * Vector2(cw * 1.2, th * 0.7)
			Pencil.stroke(self, _xf * (a + Vector2(0, 10)), _xf * (a + Vector2(16, 20)), 1.4, sd + 80.0 + i, 0.6, 0.4)
	# neck
	_draw_neck(nw, tone, 22.0)
	# head (from behind): skull, hair, ears
	_draw_head_back()
	_draw_arms()

func _draw_neck(nw: float, tone: float, up: float) -> void:
	var P := params
	var poly := Pencil.transform_poly(PackedVector2Array([Vector2(-nw * 0.85, -P.neck_h - up), Vector2(nw * 0.85, -P.neck_h - up), Vector2(nw * 1.3, 14.0), Vector2(-nw * 1.3, 14.0)]), _xf)
	Pencil.fill(self, poly, tone + 0.05, P.seed_v + 2.0, _o, Vector2(1, 0), true)
	Pencil.fill(self, Pencil.translate_poly(poly, Vector2(-8, -8)), 0.0, 0.0, _o, Vector2(1, 0), false, 0.02)
	for sgn in [-1, 1]:
		var a: Vector2 = poly[0] if sgn < 0 else poly[1]
		var b: Vector2 = poly[3] if sgn < 0 else poly[2]
		Pencil.curve(self, PackedVector2Array([a, a.lerp(b, 0.5) + Vector2(sgn * -2.0, 0), b]), P.line_w, P.seed_v + 3.0 + sgn, 0.9, 0.6)
	var mid_a := poly[0].lerp(poly[1], 0.5)
	Pencil.fill(self, PackedVector2Array([poly[0], poly[1], poly[1].lerp(poly[2], 0.55), poly[0].lerp(poly[3], 0.55)]), 0.45 + cond.wear * 0.2, P.seed_v + 4.0, _o, Vector2(1, 0), false, 0.5)

func _draw_head_back() -> void:
	var P := params
	var sd := P.seed_v
	var w := P.head_w * 0.5
	var h := P.head_h * 0.5
	var wear := cond.wear
	var tone := P.skin_tone + cond.tone_add() * 0.5
	var ax := Vector2(1, 0)
	draw_set_transform(_head, pose.head_tilt + pose.lean * 0.4, Vector2.ONE)
	# ears (peeking either side)
	for sgn in [-1, 1]:
		var sl := "l" if sgn < 0 else "r"
		var swell := cond.region("ear_" + sl)
		var ec := Vector2(sgn * (w * 0.98 + 2.0), h * 0.16)
		var ear := Pencil.ellipse(ec, 11.0 + swell * 6.0, 21.0 + swell * 6.0, 0.15 * sgn, 12)
		Pencil.part(self, ear, tone + 0.15 + swell * 0.3, 0.5, sd + 3.0 + sgn, ec, ax, Vector2(-0.7, -0.7), 5.0, 2.0, swell * 0.6)
		Pencil.curve(self, PackedVector2Array([ec + Vector2(sgn * 2, -12), ec + Vector2(-sgn * 3, -2), ec + Vector2(sgn * 2, 10)]), 1.5, sd + 4.0, 0.7)
	# skull
	var ctrl := PackedVector2Array([
		Vector2(0, -h), Vector2(w * 0.62, -h * 0.92), Vector2(w * 0.97, -h * 0.40), Vector2(w * 1.0, h * 0.12),
		Vector2(w * 0.90, h * 0.55), Vector2(w * 0.58, h * 0.92), Vector2(w * 0.2, h * 1.02),
		Vector2(-w * 0.2, h * 1.02), Vector2(-w * 0.58, h * 0.92), Vector2(-w * 0.90, h * 0.55),
		Vector2(-w * 1.0, h * 0.12), Vector2(-w * 0.97, -h * 0.40), Vector2(-w * 0.62, -h * 0.92)])
	var skull := Pencil.smooth(ctrl, 4, true)
	Pencil.part(self, skull, tone, 0.5, sd + 5.0, Vector2.ZERO, ax, Vector2(-0.7, -0.6), 18.0, P.line_w + 0.3)
	# visible cheek bruises beyond the skull edge
	for sgn in [-1, 1]:
		var sl := "l" if sgn < 0 else "r"
		var cb := cond.region("cheek_" + sl)
		if cb > 0.04:
			Pencil.fill(self, Pencil.ellipse(Vector2(sgn * w * 0.86, h * 0.45), 16.0 + cb * 8.0, 24.0, 0.2 * sgn, 12), 0.6, sd + 8.0 + sgn, Vector2.ZERO, ax, false, 0.3 + cb * 0.5, 1.0)
	# hair: spiky crown
	var hair_pts := PackedVector2Array()
	var n_spikes := 15
	for i in n_spikes + 1:
		var u := float(i) / float(n_spikes)
		var a := lerpf(PI * 1.02, PI * 1.98, u)
		var spike := 14.0 + 24.0 * Pencil.hash01(sd * 17.0 + float(i) * 1.9)
		var base := Vector2(cos(a) * w * 0.99, sin(a) * h * 0.98 + h * 0.08)
		var tip := Vector2(cos(a) * (w * 0.99 + spike * 0.8), sin(a) * (h * 0.98 + spike) + h * 0.08 + (Pencil.hash01(float(i) * 4.2) - 0.5) * 8.0)
		hair_pts.append(base * 0.97)
		hair_pts.append(tip)
	# hairline across the back of the head (jagged)
	var hl := PackedVector2Array()
	for i in 9:
		var u := float(i) / 8.0
		hl.append(Vector2(lerpf(w * 0.97, -w * 0.97, u), h * 0.20 + sin(u * PI) * h * 0.06 + (6.0 if i % 2 == 0 else -4.0)))
	var hair := hair_pts + hl
	var wet := cond.sweat * 0.12
	Pencil.part(self, hair, 0.80 + wear * 0.1 + wet, 0.9, sd + 6.0, Vector2(0, -h * 0.3), ax, Vector2(-0.7, -0.7), 10.0, 2.6)
	# strands radiating from the crown
	var crown := Vector2(w * 0.1, -h * 0.55)
	for i in 14:
		var a := TAU * float(i) / 14.0 + 0.2
		var r0 := 8.0 + 8.0 * Pencil.hash01(float(i) * 3.3)
		var r1 := h * 0.5 + 18.0 * Pencil.hash01(float(i) * 5.7)
		var p0 := crown + Vector2(cos(a), sin(a)) * r0
		var p1 := crown + Vector2(cos(a), sin(a) * 0.9) * r1
		if p1.y < h * 0.14:
			Pencil.stroke(self, p0, p1, 1.4, sd + 20.0 + i, 0.5, 0.6)
	# neck shadow under hairline
	Pencil.fill(self, PackedVector2Array([Vector2(-w * 0.8, h * 0.62), Vector2(w * 0.8, h * 0.62), Vector2(w * 0.5, h * 1.0), Vector2(-w * 0.5, h * 1.0)]), 0.45 + wear * 0.2, sd + 21.0, Vector2.ZERO, ax, false, 0.45)
	if cond.sweat > 0.1:
		for i in int(cond.sweat * 4.0):
			var px := (Pencil.hash01(sd + float(i) * 2.0) - 0.5) * w * 1.3
			var py := -h * 0.2 + fmod(time * 20.0 + float(i) * 31.0, h * 1.1)
			Pencil.outline(self, Pencil.ellipse(Vector2(px, py), 2.6, 4.6, 0.0, 8), 1.2, sd + float(i), 0.3, Pencil.GRAPHITE, true, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------------ arms + gloves

func _draw_arms() -> void:
	var P := params
	var sd := P.seed_v
	var tone := _tone()
	for i in 2:
		var sgn := -1 if i == 0 else 1
		var s := _sh[i]
		var e := _el[i]
		var g := _gl[i]
		var k: float = sqrt(_stretch[i])
		var ra := P.arm_r / k
		var rf := P.forearm_r / k
		# deltoid
		var dc := s + Vector2(0, 2)
		var dr := P.deltoid_r * (0.95 if not P.front else 1.0)
		Pencil.part(self, Pencil.ellipse(dc, dr, dr * 0.92, 0.0, 16), tone + 0.04, P.shade_k, sd + 100.0 + i, dc, Vector2(1, 0), Vector2(-0.7, -0.7), 16.0, P.line_w)
		# upper arm
		var ua := Pencil.capsule(s, e, ra * 1.12, ra * 0.92, 6)
		Pencil.part(self, ua, tone, P.shade_k, sd + 102.0 + i, s, (e - s).normalized(), Vector2(-0.7, -0.5), 14.0, P.line_w)
		# biceps / triceps line
		var um := (s + e) * 0.5
		var un := Vector2(-(e - s).y, (e - s).x).normalized()
		Pencil.curve(self, PackedVector2Array([s.lerp(e, 0.25) + un * ra * 0.1, um + un * ra * 0.35, s.lerp(e, 0.8) + un * ra * 0.1]), 1.6, sd + 104.0 + i, 0.5, 0.6)
		# forearm
		var fa := Pencil.capsule(e, g, rf * 1.0, rf * 0.82, 6)
		Pencil.part(self, fa, tone + 0.02, P.shade_k, sd + 106.0 + i, e, (g - e).normalized(), Vector2(-0.7, -0.5), 12.0, P.line_w)
		# elbow pad / shading
		Pencil.fill(self, Pencil.ellipse(e, ra * 0.7, ra * 0.7, 0.0, 10), 0.5 + cond.wear * 0.2, sd + 108.0, e, Vector2(1, 0), false, 0.45)
		if P.tattoos:
			_draw_arm_tattoos(i, s, e, dr, ra)
		_draw_glove(i, g, (g - e).angle(), P.glove_r * pose.glove_scale[i])
	_update_trail()

# ------------------------------------------------------------------ tattoos (graphite ink, follow the limbs)

## Tapered, curved "tribal blade" from a to b bulging sideways by `bend`.
func _blade(a: Vector2, b: Vector2, bend: float, width: float, alpha: float = 0.95) -> void:
	var n := 7
	var d := b - a
	var nrm := Vector2(-d.y, d.x).normalized()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / float(n)
		var c := a + d * u + nrm * sin(u * PI) * bend
		var wd := width * 1.45 * sin(minf(u * 1.15, 1.0) * PI) * (1.0 - u * 0.3)
		left.append(c + nrm * wd * 0.5)
		right.append(c - nrm * wd * 0.5)
	right.reverse()
	var poly := left + right
	if Geometry2D.triangulate_polygon(poly).is_empty():
		return
	draw_colored_polygon(poly, Color(Pencil.GRAPHITE.r, Pencil.GRAPHITE.g, Pencil.GRAPHITE.b, alpha))

func _draw_skull_tattoo(c: Vector2, r: float, rot: float) -> void:
	draw_set_transform(c, rot, Vector2.ONE)
	var ink := Color(Pencil.GRAPHITE.r, Pencil.GRAPHITE.g, Pencil.GRAPHITE.b, 0.85)
	var cr := Pencil.ellipse(Vector2(0, -r * 0.1), r * 0.9, r * 0.8, 0.0, 16)
	draw_colored_polygon(cr, Color(0.96, 0.93, 0.86, 0.9))
	Pencil.outline(self, cr, 2.0, params.seed_v + 300.0, 0.4, Pencil.GRAPHITE, true, false)
	var jaw := PackedVector2Array([Vector2(-r * 0.5, r * 0.55), Vector2(r * 0.5, r * 0.55), Vector2(r * 0.42, r * 1.0), Vector2(-r * 0.42, r * 1.0)])
	draw_colored_polygon(jaw, Color(0.96, 0.93, 0.86, 0.9))
	Pencil.outline(self, jaw, 1.8, params.seed_v + 301.0, 0.4, Pencil.GRAPHITE, true, false)
	for sgn in [-1, 1]:
		draw_colored_polygon(Pencil.ellipse(Vector2(sgn * r * 0.38, -r * 0.1), r * 0.26, r * 0.3, 0.0, 10), ink)
	draw_colored_polygon(PackedVector2Array([Vector2(0, r * 0.15), Vector2(-r * 0.1, r * 0.4), Vector2(r * 0.1, r * 0.4)]), ink)
	for i in 5:
		var x := lerpf(-r * 0.34, r * 0.34, float(i) / 4.0)
		draw_line(Vector2(x, r * 0.58), Vector2(x, r * 0.98), ink, 1.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_arm_tattoos(i: int, s: Vector2, e: Vector2, dr: float, ra: float) -> void:
	var sgn := -1.0 if i == 0 else 1.0
	var dir := (e - s).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	if i == 0:                                          # skull on the left (screen) deltoid, tribal swooshes around it
		_draw_skull_tattoo(s + Vector2(-dr * 0.12, dr * 0.05), dr * 0.40, 0.0)
		_blade(s + Vector2(-dr * 0.75, -dr * 0.35), s + Vector2(dr * 0.1, -dr * 0.8), -dr * 0.22, dr * 0.2)
		_blade(s + Vector2(-dr * 0.8, dr * 0.35), s + Vector2(-dr * 0.2, dr * 0.85), dr * 0.2, dr * 0.18)
	else:
		_blade(s + Vector2(-dr * 0.3, -dr * 0.75), s + Vector2(dr * 0.7, -dr * 0.2), -dr * 0.22, dr * 0.22)
		_blade(s + Vector2(-dr * 0.5, -dr * 0.2), s + Vector2(dr * 0.55, dr * 0.35), -dr * 0.2, dr * 0.2)
		_blade(s + Vector2(-dr * 0.1, dr * 0.35), s + Vector2(dr * 0.5, dr * 0.8), -dr * 0.15, dr * 0.16)
	# upper arm swooshes
	for k in 2:
		var u0 := s.lerp(e, 0.38 + 0.26 * float(k))
		_blade(u0 - nrm * ra * 0.75, u0 + nrm * ra * 0.6 + dir * ra * 0.9, ra * 0.35 * sgn, ra * 0.3)

func _draw_chest_tattoos() -> void:
	var P := params
	var cw := P.chest_w * 0.5
	for sgn in [-1.0, 1.0]:
		var a := _xf * Vector2(sgn * cw * 0.16, 44.0)
		var b := _xf * Vector2(sgn * cw * 0.74, 28.0)
		_blade(a, b, -sgn * 9.0, 16.0, 0.9)
		_blade(_xf * Vector2(sgn * cw * 0.30, 66.0), _xf * Vector2(sgn * cw * 0.82, 54.0), -sgn * 8.0, 12.0, 0.88)

func _draw_glove(i: int, c: Vector2, ang: float, r: float) -> void:
	var P := params
	var sd := P.seed_v + 200.0 + float(i) * 3.0
	var tone := P.glove_tone + cond.wear * 0.05
	draw_set_transform(c, ang + pose.glove_roll[i], Vector2.ONE)
	var ax := Vector2(1, 0)
	# cuff
	var cl := 1.75 if P.wraps else 1.15
	var cuff := PackedVector2Array([Vector2(-r * cl, -r * 0.62), Vector2(-r * 0.25, -r * 0.7), Vector2(-r * 0.25, r * 0.7), Vector2(-r * cl, r * 0.62)])
	Pencil.part(self, cuff, 0.10, 0.3, sd, Vector2.ZERO, ax, Vector2(-0.7, -0.7), 5.0, 2.2)
	if P.wraps:                                           # layered tape bands
		for j in 6:
			var wx := -r * (0.38 + 0.23 * float(j))
			Pencil.curve(self, PackedVector2Array([Vector2(wx, -r * 0.66), Vector2(wx - 5.0, 0.0), Vector2(wx + 2.0, r * 0.66)]), 1.6, sd + 10.0 + float(j), 0.75, 0.6)
	for j in 3:
		Pencil.stroke(self, Vector2(-r * (0.95 - 0.25 * float(j)), -r * 0.66), Vector2(-r * (0.95 - 0.25 * float(j)), r * 0.66), 1.3, sd + 1.0 + j, 0.55, 0.4)
	# fist body
	var fist := Pencil.smooth(PackedVector2Array([
		Vector2(-r * 0.25, -r * 0.82), Vector2(r * 0.45, -r * 1.0), Vector2(r * 1.05, -r * 0.55), Vector2(r * 1.15, r * 0.1),
		Vector2(r * 0.90, r * 0.78), Vector2(r * 0.3, r * 1.0), Vector2(-r * 0.25, r * 0.82)]), 4, true)
	Pencil.part(self, fist, tone, 0.75, sd + 2.0, Vector2.ZERO, ax, Vector2(-0.6, -0.8), r * 0.5, 2.8)
	# thumb
	var th_side := -1.0 if i == 0 else 1.0
	if not P.front:
		th_side = -th_side
	var thumb := Pencil.ellipse(Vector2(r * 0.2, th_side * r * 0.86), r * 0.46, r * 0.26, 0.2 * th_side, 12)
	Pencil.part(self, thumb, tone + 0.05, 0.6, sd + 3.0, Vector2(r * 0.2, th_side * r * 0.86), ax, Vector2(-0.6, -0.8), 6.0, 2.2)
	# knuckle seams + highlight
	for j in 3:
		var y := lerpf(-r * 0.5, r * 0.5, float(j) / 2.0)
		Pencil.curve(self, PackedVector2Array([Vector2(r * 0.55, y - 6.0), Vector2(r * 0.8, y), Vector2(r * 0.55, y + 6.0)]), 1.5, sd + 5.0 + j, 0.55, 0.5)
	Pencil.curve(self, PackedVector2Array([Vector2(r * 0.1, -r * 0.62), Vector2(r * 0.55, -r * 0.78), Vector2(r * 0.9, -r * 0.5)]), 1.2, sd + 8.0, 0.35, 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _update_trail() -> void:
	for i in 2:
		var t: Array = _trail[i]
		t.push_front(_gl[i])
		if t.size() > 6:
			t.pop_back()
		if t.size() >= 3:
			var speed: float = (t[0] - t[2]).length()
			if speed > 60.0:
				var a := clampf((speed - 60.0) / 160.0, 0.0, 0.8)
				for j in range(1, t.size()):
					var off: Vector2 = Vector2(0, -3.0 * float(j) * 0.0)
					draw_line(t[j - 1] + off, t[j] + off, Color(Pencil.GRAPHITE.r, Pencil.GRAPHITE.g, Pencil.GRAPHITE.b, a * (1.0 - float(j) / 7.0)), 5.0 - float(j) * 0.6, true)
