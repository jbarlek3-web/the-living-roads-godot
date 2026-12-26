extends Node3D
# Realistic 3D presentation layer. Simulation state is owned by GameState/core;
# this scene only renders snapshots and forwards player commands.

const HUBS := {
	"northern_living_place": Vector3(0, 0, -150),
	"mesoamerican_crossroads": Vector3(-45, 0, 0),
	"andean_roads": Vector3(35, 0, 150),
}
const TerrainCost = preload("res://scripts/core/terrain_cost.gd")
const ObjectiveState = preload("res://scripts/core/objective_state.gd")
const Minimap = preload("res://scripts/presentation/minimap.gd")
const PROP_DIR := "res://assets/polyfork/"
const HUB_FILES := {
	"northern_living_place": "res://assets/blender/hub_northern.glb",
	"mesoamerican_crossroads": "res://assets/blender/hub_mesoamerican.glb",
	"andean_roads": "res://assets/blender/hub_andean.glb",
}

var curve: Curve3D
var traveler: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var env: WorldEnvironment
var rain: GPUParticles3D
var snow: GPUParticles3D
var dust: GPUParticles3D
var cam_yaw := PI # camera north of player, looking south down the road
var cam_pitch := 0.48
var cam_dist := 15.0
var cam_target := Vector3.ZERO
var dragging := false
var day_t := 0.38 # golden morning
var sim_timer := 0.0
var display_progress := 0.0
var status_label: Label
var journal: RichTextLabel
var route_box: VBoxContainer
var title_label: Label
var rng := RandomNumberGenerator.new()
var ambience: AudioStreamPlayer
# --- playable prototype state ---
var baked_points: PackedVector3Array = PackedVector3Array()
var player: CharacterBody3D
var player_shape: CollisionShape3D
var objective = ObjectiveState.new()
var caches: Array = [] # {id, pos, node, marker, label}
var stations: Array = [] # {hub, kind, pos, label}
var stamina := 100.0
var sprint_latched_off := false
var stamina_regen_delay := 0.0
var fatigue_acc := 0.0
var climb_acc := 0.0
var exertion_points := 0
var prev_player_y := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var heading := Vector3(0, 0, 1)
var walk_cycle := 0.0
var was_fast_traveling := false
var dwell_hub := ""
var dwell_time := 0.0
var counted_hub := ""
var bound_hint_shown := false
var leg_costs: Dictionary = {} # "northern_living_place>mesoamerican_crossroads" -> {dist, climb, descent}
var objective_label: Label
var prompt_label: Label
var prompt_panel: PanelContainer
var stamina_bar: ProgressBar
var cost_label: Label
var minimap: Control
var minimap_timer := 0.0

func _ready() -> void:
	rng.seed = 12345
	_build_curve()
	baked_points = curve.get_baked_points()
	_build_environment()
	_build_terrain()
	_build_road()
	_build_river()
	_build_vegetation()
	_build_hubs()
	_build_traveler()
	_build_props_stations_caches()
	_build_particles()
	_build_hud()
	_compute_leg_costs()
	_update_objective_hud()
	print("PROTOTYPE hubs 3 caches %d stations %d road_baked %d leg_costs %s" % [caches.size(), stations.size(), baked_points.size(), str(leg_costs)])
	ambience = AudioStreamPlayer.new()
	ambience.volume_db = -16.0
	add_child(ambience)
	GameState.state_changed.connect(_on_state)
	GameState.event_recorded.connect(_on_event)
	_on_state(GameState.current_state)
	_add_journal("Welcome to the Living Roads. You are on foot at the Northern Living Place.")
	_add_journal("Objective: collect 3 provision caches along the road south, reach the Crossroads, then the Andean Roads.")
	_add_journal(_route_cost_text("northern_living_place", "mesoamerican_crossroads"))
	var args := OS.get_cmdline_user_args()
	if "--auto-travel" in args:
		GameState.execute_travel_command(&"n_to_m")
	for a in args:
		if a.begins_with("--place="):
			_apply_place(a.trim_prefix("--place="))
	for a in args:
		if a.begins_with("--shot="):
			_take_shot(a.trim_prefix("--shot="))
		if a.begins_with("--weather="):
			GameState.current_state.weather = StringName(a.trim_prefix("--weather="))
			_apply_weather(GameState.current_state)
		if a.begins_with("--at="):
			var loc := a.trim_prefix("--at=")
			GameState.current_state.current_location_id = StringName(loc)
			_teleport_player(_hub_spawn(loc))
			_on_state(GameState.current_state)

func _build_curve() -> void:
	curve = Curve3D.new()
	var pts := [HUBS["northern_living_place"], Vector3(18, 0, -105), Vector3(-8, 0, -55),
		HUBS["mesoamerican_crossroads"], Vector3(-5, 0, 55), Vector3(28, 0, 105), HUBS["andean_roads"]]
	for i in pts.size():
		var p: Vector3 = pts[i]
		var prev: Vector3 = pts[maxi(0, i - 1)]
		var nxt: Vector3 = pts[mini(pts.size() - 1, i + 1)]
		var tangent := (nxt - prev) * 0.22
		curve.add_point(Vector3(p.x, 0, p.z), -tangent, tangent)
	curve.bake_interval = 2.0

func height_at(x: float, z: float) -> float:
	var h := 2.2 * sin(x * 0.018) * cos(z * 0.015) + 1.4 * sin((x + z) * 0.03)
	# Andean highlands rise to the south/east; northern shore dips.
	var south := clampf((z - 60.0) / 140.0, 0.0, 1.0)
	h += south * south * (16.0 + 7.0 * sin(x * 0.04))
	h += clampf((absf(x) - 90.0) / 90.0, 0.0, 1.0) * 10.0
	h -= clampf((-z - 150.0) / 60.0, 0.0, 1.0) * 3.0
	# Flatten near road + hubs so buildings/traveler sit cleanly.
	var d := _dist_to_road(x, z)
	var flat := lerpf(0.0, 1.0, clampf((d - 7.0) / 26.0, 0.0, 1.0))
	# Smooth plateau (design-spec cliff fix): hard z-bands made a 2 m step and
	# an 11 m cliff on the road; smoothstep keeps hub centers at 0/2/13 m with
	# max road grade ~0.22 on the southern climb.
	var hub_h := 2.0 * smoothstep(-85.0, -35.0, z) + 11.0 * smoothstep(65.0, 115.0, z)
	return lerpf(hub_h, h, flat)

func _dist_to_road(x: float, z: float) -> float:
	var best := 1e9
	for p in baked_points:
		var dd := Vector2(x - p.x, z - p.z).length()
		if dd < best: best = dd
	return best

func _mat(tex: String, tint := Color.WHITE, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(tex):
		m.albedo_texture = load(tex)
		m.uv1_scale = Vector3(28, 28, 28)
	m.albedo_color = tint
	m.roughness = rough
	return m

func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.24, 0.42, 0.68)
	psm.sky_horizon_color = Color(0.86, 0.78, 0.64)
	psm.ground_bottom_color = Color(0.16, 0.18, 0.14)
	psm.ground_horizon_color = Color(0.72, 0.66, 0.54)
	psm.sun_angle_max = 18.0
	sky.sky_material = psm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.fog_enabled = true
	e.fog_light_color = Color(0.78, 0.76, 0.70)
	e.fog_density = 0.0016
	e.glow_enabled = true
	e.glow_intensity = 0.35
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 420.0
	sun.light_energy = 2.6
	sun.light_color = Color(1.0, 0.88, 0.72)
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 52.0
	camera.far = 900.0
	add_child(camera)
	_apply_day()

func _apply_day() -> void:
	var ang := lerpf(-0.25, PI + 0.25, day_t)
	sun.rotation = Vector3(-maxf(0.18, sin(ang)) * 1.05, -0.7 + day_t * 1.4, 0)
	var warm := clampf(1.0 - absf(day_t - 0.5) * 1.6, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.72 + 0.24 * warm, 0.52 + 0.38 * warm)
	sun.light_energy = 1.2 + 1.7 * sin(clampf(ang, 0.0, PI))

func _build_terrain() -> void:
	var size := 460.0
	var n := 110
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in n:
		for ix in n:
			var x0 := -size / 2 + size * ix / n
			var x1 := -size / 2 + size * (ix + 1) / n
			var z0 := -size / 2 + size * iz / n
			var z1 := -size / 2 + size * (iz + 1) / n
			_quad(st, x0, z0, x1, z1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat("res://assets/textures/grass.png")
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	add_child(mi)
	# Terrain collision: HeightMapShape3D sampled from the same height_at()
	# grid as the visual mesh (111x111 verts, 460 m), so physics and visuals
	# cannot drift apart. Cell size via shape-node scale.
	var body := StaticBody3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = n + 1
	shape.map_depth = n + 1
	var data := PackedFloat32Array()
	data.resize((n + 1) * (n + 1))
	for iz in n + 1:
		for ix in n + 1:
			var x := -size / 2 + size * ix / n
			var z := -size / 2 + size * iz / n
			data[iz * (n + 1) + ix] = height_at(x, z)
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3(size / n, 1.0, size / n)
	body.add_child(cs)
	add_child(body)

func gradient_at(x: float, z: float) -> Vector2:
	# Central finite differences; eps 1.5 m is the effective cell size
	# (terrain-hydrology: slope depends on cell size — stated, not hidden).
	var e := 1.5
	return Vector2((height_at(x + e, z) - height_at(x - e, z)) / (2.0 * e),
		(height_at(x, z + e) - height_at(x, z - e)) / (2.0 * e))

func _add_static_box(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = pos
	body.rotation.y = yaw
	body.add_child(cs)
	add_child(body)

func _vcolor(x: float, z: float, h: float) -> Color:
	var north := Color(0.38, 0.58, 0.34)
	var mid := Color(0.72, 0.68, 0.42)
	var high := Color(0.58, 0.52, 0.46)
	var c := north.lerp(mid, clampf((z + 150.0) / 180.0, 0.0, 1.0))
	c = c.lerp(high, clampf((h - 8.0) / 16.0, 0.0, 1.0))
	if h > 24.0: c = c.lerp(Color(1.25, 1.25, 1.28), clampf((h - 24.0) / 8.0, 0.0, 1.0))
	return c

func _quad(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float) -> void:
	var pts := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for p in pts:
		var h := height_at(p.x, p.y)
		st.set_color(_vcolor(p.x, p.y, h))
		st.set_uv(Vector2(p.x, p.y) / 460.0)
		st.add_vertex(Vector3(p.x, h, p.y))

func _build_road() -> void:
	var baked := curve.get_baked_points()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := 2.25
	for i in baked.size() - 1:
		var a: Vector3 = baked[i]
		var b: Vector3 = baked[i + 1]
		var dir := (b - a).normalized()
		var side := Vector3(-dir.z, 0, dir.x) * width
		var quad := [a - side, a + side, b + side, a - side, b + side, b - side]
		var uvs := [Vector2(0, i * 0.35), Vector2(1, i * 0.35), Vector2(1, (i + 1) * 0.35),
			Vector2(0, i * 0.35), Vector2(1, (i + 1) * 0.35), Vector2(0, (i + 1) * 0.35)]
		for j in 6:
			var p: Vector3 = quad[j]
			st.set_uv(uvs[j])
			st.add_vertex(Vector3(p.x, height_at(p.x, p.z) + 0.24, p.z))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/dirt_road.png"):
		m.albedo_texture = load("res://assets/textures/dirt_road.png")
	m.albedo_color = Color(0.66, 0.52, 0.38)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.98
	mi.material_override = m
	add_child(mi)
	# Stone edging posts along road
	for i in range(0, baked.size(), 14):
		var p: Vector3 = baked[i]
		_add_box(Vector3(p.x + 3.4, height_at(p.x + 3.4, p.z) + 0.45, p.z), Vector3(0.35, 0.9, 0.35),
			Color(0.55, 0.53, 0.5), "res://assets/textures/stone.png")

func _build_river() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(460, 34)
	mi.mesh = pm
	mi.position = Vector3(0, -0.55, -196)
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/water.png"):
		m.albedo_texture = load("res://assets/textures/water.png")
		m.uv1_scale = Vector3(24, 3, 1)
	m.albedo_color = Color(0.75, 0.95, 1.05)
	m.metallic = 0.55
	m.roughness = 0.18
	mi.material_override = m
	add_child(mi)

func _add_box(pos: Vector3, size: Vector3, color: Color, tex := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	if tex != "" and ResourceLoader.exists(tex):
		m.albedo_texture = load(tex)
	m.albedo_color = color
	m.roughness = 0.9
	mi.material_override = m
	add_child(mi)
	return mi

func _multimesh(mesh: Mesh, mat: Material, transforms: Array) -> void:
	if transforms.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)

func _build_vegetation() -> void:
	var pine_t: Array = []
	var trunk_t: Array = []
	var leaf_t: Array = []
	var rock_t: Array = []
	for i in 900:
		var x := rng.randf_range(-215, 215)
		var z := rng.randf_range(-215, 215)
		if _dist_to_road(x, z) < 9.0: continue
		var near_hub := false
		for h in HUBS.values():
			if Vector2(x - h.x, z - h.z).length() < 24.0: near_hub = true
		if near_hub: continue
		var y := height_at(x, z)
		var s := rng.randf_range(0.75, 1.5)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.35), s))
		if z < -55 and rng.randf() < 0.88:
			pine_t.append(Transform3D(basis, Vector3(x, y + 3.4 * s, z)))
			trunk_t.append(Transform3D(basis, Vector3(x, y + 1.0 * s, z)))
		elif z < 85 and rng.randf() < 0.72:
			leaf_t.append(Transform3D(basis, Vector3(x, y + 3.0 * s, z)))
			trunk_t.append(Transform3D(basis, Vector3(x, y + 1.0 * s, z)))
		elif rng.randf() < 0.35:
			rock_t.append(Transform3D(basis.scaled(Vector3(1, 0.55, 1)), Vector3(x, y + 0.3, z)))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.15; cone.bottom_radius = 1.9; cone.height = 6.4; cone.radial_segments = 9
	_multimesh(cone, _mat("res://assets/textures/leaves.png", Color(0.42, 0.62, 0.42)), pine_t)
	var cone2 := CylinderMesh.new()
	cone2.top_radius = 0.08; cone2.bottom_radius = 1.25; cone2.height = 4.6; cone2.radial_segments = 9
	var pine_t2: Array = []
	for t in pine_t:
		pine_t2.append(Transform3D(t.basis, t.origin + Vector3(0, 2.6, 0)))
	_multimesh(cone2, _mat("res://assets/textures/leaves.png", Color(0.36, 0.56, 0.38)), pine_t2)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16; trunk.bottom_radius = 0.26; trunk.height = 2.4; trunk.radial_segments = 7
	_multimesh(trunk, _mat("", Color(0.36, 0.25, 0.17)), trunk_t)
	var blob := SphereMesh.new()
	blob.radius = 2.1; blob.height = 3.6; blob.radial_segments = 10; blob.rings = 6
	_multimesh(blob, _mat("res://assets/textures/leaves.png", Color(0.62, 0.85, 0.5)), leaf_t)
	var rock := SphereMesh.new()
	rock.radius = 1.15; rock.height = 1.7; rock.radial_segments = 8; rock.rings = 5
	_multimesh(rock, _mat("res://assets/textures/stone.png", Color(0.8, 0.8, 0.78)), rock_t)

func _build_hubs() -> void:
	for id in HUBS:
		var pos: Vector3 = HUBS[id]
		pos.y = height_at(pos.x, pos.z)
		var path: String = HUB_FILES[id]
		if ResourceLoader.exists(path):
			var scene: PackedScene = load(path)
			var inst := scene.instantiate()
			inst.position = pos
			inst.rotation.y = 0.0 # fixed so building colliders align
			add_child(inst)
		else:
			_fallback_hub(pos, id)
		# Approximate building colliders from the Blender hub layouts.
		var blocks: Array = {
			"northern_living_place": [[Vector3(-4.6, 0, -3.4), Vector3(6.5, 4.5, 5.5)]],
			"mesoamerican_crossroads": [[Vector3(-5.6, 0, -4.6), Vector3(6, 4.5, 5)],
				[Vector3(-6.2, 0, 3.6), Vector3(5.5, 4.5, 5)], [Vector3(5.8, 0, -4.4), Vector3(6, 4.5, 5)]],
			"andean_roads": [[Vector3(-5.2, 0, 1.8), Vector3(6, 4.5, 5.5)],
				[Vector3(5.4, 0, 1.4), Vector3(6, 4.5, 5.5)],
				[Vector3(9.8, 0, -11), Vector3(7, 12, 7)], [Vector3(-9.5, 0, -10.5), Vector3(7, 11, 7)]],
		}[id]
		for b in blocks:
			var bp: Vector3 = pos + b[0]
			bp.y = height_at(bp.x, bp.z) + b[1].y * 0.5
			_add_static_box(bp, b[1])
		var label := Label3D.new()
		label.text = ScenarioCatalog.region_label(id)
		label.font_size = 96
		label.pixel_size = 0.012
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(1, 0.96, 0.86)
		label.outline_size = 10
		label.position = pos + Vector3(0, 15, 0)
		add_child(label)
		var lamp := OmniLight3D.new()
		lamp.position = pos + Vector3(0, 4.5, 0)
		lamp.light_color = Color(1.0, 0.72, 0.42)
		lamp.light_energy = 1.1
		lamp.omni_range = 26.0
		add_child(lamp)

func _fallback_hub(pos: Vector3, id: String) -> void:
	var wall := Color(0.72, 0.6, 0.45) if id != "mesoamerican_crossroads" else Color(0.9, 0.84, 0.7)
	for i in 5:
		var off := Vector3(rng.randf_range(-11, 11), 0, rng.randf_range(-9, 9))
		if off.length() < 4.0: off.x += 6.0
		var p := pos + off
		p.y = height_at(p.x, p.z)
		_add_box(p + Vector3(0, 1.7, 0), Vector3(5.5, 3.4, 4.6), wall, "res://assets/textures/stone.png")
		var roof := _add_box(p + Vector3(0, 4.0, 0), Vector3(6.2, 0.5, 5.3), Color(0.42, 0.3, 0.2))
		roof.rotation.z = 0.16

func _hub_spawn(id: String) -> Vector3:
	var pos: Vector3 = HUBS[id]
	pos += Vector3(2.5, 0, 7.0)
	pos.y = height_at(pos.x, pos.z) + 0.2
	return pos

func _build_traveler() -> void:
	player = CharacterBody3D.new()
	player.floor_max_angle = deg_to_rad(50.0)
	player.floor_snap_length = 0.6
	player.safe_margin = 0.08
	player_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	player_shape.shape = capsule
	player_shape.position.y = 0.95
	player.add_child(player_shape)
	add_child(player)
	player.global_position = _hub_spawn("northern_living_place")
	prev_player_y = player.global_position.y
	cam_target = player.global_position + Vector3(0, 2.2, 0)
	traveler = Node3D.new()
	traveler.scale = Vector3.ONE * 1.08
	player.add_child(traveler)
	if ResourceLoader.exists("res://assets/blender/traveler.glb"):
		var inst = load("res://assets/blender/traveler.glb").instantiate()
		traveler.add_child(inst)
	else:
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new(); cap.radius = 0.34; cap.height = 1.55
		body.mesh = cap; body.position.y = 0.95
		body.material_override = _mat("", Color(0.48, 0.24, 0.16))
		traveler.add_child(body)
		var head := MeshInstance3D.new()
		var sph := SphereMesh.new(); sph.radius = 0.24; sph.height = 0.48
		head.mesh = sph; head.position.y = 1.92
		head.material_override = _mat("", Color(0.78, 0.58, 0.44))
		traveler.add_child(head)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.5, 1.4, 0.3)
	glow.light_color = Color(1.0, 0.7, 0.4)
	glow.light_energy = 0.7
	glow.omni_range = 7.0
	traveler.add_child(glow)

func _particles(amount: int, color: Color, vel: Vector3, size: float, gravity: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.6
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = vel.normalized()
	pm.initial_velocity_min = vel.length() * 0.8
	pm.initial_velocity_max = vel.length() * 1.2
	pm.gravity = gravity
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(45, 2, 45)
	pm.scale_min = size; pm.scale_max = size * 1.7
	pm.color = color
	p.process_material = pm
	var quad := QuadMesh.new(); quad.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = m
	p.draw_pass_1 = quad
	add_child(p)
	return p

func _build_particles() -> void:
	rain = _particles(1400, Color(0.75, 0.85, 1.0, 0.75), Vector3(2, -26, 0), 1.4, Vector3(0, -4, 0))
	snow = _particles(900, Color(1, 1, 1, 0.95), Vector3(1.2, -3.2, 0.6), 1.5, Vector3(0, -0.4, 0))
	dust = _particles(260, Color(0.95, 0.82, 0.55, 0.5), Vector3(2.4, 0.5, 0.8), 1.1, Vector3.ZERO)
	dust.emitting = true

func _apply_weather(state) -> void:
	var w := str(state.weather)
	rain.emitting = w in ["rain", "storm"]
	snow.emitting = w == "snow"
	dust.emitting = w == "clear"
	env.environment.fog_density = 0.0042 if w in ["storm", "rain"] else 0.0016
	sun.light_energy = 1.1 if w in ["storm", "rain"] else 2.6
	if ambience:
		var track := "rain" if w in ["rain", "storm"] else ("wind" if str(state.current_location_id) == "andean_roads" else "forest")
		var path := "res://assets/audio/" + track + ".wav"
		if ResourceLoader.exists(path) and (ambience.stream == null or ambience.stream.resource_path != path):
			var stream: AudioStreamWAV = load(path)
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
			ambience.stream = stream
			ambience.play()


# ---------------- Props, stations, caches ----------------
# Polyfork GLBs (CC BY 4.0, see CREDITS.md): real-world metres, pivot at
# ground, flat vertex colours. Small dressing only, scale 1.0, simple
# box collision sized from the scout's measured bounding boxes.
const PROP_COLLISION := {
	"trail-signpost-bd29a7": Vector3(0.5, 2.0, 0.5),
	"wooden-crate-e46521": Vector3(0.65, 0.65, 0.65),
	"wooden-barrel-ab50ca": Vector3(0.65, 0.9, 0.65),
	"stone-ring-campfire-8a0c6f": Vector3(1.5, 0.7, 1.5),
	"canvas-ridge-tent-f0df0d": Vector3(2.4, 1.5, 3.4),
	"market-stall-94937d": Vector3(2.0, 2.1, 1.2),
	"lantern-post-f47665": Vector3(0.45, 2.4, 0.45),
	"stone-cairn-a9bf48": Vector3(1.0, 1.35, 1.0),
}

func _place_prop(prop_id: String, pos: Vector3, yaw := 0.0, collide := true) -> Node3D:
	var path := PROP_DIR + prop_id + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("Missing prop " + path)
		return null
	var inst: Node3D = load(path).instantiate()
	inst.position = Vector3(pos.x, height_at(pos.x, pos.z), pos.z)
	inst.rotation.y = yaw
	add_child(inst)
	var anim := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim and anim.has_animation("tick"):
		anim.get_animation("tick").loop_mode = Animation.LOOP_LINEAR
		anim.play("tick")
	if collide and PROP_COLLISION.has(prop_id):
		var sz: Vector3 = PROP_COLLISION[prop_id]
		_add_static_box(inst.position + Vector3(0, sz.y * 0.5, 0), sz, yaw)
	return inst

func _station(hub: String, kind: String, offset: Vector3, prop_id: String, yaw: float, text: String) -> void:
	var base: Vector3 = HUBS[hub]
	var pos := base + offset
	_place_prop(prop_id, pos, yaw)
	if kind == "resupply":
		_place_prop("wooden-barrel-ab50ca", pos + Vector3(0.85, 0, 0.3), yaw + 0.4)
		_place_prop("wooden-crate-e46521", pos + Vector3(-0.2, 0, 0.75), yaw - 0.3)
	if kind == "rest":
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(pos.x, height_at(pos.x, pos.z) + 1.2, pos.z)
		lamp.light_color = Color(1.0, 0.62, 0.32)
		lamp.light_energy = 1.2
		lamp.omni_range = 9.0
		add_child(lamp)
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(1, 0.94, 0.8)
	label.outline_size = 8
	label.position = Vector3(pos.x, height_at(pos.x, pos.z) + 3.1, pos.z)
	add_child(label)
	stations.append({"hub": hub, "kind": kind,
		"pos": Vector3(pos.x, height_at(pos.x, pos.z), pos.z)})

func _build_props_stations_caches() -> void:
	# Interact stations: rest (campfire) / resupply (crates) / guide (signpost).
	_station("northern_living_place", "rest", Vector3(-6.5, 0, 4.5), "stone-ring-campfire-8a0c6f", 0.3, "Rest")
	_station("northern_living_place", "resupply", Vector3(6.5, 0, 3.0), "wooden-crate-e46521", 0.2, "Resupply")
	_station("northern_living_place", "guide", Vector3(5.5, 0, 11.5), "trail-signpost-bd29a7", 2.8, "Guide")
	_station("mesoamerican_crossroads", "rest", Vector3(7.5, 0, 4.5), "stone-ring-campfire-8a0c6f", 1.1, "Rest")
	_station("mesoamerican_crossroads", "resupply", Vector3(9.0, 0, -1.5), "wooden-crate-e46521", -0.4, "Resupply")
	_station("mesoamerican_crossroads", "guide", Vector3(-2.0, 0, 8.5), "trail-signpost-bd29a7", 0.4, "Guide")
	_station("andean_roads", "rest", Vector3(6.5, 0, 5.5), "stone-ring-campfire-8a0c6f", 2.0, "Rest")
	_station("andean_roads", "resupply", Vector3(-6.5, 0, 6.5), "wooden-crate-e46521", 0.7, "Resupply")
	_station("andean_roads", "guide", Vector3(0.5, 0, 9.5), "trail-signpost-bd29a7", 3.0, "Guide")
	# Dressing props.
	var n: Vector3 = HUBS["northern_living_place"]
	_place_prop("canvas-ridge-tent-f0df0d", n + Vector3(-9.5, 0, 7.5), 0.8)
	_place_prop("lantern-post-f47665", n + Vector3(-3.0, 0, 9.0), 0.0)
	var m: Vector3 = HUBS["mesoamerican_crossroads"]
	_place_prop("market-stall-94937d", m + Vector3(10.5, 0, -5.5), -0.5)
	_place_prop("lantern-post-f47665", m + Vector3(4.0, 0, 7.0), 0.0)
	var a: Vector3 = HUBS["andean_roads"]
	_place_prop("stone-cairn-a9bf48", a + Vector3(3.5, 0, 10.0), 0.4)
	_place_prop("lantern-post-f47665", a + Vector3(-3.5, 0, 9.0), 0.0)
	# Provision caches along the road (curve fractions per design spec).
	var defs := [[&"cache_north_road", 0.20, 5.0], [&"cache_crossroads", 0.46, -5.0],
		[&"cache_high_road", 0.75, 5.0]]
	for d in defs:
		var t: float = d[1]
		var p := curve.sample_baked(t * curve.get_baked_length())
		var ahead := curve.sample_baked(clampf(t + 0.01, 0, 1) * curve.get_baked_length())
		var dir := (ahead - p)
		dir.y = 0
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0, dir.x) * float(d[2])
		var pos := p + side
		pos.y = height_at(pos.x, pos.z)
		var node := Node3D.new()
		node.position = pos
		add_child(node)
		var crate := _place_prop("wooden-crate-e46521", pos, rng.randf() * TAU, false)
		var barrel := _place_prop("wooden-barrel-ab50ca", pos + Vector3(0.8, 0, 0.4), 0.3, false)
		var marker := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.32
		sph.height = 0.64
		marker.mesh = sph
		marker.position = Vector3(0, 1.9, 0)
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(1.0, 0.78, 0.25)
		mm.emission_enabled = true
		mm.emission = Color(1.0, 0.65, 0.15)
		mm.emission_energy_multiplier = 2.4
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		marker.material_override = mm
		node.add_child(marker)
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.14
		cyl.bottom_radius = 0.3
		cyl.height = 7.0
		beam.mesh = cyl
		beam.position = Vector3(0, 3.5, 0)
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(1.0, 0.8, 0.3, 0.28)
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.no_depth_test = false
		beam.material_override = bm
		node.add_child(beam)
		var glow := OmniLight3D.new()
		glow.position = Vector3(0, 1.6, 0)
		glow.light_color = Color(1.0, 0.75, 0.35)
		glow.light_energy = 0.9
		glow.omni_range = 8.0
		node.add_child(glow)
		var label := Label3D.new()
		label.text = "Provision cache"
		label.font_size = 44
		label.pixel_size = 0.006
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(1, 0.9, 0.65)
		label.outline_size = 8
		label.position = Vector3(0, 2.9, 0)
		node.add_child(label)
		caches.append({"id": d[0], "pos": pos, "node": node, "marker": marker,
			"props": [crate, barrel]})

func _compute_leg_costs() -> void:
	# Road-true distance + climb/descent integrated along baked points
	# (network-accessibility: never crow-flies). Split at the Crossroads.
	var meso: Vector3 = HUBS["mesoamerican_crossroads"]
	var split := 0
	var best := 1e18
	for i in baked_points.size():
		var dd := Vector2(baked_points[i].x - meso.x, baked_points[i].z - meso.z).length_squared()
		if dd < best:
			best = dd
			split = i
	leg_costs["northern_living_place>mesoamerican_crossroads"] = _integrate_leg(0, split)
	leg_costs["mesoamerican_crossroads>andean_roads"] = _integrate_leg(split, baked_points.size() - 1)

func _integrate_leg(i0: int, i1: int) -> Dictionary:
	var dist := 0.0
	var climb := 0.0
	var descent := 0.0
	for i in range(i0, i1):
		var a := baked_points[i]
		var b := baked_points[i + 1]
		dist += Vector2(b.x - a.x, b.z - a.z).length()
		var dh := height_at(b.x, b.z) - height_at(a.x, a.z)
		if dh > 0.0: climb += dh
		else: descent -= dh
	return {"dist": dist, "climb": climb, "descent": descent}

func _leg_key(from_id: String, to_id: String) -> String:
	var key := from_id + ">" + to_id
	if leg_costs.has(key):
		return key
	return to_id + ">" + from_id # reverse leg: same road, climb/descent swap

func _route_cost(from_id: String, to_id: String) -> Dictionary:
	var key := _leg_key(from_id, to_id)
	if not leg_costs.has(key):
		return {}
	var leg: Dictionary = leg_costs[key]
	var climb: float = leg.climb
	var descent: float = leg.descent
	if key != from_id + ">" + to_id:
		climb = leg.descent
		descent = leg.climb
	var st = GameState.current_state
	return TerrainCost.route_cost(leg.dist, climb, descent, str(st.weather), str(st.season))

func _route_cost_text(from_id: String, to_id: String) -> String:
	var c := _route_cost(from_id, to_id)
	if c.is_empty():
		return ""
	return "Route cost %.1f · %d m road · +%d m climb · weather ×%.2f — fictional-terrain estimate, not surveyed data." % [
		c.cost, int(round(c.distance_m)), int(round(c.climb_m)), c.weather_factor]

# ---------------- HUD ----------------
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0; panel.anchor_right = 1.0
	panel.anchor_top = 0.5; panel.anchor_bottom = 0.5
	panel.offset_left = -428; panel.offset_right = -20
	panel.offset_top = -350; panel.offset_bottom = 350
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.05, 0.82)
	style.corner_radius_top_left = 14; style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14; style.corner_radius_bottom_right = 14
	style.content_margin_left = 18; style.content_margin_right = 18
	style.content_margin_top = 16; style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	panel.add_child(vb)
	title_label = Label.new()
	title_label.text = "THE LIVING ROADS"
	title_label.add_theme_font_size_override("font_size", 27)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	vb.add_child(title_label)
	var sub := Label.new()
	sub.text = "WASD move · Shift sprint · Space jump\nE interact · M map · drag orbit · wheel zoom\nFictionalized gateways, generalized landscapes."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color(0.82, 0.8, 0.74))
	vb.add_child(sub)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 17)
	vb.add_child(status_label)
	cost_label = Label.new()
	cost_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cost_label.add_theme_font_size_override("font_size", 13)
	cost_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.72))
	vb.add_child(cost_label)
	route_box = VBoxContainer.new()
	route_box.add_theme_constant_override("separation", 7)
	vb.add_child(route_box)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 7); vb.add_child(row)
	_btn(row, "Rest", func(): GameState.rest())
	_btn(row, "Resupply", func(): GameState.resupply())
	_btn(row, "Ask Guide", func(): GameState.request_npc_proposal())
	var row2 := HBoxContainer.new(); row2.add_theme_constant_override("separation", 7); vb.add_child(row2)
	_btn(row2, "Save", func(): _save_game())
	_btn(row2, "Load", func(): _load_game())
	_btn(row2, "Reset", func(): _reset_prototype())
	journal = RichTextLabel.new()
	journal.custom_minimum_size = Vector2(368, 200)
	journal.scroll_following = true
	journal.add_theme_color_override("default_color", Color(0.92, 0.9, 0.84))
	vb.add_child(journal)
	# Objective panel, top-left.
	var opanel := PanelContainer.new()
	opanel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	opanel.offset_left = 16
	opanel.offset_top = 14
	opanel.offset_right = 492
	opanel.offset_bottom = 128
	var ostyle := StyleBoxFlat.new()
	ostyle.bg_color = Color(0.07, 0.06, 0.05, 0.82)
	ostyle.set_corner_radius_all(12)
	ostyle.content_margin_left = 14
	ostyle.content_margin_right = 14
	ostyle.content_margin_top = 10
	ostyle.content_margin_bottom = 10
	opanel.add_theme_stylebox_override("panel", ostyle)
	layer.add_child(opanel)
	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 6)
	opanel.add_child(ovb)
	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 17)
	objective_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	ovb.add_child(objective_label)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	ovb.add_child(srow)
	var slab := Label.new()
	slab.text = "Stamina"
	slab.add_theme_color_override("font_color", Color(0.85, 0.83, 0.76))
	srow.add_child(slab)
	stamina_bar = ProgressBar.new()
	stamina_bar.min_value = 0
	stamina_bar.max_value = 100
	stamina_bar.value = 100
	stamina_bar.show_percentage = false
	stamina_bar.custom_minimum_size = Vector2(300, 14)
	stamina_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(stamina_bar)
	# Minimap below the objective panel.
	minimap = Minimap.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.offset_left = 16
	minimap.offset_top = 138
	minimap.offset_right = 264
	minimap.offset_bottom = 386
	var rp := PackedVector2Array()
	for bp in baked_points:
		rp.append(Vector2(bp.x, bp.z))
	minimap.road_points = rp
	layer.add_child(minimap)
	# Interact prompt, bottom-center.
	prompt_panel = PanelContainer.new()
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.offset_left = -260
	prompt_panel.offset_right = 260
	prompt_panel.offset_top = -86
	prompt_panel.offset_bottom = -34
	prompt_panel.add_theme_stylebox_override("panel", ostyle)
	layer.add_child(prompt_panel)
	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 18)
	prompt_label.add_theme_color_override("font_color", Color(1, 0.95, 0.82))
	prompt_panel.add_child(prompt_label)
	prompt_panel.visible = false

func _btn(parent: Control, text: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(104, 38)
	b.pressed.connect(fn)
	parent.add_child(b)

func _add_journal(msg: String) -> void:
	if journal: journal.append_text(msg + "\n")

func _on_event(event) -> void:
	var msg := ""
	match str(event.kind):
		"travel_started": msg = "Journey started to %s." % ScenarioCatalog.region_label(event.payload.destination_id)
		"travel_progressed": msg = "On the road… %d/%d" % [event.payload.progress, event.payload.duration]
		"travel_completed": msg = "Arrived at %s!" % ScenarioCatalog.region_label(event.payload.destination_id)
		"travel_paused": msg = "Travel paused: conditions blocked the road."
		"command_rejected": msg = "Cannot travel: %s" % str(event.payload.reason).replace("_", " ")
		"npc_proposal": msg = "Guide: %s" % event.payload.display_copy
		"rested": msg = "Rested. Fatigue now %d." % event.payload.fatigue
		"resupplied": msg = "Resupplied. Provisions now %d." % event.payload.provisions
		"weather_changed": msg = "Weather turned %s (%s season)." % [event.payload.weather, event.payload.season]
		"cache_collected": msg = "Cache recovered. Provisions now %d." % event.payload.provisions
		"arrived_on_foot": msg = "Reached %s on foot." % ScenarioCatalog.region_label(event.payload.destination_id)
		"exerted": msg = "The climb tells. Fatigue now %d." % event.payload.fatigue
	if msg != "": _add_journal(msg)

func _on_state(state) -> void:
	if status_label == null: return
	var loc := ScenarioCatalog.region_label(state.current_location_id)
	var txt := "%s\nProvisions %d   Fatigue %d\nSeason %s · Weather %s · Day tick %d" % [
		loc, state.provisions, state.fatigue, str(state.season).capitalize(),
		str(state.weather).capitalize(), state.tick]
	if state.active_route_id != &"":
		var route = GameState.simulation.routes[state.active_route_id]
		txt += "\nTraveling to %s — %d/%d" % [ScenarioCatalog.region_label(route.destination_id),
			state.progress_ticks, route.duration_ticks]
	status_label.text = txt
	for c in route_box.get_children(): c.queue_free()
	if state.active_route_id == &"":
		for route in ScenarioCatalog.get_routes():
			if route.origin_id == state.current_location_id:
				var b := Button.new()
				var rc := _route_cost(str(route.origin_id), str(route.destination_id))
				b.add_theme_font_size_override("font_size", 15)
				b.text = "Fast-travel: %s (%d prov · cost %.1f)" % [ScenarioCatalog.region_label(route.destination_id), route.provision_cost, rc.get("cost", 0.0)]
				b.custom_minimum_size = Vector2(368, 42)
				var rid: StringName = route.route_id
				b.pressed.connect(func(): GameState.execute_travel_command(rid))
				route_box.add_child(b)
	_apply_weather(state)
	if cost_label:
		var nxt := _next_leg(state)
		cost_label.text = _route_cost_text(nxt[0], nxt[1]) if nxt.size() == 2 else ""
	_update_objective_hud()

func _next_leg(state) -> Array:
	match str(state.current_location_id):
		"northern_living_place": return ["northern_living_place", "mesoamerican_crossroads"]
		"mesoamerican_crossroads": return ["mesoamerican_crossroads", "andean_roads"]
		"andean_roads": return ["andean_roads", "mesoamerican_crossroads"]
	return []

func _update_objective_hud() -> void:
	if objective_label:
		objective_label.text = "Objective: " + objective.objective_text()
		if not objective.completed:
			objective_label.text += "  [%s]" % ObjectiveState.format_time(objective.elapsed_sec)

func _save_game() -> void:
	var ok := GameState.save_game()
	if ok:
		var f := FileAccess.open("user://living_roads_objective.json", FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(objective.to_dict()))
	_add_journal("Saved." if ok else "Save failed.")

func _load_game() -> void:
	if GameState.load_game():
		# Objective sidecar; absent in pre-prototype saves -> fresh objective,
		# core state still loads (graceful old-save compatibility).
		if FileAccess.file_exists("user://living_roads_objective.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("user://living_roads_objective.json"))
			if typeof(d) == TYPE_DICTIONARY:
				objective = ObjectiveState.from_dict(d)
				for c in caches:
					var taken: bool = objective.collected.has(c.id)
					c.node.visible = not taken
					for prop in c.props:
						if prop: prop.visible = not taken
		_teleport_player(_hub_spawn(str(GameState.current_state.current_location_id)))
		_add_journal("Loaded.")
		_update_objective_hud()
	else:
		_add_journal("No save found.")

func _reset_prototype() -> void:
	GameState.reset_scenario()
	objective = ObjectiveState.new()
	stamina = 100.0
	fatigue_acc = 0.0
	climb_acc = 0.0
	exertion_points = 0
	counted_hub = ""
	dwell_hub = ""
	for c in caches:
		c.node.visible = true
		for prop in c.props:
			if prop: prop.visible = true
	_teleport_player(_hub_spawn("northern_living_place"))
	cam_yaw = PI
	_add_journal("New journey. Collect the 3 caches and head south.")
	_update_objective_hud()

func _teleport_player(pos: Vector3) -> void:
	if player == null:
		return
	player.global_position = pos
	player.velocity = Vector3.ZERO
	prev_player_y = pos.y
	cam_target = pos + Vector3(0, 2.2, 0)

# ---------------- Loop / camera / player ----------------
func _process(delta: float) -> void:
	day_t = fmod(day_t + delta * 0.004, 1.0)
	_apply_day()
	var state = GameState.current_state
	if not objective.completed:
		objective.elapsed_sec += delta
	if state.active_route_id != &"":
		if not was_fast_traveling:
			was_fast_traveling = true
			player_shape.disabled = true
			_add_journal("Fast-traveling the road. Free-roam resumes on arrival.")
		sim_timer += delta
		if sim_timer >= 1.15:
			sim_timer = 0.0
			GameState.advance_time()
			state = GameState.current_state
		var target_t := _traveler_t(state)
		display_progress = lerpf(display_progress, target_t, clampf(delta * 1.6, 0.0, 1.0))
		var pos := curve.sample_baked(display_progress * curve.get_baked_length())
		pos.y = height_at(pos.x, pos.z) + 0.1
		player.global_position = pos
		var ahead := curve.sample_baked(clampf(display_progress + 0.01, 0, 1) * curve.get_baked_length())
		var dir := ahead - pos
		dir.y = 0
		if dir.length() > 0.01:
			heading = dir.normalized()
			player.rotation.y = lerp_angle(player.rotation.y, atan2(dir.x, dir.z), delta * 3.0)
		walk_cycle += delta * 9.0
		traveler.position.y = absf(sin(walk_cycle)) * 0.07
		cam_yaw += delta * 0.045
	elif was_fast_traveling:
		was_fast_traveling = false
		player_shape.disabled = false
		_teleport_player(_hub_spawn(str(state.current_location_id)))
		_reach_hub(str(state.current_location_id))
	# Camera follows the player in both modes.
	var focus := player.global_position + Vector3(0, 2.2, 0)
	cam_target = cam_target.lerp(focus, clampf(delta * 4.0, 0, 1))
	var off := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * cam_dist
	camera.position = cam_target + off
	# Keep the camera out of the terrain.
	var cam_floor := height_at(camera.position.x, camera.position.z) + 1.2
	if camera.position.y < cam_floor:
		camera.position.y = cam_floor
	camera.look_at(cam_target, Vector3.UP)
	for p in [rain, snow, dust]:
		p.position = player.global_position + Vector3(0, 26, 0)
	# Cache marker bob/pulse.
	for c in caches:
		if c.node.visible:
			c.marker.position.y = 1.9 + sin(Time.get_ticks_msec() * 0.003 + c.pos.x) * 0.18
	if state.active_route_id == &"":
		_check_caches_and_prompt()
		_check_hub_arrival(delta)
	if stamina_bar:
		stamina_bar.value = stamina
	_update_objective_hud()
	minimap_timer += delta
	if minimap and minimap.visible and minimap_timer >= 0.1:
		minimap_timer = 0.0
		_refresh_minimap()

func _refresh_minimap() -> void:
	var hub_defs := [["northern_living_place", "Northern", Color(0.0, 0.45, 0.70)],
		["mesoamerican_crossroads", "Crossroads", Color(0.90, 0.62, 0.0)],
		["andean_roads", "Andean", Color(0.84, 0.37, 0.0)]]
	var hs: Array = []
	for h in hub_defs:
		var hp: Vector3 = HUBS[h[0]]
		hs.append({"pos": Vector2(hp.x, hp.z), "label": h[1], "color": h[2],
			"current": str(GameState.current_state.current_location_id) == h[0]})
	minimap.hubs = hs
	var cs: Array = []
	for c in caches:
		cs.append({"pos": Vector2(c.pos.x, c.pos.z),
			"taken": objective.collected.has(c.id)})
	minimap.caches = cs
	minimap.player_pos = Vector2(player.global_position.x, player.global_position.z)
	minimap.player_dir = Vector2(heading.x, heading.z)

func _physics_process(delta: float) -> void:
	if player == null or GameState.current_state.active_route_id != &"":
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_fwd := -camera.global_transform.basis.z
	cam_fwd.y = 0
	cam_fwd = cam_fwd.normalized()
	var cam_right := camera.global_transform.basis.x
	cam_right.y = 0
	cam_right = cam_right.normalized()
	var wish := cam_right * input_dir.x + cam_fwd * (-input_dir.y)
	var moving := wish.length() > 0.05
	if moving:
		wish = wish.normalized()
	var grad := gradient_at(player.global_position.x, player.global_position.z)
	var grade := TerrainCost.grade_along(grad, Vector2(wish.x, wish.z)) if moving else 0.0
	# Stamina: gates sprint only, never walking (design spec).
	if stamina <= 0.0:
		sprint_latched_off = true
	elif stamina >= 15.0:
		sprint_latched_off = false
	var sprinting := moving and Input.is_action_pressed("sprint") and not sprint_latched_off and stamina > 0.0
	var drain := TerrainCost.stamina_drain(grade, sprinting) if moving else 0.0
	if drain > 0.0:
		stamina = maxf(0.0, stamina - drain * delta)
		stamina_regen_delay = 0.8
	else:
		stamina_regen_delay -= delta
		if stamina_regen_delay <= 0.0:
			stamina = minf(100.0, stamina + 16.0 * delta)
	var speed := 0.0
	if moving:
		if TerrainCost.is_blocked(grad, Vector2(wish.x, wish.z)):
			# Constraint, not a weight: cancel the uphill component, slide
			# along the contour so the player can always traverse out.
			var gdir := Vector3(grad.x, 0, grad.y).normalized()
			var lateral := wish - gdir * wish.dot(gdir)
			if lateral.length() > 0.15:
				wish = lateral.normalized()
				speed = TerrainCost.BASE_WALK_SPEED * 0.45
		else:
			speed = TerrainCost.move_speed(grad, Vector2(wish.x, wish.z), sprinting)
	var target_h := wish * speed
	var accel := 30.0 if player.is_on_floor() else 8.0
	player.velocity.x = move_toward(player.velocity.x, target_h.x, accel * delta)
	player.velocity.z = move_toward(player.velocity.z, target_h.z, accel * delta)
	if player.is_on_floor():
		coyote = 0.12
		if player.velocity.y < 0.0:
			player.velocity.y = -1.0
	else:
		coyote -= delta
		player.velocity.y -= 22.0 * delta
	jump_buffer -= delta
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.12
	if jump_buffer > 0.0 and coyote > 0.0:
		player.velocity.y = 7.5
		jump_buffer = 0.0
		coyote = 0.0
	player.move_and_slide()
	# World bounds: soft wall at the terrain edge.
	var pp := player.global_position
	var clamped := Vector3(clampf(pp.x, -220.0, 220.0), pp.y, clampf(pp.z, -220.0, 220.0))
	if clamped != pp:
		player.global_position = clamped
		if not bound_hint_shown:
			bound_hint_shown = true
			_add_journal("The road ends at the edge of the known map. Turn back.")
	if pp.y < height_at(pp.x, pp.z) - 6.0:
		_teleport_player(_hub_spawn(str(GameState.current_state.current_location_id)))
		_add_journal("You scramble back to the road.")
	# Heading, walk bob, exertion (climb-integrated, movement-trajectory style).
	var hvel := Vector3(player.velocity.x, 0, player.velocity.z)
	if hvel.length() > 0.4:
		heading = hvel.normalized()
		player.rotation.y = lerp_angle(player.rotation.y, atan2(heading.x, heading.z), delta * 12.0)
		if player.is_on_floor():
			walk_cycle += delta * hvel.length() * 1.6
			traveler.position.y = absf(sin(walk_cycle)) * 0.06
	else:
		traveler.position.y = lerpf(traveler.position.y, 0.0, delta * 8.0)
	var dh := player.global_position.y - prev_player_y
	prev_player_y = player.global_position.y
	if dh > 0.0 and player.is_on_floor():
		climb_acc += dh
	fatigue_acc += TerrainCost.fatigue_rate(grade, sprinting) * delta if moving else 0.0
	if (climb_acc >= 8.0 or fatigue_acc >= 1.0) and exertion_points < 9:
		climb_acc = 0.0
		fatigue_acc = 0.0
		exertion_points += 1
		GameState.apply_exertion(1)

func _nearest_cache(max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for c in caches:
		if objective.collected.has(c.id):
			continue
		var d := player.global_position.distance_to(c.pos)
		if d < best_d:
			best_d = d
			best = c
	return best

func _nearest_station(max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for st in stations:
		var d := player.global_position.distance_to(st.pos)
		if d < best_d:
			best_d = d
			best = st
	return best

func _check_caches_and_prompt() -> void:
	var near_cache := _nearest_cache(4.5)
	if not near_cache.is_empty() and player.global_position.distance_to(near_cache.pos) < 2.6:
		_collect_cache(near_cache)
		near_cache = {}
	var text := ""
	if not near_cache.is_empty():
		text = "[E] Collect provision cache (+2 provisions)"
	else:
		var st := _nearest_station(5.0)
		if not st.is_empty():
			match st.kind:
				"rest": text = "[E] Rest at the campfire (fatigue -6)"
				"resupply": text = "[E] Resupply from the crates (+8 provisions)"
				"guide": text = "[E] Ask the guide"
	prompt_panel.visible = text != ""
	prompt_label.text = text

func _collect_cache(c: Dictionary) -> void:
	if not objective.collect(c.id):
		return
	c.node.visible = false
	for prop in c.props:
		if prop: prop.visible = false
	GameState.collect_provisions(2)
	_add_journal("Cache recovered (%d/3)." % objective.cache_count())
	if objective.caches_done():
		_add_journal("All caches gathered. " + objective.objective_text())
	_update_objective_hud()

func _do_interact() -> void:
	if GameState.current_state.active_route_id != &"":
		return
	var c := _nearest_cache(4.5)
	if not c.is_empty():
		_collect_cache(c)
		return
	var st := _nearest_station(5.0)
	if st.is_empty():
		return
	match st.kind:
		"rest":
			GameState.rest()
			stamina = 100.0
		"resupply": GameState.resupply()
		"guide": GameState.request_npc_proposal()

func _check_hub_arrival(delta: float) -> void:
	var nearest := ""
	var nearest_d := 1e9
	for id in HUBS:
		var hp: Vector3 = HUBS[id]
		var d := Vector2(player.global_position.x - hp.x, player.global_position.z - hp.z).length()
		if d < nearest_d:
			nearest_d = d
			nearest = id
	if nearest_d < 18.0:
		if dwell_hub == nearest:
			dwell_time += delta
		else:
			dwell_hub = nearest
			dwell_time = 0.0
		if (nearest_d < 12.0 or dwell_time >= 3.0) and counted_hub != nearest:
			counted_hub = nearest
			_reach_hub(nearest)
	elif nearest_d > 24.0:
		dwell_hub = ""
		dwell_time = 0.0
		counted_hub = ""

func _reach_hub(hub_id: String) -> void:
	var was_completed: bool = objective.completed
	var first: bool = objective.reach_hub(StringName(hub_id))
	GameState.sync_location_on_foot(StringName(hub_id))
	if first and hub_id != "northern_living_place":
		_add_journal("Objective: " + objective.objective_text())
	if objective.completed and not was_completed:
		_add_journal("Journey complete — Northern → Crossroads → Andean in %s. Caches 3/3." % ObjectiveState.format_time(objective.completion_sec))
		_add_journal("Free-roam, fast-travel back, or Reset to run it again.")
	_update_objective_hud()

func _traveler_t(state) -> float:
	var anchors := {"northern_living_place": 0.0, "mesoamerican_crossroads": 0.5, "andean_roads": 1.0}
	if state.active_route_id == &"":
		return anchors.get(str(state.current_location_id), 0.0)
	var route = GameState.simulation.routes[state.active_route_id]
	var a: float = anchors.get(str(route.origin_id), 0.0)
	var b: float = anchors.get(str(route.destination_id), 0.0)
	return lerpf(a, b, clampf(float(state.progress_ticks) / float(route.duration_ticks), 0.0, 1.0))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_do_interact()
	elif event.is_action_pressed("toggle_minimap"):
		if minimap:
			minimap.visible = not minimap.visible
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_dist = clampf(cam_dist * 0.88, 7.0, 60.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_dist = clampf(cam_dist * 1.14, 7.0, 60.0)
	elif event is InputEventMouseMotion and dragging:
		cam_yaw -= event.relative.x * 0.005
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.004, 0.14, 1.15)

func _apply_place(place: String) -> void:
	# Screenshot / QA placements (also handy for debugging).
	match place:
		"northern", "spawn":
			_teleport_player(_hub_spawn("northern_living_place"))
			cam_yaw = PI
			cam_dist = 17.0
		"cache1":
			var c: Dictionary = caches[0]
			_teleport_player(c.pos + Vector3(2.5, 0.2, -4.5))
			cam_yaw = PI
			cam_dist = 15.0
		"crossroads":
			objective.collect(&"cache_north_road")
			objective.collect(&"cache_crossroads")
			for c in caches.slice(0, 2):
				c.node.visible = false
				for prop in c.props:
					if prop: prop.visible = false
			var st: Dictionary = stations[5] # crossroads guide signpost
			_teleport_player(st.pos + Vector3(1.5, 0.2, 3.5))
			objective.reach_hub(&"mesoamerican_crossroads")
			GameState.current_state.current_location_id = &"mesoamerican_crossroads"
			cam_yaw = PI
			cam_dist = 16.0
		"andean":
			for c in caches:
				objective.collect(c.id)
				c.node.visible = false
				for prop in c.props:
					if prop: prop.visible = false
			objective.elapsed_sec = 754.0
			objective.reach_hub(&"mesoamerican_crossroads")
			_teleport_player(_hub_spawn("andean_roads") + Vector3(0, 0, 4.0))
			GameState.current_state.current_location_id = &"andean_roads"
			_reach_hub("andean_roads")
			cam_yaw = 0.0
			cam_dist = 18.0
	_update_objective_hud()
	_on_state(GameState.current_state)

func _take_shot(name: String) -> void:
	await get_tree().create_timer(2.2).timeout
	cam_target = player.global_position + Vector3(0, 2.2, 0)
	_check_caches_and_prompt()
	_refresh_minimap()
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	img.save_png("res://screenshots/" + name + ".png")
	print("SHOT_SAVED ", name, " ", img.get_size(), " player=", player.global_position,
		" objective=", objective.objective_text())
	get_tree().quit()
