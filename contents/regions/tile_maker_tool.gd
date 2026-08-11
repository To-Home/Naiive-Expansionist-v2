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

@export var tooltip_name : String
@export var tooltip_desc : String


@export var region_shape: PackedVector2Array

@export var region_mesh : Dictionary

@export var icon : Texture

@export var action_on_conquer: Array[region_action]

@export var action_on_interact: Array[region_action]

func _save_new_region():
	if FileAccess.file_exists("res://contents/regions/regions_resources/" + str(region_id) + ".tres") == false:
		var save_path = "res://contents/regions/regions_resources/"
		save_path += str(region_id) + ".tres"
		
		var new_region = base_region.new()
		
		new_region.region_name = region_name
		new_region.region_id = region_id
		new_region.tooltip_name = tooltip_name
		new_region.tooltip_desc = tooltip_desc
		new_region.region_shape = region_shape
		new_region.region_mesh = region_mesh
		new_region.icon = icon
		new_region.action_on_conquer = action_on_conquer
		new_region.action_on_interact = action_on_interact
		
		ResourceSaver.save(new_region, save_path)
		
	else:
		print(name + " ERROR: REGION ID ALREADY EXISTS.")

func _test_visualize_region():
	var new = preload("res://contents/regions/visual_tile.tscn")
	var visual_region_scene = new.instantiate()
	self.add_child(visual_region_scene)
	visual_region_scene.gen_region(region_shape)
	
func _reset_test_region():
	for child in get_children():
		child.queue_free()
		
