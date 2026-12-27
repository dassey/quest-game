class_name Cheese
## Melted cheese: splats that stick, sag and fade, plus flying blobs.

const MAX_SPLATS := 36
static var _meshes: Array[Mesh] = []
static var _blob: Mesh
static var _splats: Array[MeshInstance3D] = []

static func _load() -> void:
	if _meshes: return
	var s := (load("res://game/models/cheese.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var mat := m.mesh.surface_get_material(0) as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = Color(0.35, 0.13, 0.0)
		if m.name.begins_with("blob"): _blob = m.mesh
		else: _meshes.append(m.mesh)
	s.free()

static func splat(parent: Node, at: Vector3, normal: Vector3, size: float) -> void:
	_load()
	var m := MeshInstance3D.new()
	m.mesh = _meshes.pick_random()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	var wall := absf(normal.y) < 0.6
	var side := Vector3.UP if wall else Vector3.RIGHT      # on walls, keep "down" down so it can drip
	var x := side.cross(normal).normalized()
	var turn := 0.0 if wall else randf() * TAU
	var b := Basis(x, normal, x.cross(normal)).rotated(normal, turn)
	m.global_transform = Transform3D(b, at + normal * 0.004)
	m.scale = Vector3.ONE * 0.05
	var full := Vector3(size, size, size)
	var t := m.create_tween()
	t.tween_property(m, "scale", full, 0.12).set_ease(Tween.EASE_OUT)
	if wall:
		t.tween_property(m, "scale", full * Vector3(0.95, 0.8, 1.5), 7.0)
		t.parallel().tween_property(m, "global_position", m.global_position + Vector3.DOWN * size * 0.25, 7.0)
	t.tween_interval(25.0)
	t.tween_property(m, "scale", full * 0.01, 1.0)
	t.tween_callback(m.queue_free)
	_splats = _splats.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	_splats.append(m)
	if _splats.size() > MAX_SPLATS: (_splats.pop_front() as Node).queue_free()

static func splash(from: Node3D, at: Vector3, dir: Vector3, amount: int) -> void:
	_load()
	var p := CPUParticles3D.new()
	p.mesh = _blob
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.9
	p.direction = dir
	p.spread = 55.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.7
	from.get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
