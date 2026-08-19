extends Camera3D

## Maximum tilt angle in degrees
@export var max_tilt_angle : float = 2
## Smoothness factor (higher numbers mean faster alignment)
@export var tilt_smoothness : float = 0.5

# Base orientation of the camera
var base_rotation : Vector3

func _ready() -> void:
	# Save the initial camera rotation
	base_rotation = rotation

var is_ready = false

func set_base_rotation():
	base_rotation = rotation
	is_ready = true
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if is_ready == true:
			# Get current viewport size and mouse position
			var viewport_size : Vector2 = get_viewport().size
			var mouse_pos : Vector2 = get_viewport().get_mouse_position()
			
			# Normalize mouse position to range from -1.0 to 1.0
			# (0, 0) represents the exact center of the screen
			var center_offset : Vector2 = Vector2(
				(mouse_pos.x / (viewport_size.x/2)) * 2.0 - 1.0,
				(mouse_pos.y / (viewport_size.y/2)) * 2.0 - 1.0
			)
			
			# Clamp values to avoid out-of-bounds calculations if mouse leaves window
			center_offset.x = clamp(center_offset.x, -1.0, 1.0)
			center_offset.y = clamp(center_offset.y, -1.0, 1.0)
			
			# Calculate target tilt angles in radians
			# Mouse X moves the camera horizontally (Y-axis rotation)
			# Mouse Y moves the camera vertically (X-axis rotation)
			var target_yaw : float = base_rotation.y - deg_to_rad(center_offset.x * max_tilt_angle)
			var target_pitch : float = base_rotation.x - deg_to_rad(center_offset.y * max_tilt_angle)
			
			# Linearly interpolate to create a smooth, organic lag effect
			rotation.y = lerp(rotation.y, target_yaw, tilt_smoothness)
			rotation.x = lerp(rotation.x, target_pitch, tilt_smoothness)
