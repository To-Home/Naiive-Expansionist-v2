extends ColorRect

## The horizontal world height onto which the full-screen grain is projected.
## Keep this at the board/top-surface height you want the pattern attached to.
@export var world_plane_y: float = 0.0
## Optional explicit camera. When empty, the viewport's active Camera3D is used.
@export var target_camera: Camera3D

@onready var grain_material := material as ShaderMaterial


func _process(_delta: float) -> void:
	if grain_material == null:
		return

	var camera := target_camera
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_3d()
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return

	var viewport_size := get_viewport_rect().size
	if viewport_size.y <= 0.0:
		return

	var camera_basis := camera.global_transform.basis.orthonormalized()
	grain_material.set_shader_parameter("camera_position", camera.global_position)
	grain_material.set_shader_parameter("camera_right", camera_basis.x)
	grain_material.set_shader_parameter("camera_up", camera_basis.y)
	grain_material.set_shader_parameter("camera_basis_z", camera_basis.z)
	grain_material.set_shader_parameter("camera_size", camera.size)
	grain_material.set_shader_parameter("viewport_aspect", viewport_size.x / viewport_size.y)
	grain_material.set_shader_parameter("world_plane_y", world_plane_y)
	grain_material.set_shader_parameter("camera_keeps_width", camera.keep_aspect == Camera3D.KEEP_WIDTH)
