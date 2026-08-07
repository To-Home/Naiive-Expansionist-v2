extends Resource

class_name base_region


@export var region_name : String

@export var region_id : int

@export var region_shape: PackedVector2Array

@export var region_mesh : Dictionary
# =  {
# "Vector3(position)": String(mesh file location),
#  
@export var icon : Texture #to be placed on top of Vector3.ZERO tile


func can_spawn() -> bool:
	return true
	
