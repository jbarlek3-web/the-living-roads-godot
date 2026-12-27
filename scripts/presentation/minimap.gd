extends Control
# Cartographic minimap (cartography-geoviz): one message — where am I on the
# road; north up (-Z) with explicit north arrow; 50 m scale bar; legend;
# Okabe-Ito colorblind-safe palette, shape+color coding (diamonds vs circles
# vs triangle), muted parchment basemap so thematic symbols win.
# Fictional terrain: world metres on invented land, not a surveyed map.

var road_points: PackedVector2Array = PackedVector2Array() # world XZ
var hubs: Array = [] # {pos: Vector2, label: String, color: Color, current: bool}
var caches: Array = [] # {pos: Vector2, taken: bool}
var markers: Array = [] # {pos, shape: diamond|square|star|check|triangle, color, taken}
var player_pos := Vector2.ZERO
var player_dir := Vector2(0, 1) # world XZ heading
var world_extent := 235.0
var pulse := 0.0

const COL_BG := Color(0.91, 0.86, 0.75, 0.92) # parchment #E8DCC0
const COL_CASING := Color(0.29, 0.21, 0.13) # #4A3520
const COL_ROAD := Color(0.79, 0.66, 0.42) # #C9A86A
const COL_CACHE := Color(0.80, 0.47, 0.65) # Okabe-Ito pink #CC79A7
const COL_TAKEN := Color(0.55, 0.52, 0.48)
const COL_TEXT := Color(0.16, 0.13, 0.09) # #2A2018

func _to_map(p: Vector2) -> Vector2:
	var s := minf(size.x, size.y) / (world_extent * 2.0)
	return size * 0.5 + Vector2(p.x, p.y) * s # north (-Z) up

func _process(delta: float) -> void:
	pulse += delta
	if visible:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COL_BG)
	draw_rect(Rect2(Vector2.ZERO, size), COL_CASING, false, 2.0)
	var font := get_theme_default_font()
	if road_points.size() > 1:
		var pts := PackedVector2Array()
		for p in road_points:
			pts.append(_to_map(p))
		draw_polyline(pts, COL_CASING, 5.0, true)
		draw_polyline(pts, COL_ROAD, 3.0, true)
	var alpha := 0.75 + 0.25 * sin(pulse * TAU / 1.2)
	for c in caches:
		var m := _to_map(c.pos)
		var d := 6.0
		var diamond := PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0),
			m + Vector2(0, d), m + Vector2(-d, 0), m + Vector2(0, -d)])
		if c.taken:
			draw_polyline(diamond, COL_TAKEN, 1.8, true)
		else:
			var col := COL_CACHE
			col.a = alpha
			draw_colored_polygon(diamond, col)
			draw_polyline(diamond, Color.WHITE, 1.2, true)
	for mk in markers:
		_draw_marker(mk, alpha)
	for h in hubs:
		var m := _to_map(h.pos)
		if h.get("current", false):
			draw_circle(m, 9.0, COL_TEXT, false, 2.0)
		draw_circle(m, 6.0, h.color)
		draw_circle(m, 6.0, Color.WHITE, false, 2.0)
		var label: String = h.label
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var lp := m + Vector2(-tw * 0.5, -11)
		lp.x = clampf(lp.x, 3.0, size.x - tw - 3.0)
		lp.y = clampf(lp.y, 12.0, size.y - 20.0)
		draw_string(font, lp + Vector2(1, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_BG)
		draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_TEXT)
	# Player: black triangle rotated to heading, white outline.
	var pm := _to_map(player_pos)
	var dir := player_dir.normalized()
	if dir.length() < 0.1:
		dir = Vector2(0, 1)
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([pm + dir * 9.0, pm - dir * 6.0 + side * 5.5,
		pm - dir * 6.0 - side * 5.5, pm + dir * 9.0])
	draw_colored_polygon(tri, Color.BLACK)
	draw_polyline(tri, Color.WHITE, 1.6, true)
	# North arrow.
	var n0 := Vector2(size.x - 15, 24)
	draw_colored_polygon(PackedVector2Array([n0 + Vector2(0, -11), n0 + Vector2(5, 4), n0 + Vector2(-5, 4)]), COL_TEXT)
	draw_string(font, n0 + Vector2(-4, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_TEXT)
	# Scale bar: 50 m in two 25 m segments.
	var s := minf(size.x, size.y) / (world_extent * 2.0)
	var seg := 25.0 * s
	var b0 := Vector2(10, size.y - 24)
	draw_rect(Rect2(b0, Vector2(seg, 4)), COL_TEXT)
	draw_rect(Rect2(b0 + Vector2(seg, 0), Vector2(seg, 4)), Color.WHITE)
	draw_rect(Rect2(b0, Vector2(seg * 2, 4)), COL_TEXT, false, 1.0)
	draw_string(font, b0 + Vector2(seg * 2 + 5, 5), "50 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_TEXT)
	draw_string(font, Vector2(8, size.y - 6), "◆ cache ■ bundle ★ quest ✓ view ● hub ▲ you",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_TEXT)


func _draw_marker(mk: Dictionary, alpha: float) -> void:
	var m := _to_map(mk.pos)
	var col: Color = mk.get("color", COL_CACHE)
	if mk.get("taken", false):
		col = COL_TAKEN
	else:
		col.a = alpha
	match str(mk.get("shape", "diamond")):
		"square":
			draw_rect(Rect2(m - Vector2(5, 5), Vector2(10, 10)), col)
			draw_rect(Rect2(m - Vector2(5, 5), Vector2(10, 10)), Color.WHITE, false, 1.2)
		"star":
			var pts := PackedVector2Array()
			for i in 11:
				var ang := -PI / 2.0 + i * PI / 5.0
				var r := 8.0 if i % 2 == 0 else 3.4
				pts.append(m + Vector2(cos(ang), sin(ang)) * r)
			draw_colored_polygon(pts, col)
			draw_polyline(pts, Color.WHITE, 1.2, true)
		"check":
			draw_polyline(PackedVector2Array([m + Vector2(-6, 0), m + Vector2(-2, 5),
				m + Vector2(7, -6)]), col, 2.6, true)
		"triangle":
			var tri := PackedVector2Array([m + Vector2(0, -7), m + Vector2(6, 5),
				m + Vector2(-6, 5), m + Vector2(0, -7)])
			draw_colored_polygon(tri, col)
			draw_polyline(tri, Color.WHITE, 1.2, true)
		_:
			var d := 6.0
			var diamond := PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0),
				m + Vector2(0, d), m + Vector2(-d, 0), m + Vector2(0, -d)])
			draw_colored_polygon(diamond, col)
			draw_polyline(diamond, Color.WHITE, 1.2, true)
