@tool

extends Node3D

class_name visual_tile

@export var sample_region_shape : PackedVector2Array

#to be written by map manager, to connect the visual tile with the dic key
var my_entry : Vector3

var uni_scale = 0.75
var uni_scale_y = 1.2

#func _input(event: InputEvent) -> void:
	#if event.is_action_pressed("l_click"):
		#if in_focus == true:
			#update_region_color(Color.INDIAN_RED)
#
	#if event.is_action_pressed("r_click"):
		#if in_focus == true:
			#update_region_color(Color.SKY_BLUE)
			#
	#if event.is_action_pressed("ui_accept"):
		#gen_region(sample_region_shape)
	#if event.is_action_pressed("ui_left"):
		#update_region_color(Color(0.5,0,0,1))
	#if event.is_action_pressed("ui_right"):
		#for tile in all_tiles:
			#print(tile.position)
	#if event.is_action_pressed("ui_up"):
		#print(sample_region_shape)
		#beautify_region(sample_region_shape)
		
#all tiles including ones specified in original pv2array + connection tiles for smoothing
var all_tiles : Array[MeshInstance3D]



var in_focus = false
#
#func mouse_entered_tile():
	#for tile in all_tiles:
		#var mat : StandardMaterial3D = tile.get_active_material(0)
		#mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	#in_focus = true
	#if Input.is_action_pressed("l_click"):
		#update_region_color(Color.INDIAN_RED)
	#if Input.is_action_pressed("r_click"):
		#update_region_color(Color.SKY_BLUE)
		#
		#
#func mouse_exited_tile():
	#for tile in all_tiles:
		#var mat : StandardMaterial3D = tile.get_active_material(0)
		#mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_DISABLED
		#
	#in_focus = false

@onready var area_3d: Area3D = $Area3D


func gen_region(reference : PackedVector2Array):
	for pos in reference:
		
		var new_tile : MeshInstance3D = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
		self.add_child(new_tile)
		
		all_tiles.append(new_tile)
		
		#new_tile.cast_shadow = 0
		
		var new_collision = CollisionShape3D.new()
		area_3d.add_child(new_collision)
		var newbox = BoxShape3D.new()
		newbox.size = Vector3(1,0.5,1)
		new_collision.shape = newbox
		
		#var m_enter_callable: Callable = mouse_entered_tile
		##m_enter_callable = m_enter_callable.bind(new_tile)
		#area_3d.connect("mouse_entered", m_enter_callable)
		#
		#var m_exit_callable: Callable = mouse_exited_tile
		##m_exit_callable = m_exit_callable.bind(new_tile)
		#area_3d.connect("mouse_exited", m_exit_callable)
		
		
		new_tile.position.x = pos.x
		new_tile.position.z = pos.y
		new_collision.global_position = new_tile.global_position
		
		new_tile.scale = Vector3(uni_scale,uni_scale_y,uni_scale)
		
		#var tile_size : float = 1 * new_tile.scale.x
		
		var new_mat : StandardMaterial3D = new_tile.get_surface_override_material(0).duplicate(true)
		new_mat.albedo_color = Color.ANTIQUE_WHITE
		#new_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		#new_mat.roughness = 0.25
		new_tile.set_surface_override_material(0, new_mat)
		
		
		
		var dividers = 4
		
		if reference.has(Vector2(pos.x + 1, pos.y)):
			
			for x in dividers:
				var new_connection_tile : MeshInstance3D = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
				self.add_child(new_connection_tile)
				#new_connection_tile.cast_shadow = 0
				all_tiles.append(new_connection_tile)
				var f : float = float(x)
				new_connection_tile.position.x = pos.x + (f/dividers)
				new_connection_tile.position.z = pos.y
				new_connection_tile.scale = Vector3(uni_scale,uni_scale_y,uni_scale)

				new_connection_tile.set_surface_override_material(0, new_mat)
		
		if reference.has(Vector2(pos.x, pos.y + 1)):

			for x in dividers:
					
				var new_connection_tile : MeshInstance3D = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
				self.add_child(new_connection_tile)
				#new_connection_tile.cast_shadow = 0
				all_tiles.append(new_connection_tile)
				var f : float = float(x)
				new_connection_tile.position.x = pos.x
				new_connection_tile.position.z = pos.y + (f/dividers)
				new_connection_tile.scale = Vector3(uni_scale,uni_scale_y,uni_scale)

				new_connection_tile.set_surface_override_material(0, new_mat)
		
		if reference.has(Vector2(pos.x, pos.y + 1)) and reference.has(Vector2(pos.x+1, pos.y + 1)) and reference.has(Vector2(pos.x+1, pos.y)):


			var new_connection_tile : MeshInstance3D = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
			self.add_child(new_connection_tile)
			#new_connection_tile.cast_shadow = 0
			all_tiles.append(new_connection_tile)
			new_connection_tile.position.x = pos.x + 0.5
			new_connection_tile.position.z = pos.y + 0.5
			new_connection_tile.scale = Vector3(uni_scale,uni_scale_y,uni_scale)

			new_connection_tile.set_surface_override_material(0, new_mat)
			
		
		
	
	beautify_region(reference)



func beautify_region(reference : PackedVector2Array):
	print("1")
	var min_x = INF
	var max_x = -INF
	var min_y = INF
	var max_y = -INF
	
	for tile in reference:
		if tile.x < min_x:
			min_x = tile.x
		if tile.x > max_x:
			max_x = tile.x
			
		if tile.y < min_y:
			min_y = tile.y
		if tile.y > max_y:
			max_y = tile.y
		
		

		
	if min_x != INF and max_x != -INF and min_y != INF and max_y != -INF:
		print(min_x,max_x,min_y,max_y)
		for x in range(min_x, max_x+1):
			for y in range(min_y, max_y+1):
				var pos = Vector2(x,y)
				if reference.has(pos) == false:
					var up_cell = false
					var down_cell = false
					var left_cell = false
					var right_cell = false
					var up_7cell = false
					var up_9cell = false
					var down_1cell = false
					var down_3cell = false
					
					if reference.has(Vector2(pos.x,pos.y-1)):
						up_cell = true
					if reference.has(Vector2(pos.x,pos.y+1)):
						down_cell = true
					if reference.has(Vector2(pos.x-1,pos.y)):
						left_cell = true
					if reference.has(Vector2(pos.x+1,pos.y)):
						right_cell = true
					
					if up_cell == true and left_cell == true and reference.has(Vector2(pos.x-1,pos.y-1)):
						up_7cell = true
					if up_cell == true and right_cell == true and reference.has(Vector2(pos.x+1,pos.y-1)):
						up_9cell = true
					if down_cell == true and left_cell == true and reference.has(Vector2(pos.x-1,pos.y+1)):
						down_1cell = true
					if down_cell == true and right_cell == true and reference.has(Vector2(pos.x+1,pos.y+1)):
						down_3cell = true
					
					var pos_correction = 1 - uni_scale
					
					if up_7cell == true:
						var fin_pos = Vector2(pos.x - pos_correction, pos.y - pos_correction)

						spawn_smoothing_tiles(fin_pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", 0)
						#DebugDraw3D.draw_text(Vector3(fin_pos.x, 0, fin_pos.y), "0", 32, Color.ALICE_BLUE, 30)
						
					if up_9cell == true:
						var fin_pos = Vector2(pos.x + pos_correction, pos.y - pos_correction)

						spawn_smoothing_tiles(fin_pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", -90)
						#DebugDraw3D.draw_text(Vector3(fin_pos.x, 0, fin_pos.y), "90", 32, Color.ALICE_BLUE, 30)
						
					if down_3cell == true:
						var fin_pos = Vector2(pos.x + pos_correction, pos.y + pos_correction)

						spawn_smoothing_tiles(fin_pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", -180)
						#DebugDraw3D.draw_text(Vector3(fin_pos.x, 0, fin_pos.y), "180", 32, Color.ALICE_BLUE, 30)
						
					if down_1cell == true:
						var fin_pos = Vector2(pos.x - pos_correction, pos.y + pos_correction)

						spawn_smoothing_tiles(fin_pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", -270)
						#DebugDraw3D.draw_text(Vector3(fin_pos.x, 0, fin_pos.y), "270", 32, Color.ALICE_BLUE, 30)
						
					
							
					##CHECK NO SIDED CORNER
					#if up_7cell == false and up_9cell == false and down_1cell == false and down_3cell == false:
						#pass
						#
					##CHECK ALL SIDED CORNER
					#elif up_7cell == true and up_9cell == true and down_1cell == true and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/016_cube_4_corner.tscn", 0)
						#
					## CHECK UP_7CELL == TRUE
					#elif up_7cell == true and up_9cell == false and down_1cell == false and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", 0)
						#
					#elif up_7cell == true and up_9cell == false and down_1cell == false and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/019_cube_2_cornerdiagonal.tscn", 0)
						#
					#elif up_7cell == true and up_9cell == false and down_1cell == true and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/018_cube_2_corner_straight.tscn", -270)
						#
					#elif up_7cell == true and up_9cell == false and down_1cell == true and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/017_cube_3_corner.tscn", -270)
						#
					#elif up_7cell == true and up_9cell == true and down_1cell == false and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/018_cube_2_corner_straight.tscn", 0)
						#
					#elif up_7cell == true and up_9cell == true and down_1cell == false and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/017_cube_3_corner.tscn", -90)
					#
					#elif up_7cell == true and up_9cell == true and down_1cell == true and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/017_cube_3_corner.tscn", 0)
						#
#
					## CHECK UP_9CELL == TRUE
					#elif up_7cell == false and up_9cell == true and down_1cell == false and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", -90)
					#elif up_7cell == false and up_9cell == true and down_1cell == false and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/018_cube_2_corner_straight.tscn", -90)
					#elif up_7cell == false and up_9cell == true and down_1cell == true and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/019_cube_2_cornerdiagonal.tscn", -180)
					#elif up_7cell == false and up_9cell == true and down_1cell == true and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/017_cube_3_corner.tscn", -180)
#
					## CHECK else
					#elif up_7cell == false and up_9cell == false and down_1cell == false and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", -180)
					#elif up_7cell == false and up_9cell == false and down_1cell == true and down_3cell == false:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/020_cube_1_corner.tscn", -270)
					#elif up_7cell == false and up_9cell == false and down_1cell == true and down_3cell == true:
						#spawn_smoothing_tiles(pos, "res://assets_3d/tiles/018_cube_2_corner_straight.tscn", -180)
				
func spawn_smoothing_tiles(pos: Vector2, link: String, rotation_deg : int):
	
	print("smoothed on ", pos )
	
	
	
	var new_connection_tile : MeshInstance3D = load(link).instantiate()
	self.add_child(new_connection_tile)
	#new_connection_tile.cast_shadow = 0
	all_tiles.append(new_connection_tile)
	
	new_connection_tile.position.x = pos.x
	new_connection_tile.position.z = pos.y
	new_connection_tile.rotation_degrees.y = rotation_deg
	
	new_connection_tile.scale = Vector3(uni_scale,uni_scale_y,uni_scale)

	
	var mat : StandardMaterial3D = all_tiles[0].get_surface_override_material(0).duplicate(true)
	#mat.albedo_color = Color.BLUE
	new_connection_tile.set_surface_override_material(0, mat)
	

var my_color : Color

func update_region_color(new_color : Color):
	if my_color != new_color:
		my_color = new_color
		self.rotation_degrees.z = -180
		scale_tween = get_tree().create_tween()
		scale_tween.tween_property(self, "rotation_degrees", Vector3(0,0,0), 0.2).set_trans(Tween.TRANS_CIRC)
		
		await get_tree().create_timer(0.1).timeout
		
		for tile in all_tiles:
			var true_color : Color = new_color
			true_color.s *= 0.8
			true_color = true_color.darkened(0.3)
			
			var mat : StandardMaterial3D = tile.get_surface_override_material(0)
			mat.albedo_color = true_color
	
func _on_area_3d_mouse_entered() -> void:
	for tile in all_tiles:
		var mat : StandardMaterial3D = tile.get_active_material(0)
		mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
		mat.stencil_reference = 1
		mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_EQUAL
		
	in_focus = true
	#if Input.is_action_pressed("l_click"):
		#update_region_color(Color.INDIAN_RED)
	#if Input.is_action_pressed("r_click"):
		#update_region_color(Color.SKY_BLUE)


func _on_area_3d_mouse_exited() -> void:
	for tile in all_tiles:
		var mat : StandardMaterial3D = tile.get_active_material(0)
		mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_DISABLED
		
		
	
	in_focus = false

var scale_tween : Tween
var rot_tween : Tween

func spawn_animation():
	self.scale = Vector3(0.01,0.01,0.01)
	visible = true
	scale_tween = get_tree().create_tween()
	scale_tween.tween_property(self, "scale", Vector3(1,1,1), 0.3).set_trans(Tween.TRANS_ELASTIC)
	self.rotation_degrees.z = -90
	scale_tween = get_tree().create_tween()
	scale_tween.tween_property(self, "rotation_degrees", Vector3(0,0,0), 0.8).set_trans(Tween.TRANS_CIRC)
