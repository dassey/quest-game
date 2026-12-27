class_name Gorilla
extends CharacterBody3D
## A gorilla that wanders, runs from the monster, and punches when it is cornered or brave.

enum { ROAM, FLEE, CHASE, ATTACK, HELD, THROWN, STUNNED }
const SEE := 6.5
const REACH := 1.55
const GRAVITY := 9.8
const RUN := 3.6

@export var look: PackedScene
@export var size := 0.62
@export var brave := false

var state := ROAM
var _anim: AnimationPlayer
var _model: Node3D
var _time := 0.0
var _wait := 0.0
var _goal := Vector3.ZERO
var _hit_done := false
var _spin := Vector3.ZERO
var _shadow: MeshInstance3D
var _stuck := 0.0
var _home := Vector3.ZERO
var _voice: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("gorillas")
	collision_layer = 2
	collision_mask = 1 | 2
	_model = look.instantiate()
	add_child(_model)
	_model.scale = Vector3.ONE * size
	_anim = _model.find_child("AnimationPlayer", true, false)
	for n in ["idle", "run", "held"]: _anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_anim.playback_default_blend_time = 0.15
	_anim.play("idle")
	_anim.seek(randf() * 2.0)
	var s := CollisionShape3D.new()
	var c := SphereShape3D.new()
	c.radius = radius()
	s.shape = c
	s.position.y = radius() + 0.02
	add_child(s)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 4.0
	add_child(_voice)
	_make_shadow()
	_home = global_position
	_pick_goal()

func radius() -> float: return 0.75 * size
func centre() -> Vector3: return global_position + global_basis.y * size * 1.0
func can_catch() -> bool: return state != HELD

func say(sound: String, pitch := 1.0) -> void:
	_voice.stream = load("res://game/sounds/%s.wav" % sound)
	_voice.pitch_scale = pitch * randf_range(0.9, 1.12)
	_voice.play()

func _physics_process(delta: float) -> void:
	_time += delta
	_wait = maxf(0.0, _wait - delta)
	match state:
		HELD: pass
		THROWN: _fly(delta)
		STUNNED:
			_fall(delta)
			velocity.x *= 0.9; velocity.z *= 0.9
			move_and_slide()
			if _time > 1.2: _go(CHASE if brave else FLEE)
		_: _think(delta)
	if global_position.y < -5.0:
		global_position = _home + Vector3.UP * 0.3
		_go(ROAM)
	_place_shadow()

func _go(s: int) -> void:
	state = s
	_time = 0.0
	match s:
		ROAM: _pick_goal()
		ATTACK:
			_hit_done = false
			_anim.play("attack")
			say("roar")
		STUNNED: _anim.play("idle")
		HELD: _anim.play("held", -1, 1.4)
		THROWN: _anim.play("held", -1, 2.2)

func _think(delta: float) -> void:
	var p: Monster = get_tree().get_first_node_in_group("player")
	var to := p.head() - global_position if p else Vector3(99, 0, 0)
	to.y = 0.0
	var near := to.length()
	var speed := 0.0
	var dir := Vector3.ZERO
	match state:
		ROAM:
			if near < SEE: _go(CHASE if brave else FLEE)
			elif _time < 6.0 and global_position.distance_to(_goal) > 0.6: dir = _goal - global_position; speed = RUN * 0.45
			elif _time > 8.0: _go(ROAM)
			elif _wait <= 0.0 and randf() < 0.004:
				_anim.play("chest_beat"); say("hoot"); _wait = 4.0
		FLEE:
			dir = -to; speed = RUN
			if near > SEE + 2.5: _go(ROAM)
		CHASE:
			dir = to; speed = RUN * 0.8
			if near > SEE + 4.0: _go(ROAM)
		ATTACK:
			_turn(to, delta * 2.0)
			if _time > 0.42 and not _hit_done:
				_hit_done = true
				if near < REACH + 0.5 and p.head().y - global_position.y < 2.2: p.hurt(global_position); say("thud")
			if _time > 0.9: _wait = randf_range(1.0, 2.0); _go(CHASE if brave else FLEE)
	if state in [FLEE, CHASE] and near < REACH and _wait <= 0.0 and (brave or _stuck > 0.25): _go(ATTACK)
	if state == CHASE and near < REACH * 0.8: speed = 0.0
	if speed > 0.0:
		dir.y = 0.0
		dir = _steer(dir.normalized())
		_turn(dir, delta)
		velocity.x = move_toward(velocity.x, dir.x * speed, 14.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * speed, 14.0 * delta)
		if _anim.current_animation != "run": _anim.play("run")
		_anim.speed_scale = clampf(speed / RUN * 1.25, 0.7, 1.4)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		_anim.speed_scale = 1.0
		if state != ATTACK and _anim.current_animation != "idle" and (_anim.current_animation != "chest_beat" or not _anim.is_playing()): _anim.play("idle")
	_fall(delta)
	move_and_slide()
	var flat := Vector2(velocity.x, velocity.z).length()
	_stuck = _stuck + delta if speed > 0.0 and flat < speed * 0.35 else maxf(0.0, _stuck - delta)
	if _stuck > 1.2 and is_on_floor(): velocity.y = 4.6; _stuck = 0.0   # hop over whatever is in the way

func _fall(delta: float) -> void:
	velocity.y = -0.5 if is_on_floor() and velocity.y <= 0.0 else velocity.y - GRAVITY * delta

func _turn(dir: Vector3, delta: float) -> void:
	if dir.length_squared() > 0.001: rotation = Vector3(0, lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, 9.0 * delta)), 0)

## Looks along a fan of directions and takes the clearest one close to where it wants to go.
func _steer(want: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * radius()
	var best := want
	var top := -99.0
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
		var d := want.rotated(Vector3.UP, a)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 2.2, 1))
		var free: float = 2.2 if hit.is_empty() else from.distance_to(hit.position)
		var s := free * 1.4 - absf(a) + (0.35 if d.dot(global_basis.z) > 0.6 else 0.0)
		if s > top: top = s; best = d
	return best

func _pick_goal() -> void:
	_goal = _home + Vector3(randf_range(-4, 4), 0, randf_range(-3, 3))

# ---- being caught, thrown and smacked
func catch_by(hand: MonsterHand) -> bool:
	if not can_catch(): return false
	_go(HELD)
	collision_layer = 0
	velocity = Vector3.ZERO
	say("hoot", 1.25)
	var p: Monster = get_tree().get_first_node_in_group("player")
	if p: p.caught += 1; get_tree().call_group("scoreboard", "show_caught", p.caught)
	return true

func follow_hand(hand: MonsterHand, delta: float) -> void:
	var want := hand.global_position + hand.aim_dir() * 0.45
	var at := centre().lerp(want, minf(1.0, 14.0 * delta))
	if at.distance_to(want) < 0.25: at = want
	var face := -hand.aim_dir()
	rotation = Vector3(0, atan2(face.x, face.z), 0)
	global_position = at - global_basis.y * size

func throw(v: Vector3) -> void:
	_go(THROWN)
	collision_layer = 2
	velocity = v.limit_length(16.0)
	_spin = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * minf(v.length(), 8.0)
	if v.length() > 3.0: say("roar", 1.3)

func smack(v: Vector3, at: Vector3) -> bool:
	if state in [HELD, THROWN]: return false
	Cheese.splash(self, at, (centre() - at).normalized(), 7)
	throw(v.limit_length(7.0) * 0.8 + Vector3.UP * 2.2)
	say("splat")
	return true

func _fly(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	var c0 := centre()
	global_basis = (Basis.from_euler(_spin * delta) * global_basis).orthonormalized()
	global_position += c0 - centre()
	var c := move_and_collide(velocity * delta)
	if c:
		var n := c.get_normal()
		var force := -velocity.dot(n)
		if force > 3.0:
			Cheese.splat(get_parent(), c.get_position(), n, clampf(force / 8.0, 0.5, 1.4))
			Cheese.splash(self, c.get_position(), n, 6)
			say("splat")
		var other := c.get_collider()
		if other is Gorilla and force > 3.0 and other.state not in [HELD, THROWN]: other.throw(-n * force * 0.6 + Vector3.UP * 2.0)
		velocity = velocity.slide(n) * 0.85 + n * maxf(force, 0.0) * 0.35
		_spin *= 0.4
	if _time > 0.3 and velocity.length() < 0.9 and c or _time > 5.0:
		rotation = Vector3(0, rotation.y, 0)
		_go(STUNNED)

func _make_shadow() -> void:
	_shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size * 2.3
	q.orientation = PlaneMesh.FACE_Y
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0, 0, 0, 0.75)); g.gradient.set_color(1, Color(0, 0, 0, 0))
	g.width = 64; g.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = g
	q.material = m
	_shadow.mesh = q
	_shadow.top_level = true
	add_child(_shadow)

func _place_shadow() -> void:
	var from := centre()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1))
	_shadow.visible = not hit.is_empty() and hit.normal.y > 0.7
	if _shadow.visible: _shadow.global_position = hit.position + Vector3.UP * 0.015
