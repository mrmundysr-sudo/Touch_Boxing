class_name Pencil
extends RefCounted
## Procedural graphite-pencil drawing toolkit. Every function draws onto a CanvasItem inside its _draw().
## Fills go through shaders/pencil.gdshader (hatching is generated on the GPU in each part's own
## coordinate frame, so strokes travel with limbs). Outlines are jittered polylines that "boil" ~10x/s.

const PAPER := Color(0.945, 0.915, 0.86)
const GRAPHITE := Color(0.12, 0.12, 0.14)
const RED := Color(0.72, 0.16, 0.14)

static var boil_frame: int = 0
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/pencil.gdshader")
	return _mat

static func set_time(t: float) -> void:
	var f := int(t * 10.0)
	if f != boil_frame:
		boil_frame = f
		material().set_shader_parameter("boil", float(f))

# ------------------------------------------------------------------ noise / geometry helpers

static func hash01(a: float) -> float:
	var h := sin(a * 12.9898) * 43758.5453
	return h - floorf(h)

static func jit(i: int, seed_v: float, amp: float) -> Vector2:
	var f := float(boil_frame)
	var h := sin(float(i) * 12.9898 + seed_v * 78.233 + f * 37.719) * 43758.5453
	var h2 := sin(float(i) * 39.346 + seed_v * 11.135 + f * 17.123) * 24634.6345
	return Vector2(h - floorf(h) - 0.5, h2 - floorf(h2) - 0.5) * (2.0 * amp)

static func smooth(ctrl: PackedVector2Array, sub: int = 4, closed: bool = true) -> PackedVector2Array:
	var n := ctrl.size()
	var out := PackedVector2Array()
	if n < 3:
		return ctrl
	var segs := n if closed else n - 1
	for i in segs:
		var p0 := ctrl[(i - 1 + n) % n] if (closed or i > 0) else ctrl[0]
		var p1 := ctrl[i]
		var p2 := ctrl[(i + 1) % n]
		var p3 := ctrl[(i + 2) % n] if (closed or i + 2 < n) else ctrl[n - 1]
		for s in sub:
			var t := float(s) / float(sub)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(ctrl[n - 1])
	return out

static func ellipse(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	var cs := cos(rot)
	var sn := sin(rot)
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := Vector2(cos(a) * rx, sin(a) * ry)
		out[i] = c + Vector2(p.x * cs - p.y * sn, p.x * sn + p.y * cs)
	return out

## Tapered limb silhouette between two joints (convex hull of two discs: always a valid simple polygon).
static func capsule(a: Vector2, b: Vector2, ra: float, rb: float, cap: int = 6) -> PackedVector2Array:
	var d := b - a
	var dist := d.length()
	if dist < absf(ra - rb) + 1.0:
		return ellipse(a if ra > rb else b, maxf(ra, rb), maxf(ra, rb), 0.0, 12)
	var ang := d.angle()
	# tangent offset angle for unequal radii
	var k := acos(clampf((ra - rb) / dist, -1.0, 1.0))
	var pts := PackedVector2Array()
	for i in cap + 1:                         # cap around b (from +k to -k through direction d)
		var t := lerpf(ang - k, ang + k, float(i) / float(cap))
		pts.append(b + Vector2(cos(t), sin(t)) * rb)
	for i in cap + 1:                         # cap around a
		var t := lerpf(ang + k, ang + TAU - k, float(i) / float(cap))
		pts.append(a + Vector2(cos(t), sin(t)) * ra)
	return pts

static func translate_poly(p: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(p.size())
	for i in p.size():
		out[i] = p[i] + off
	return out

static func transform_poly(p: PackedVector2Array, xf: Transform2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(p.size())
	for i in p.size():
		out[i] = xf * p[i]
	return out

# ------------------------------------------------------------------ drawing primitives

## Fill a polygon with shader-generated hatching. tone: 0 bare paper .. 1 dense graphite.
## origin/axis define the part's own frame so hatching moves with the limb.
## opaque=false draws an ink-only overlay (bruises, shadow crescents) with alpha.
static func fill(ci: CanvasItem, pts: PackedVector2Array, tone: float, seed_v: float, origin: Vector2, axis: Vector2,
		opaque: bool = true, alpha: float = 1.0, tint: float = 0.0) -> void:
	var n := pts.size()
	if n < 3 or Geometry2D.triangulate_polygon(pts).is_empty():
		return                        # degenerate / self-intersecting: skip rather than spam engine errors
	var uvs := PackedVector2Array()
	uvs.resize(n)
	var ay := Vector2(-axis.y, axis.x)
	for i in n:
		var d := pts[i] - origin
		uvs[i] = Vector2(100.0 + d.dot(axis) * 0.01, d.dot(ay) * 0.01)
	var col := Color(clampf(tone, 0.0, 1.0), fposmod(seed_v, 1.0), tint, 1.0 if opaque else clampf(alpha, 0.02, 0.98))
	ci.draw_colored_polygon(pts, col, uvs)

static func outline(ci: CanvasItem, pts: PackedVector2Array, w: float = 2.4, seed_v: float = 0.0, amp: float = 1.1,
		col: Color = GRAPHITE, closed: bool = true, double: bool = true) -> void:
	var n := pts.size()
	if n < 2:
		return
	var a := PackedVector2Array()
	a.resize(n + (1 if closed else 0))
	for i in n:
		a[i] = pts[i] + jit(i, seed_v, amp)
	if closed:
		a[n] = a[0]
	ci.draw_polyline(a, col, w, true)
	if double:
		var b := PackedVector2Array()
		b.resize(a.size())
		for i in n:
			b[i] = pts[i] + jit(i + 101, seed_v + 3.7, amp * 1.5)
		if closed:
			b[n] = b[0]
		ci.draw_polyline(b, Color(col.r, col.g, col.b, col.a * 0.5), w * 0.55, true)

## Complete shaded body part: base hatch, a shadow crescent on the side away from the light, outline.
static func part(ci: CanvasItem, pts: PackedVector2Array, tone: float, shade: float, seed_v: float, origin: Vector2, axis: Vector2,
		light: Vector2 = Vector2(-0.7, -0.7), shade_off: float = 14.0, line_w: float = 2.4, tint: float = 0.0, extra_alpha: float = 1.0) -> void:
	fill(ci, pts, tone, seed_v, origin, axis, true, 1.0, tint)
	if shade > 0.02:
		var shifted := translate_poly(pts, light * shade_off)
		var res := Geometry2D.clip_polygons(pts, shifted)
		for poly in res:
			if poly.size() >= 3:
				fill(ci, poly, shade, seed_v + 0.31, origin, axis, false, 0.85)
	outline(ci, pts, line_w, seed_v)

## A single wobbly graphite stroke.
static func stroke(ci: CanvasItem, a: Vector2, b: Vector2, w: float = 2.0, seed_v: float = 0.0, alpha: float = 0.9, amp: float = 1.2) -> void:
	var m := (a + b) * 0.5 + jit(7, seed_v, amp * 1.3)
	var pts := PackedVector2Array([a + jit(1, seed_v, amp), m, b + jit(3, seed_v, amp)])
	ci.draw_polyline(smooth(pts, 4, false), Color(GRAPHITE.r, GRAPHITE.g, GRAPHITE.b, alpha), w, true)

static func curve(ci: CanvasItem, ctrl: PackedVector2Array, w: float = 2.0, seed_v: float = 0.0, alpha: float = 0.9, amp: float = 0.8, col: Color = GRAPHITE) -> void:
	var pts := PackedVector2Array()
	for i in ctrl.size():
		pts.append(ctrl[i] + jit(i, seed_v, amp))
	ci.draw_polyline(smooth(pts, 4, false), Color(col.r, col.g, col.b, alpha), w, true)

## Short parallel hatch strokes inside a rotated box (used for hair, stubble, crowd, shading accents).
static func hatch_patch(ci: CanvasItem, center: Vector2, half: Vector2, ang: float, count: int, seed_v: float, w: float = 1.3, alpha: float = 0.7, col: Color = GRAPHITE) -> void:
	var segs := PackedVector2Array()
	var d := Vector2(cos(ang), sin(ang))
	var nrm := Vector2(-d.y, d.x)
	for i in count:
		var u := (float(i) + 0.5) / float(count) * 2.0 - 1.0
		var len_k := 0.55 + 0.45 * hash01(seed_v * 13.0 + float(i))
		var off := nrm * (u * half.y) + d * ((hash01(seed_v + float(i) * 3.1) - 0.5) * half.x * 0.5)
		var a := center + off - d * half.x * len_k
		var b := center + off + d * half.x * len_k
		segs.append(a + jit(i, seed_v, 0.7))
		segs.append(b + jit(i + 50, seed_v, 0.7))
	ci.draw_multiline(segs, Color(col.r, col.g, col.b, alpha), w, true)

static func dot_cloud(ci: CanvasItem, center: Vector2, rx: float, ry: float, count: int, seed_v: float, alpha: float = 0.6) -> void:
	for i in count:
		var a := hash01(seed_v + float(i) * 1.7) * TAU
		var r := sqrt(hash01(seed_v * 3.0 + float(i) * 2.3))
		var p := center + Vector2(cos(a) * rx * r, sin(a) * ry * r)
		ci.draw_circle(p, 0.9, Color(GRAPHITE.r, GRAPHITE.g, GRAPHITE.b, alpha))
