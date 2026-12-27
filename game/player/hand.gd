class_name MonsterHand
extends Node3D
## One robot hand: collides with the level, closes its fingers, grabs, smacks and throws gorillas.

const RADIUS := 0.09
const GRAB_RADIUS := 0.55
const PULL_RANGE := 6.0
const SMACK_SPEED := 3.2

@export var controller: XRController3D
@export var is_left := false
@export var model: PackedScene

var touching := false
var hit_now := false
var normal := Vector3.UP             ## of the surface last touched
var velocity := Vector3.ZERO       ## hand speed in the world, smoothed
var body_velocity := Vector3.ZERO  ## set by the player
var held: Gorilla
var grip := 0.0                    ## 0 to 1; read from the controller unless a test drives it
var test_grip := -1.0

var _last := Vector3.ZERO
var _smack_wait := 0.0
var _anim: AnimationPlayer
var _was_grip := false
var _sphere := SphereShape3D.new()
var _beam: MeshInstance3D

func _ready() -> void:
	top_level = true
	_sphere.radius = RADIUS
	var m := model.instantiate()
	add_child(m)
	# Palm model: fingers +Y, palm +Z, thumb +X (right) or -X (left). Grip pose: fingers -Y, thumb -Z.
	m.basis = Basis(Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(1, 0, 0)) if is_left else Basis(Vector3(0, 0, -1), Vector3(0, -1, 0), Vector3(-1, 0, 0))
	m.scale = Vector3.ONE * 1.3
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D   # bare metal is black with nothing to reflect
		mat.metallic = 0.25
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color(0.16, 0.18, 0.2)
	_anim = m.find_child("AnimationPlayer", true, false)
	_anim.play("grip")
	_anim.pause()
	_beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.012; c.bottom_radius = 0.012; c.height = 1.0; c.radial_segments = 6; c.rings = 0
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.3, 0.9, 1.0, 0.6)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c.material = bm
	_beam.mesh = c
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)
	global_position = controller.global_position
	_last = global_position

func target() -> Vector3:
	return controller.global_position

## Moves a hand-sized ball and reports where it ends up. Slides a little along what it hits.
func sweep(from: Vector3, motion: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sphere
	q.collision_mask = 1
	q.transform.origin = from
	q.motion = motion
	var f := space.cast_motion(q)
	if f[0] >= 1.0:
		return {hit = false, pos = from + motion}
	var pos := from + motion * f[0]
	q.motion = Vector3.ZERO
	q.transform.origin = from + motion * f[1]
	q.margin = 0.01
	var info := space.get_rest_info(q)
	if info:
		var n: Vector3 = info.normal
		normal = n
		var deep := RADIUS - (pos - (info.point as Vector3)).dot(n)
		if deep > 0.0: pos += n * deep
		var rest := (motion * (1.0 - f[0])).slide(n) * 0.03
		q.transform.origin = pos
		q.motion = rest
		pos += rest * space.cast_motion(q)[0]
	return {hit = true, pos = pos}

func aim_dir() -> Vector3:
	return -global_basis.y.slerp(global_basis.z, 0.35).normalized()

## Called by the player after movement is settled.
func act(delta: float) -> void:
	global_basis = controller.global_basis.orthonormalized()
	var v := (global_position - _last) / delta
	velocity = velocity.lerp(v, 0.35)
	_last = global_position
	grip = test_grip if test_grip >= 0.0 else controller.get_float("grip")
	_anim.seek(lerpf(_anim.current_animation_position, clampf(grip, 0.0, 1.0), 0.4), true)
	var closed := grip > 0.6 if not _was_grip else grip > 0.35
	if closed and not _was_grip: _try_grab()
	if not closed and _was_grip: release()
	_was_grip = closed
	_smack_wait = maxf(0.0, _smack_wait - delta)
	if held:
		if not is_instance_valid(held): held = null
		else: held.follow_hand(self, delta)
	elif _smack_wait <= 0.0 and (velocity - body_velocity).length() > SMACK_SPEED:
		for g in _near(0.4):
			if g.smack((velocity - body_velocity), global_position):
				_smack_wait = 0.35
				buzz(0.9, 0.12)
				break
	_update_beam()

func _near(r: float) -> Array[Gorilla]:
	var out: Array[Gorilla] = []
	for g: Gorilla in get_tree().get_nodes_in_group("gorillas"):
		if g.centre().distance_to(global_position) < r + g.radius() and g.can_catch(): out.append(g)
	out.sort_custom(func(a: Gorilla, b: Gorilla) -> bool: return a.centre().distance_squared_to(global_position) < b.centre().distance_squared_to(global_position))
	return out

func _aimed() -> Gorilla:
	var best: Gorilla
	var score := 0.93
	for g: Gorilla in get_tree().get_nodes_in_group("gorillas"):
		var d := g.centre() - global_position
		if not g.can_catch() or d.length() > PULL_RANGE: continue
		var s := d.normalized().dot(aim_dir())
		if s > score:
			var q := PhysicsRayQueryParameters3D.create(global_position, g.centre(), 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): best = g; score = s
	return best

func _try_grab() -> void:
	if touching: return
	var near := _near(GRAB_RADIUS - 0.3)
	var g: Gorilla = near[0] if near else _aimed()
	if g and g.catch_by(self):
		held = g
		buzz(0.7, 0.15)

func release() -> void:
	if held and is_instance_valid(held): held.throw(velocity * 1.5)
	held = null

func _update_beam() -> void:
	var far := held and held.centre().distance_to(global_position) > 0.8
	_beam.visible = far
	if far:
		var d := held.centre() - global_position
		var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		_beam.global_transform = Transform3D(Basis.looking_at(d, up) * Basis(Vector3.RIGHT, PI / 2), global_position + d / 2).scaled_local(Vector3(1, d.length(), 1))

func buzz(strength: float, time: float) -> void:
	controller.trigger_haptic_pulse("haptic", 0.0, strength, time, 0.0)
