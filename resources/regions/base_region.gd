extends Resource

class_name base_region


@export var region_name : String

@export var region_id : int

@export var region_shape: PackedVector2Array

@export var tooltip_name : String
@export var tooltip_desc : String


@export var region_mesh : Dictionary
# =  {
# "Vector3(position)": String(mesh file location),
#  
@export var icon : Texture #to be placed on top of Vector3.ZERO tile


func can_spawn() -> bool:
	return true
	



#called by the main game script, by inputting the region's key in the map managers region_data dictionary 
#+ top/manager node itself
#SO, region key refers to the Vector3 that the region_data dictionary saves entries by.
#base_region resources are literally launchpads to store data and connect to the right functions.

@export var action_on_conquer: Array[region_action] = []

func on_conquered(region_key : Vector3, context: Node) -> void:
	for action in action_on_conquer:
		action.execute(region_key, context)


@export var action_on_interact: Array[region_action] = []

func on_interacted(region_key : Vector3, context: Node) -> void:
	for action in action_on_interact:
		action.execute(region_key, context)
		

#make more of these var-func sets with region_action arrays when more situations that need functions arise.
