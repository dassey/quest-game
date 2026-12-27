class_name Monster
extends CharacterBody3D
## The player. Arm movement follows the approach of Another Axiom's GorillaLocomotion (MIT):
## a hand that hits something stays put, and the body moves by however far the hand should have gone.

const JUMP_MULTIPLIER := 1.15
const MAX_JUMP_SPEED := 6.5
const VELOCITY_LIMIT := 0.45
const HISTORY := 9
const UNSTICK := 1.4
const GRAVITY := 9.8
const HEALTH := 6

@onready var origin: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var shape: CollisionShape3D = $Shape
@onready var left: MonsterHand = $LeftHand
@onready var right: MonsterHand = $RightHand
@onready var fade: MeshInstance3D = $XROrigin3D/XRCamera3D/Fade

var health := HEALTH
var caught := 0
var _hist: Array[Vector3] = []
var _prev := Vector3.ZERO
var _spawn: Transform3D
var _hurt := 0.0
var _down := false

func _ready() -> void:
	add_to_group("player")
	_spawn = global_transform
	_prev = global_position

func head() -> Vector3:
	return camera.global_position

func _physics_process(delta: float) -> void:
	shape.position = shape.get_parent().to_local(head()) + Vector3(0, -0.42, 0)
	if not (left.touching or right.touching):
		velocity.y -= GRAVITY * delta
		move_and_slide()
		if is_on_floor():
			var k := exp(-3.5 * delta)
			velocity.x *= k; velocity.z *= k
	_move_with_hands(delta)
	_remember(delta)
	for h: MonsterHand in [left, right]:
		h.body_velocity = (global_position - _prev) / delta
		h.act(delta)
	_prev = global_position
	_hurt = maxf(0.0, _hurt - delta * 1.5)
	if not _down: _set_fade(Color(0.6, 0.02, 0.0, _hurt * 0.55))
	if global_position.y < -6.0: respawn()

func _move_with_hands(delta: float) -> void:
	var press := Vector3.DOWN * 2.0 * GRAVITY * delta * delta
	var moves: Array[Vector3] = []
	var any := false
	for h: MonsterHand in [left, right]:
		h.hit_now = false
		var mv := Vector3.ZERO
		var r := h.sweep(h.global_position, h.target() - h.global_position + press)
		if r.hit:
			mv = (h.global_position if h.touching else r.pos as Vector3) - h.target()
			h.hit_now = true
			any = true
		moves.append(mv)
	var move := moves[0] + moves[1]
	if (left.hit_now or left.touching) and (right.hit_now or right.touching): move *= 0.5
	if any: velocity = Vector3.ZERO
	if move.length() > 0.0001:
		var c := move_and_collide(move)
		if c: move_and_collide(c.get_remainder().slide(c.get_normal()))
	for h: MonsterHand in [left, right]:
		# A hand that was just pushing leans in slightly, so it keeps its hold between frames.
		var lean := -h.normal * 0.012 if h.hit_now else Vector3.ZERO
		var r := h.sweep(h.global_position, h.target() - h.global_position + lean)
		var was := h.touching
		h.touching = r.hit
		if not (r.hit and h.hit_now and h.global_position.distance_to(r.pos) < 0.03):   # holding on: do not creep
			h.global_position = r.pos
		if h.touching and not was: h.buzz(0.35, 0.05)
		if h.touching and h.global_position.distance_to(h.target()) > UNSTICK:
			h.global_position = h.target()
			h.touching = false

func _remember(delta: float) -> void:
	_hist.append((global_position - _prev) / delta)
	if _hist.size() > HISTORY: _hist.pop_front()
	if not (left.touching or right.touching): return
	var avg := Vector3.ZERO
	for v in _hist: avg += v
	avg /= _hist.size()
	velocity = (avg * JUMP_MULTIPLIER).limit_length(MAX_JUMP_SPEED) if avg.length() > VELOCITY_LIMIT else Vector3.ZERO

func hurt(from: Vector3) -> void:
	if _down or _hurt > 0.5: return
	health -= 1
	_hurt = 1.0
	var d := global_position - from
	d.y = 0.0
	left.touching = false; right.touching = false
	velocity = d.normalized() * 4.5 + Vector3.UP * 2.5
	for h: MonsterHand in [left, right]: h.buzz(1.0, 0.25)
	if health <= 0: respawn()

## Beaten: fade out, come back at the start, keep everything you caught.
func respawn() -> void:
	if _down: return
	_down = true
	left.release(); right.release()
	var t := create_tween()
	t.tween_method(func(a: float) -> void: _set_fade(Color(0, 0, 0, a)), 0.0, 1.0, 0.5)
	t.tween_callback(func() -> void:
		global_transform = _spawn
		velocity = Vector3.ZERO
		_hist.clear()
		_prev = global_position
		health = HEALTH
		for h: MonsterHand in [left, right]:
			h.global_position = h.target()
			h.touching = false)
	t.tween_interval(0.4)
	t.tween_method(func(a: float) -> void: _set_fade(Color(0, 0, 0, a)), 1.0, 0.0, 0.8)
	t.tween_callback(func() -> void: _down = false)

func _set_fade(c: Color) -> void:
	fade.visible = c.a > 0.01
	(fade.material_override as StandardMaterial3D).albedo_color = c
