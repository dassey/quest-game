extends Node3D
## Puts the baked light on the level mesh and builds its collision from the box list.

const LIGHT := preload("res://game/lab/lab_light.png")
const SHADER := preload("res://game/lab/lab.gdshader")

func _ready() -> void:
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			var mat := ShaderMaterial.new()
			mat.shader = SHADER
			mat.set_shader_parameter("light_tex", LIGHT)
			mat.set_shader_parameter("albedo", src.albedo_color)
			if src.albedo_texture: mat.set_shader_parameter("albedo_tex", src.albedo_texture)
			if src.emission_enabled:
				var e := src.emission if not src.emission_texture else Color.WHITE
				mat.set_shader_parameter("emission", Vector3(e.r, e.g, e.b) * minf(src.emission_energy_multiplier, 2.0))
				if src.emission_texture: mat.set_shader_parameter("emission_tex", src.emission_texture)
			m.mesh.surface_set_material(i, mat)   # replaces the imported one, so its unused textures are freed
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var data: Array = (load("res://game/lab/lab_colliders.json") as JSON).data
	for c: Array in data:   # Blender x, y, z, size x, y, z, turn about up
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(c[3], c[5], c[4])
		b.margin = 0.01
		s.shape = b
		s.position = Vector3(c[0], c[2], -c[1])
		s.rotation.y = c[6]
		body.add_child(s)
