extends Node3D
## Starts VR, spawns the gorillas and keeps the lab computer's screen up to date.

const LOOKS := [preload("res://game/models/silverback.glb"), preload("res://game/models/mountain.glb")]
const SPAWNS := [Vector3(-1.2, 0.1, 2.6), Vector3(5.6, 0.1, -1.0), Vector3(-6.6, 2.7, -3.0), Vector3(11.0, 0.1, 0.4), Vector3(14.5, 0.1, -0.6), Vector3(16.4, 0.1, 1.0)]

@onready var screen: Label3D = $Screen

func _ready() -> void:
	screen.add_to_group("scoreboard")
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr and xr.is_initialized():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		xr.session_begun.connect(func() -> void:
			var rates := xr.get_available_display_refresh_rates()
			if 90.0 in rates: xr.display_refresh_rate = 90.0
			Engine.physics_ticks_per_second = int(xr.display_refresh_rate) if xr.display_refresh_rate > 0.0 else 90)
	for i in SPAWNS.size():
		var g := Gorilla.new()
		g.look = LOOKS[i % 2]
		g.brave = i % 3 == 2
		g.size = randf_range(0.56, 0.68)
		g.position = SPAWNS[i]
		g.rotation.y = randf() * TAU
		add_child(g)
