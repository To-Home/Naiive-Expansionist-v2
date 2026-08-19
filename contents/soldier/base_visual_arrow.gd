extends CSGCylinder3D

class_name base_visual_arrow

var dir = Vector3.ZERO

var mouse_in = false

var length = 1

var size_tween : Tween
@onready var arrow_root: CSGBox3D = $ArrowRoot

func _ready() -> void:
	self.position.x += length-1

func _on_area_3d_mouse_entered() -> void:
	mouse_in = true
	if size_tween != null:
		size_tween.kill()
	size_tween = get_tree().create_tween()
	size_tween.tween_property(self, "scale", Vector3(self.scale.x*1.8,self.scale.y*1.8,1), 0.1)
	
	var mat :StandardMaterial3D = self.material.duplicate(true)
	mat.albedo_color = mat.albedo_color.lightened(0.5)

func _on_area_3d_mouse_exited() -> void:
	mouse_in = false
	if size_tween != null:
		size_tween.kill()
	size_tween = get_tree().create_tween()
	size_tween.tween_property(self, "scale", Vector3(length,1,0.8), 0.1)


signal on_arrow_pressed_to_dir


func _on_area_3d_input_event(camera: Node, event: InputEvent, event_position: Vector3, normal: Vector3, shape_idx: int) -> void:
	if event.is_action_pressed("l_click") or event.is_action_released("l_click"):
		on_arrow_pressed_to_dir.emit(dir, length)
