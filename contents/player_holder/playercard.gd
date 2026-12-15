extends Node3D

class_name player_card

@onready var csg_box_3d_8: CSGBox3D = $CSGBox3D8
@onready var omni_light_3d: OmniLight3D = $OmniLight3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var mat : StandardMaterial3D = csg_box_3d_8.material.duplicate()
	mat.albedo_color = card_color
	
	csg_box_3d_8.material = mat
	
	omni_light_3d.light_color = light_color


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


@export var card_color : Color
@export var light_color : Color
