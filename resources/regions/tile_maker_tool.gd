@tool

extends Node3D


@export_group("Funtion Toggles")

@export var save_region : bool:
	set(value):
		if value == true:
			save_region = false
			_save_new_region()

@export var visualize_region : bool:
	set(value):
		if value == true:
			visualize_region = false
			_test_visualize_region()
			

@export var reset_visual_region : bool:
	set(value):
		if value == true:
			reset_visual_region = false
			_reset_test_region()
			
			
@export var gen_region_id : bool:
	set(value):
		if value == true:
			gen_region_id = false
			region_id = hash(region_name)

@export_group("Region Properties")


@export var region_name : String

@export var region_id : int

@export var region_shape: PackedVector2Array

@export var region_mesh : Dictionary

@export var icon : Texture

@export var action_on_conquered : Callable

func _save_new_region():
	if FileAccess.file_exists("res://resources/regions/all_regions/" + str(region_id) + ".tres") == false:
		var save_path = "res://resources/regions/all_regions/"
		save_path += str(region_id) + ".tres"
		
		var new_region = base_region.new()
		
		new_region.region_name = region_name
		new_region.region_id = region_id
		new_region.region_shape = region_shape
		new_region.region_mesh = region_mesh
		new_region.icon = icon
		
		ResourceSaver.save(new_region, save_path)
		
	else:
		print(name + " ERROR: REGION ID ALREADY EXISTS.")

func _test_visualize_region():
	var new = load("res://resources/regions/visual_tile.tscn")
	var visual_region_scene = new.instantiate()
	self.add_child(visual_region_scene)
	
func _reset_test_region():
	for child in get_children():
		child.queue_free()
		
