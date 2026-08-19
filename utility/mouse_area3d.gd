extends Area3D

class_name mouse_area3d

var mouse_is_entered = false
var is_selected = false

func _on_mouse_entered() -> void:
	mouse_is_entered = true

func _on_mouse_exited() -> void:
	mouse_is_entered = false
	
signal select_requested


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("l_click"):
		if mouse_is_entered == true:
			select_requested.emit()	
