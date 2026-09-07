@tool

extends Node3D

@export var target_gridmap: GridMap


@export var cleanup_tiles : bool:
	set(value):
		if value == true:
			var all_cells = target_gridmap.get_used_cells()
			
			var min_x = 9999
			var max_x = -9999
			var min_z = 9999
			var max_z = -9999
			
			var y_coor = 0

			for coordinate in all_cells:
				
				if coordinate.x < min_x:
					min_x = coordinate.x
				if coordinate.x > max_x:
					max_x = coordinate.x
				if coordinate.z < min_z:
					min_z = coordinate.z
				if coordinate.z > max_z:
					max_z = coordinate.z
				
				y_coor = coordinate.y
				
				#MODIFY NON-CORNER TILES TO CORRECTLY PRESENT THEIR SHAPES
				
				if target_gridmap.get_cell_item(coordinate) <= 16:
					#var target = target_gridmap.get_cell_item(coordinate)
					var up_cell = target_gridmap.get_cell_item(Vector3(coordinate.x,coordinate.y,coordinate.z-1))
					var down_cell = target_gridmap.get_cell_item(Vector3(coordinate.x,coordinate.y,coordinate.z+1))
					var left_cell = target_gridmap.get_cell_item(Vector3(coordinate.x-1,coordinate.y,coordinate.z))
					var right_cell = target_gridmap.get_cell_item(Vector3(coordinate.x+1,coordinate.y,coordinate.z))
					
					if up_cell > 16:
						up_cell = -1
					if down_cell > 16:
						down_cell = -1
					if left_cell > 16:
						left_cell = -1
					if right_cell > 16:
						right_cell = -1
						
					#IF ALL 4 SIDES ARE SURROUNDED
					if up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 5)
					
					#IF NO SIDES ARE SURROUNDED
					elif up_cell == -1 and down_cell == -1 and left_cell == -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 0)
					
					#IF 3/4 SIDES ARE SURROUNDED
					elif up_cell == -1 and down_cell == -1 and left_cell == -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 11)
						
					elif up_cell == -1 and down_cell == -1 and left_cell != -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 12)
						
					elif up_cell == -1 and down_cell != -1 and left_cell == -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 10)
					
					elif up_cell != -1 and down_cell == -1 and left_cell == -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 13)
					
					#IF 2/4 SIDES ARE SURROUNDED (CORNER)
					elif up_cell != -1 and down_cell == -1 and left_cell != -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 9)
					
					elif up_cell != -1 and down_cell == -1 and left_cell == -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 7)
					
					elif up_cell == -1 and down_cell != -1 and left_cell != -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 3)
					
					elif up_cell == -1 and down_cell != -1 and left_cell == -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 1)
					
					#IF 2/4 SIDES ARE SURROUNDED (SIDES)
					elif up_cell == -1 and down_cell == -1 and left_cell != -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 14)
						
					elif up_cell != -1 and down_cell != -1 and left_cell == -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 15)
						
					#IF 1/4 SIDES ARE SURROUNDED
					elif up_cell == -1 and down_cell != -1 and left_cell != -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 2)
					
					elif up_cell != -1 and down_cell == -1 and left_cell != -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 8)
					
					elif up_cell != -1 and down_cell != -1 and left_cell == -1 and right_cell != -1:
						target_gridmap.set_cell_item(coordinate, 4)
						
					elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell == -1:
						target_gridmap.set_cell_item(coordinate, 6)	
				
				
			#SCAN ALL CELLS INCLUDING EMPTY, INSIDE THE PAINTED AREA
			for z in range(min_z, max_z + 1):
				for x in range(min_x, max_x + 1):
					var coordinate = (Vector3(x,y_coor,z))
					
					#IF CELL IS EMPTY,
					if target_gridmap.get_cell_item(Vector3(x,y_coor,z)) == -1:
						
						var up_cell = target_gridmap.get_cell_item(Vector3(coordinate.x,coordinate.y,coordinate.z-1))
						var down_cell = target_gridmap.get_cell_item(Vector3(coordinate.x,coordinate.y,coordinate.z+1))
						var left_cell = target_gridmap.get_cell_item(Vector3(coordinate.x-1,coordinate.y,coordinate.z))
						var right_cell = target_gridmap.get_cell_item(Vector3(coordinate.x+1,coordinate.y,coordinate.z))
						
						var up_7cell = target_gridmap.get_cell_item(Vector3(coordinate.x-1,coordinate.y,coordinate.z-1))
						var up_9cell = target_gridmap.get_cell_item(Vector3(coordinate.x+1,coordinate.y,coordinate.z-1))
						
						var down_1cell = target_gridmap.get_cell_item(Vector3(coordinate.x-1,coordinate.y,coordinate.z+1))
						var down_3cell = target_gridmap.get_cell_item(Vector3(coordinate.x+1,coordinate.y,coordinate.z+1))
						
						
						if up_cell > 16:
							up_cell = -1
						if down_cell > 16:
							down_cell = -1
						if left_cell > 16:
							left_cell = -1
						if right_cell > 16:
							right_cell = -1
							
						if up_7cell > 16:
							up_7cell = -1
						if up_9cell > 16:
							up_9cell = -1
						if down_1cell > 16:
							down_1cell = -1
						if down_3cell > 16:
							down_3cell = -1
						
						var tl_exist = false
						var tr_exist = false
						var bl_exist = false
						var br_exist = false
						
						if up_cell != -1 and up_7cell != -1 and left_cell != -1:
							tl_exist = true
						
						if up_cell != -1 and up_9cell != -1 and right_cell != -1:
							tr_exist = true
						
						if down_cell != -1 and down_1cell != -1 and left_cell != -1:
							bl_exist = true
						
						if down_cell != -1 and down_3cell != -1 and right_cell != -1:
							br_exist = true
						
						
						
						#CHECK NO SIDED CORNER
						if tl_exist == false and tr_exist == false and bl_exist == false and br_exist == false:
							target_gridmap.set_cell_item(coordinate, -1)
							
						#CHECK ALL SIDED CORNER
						elif tl_exist == true and tr_exist == true and bl_exist == true and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 16)
							
						
						#CHECK TL_EXIST == TRUE:
						
						elif tl_exist == true and tr_exist == false and bl_exist == false and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 20, 0)
						elif tl_exist == true and tr_exist == false and bl_exist == false and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 19, 0)
						elif tl_exist == true and tr_exist == false and bl_exist == true and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 18, 16)
						elif tl_exist == true and tr_exist == false and bl_exist == true and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 17, 16)
						elif tl_exist == true and tr_exist == true and bl_exist == false and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 18, 0)
						elif tl_exist == true and tr_exist == true and bl_exist == false and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 17, 22)
						elif tl_exist == true and tr_exist == true and bl_exist == true and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 17, 0)
						
						#CHECK TR_EXIST == TRUE:
						elif tl_exist == false and tr_exist == true and bl_exist == false and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 20, 22)
						elif tl_exist == false and tr_exist == true and bl_exist == false and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 18, 22)
						elif tl_exist == false and tr_exist == true and bl_exist == true and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 19, 22)
						elif tl_exist == false and tr_exist == true and bl_exist == true and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 17, 10)
						
						#CHECK else:
						elif tl_exist == false and tr_exist == false and bl_exist == false and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 20, 10)
						elif tl_exist == false and tr_exist == false and bl_exist == true and br_exist == false:
							target_gridmap.set_cell_item(coordinate, 20, 16)
						elif tl_exist == false and tr_exist == false and bl_exist == true and br_exist == true:
							target_gridmap.set_cell_item(coordinate, 18, 10)
							
							
						##CHECK 3 CORNER
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell != -1 and up_9cell != -1 and down_1cell != -1 and down_3cell == -1:
							#target_gridmap.set_cell_item(coordinate, 17, 0)
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell != -1 and up_9cell != -1 and down_1cell == -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 17, 22)
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell == -1 and up_9cell != -1 and down_1cell != -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 17, 10)
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell != -1 and up_9cell == -1 and down_1cell != -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 17, 16)
						#
						#
						##CHECK 2 CORNER
						#elif up_cell != -1 and down_cell == -1 and left_cell != -1 and right_cell != -1 and up_7cell != -1 and up_9cell != -1 and down_1cell == -1 and down_3cell == -1:
							#target_gridmap.set_cell_item(coordinate, 18, 0)
						#elif up_cell != -1 and down_cell != -1 and left_cell == -1 and right_cell != -1 and up_7cell == -1 and up_9cell != -1 and down_1cell == -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 18, 22)
						#elif up_cell == -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell == -1 and up_9cell == -1 and down_1cell != -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 18, 10)
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell == -1 and up_7cell != -1 and up_9cell == -1 and down_1cell != -1 and down_3cell == -1:
							#target_gridmap.set_cell_item(coordinate, 18, 16)
						#
						##CHECK DIA CORNER
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell != -1 and up_9cell == -1 and down_1cell == -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 19, 0)
						#elif up_cell != -1 and down_cell != -1 and left_cell != -1 and right_cell != -1 and up_7cell != -1 and up_9cell != -1 and down_1cell == -1 and down_3cell == -1:
							#target_gridmap.set_cell_item(coordinate, 19, 22)
						#
						#
						##CHECK 1 CORNER
						#elif up_cell != -1 and down_cell == -1 and left_cell != -1 and right_cell == -1 and up_7cell != -1 and down_3cell == -1:
							#target_gridmap.set_cell_item(coordinate, 20, 0)
						#elif up_cell != -1 and down_cell == -1 and left_cell == -1 and right_cell != -1 and up_9cell != -1 and down_1cell == -1:
							#target_gridmap.set_cell_item(coordinate, 20, 22)
						#elif up_cell == -1 and down_cell != -1 and left_cell == -1 and right_cell != -1 and up_7cell == -1 and down_3cell != -1:
							#target_gridmap.set_cell_item(coordinate, 20, 10)
						#elif up_cell == -1 and down_cell != -1 and left_cell != -1 and right_cell == -1 and up_9cell == -1 and down_1cell != -1:
							#target_gridmap.set_cell_item(coordinate, 20, 16)
						#
						#NOTE!!
						#REFACTOR TO CHECK IF 1379 CORNER ADJ CELLS EXIST(IF 896, THEN CORNER EXIST, IF 89 OR 9, CORNER DON'T EXIST),
						#THEN GO INTO GENERATE CORNER BASED ON THAT INFO (COMBINATIONS OF 4 BOOLS).
						#RN, IT DOESN'T CHECK ALL CASES AND IS MEANINGLESSLY LONG.
						
						
						
						
							
					#target_gridmap.set_cell_item(coordinate, 0)
					
				
			cleanup_tiles = false
			

@export var setup_f2 : bool = false:
	set(value):
		if value == true:
			setup_f2 = false
			
			var all_cells = target_gridmap.get_used_cells()
			
			for coordinate in all_cells:
				if coordinate.y == 0:
					var cellid = target_gridmap.get_cell_item(coordinate)
					if cellid < 16:
						target_gridmap.set_cell_item(Vector3(coordinate.x, coordinate.y + 1, coordinate.z), 21)
				

@export var map_name : String

@export var save_tiles : bool:
	set(value):
		if value == true:
			save_tiles = false
			
			
			
			var save_path = "res://contents/maps/maps_resources/"
			save_path += map_name + ".tres"
			
			var new_map = base_map.new()
			
			var all_cells = target_gridmap.get_used_cells()
			
			for coordinate in all_cells:
				new_map.map_silhouette[coordinate] = {
					"id" : target_gridmap.get_cell_item(coordinate),
					"orientation" : target_gridmap.get_cell_item_orientation(coordinate)
					}
			
			ResourceSaver.save(new_map, save_path)
			


@export var target_map : base_map

@export var load_tiles : bool:
	set(value):
		if value == true:
			load_tiles = false
			if target_map != null:
				target_gridmap.clear()
				
				for coordinate in target_map.map_silhouette.keys():
					target_gridmap.set_cell_item(coordinate, target_map.map_silhouette[coordinate]["id"], target_map.map_silhouette[coordinate]["orientation"])
					
				
				
			

@export var clearmap : bool:
	set(value):
		if value == true:
			clearmap = false
			
			target_gridmap.clear()

@export var clearf2 : bool:
	set(value):
		if value == true:
			clearf2 = false
			var all_cells = target_gridmap.get_used_cells()
			for coordinate in all_cells:
				if coordinate.y == 1:
					target_gridmap.set_cell_item(coordinate, -1)
				
			#target_gridmap.clear()
			


@export var run_test_script : bool:
	set(value):
		if value == true:
			run_test_script = false
			
			var all_cells = target_gridmap.get_used_cells()
			
			

			for coordinate in all_cells:
				var local_pos = target_gridmap.map_to_local(coordinate)
				var global_pos = target_gridmap.to_global(local_pos)
	
				print(global_pos)
				



@onready var tiles: Node3D = $tiles


@export var reset_tiles : bool:
	set(value):
		if value == true:
			reset_tiles = false
			
			for child in tiles.get_children():
				child.queue_free()


func get_cell_size(grid: GridMap) -> int:
	var local_pos1 = grid.map_to_local(Vector3(0,0,0))
	var global_pos1 = grid.to_global(local_pos1)
	
	var local_pos2 = grid.map_to_local(Vector3(1,0,0))
	var global_pos2 = grid.to_global(local_pos2)
	
	return global_pos2.x - global_pos1.x
	

@onready var debug_command_line_edit: LineEdit = $CanvasLayer/HBoxContainer/DebugCommandLineEdit
@onready var apm: Node3D = $AstarPathMaker


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		print("up")
		if prev_command != null:
			print("up2")
			debug_command_line_edit.text = prev_command

var prev_command : String

func _on_submit_debug_command_pressed() -> void:
	_execute_cheat(debug_command_line_edit.text)
	prev_command = debug_command_line_edit.text
	debug_command_line_edit.clear()
	
func _execute_cheat(code: String) -> void:
	var expression := Expression.new()

	# Parse the code string. No input variable names needed
	# unless you want to support things like "speed = 5" via args.
	var error := expression.parse(code)
	if error != OK:
		push_error("Cheat parse error: %s" % expression.get_error_text())
		return

	# 'self' in the typed code will resolve to whatever base instance
	# you pass here. Pass the node you want "self" to refer to —
	# often the player, or get_tree().current_scene.
	var target := get_target_node()

	var result = expression.execute([], target, false)
	# false = don't show errors in a popup; we handle it manually below

	if expression.has_execute_failed():
		push_error("Cheat execution error: %s" % expression.get_error_text())
	else:
		print("Cheat executed. Result: %s" % str(result))

func get_target_node() -> Node:
	# Point this at whatever "self" should mean in your cheats.
	# Example: the player node, or the current scene root.
	return get_tree().current_scene

var grid_pos_tween : Tween
var camera_tween : Tween

@onready var camera_3d_2: Camera3D = $Camera3D2
@onready var world_environment: WorldEnvironment = $WorldEnvironment

var camera_pos = Vector3(0,24,8.3)
var camera_rot = Vector3(-65,0,0)
var camera_size = 27

@onready var color_rect: ColorRect = $CanvasLayer/ColorRect

func _ready() -> void:
	#target_gridmap.position.y = 50
	#grid_pos_tween = get_tree().create_tween()
	#grid_pos_tween.tween_property(target_gridmap, "position", Vector3(0,0,0), 1).set_trans(Tween.TRANS_ELASTIC)
	##await get_tree().create_timer(1.0).timeout
	
	
	
	apm.setup_points()
	
	#camera_3d_2.size = 20
	#camera_tween = get_tree().create_tween()
	#camera_tween.tween_property(camera_3d_2, "size", 27, 3)
	#var t1 : Tween
	#t1 = get_tree().create_tween()
	#t1.tween_property(world_environment.environment, "background_energy_multiplier", 1.2, 3).set_trans(Tween.TRANS_QUINT).from(0)
	#
	#var t2 : Tween
	#t2 = get_tree().create_tween()
	#t2.tween_property(world_environment.environment, "adjustment_contrast", 1.1, 3).set_trans(Tween.TRANS_QUINT).from(2)
	#
	#var t3 : Tween
	#t3 = get_tree().create_tween()
	#t3.tween_property(world_environment.environment, "adjustment_brightness", 1.3, 2).set_trans(Tween.TRANS_QUINT).from(0.1)
	#
	#var t4 : Tween
	#t4 = get_tree().create_tween()
	#t4.tween_property(world_environment.environment, "adjustment_saturation", 1.1, 2).set_trans(Tween.TRANS_QUINT).from(0.1)
	#
	#
	#var t5 : Tween
	#t5 = get_tree().create_tween()
	#t5.tween_property(color_rect.material, "shader_parameter/grain_amount", 0.05, 2).set_trans(Tween.TRANS_QUINT).from(0)
	#
	##await get_tree().create_timer(1).timeout
	#
	#camera_3d_2.position = Vector3(0,3,8.3)
	#camera_3d_2.rotation_degrees = Vector3(-20,0,0)
	#camera_3d_2.size = 10
	#
	#var ct1 : Tween
	#ct1 = get_tree().create_tween()
	#ct1.tween_property(camera_3d_2, "position", camera_pos, 4).set_trans(Tween.TRANS_ELASTIC)#.from(0.1)
	#var ct2 : Tween
	#ct2 = get_tree().create_tween()
	#ct2.tween_property(camera_3d_2, "rotation_degrees", camera_rot, 4).set_trans(Tween.TRANS_QUINT)#.from(0.1)
	#var ct3 : Tween
	#ct3 = get_tree().create_tween()
	#ct3.tween_property(camera_3d_2, "size", camera_size, 4).set_trans(Tween.TRANS_QUINT)#.from(0.1)
	#
#
	#
	#await get_tree().create_timer(4).timeout
	
	#camera_3d_2.position = camera_pos
	#camera_3d_2.rotation_degrees = camera_rot
	#camera_3d_2.size = camera_size
	#
	camera_3d_2.set_base_rotation()
