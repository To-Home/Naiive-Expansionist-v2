extends Node3D

class_name base_visual_soldier

@export var mycolor : Color:
	set(value):
		mycolor = value
		
		if is_node_ready():
			update_outer_color()

@onready var outer_circle: CSGCylinder3D = $OuterCircle
@onready var inner_circle: CSGCylinder3D = $InnerCircle


func update_outer_color():
	var mat = outer_circle.material
	mat.albedo_color = mycolor
	

func _ready() -> void:
	update_outer_color()
