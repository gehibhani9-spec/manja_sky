extends Node3D

## GPU line mesh renderer - builds line geometry from simulation

class_name LineRenderer

@onready var line_mesh: MeshInstance3D = %LineMesh

var line_sim: LineSimulation = null
var ghost_mode: bool = false
var segment_count: int = 60

func _ready() -> void:
	_rebuild_mesh()

func set_line_simulation(sim: LineSimulation) -> void:
	line_sim = sim
	if line_sim:
		segment_count = line_sim.SEGMENTS
		_rebuild_mesh()

func set_ghost_mode(enabled: bool) -> void:
	ghost_mode = enabled
	line_mesh.visible = not enabled
	# Ghost uses separate mesh with lower opacity
	if enabled:
		_create_ghost_mesh()

func update_line(uniforms: Dictionary) -> void:
	if not line_sim:
		return

	var mat = line_mesh.material_override
	if mat:
		mat.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)
		mat.set_shader_parameter("line_health", uniforms.health)
		mat.set_shader_parameter("base_color", uniforms.color)
		mat.set_shader_parameter("transparency", uniforms.transparency)
		mat.set_shader_parameter("shimmer", uniforms.shimmer)
		mat.set_shader_parameter("glow", uniforms.glow)
		mat.set_shader_parameter("iridescent", uniforms.iridescent)
		mat.set_shader_parameter("thickness", uniforms.thickness)

	# Update vertex buffer with positions
	_update_vertex_buffer(uniforms.positions, uniforms.tensions)

func _rebuild_mesh() -> void:
	var array_mesh = ArrayMesh.new()
	var arrays = []
	arrays.resize(RenderingServer.ARRAY_MAX)

	# Vertices: 2 per segment (quad strip)
	var vertices = PackedVector3Array()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()

	for i in range(segment_count + 1):
		var t = i / segment_count
		# Two vertices per segment (width handled in shader)
		vertices.append(Vector3(-0.5, t, 0))
		vertices.append(Vector3(0.5, t, 0))
		uvs.append(Vector2(0, t))
		uvs.append(Vector2(1, t))

	arrays[RenderingServer.ARRAY_VERTEX] = vertices
	arrays[RenderingServer.ARRAY_TEX_UV] = uvs

	# Indices for triangle strip
	for i in range(segment_count):
		var base = i * 2
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base + 1)
		indices.append(base + 3)
		indices.append(base + 2)

	arrays[RenderingServer.ARRAY_INDEX] = indices

	array_mesh.surfaces_append_array(RenderingServer.PRIMITIVE_TRIANGLES, arrays)
	line_mesh.mesh = array_mesh

func _create_ghost_mesh() -> void:
	# Ghost mesh with additive blending, lower opacity
	var ghost_mesh = MeshInstance3D.new()
	ghost_mesh.mesh = line_mesh.mesh.duplicate()
	var mat = line_mesh.material_override.duplicate()
	mat.set_shader_parameter("base_color", Color(1, 1, 1, 0.3))
	mat.render_mode_blend_mode = RenderingServer.MATERIAL_BLEND_MODE_ADD
	ghost_mesh.material_override = mat
	ghost_mesh.name = "GhostLine"
	add_child(ghost_mesh)

func _update_vertex_buffer(positions: Array[Vector3], tensions: Array[float]) -> void:
	if not line_mesh.mesh:
		return

	var arrays = line_mesh.mesh.surface_get_arrays(0)
	var vertices = arrays[RenderingServer.ARRAY_VERTEX]

	# Update vertex positions to follow line curve
	for i in range(min(positions.size(), segment_count + 1)):
		var pos = positions[i]
		var base_idx = i * 2

		# In world space, we'd need to transform
		# For now, shader handles world positioning via instance data
		# This is simplified - real implementation uses instance buffer
		pass

	# Update tension data (passed via instance uniform buffer)
	# In Godot 4.3+, use RenderingServer.multimesh for instanced lines
	# For now, update shader uniform with tension array
	var mat = line_mesh.material_override
	if mat and tensions.size() > 0:
		# Pack tensions into a texture or uniform array
		_pass_tension_data(tensions)

func _pass_tension_data(tensions: Array[float]) -> void:
	# Create a small texture for tension data
	var tension_tex = ImageTexture.create_from_image(Image.create_from_data(
		tensions.size(), 1, false, Image.FORMAT_RF, PackedFloat32Array(tensions)
	))
	var mat = line_mesh.material_override
	mat.set_shader_parameter("tension_texture", tension_tex)

func get_segment_count() -> int:
	return segment_count