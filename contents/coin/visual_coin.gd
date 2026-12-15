extends Node3D

class_name visual_coin
#
#@export var rigid_body_3d: RigidBody3D
#
#
##func _ready() -> void:
	##rigid_body_3d.rotation_degrees.x = randi_range(-80,80)
	##rigid_body_3d.rotation_degrees.z = randi_range(-80,80)
#
#
## Called every frame. 'delta' is the elapsed time since the previous frame.
#func _process(delta: float) -> void:
	#pass
#
#@onready var body: RigidBody3D = $RigidBody3D
#
#var is_dragging := false
#var drag_camera: Camera3D
#var drag_plane: Plane
#var drag_offset := Vector3.ZERO
#var drag_target := Vector3.ZERO
#
#const DRAG_LIFT := 1.0
#
#
#func _on_rigid_body_3d_input_event(
	#camera: Node,
	#event: InputEvent,
	#event_position: Vector3,
	#normal: Vector3,
	#shape_idx: int
#) -> void:
	#if not event.is_action_pressed("l_click"):
		#return
#
	#drag_camera = camera
#
	#if drag_camera == null:
		#return
#
	#is_dragging = true
#
	#body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	#body.freeze = true
#
	## Intersect at the body's current height—not 10 units above it.
	#drag_plane = Plane(Vector3.UP, body.global_position.y)
#
	#var hit = get_mouse_plane_position()
#
	#if hit != null:
		#drag_offset = body.global_position - hit
		#drag_offset.y = 0.0
		#drag_target = body.global_position
	#else:
		#print("Initial ray did not intersect the drag plane")
#
#
#func _input(event: InputEvent) -> void:
	#if event.is_action_released("l_click") and is_dragging:
		#is_dragging = false
		#body.freeze = false
		#return
#
	#if event is InputEventMouseMotion and is_dragging:
		#
		#var hit = get_mouse_plane_position()
			#
		#if hit != null:
			#drag_target = hit + drag_offset
			#drag_target.y += DRAG_LIFT
		#body.global_position = drag_target
##
##func _physics_process(_delta: float) -> void:
	##if is_dragging:
		##body.global_position = drag_target
#
#
#func get_mouse_plane_position():
	#var mouse_position := get_viewport().get_mouse_position()
	#var ray_origin := drag_camera.project_ray_origin(mouse_position)
	#var ray_direction := drag_camera.project_ray_normal(mouse_position)
#
	#return drag_plane.intersects_ray(ray_origin, ray_direction)
