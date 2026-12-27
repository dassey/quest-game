extends Node
## Plays the game without a headset: swings the arms, catches, throws, gets hit. Prints PASS or FAIL lines.
## Run: godot --path . --xr-mode off res://test/play_test.tscn -- [folder for pictures]
var main: Node3D
var p: Monster
var shots := ""
var fails := 0

func check(what: String, ok: bool, info: Variant = "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", what, "  ", info)
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func snap(shot: String, from: Vector3, to: Vector3) -> void:
	if shots == "": return
	var c := Camera3D.new()
	c.fov = 85
	main.add_child(c)
	c.look_at_from_position(from, to)
	c.make_current()
	await ticks(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots + "/" + shot + ".png")
	c.queue_free()
	p.camera.make_current()
func hands(l: Vector3, r: Vector3) -> void:
	p.left.controller.position = l
	p.right.controller.position = r

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a: shots = a[0]
	main = load("res://game/main.tscn").instantiate()
	add_child(main)
	p = main.get_node("Player")
	var gs: Array[Gorilla] = []
	for g in get_tree().get_nodes_in_group("gorillas"): gs.append(g)
	check("six gorillas", gs.size() == 6)
	hands(Vector3(-0.3, 1.2, -0.4), Vector3(0.3, 1.2, -0.4))
	await ticks(60)
	await snap("1_hall", Vector3(3, 1.7, 5), Vector3(-1.6, 1.4, -5))
	await snap("2_door", Vector3(-2, 1.5, 1), Vector3(9, 1.2, 0))
	await snap("3_cages", Vector3(9, 1.6, 0), Vector3(17, 1.0, 0.6))
	await snap("4_computer", Vector3(2.0, 1.6, -3.2), Vector3(2, 1.25, -5))
	await snap("5_gorilla", gs[0].global_position + Vector3(1.0, 1.1, 1.6), gs[0].global_position + Vector3(0, 0.6, 0))
	for g in gs: g.set_physics_process(false)   # hold them still while testing movement
	var floor_gap := p.head().y
	check("falls and lands with the head low", floor_gap > 0.7 and floor_gap < 1.3, floor_gap)

	# Push off: both hands down onto the floor in front, then pull back hard.
	p.global_position = Vector3(5.0, -0.7, 3.4)   # open floor
	await ticks(40)
	var start := p.global_position
	for stroke in 4:
		for i in 14:
			hands(Vector3(-0.3, 1.3, -0.6), Vector3(0.3, 1.3, -0.6)); await ticks(1)
		for i in 10:
			var y := lerpf(1.3, 0.55, i / 9.0); hands(Vector3(-0.3, y, -0.6), Vector3(0.3, y, -0.6)); await ticks(1)
		for i in 16:
			var z := lerpf(-0.6, 0.35, i / 15.0); hands(Vector3(-0.3, 0.55, z), Vector3(0.3, 0.55, z)); await ticks(1)
	var gone := p.global_position - start
	check("arm swings move you forward", gone.z < -2.5, gone)
	check("stays near the floor while pushing", absf(gone.y) < 1.2, gone.y)
	check("not flung away", gone.length() < 12.0)
	# Jump: slam both hands straight down.
	hands(Vector3(-0.3, 1.4, -0.2), Vector3(0.3, 1.4, -0.2)); await ticks(90)
	var y0 := p.global_position.y; var top := y0
	for i in 12:
		var y := lerpf(1.4, 0.2, i / 11.0); hands(Vector3(-0.3, y, -0.2), Vector3(0.3, y, -0.2)); await ticks(1)
	hands(Vector3(-0.3, 1.4, -0.2), Vector3(0.3, 1.4, -0.2))
	for i in 60: await ticks(1); top = maxf(top, p.global_position.y)
	check("pushing down makes you jump", top - y0 > 0.5, top - y0)

	# Catch the nearest gorilla by hand, then throw it at the wall.
	await ticks(90)
	p.global_position = Vector3(-1.4, 0.1, 3.6); p.velocity = Vector3.ZERO
	hands(Vector3(-0.3, 1.2, -0.4), Vector3(0.3, 1.3, -0.5))
	await ticks(40)
	var g := gs[0]
	g.global_position = p.right.global_position + Vector3(0, -0.6, -0.5); g.set_physics_process(true)
	p.right.test_grip = 1.0
	await ticks(30)
	check("grabs a gorilla", p.right.held == g and g.state == Gorilla.HELD, g.state)
	check("score goes up", p.caught == 1 and "1" in main.screen.text)
	await snap("6_held", p.head() + Vector3(1.3, 0.3, 0.6), g.centre())
	await snap("7_eyes", p.head(), g.centre())
	for i in 9:
		p.right.controller.position = Vector3(0.3, 1.3, lerpf(-0.1, -0.95, i / 8.0)); await ticks(1)
	p.right.test_grip = 0.0
	await ticks(2)
	check("lets go and throws", g.state == Gorilla.THROWN and g.velocity.length() > 3.0, g.velocity)
	g.global_position = Vector3(3.4, 1.0, -3.8); g.velocity = Vector3(1, 1, -11)
	await ticks(45)
	var splats := main.find_children("*", "MeshInstance3D", false, false).size()
	check("melted cheese splats", splats > 0, splats)
	await snap("8_cheese", Vector3(3.6, 1.5, -2.6), Vector3(3.8, 1.2, -6))
	await ticks(400)
	check("gorilla gets up again", g.state in [Gorilla.ROAM, Gorilla.FLEE, Gorilla.CHASE, Gorilla.ATTACK], g.state)

	# Fight back and come back.
	var f := gs[2]
	p.global_position = Vector3(0, 0.1, 2.5)
	f.global_position = Vector3(0, 0.1, 1.2); f.set_physics_process(true)
	var hp := p.health
	for i in 40:
		await ticks(10)
		if p.health < hp: break
	check("brave gorilla hits you", p.health < hp, p.health)
	await snap("9_attack", f.global_position + Vector3(1.6, 1.0, 1.4), f.global_position + Vector3(0, 0.7, 0))
	f.set_physics_process(false)
	p.health = 1; p._hurt = 0.0; p.hurt(f.global_position)
	await ticks(300)
	check("beaten: you come back and keep your score", p.health == Monster.HEALTH and p.caught >= 1, p.global_position)

	# Let everything run and look for gorillas that fall out or get stuck.
	for x in gs: x.set_physics_process(true)
	var from: Array[Vector3] = []
	for x in gs: from.append(x.global_position)
	Engine.time_scale = 3.0
	await ticks(900)
	Engine.time_scale = 1.0
	var inside := true; var moved := 0
	for i in gs.size():
		var q := gs[i].global_position
		if q.x < -8.2 or q.x > 18.2 or absf(q.z) > 6.2 or q.y < -0.3 or q.y > 5.2: inside = false; print("  out: ", i, q)
		if q.distance_to(from[i]) > 0.5: moved += 1
	check("gorillas stay inside the lab", inside)
	check("gorillas move around", moved >= 4, moved)
	print("TRIS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " DRAWS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " TEXMEM ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " MB")
	print("DONE fails=", fails)
	get_tree().quit(fails)
