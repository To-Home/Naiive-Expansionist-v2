@tool

extends Node3D

var astar = AStar3D.new()

#func _input(event: InputEvent) -> void:
	#if event.is_action_pressed("ui_accept"):
		#astar.clear()
		#setup_points()

@export var debug_time_sec = 5

@export var target_gridmap: GridMap

var astar_points


@export var run_astar : bool = false:
	set(value):
		if value == true:
			run_astar = false
			astar.clear()
			setup_points()

# A helper function to turn 3D coordinates into a unique ID
func _get_id(cell: Vector3) -> int:
	var int_pos = Vector3i(round(cell.x * 100), round(cell.y * 100), round(cell.z * 100))
	return hash(int_pos)

func get_cell_size(grid: GridMap) -> int:
	var local_pos1 = target_gridmap.map_to_local(Vector3(0,0,0))
	var global_pos1 = target_gridmap.to_global(local_pos1)
	
	var local_pos2 = target_gridmap.map_to_local(Vector3(1,0,0))
	var global_pos2 = target_gridmap.to_global(local_pos2)
	
	return global_pos2.x - global_pos1.x
	

#CHANGE ORDER TO DRAW THE SHAPES FIRST, AND DRAW THE LINES BASED ON THE SPAWNED SHAPES
#should_connect_edge SHOULD OBVIOUSLY CHANGE, TO CHECK THE TILE DATA INSTEAD
#run a for loop in tile data keys, then a nested loop for each coordinate, deciding to draw a line or not.

func setup_points():
	gen_map_dic_1()
	spawn_big_tiles()
	debug_draw_tile_data()
	
	#var all_cells = target_gridmap.get_used_cells()
	var cell_size = get_cell_size(target_gridmap)
	
	#CHECK ALL BLOCS
	for keys in tile_data.keys():
		

		#THEN CHECK ALL COORDINATES IN EACH BLOCK
		for coordinate in tile_data[keys]["coordinates"]:
			var global_pos = coordinate

			#global_pos.x -= float(get_cell_size(target_gridmap))/2
			#global_pos.z -= float(get_cell_size(target_gridmap))/2
			
			var start_x = global_pos.x - (cell_size / 2.0)
			var start_z = global_pos.z - (cell_size / 2.0)
			var y_pos = global_pos.y
			
			# Define all 4 corners
			var top_left = Vector3(start_x, y_pos, start_z)
			var top_right = Vector3(start_x + cell_size, y_pos, start_z)
			var bottom_left = Vector3(start_x, y_pos, start_z + cell_size)
			var bottom_right = Vector3(start_x + cell_size, y_pos, start_z + cell_size)
			
			#if tile_data[keys]["coordinates"].find(coordinate) == 0:
				#DebugDraw3D.draw_sphere(top_left, 0.5, Color.RED, debug_time_sec)
				#DebugDraw3D.draw_sphere(top_right,  0.5, Color.RED, debug_time_sec)
				#DebugDraw3D.draw_sphere(bottom_left, 0.5, Color.RED, debug_time_sec)
				#DebugDraw3D.draw_sphere(bottom_right, 0.5, Color.RED, debug_time_sec)
				
			var id_tl = _get_id(top_left)
			var id_tr = _get_id(top_right)
			var id_bl = _get_id(bottom_left)
			var id_br = _get_id(bottom_right)
			
			
			# AStar ignores add_point if the ID already exists, so this safely merges adjacent cell corners
			astar.add_point(id_tl, top_left)
			astar.add_point(id_tr, top_right)
			astar.add_point(id_bl, bottom_left)
			astar.add_point(id_br, bottom_right)
			
			
			# Define neighbors based on GridMap coordinates
			var neighbor_top = coordinate + Vector3(0, 0, -1)
			var neighbor_right = coordinate + Vector3(1, 0, 0)
			var neighbor_bottom = coordinate + Vector3(0, 0, 1)
			var neighbor_left = coordinate + Vector3(-1, 0, 0)
			
			
			# Top Edge
			if should_connect_edge_tiledata_based(keys, neighbor_top):
				astar.connect_points(id_tl, id_tr)
				#print(keys, neighbor_top)
				
			# Right Edge
			if should_connect_edge_tiledata_based(keys, neighbor_right):
				astar.connect_points(id_tr, id_br)
				
			# Bottom Edge
			if should_connect_edge_tiledata_based(keys, neighbor_bottom):
				astar.connect_points(id_br, id_bl)
				
			# Left Edge
			if should_connect_edge_tiledata_based(keys, neighbor_left):
				astar.connect_points(id_bl, id_tl)
				
				
			## Connect ONLY the perimeter of this specific occupied cell
			#astar.connect_points(id_tl, id_tr) # Top edge
			#astar.connect_points(id_tr, id_br) # Right edge
			#astar.connect_points(id_br, id_bl) # Bottom edge
			#astar.connect_points(id_bl, id_tl) # Left edge
			
			draw_debug_lines()
			
	spawn_visual_tiles()
	
	#for coordinate in all_cells:
		#
		##RUN ONLY FOR 2ND LAYER
		#if coordinate.y == 1:
			#
			##RUN ONLY FOR PLACEHOLDER GRIDS
			#if target_gridmap.get_cell_item(coordinate) >= 21:
				##coordinate.y# += 1
				##x.x -= float(get_cell_size(target_gridmap))/2
				##x.z += float(get_cell_size(target_gridmap))/2
				#var local_pos = target_gridmap.map_to_local(coordinate)
				#var global_pos = target_gridmap.to_global(local_pos)
				#
				##global_pos.x -= float(get_cell_size(target_gridmap))/2
				##global_pos.z -= float(get_cell_size(target_gridmap))/2
				#
				#var start_x = global_pos.x - (cell_size / 2.0)
				#var start_z = global_pos.z - (cell_size / 2.0)
				#var y_pos = global_pos.y
				#
				## Define all 4 corners
				#var top_left = Vector3(start_x, y_pos, start_z)
				#var top_right = Vector3(start_x + cell_size, y_pos, start_z)
				#var bottom_left = Vector3(start_x, y_pos, start_z + cell_size)
				#var bottom_right = Vector3(start_x + cell_size, y_pos, start_z + cell_size)
				#
				#var id_tl = _get_id(top_left)
				#var id_tr = _get_id(top_right)
				#var id_bl = _get_id(bottom_left)
				#var id_br = _get_id(bottom_right)
				#
				#
				## AStar ignores add_point if the ID already exists, so this safely merges adjacent cell corners
				#astar.add_point(id_tl, top_left)
				#astar.add_point(id_tr, top_right)
				#astar.add_point(id_bl, bottom_left)
				#astar.add_point(id_br, bottom_right)
				#
				#
				## Define neighbors based on GridMap coordinates (adjust if your axes differ)
				#var neighbor_top = coordinate + Vector3i(0, 0, -1)
				#var neighbor_right = coordinate + Vector3i(1, 0, 0)
				#var neighbor_bottom = coordinate + Vector3i(0, 0, 1)
				#var neighbor_left = coordinate + Vector3i(-1, 0, 0)
				#
				#
				## Top Edge
				#if should_connect_edge(target_gridmap.get_cell_item(coordinate), target_gridmap.get_cell_item(neighbor_top)):
					#astar.connect_points(id_tl, id_tr)
					#print(coordinate, neighbor_top)
					#
				## Right Edge
				#if should_connect_edge(target_gridmap.get_cell_item(coordinate), target_gridmap.get_cell_item(neighbor_right)):
					#astar.connect_points(id_tr, id_br)
					#
				## Bottom Edge
				#if should_connect_edge(target_gridmap.get_cell_item(coordinate), target_gridmap.get_cell_item(neighbor_bottom)):
					#astar.connect_points(id_br, id_bl)
					#
				## Left Edge
				#if should_connect_edge(target_gridmap.get_cell_item(coordinate), target_gridmap.get_cell_item(neighbor_left)):
					#astar.connect_points(id_bl, id_tl)
					#
					#
				### Connect ONLY the perimeter of this specific occupied cell
				##astar.connect_points(id_tl, id_tr) # Top edge
				##astar.connect_points(id_tr, id_br) # Right edge
				##astar.connect_points(id_br, id_bl) # Bottom edge
				##astar.connect_points(id_bl, id_tl) # Left edge
				#
				#draw_debug_lines()
				#
				#
				#
				##var corner1 = Vector3(global_pos.x + get_cell_size(target_gridmap), global_pos.y, global_pos.z)
				##var corner2 = Vector3(global_pos.x, global_pos.y, global_pos.z + get_cell_size(target_gridmap))
				##var corner3 = Vector3(global_pos.x + get_cell_size(target_gridmap), global_pos.y, global_pos.z + get_cell_size(target_gridmap))
				##
				##astar.add_point(_get_id(global_pos), global_pos)
				##astar.add_point(_get_id(corner1), corner1)
				##astar.add_point(_get_id(corner2), corner2)
				##astar.add_point(_get_id(corner3), corner3)
				#
				##print("added point, ", global_pos)
	#
	#
	##save_tile_shapes_as_data()
	#
	#
		#
		##connect_points()

func spawn_visual_tiles():
	print(tile_data.keys())
	for keys in tile_data:
		var region_shape : PackedVector2Array 
		for coor in tile_data[keys]["coordinates"]:
			region_shape.append(Vector2(coor.x - keys.x, coor.z - keys.z))
		var new_tile : visual_tile = preload("res://contents/regions/visual_tile.tscn").instantiate()
		polygons.add_child(new_tile)
		temp_tile_saver.append(new_tile)
		
		new_tile.global_position = keys
		new_tile.global_position.y = 0.4
		new_tile.gen_region(region_shape)
	
	for pos in target_gridmap.get_used_cells():
		if pos.y == 1:
			target_gridmap.set_cell_item(pos, -1)
			
var big_tiles = [22]

func is_big_tile(id: int) -> bool:
	if big_tiles.has(id):
		return true
		
	else:
		return false

func should_connect_edge_tiledata_based(tiledata_key: Vector3, neighbor_pos: Vector3) -> bool:
	# If tiledata key of current pos has target pos, dont draw line as they are connected bloc.
	if tile_data[tiledata_key]["coordinates"].has(neighbor_pos) == true:
		return false
	else:
		return true


func should_connect_edge(current_item: int, neighbor_item: int) -> bool:
	# If the current tile is an isolated tile, it ALWAYS draws its full perimeter
	if is_big_tile(current_item) == false:
		return true
		
	# If BOTH the current tile and the neighbor tile are big tiles,
	# they are merged. DO NOT draw the edge between them.
	if is_big_tile(current_item) and is_big_tile(neighbor_item):
		return false
		(print(current_item, neighbor_item))
	# In all other cases (neighbor is empty, or neighbor is an isolated tile), draw the edge
	return true

func draw_debug_lines():
	# Optional: Move your debug drawing here to verify connections
	for id in astar.get_point_ids():
		var pos = astar.get_point_position(id)
		var connections = astar.get_point_connections(id)
		for connected_id in connections:
			var connected_pos = astar.get_point_position(connected_id)
			DebugDraw3D.draw_line(pos, connected_pos, Color.YELLOW, debug_time_sec)
			
			

#LATER, ISOLATE THIS 'TILE_DATA' IN A MANAGER NODE. THIS WILL KEEP TRACK OF WHICH TILES DO WHAT, AND BELONGS TO WHO.
#MAP SHAPE WILL BE LOADED FROM BASE_MAP.TRES RESOURCE
#TILE DATA(COLORS, OWNERS, ID, ETC) WILL BE LOADED FROM 'TILE_DATA', WHICH IS RELIANT ONLY ON THE GRIDMAP NODE
#VISUAL TILE NODES CAN ALSO EVENTUALLY BE TIED WHEN THEY ARE SPAWNED
#NATURAL FLOW WOULD BE; 1. VISUAL TILE NODES ARE PLACED SEMI-RANDOMLY
#2. INVISIBLE GRIDMAP F2 WILL BE SETUP TO MARK WHERE CONNECTED TILES ARE PLACED
#3. TILE_DATA WILL BE SET UP
#or!!
#1. CAN GEN A FULL DIC ASSUMING ALL TILES ARE ISOLATED, ONLY MARKING WHERE CERTAIN CONNCECTED TILES 'MAY' SPAWN
#2. GO THROUGH POTENTIAL LOCATIONS, CHECKING IF A BIG TILE CAN SPAWN THERE
#3. IF YES, AND HAS DECIDED TO SPAWN, UPDATE THE DIC BY ERASING THE COORDINATES IT TAKES UP, AND MAKING A NEW ENTRY WITH MULTI COORDINATES
#4. WHEN FULL ITERATION IS DONE, SPAWN VISIBLE TILE NODES BASED ON DICTIONARY.


var tile_data : Dictionary

var tile_pool : Array[PackedVector2Array] = [PackedVector2Array([
	Vector2(0,0),Vector2(0,1),Vector2(0,2)]),
	
	PackedVector2Array([
	Vector2(0,0),Vector2(1,0),Vector2(2,0)]),
	
	PackedVector2Array([
	Vector2(0,0),Vector2(1,0),Vector2(0,1)]),
	
	PackedVector2Array([
	Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1),Vector2(2,1)]),
	
	]

#function to save every single tiles into tile data

########NOTE: LATER, to reduce dependancy from 3D node (gridmap), read directly from the map resource that has been selected, instead of reading from gridmap.
func gen_map_dic_1():
	tile_data.clear()
	var all_registered_pos : Array
	
	for pos in target_gridmap.get_used_cells():
		
		if pos.y == 1:
			
			var connected_tiles : Array
			
			#var local_pos = target_gridmap.map_to_local(pos)
			
			var global_pos = target_gridmap.to_global(target_gridmap.map_to_local(pos))
			
			global_pos.y += 0.5
			
			connected_tiles.append(global_pos)
			all_registered_pos.append(global_pos)
			
			connected_tiles.sort()
			
			tile_data[global_pos] = {
				"coordinates": connected_tiles,
				"type": target_gridmap.get_cell_item(pos),
				"owner": 0,
				"color": Color(randf_range(0,1),randf_range(0,1),randf_range(0,1), 1) #DEBUG PURPOSE
			}
	

				#if has appendable adj tile, loop til unavailable
	
	
func spawn_big_tiles():
	#temp save as keys will be deleted in the for loop
	var tempkeys = tile_data.keys().duplicate(true)
	#shuffle order for a bit of randomness
	tempkeys.shuffle()
	for keys in tempkeys:
		if tile_data.keys().has(keys) == true:
			if is_big_tile(tile_data[keys]["type"]) == true:
				var possible_tiles: Array
				for tile in tile_pool:
					if check_if_can_spawn_tile(keys, tile) == true:
						possible_tiles.append(tile)
					
				if possible_tiles.size() > 0:
					spawn_tile(keys, possible_tiles.pick_random())
					
				

func check_if_can_spawn_tile(pos: Vector3, shape: PackedVector2Array) -> bool:
	var can_spawn = true
	
	#check all expanding positions;
	for check_pos in shape:
		var target_pos = Vector3(pos.x + check_pos.x, pos.y, pos.z + check_pos.y)
		#if that tile is already gone(taken), then no
		if tile_data.has(target_pos) == false:
			can_spawn = false
		#or if that tile is the center of what is expanded, then no
		else:
			if tile_data[target_pos]["coordinates"].size() != 1 or is_big_tile(tile_data[target_pos]["type"]) == false:
				can_spawn = false
				
	return can_spawn

var temp_tile_saver : Array
func spawn_tile(pos: Vector3, shape: PackedVector2Array):

	#check all expanding positions;
	for check_pos in shape:
		if check_pos != Vector2.ZERO:
			var target_pos = Vector3(pos.x + check_pos.x, pos.y, pos.z + check_pos.y)
			tile_data.erase(target_pos)
			
			tile_data[pos]["coordinates"].append(target_pos)
			
		
			#tile_data[pos]["type"] = UPDATE TYPE HERE
		
		

func debug_draw_tile_data():
	for keys in tile_data.keys():
		
		DebugDraw3D.draw_text(tile_data[keys]["coordinates"][0], str(tile_data.keys().find(keys)), 100, tile_data[keys]["color"],debug_time_sec)
		
		DebugDraw3D.draw_points(tile_data[keys]["coordinates"], DebugDraw3D.POINT_TYPE_SQUARE, 0.5, tile_data[keys]["color"], debug_time_sec)
		#print("point drawn!")
		
		
	print(tile_data)
	print(tile_data.keys().size())
	
@onready var polygons: Node3D = $"../Polygons"

@export var reset_tiles : bool = false:
	set(value):
		if value == true:
			reset_tiles = false
			reset_polygon()


func reset_polygon():
	for tile in temp_tile_saver:
		tile.queue_free()

var color_pool = [Color.RED,Color.BLUE,Color.GREEN,Color.ORANGE]

func spawn_soldier(color : Color = color_pool.pick_random()):
	var new = preload("res://contents/soldier/base_visual_soldier.tscn")
	var new_soldier : base_visual_soldier = new.instantiate()
	self.add_child(new_soldier)
	new_soldier.mycolor = color
	
	var all_pos : Array = []
	

	for x in astar.get_point_ids():
		all_pos.append(x)
	
	var pos = astar.get_point_position(all_pos.pick_random())
	
	#wrong wrong wrong... check for gridmap on each 4 corners, not the astar points
	var has_up = false
	var has_down = false
	var has_left = false
	var has_right = false
	
	for x in astar.get_point_ids():

		var ref_pos = astar.get_point_position(x)
		if ref_pos.x == pos.x - 1 and ref_pos.z == pos.z:
			has_left = true
		if ref_pos.x == pos.x + 1 and ref_pos.z == pos.z:
			has_right = true
		if ref_pos.z == pos.z - 1 and ref_pos.x == pos.x:
			has_up = true
		if ref_pos.z == pos.z + 1 and ref_pos.x == pos.x:
			has_down = true
		
	new_soldier.global_position = pos
	new_soldier.position.y = 0.6
	
	var modifier : float = new_soldier.outer_circle.radius
	modifier /= 2
	print("modi ", modifier)
	print("pos ", pos)
	
	print("has_up ", has_up)
	print("has_down ", has_down)
	print("has_left ", has_left)
	print("has_right ", has_right)
	
	if has_up == false:
		new_soldier.global_position.z += modifier
	if has_down == false:
		new_soldier.global_position.z -= modifier
	if has_left == false:
		new_soldier.global_position.x += modifier
	if has_right == false:
		new_soldier.global_position.x -= modifier
