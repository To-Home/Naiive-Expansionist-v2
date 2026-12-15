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
	#var int_pos = Vector3i(round(cell.x * 100), round(cell.y * 100), round(cell.z * 100))
	return hash(cell)

func get_cell_size(grid: GridMap) -> float:
	var local_pos1 = grid.map_to_local(Vector3(0,0,0))
	var global_pos1 = grid.to_global(local_pos1)
	
	var local_pos2 = grid.map_to_local(Vector3(1,0,0))
	var global_pos2 = grid.to_global(local_pos2)
	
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
			
			
	
	for point_id in astar.get_point_ids():
		if astar.get_point_connections(point_id).size() == 0:
			astar.remove_point(point_id)
	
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
		new_tile.my_entry = keys
		new_tile.global_position.y = 0.4
		new_tile.gen_region(region_shape)
		
		
	
	for pos in target_gridmap.get_used_cells():
		if pos.y == 1:
			target_gridmap.set_cell_item(pos, -1)
	
	temp_tile_saver.shuffle()
	await get_tree().create_timer(0.5).timeout
	var delay = 0.05
	for tile in temp_tile_saver:
		await get_tree().create_timer(delay).timeout
		tile.spawn_animation()
		if delay > 0.01:
			delay -= 0.01
			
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
		#(print(current_item, neighbor_item))
	# In all other cases (neighbor is empty, or neighbor is an isolated tile), draw the edge
	return true

func draw_debug_lines():
	# Optional: Move your debug drawing here to verify connections
	var allpoints : Array
	for id in astar.get_point_ids():
		var pos = astar.get_point_position(id)
		allpoints.append(pos)
		var connections = astar.get_point_connections(id)
		for connected_id in connections:
			var connected_pos = astar.get_point_position(connected_id)
			DebugDraw3D.draw_line(pos, connected_pos, Color.YELLOW, debug_time_sec)
		
	
	DebugDraw3D.draw_points(allpoints, DebugDraw3D.POINT_TYPE_SPHERE, 0.2, Color.BLACK, debug_time_sec)
			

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
	Vector2(0,0),Vector2(0,-1),Vector2(0,1)]),
	
	PackedVector2Array([
	Vector2(0,0),Vector2(-1,0),Vector2(1,0)]),
	
	PackedVector2Array([
	Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(-1,0)]),
	
	PackedVector2Array([
	Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(-1,0),Vector2(0,-1)]),
	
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
				"owner": -1,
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

var temp_tile_saver : Array[visual_tile]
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

var color_pool = [Color.RED,]

var all_soldiers : Array[base_visual_soldier]

func spawn_soldier(player_id : int = 0):
	
	##datafy internally
	
	#currently just random spawn; later switch to fixed spawn.
	var all_pos : Array = []
	for x in astar.get_point_ids():
		all_pos.append(x)
	var pos_id = all_pos.pick_random()
	var pos = astar.get_point_position(pos_id)

	#list data
	var new_soldier_id = hash(player_data[current_player_id])
	soldier_data[new_soldier_id] = {
		"owner_id" : player_id,
		"position_id" : pos_id,
		"trail" : []
	}
	
	
	
	player_data[current_player_id]["soldier_count"] += 1
	player_data[current_player_id]["soldier_ids"].append(new_soldier_id)
	
	
	
	##SPAWN VISUAL SOLDIER (COULD BE DETACHED LATER WHEN MAKING NO VISUAL VERSION
	
	#spawn visual soldier
	var new = preload("res://contents/soldier/base_visual_soldier.tscn")
	var new_soldier : base_visual_soldier = new.instantiate()
	self.add_child(new_soldier)
	
	all_soldiers.append(new_soldier)
	
	#setup variables
	new_soldier.mycolor = player_data[player_id]["color"]
	new_soldier.soldier_id = new_soldier_id
	
	#adjust visual position
	var has_tl = false
	var has_tr = false
	var has_bl = false
	var has_br = false
	
	for keys in tile_data.keys():
		var ycoor: float = tile_data[keys]["coordinates"].pick_random().y
		if tile_data[keys]["coordinates"].has(Vector3(pos.x - (get_cell_size(target_gridmap)/2), ycoor, pos.z - (get_cell_size(target_gridmap)/2))):
			
			has_tl = true
		if tile_data[keys]["coordinates"].has(Vector3(pos.x + (get_cell_size(target_gridmap)/2), ycoor, pos.z - (get_cell_size(target_gridmap)/2))):
			has_tr = true
		if tile_data[keys]["coordinates"].has(Vector3(pos.x - (get_cell_size(target_gridmap)/2), ycoor, pos.z + (get_cell_size(target_gridmap)/2))):
			has_bl = true
		if tile_data[keys]["coordinates"].has(Vector3(pos.x + (get_cell_size(target_gridmap)/2), ycoor, pos.z + (get_cell_size(target_gridmap)/2))):
			has_br = true
	

	new_soldier.global_position = pos
	new_soldier.position.y = 0.6
	
	var modifier : float = new_soldier.cone.radius
	modifier /= 3
	print("modi ", modifier)
	print("pos ", pos)
	
	print("has_tl ", has_tl)
	print("has_tr ", has_tr)
	print("has_bl ", has_bl)
	print("has_br ", has_br)
	
	new_soldier.soldier_mesh.position = Vector3.ZERO
	
	if has_tl == true and has_tr == true and has_bl == true and has_br == true:
		pass
	else:
		if has_tl == false:
			new_soldier.soldier_mesh.position.x += modifier
			new_soldier.soldier_mesh.position.z += modifier * 2
		if has_tr == false:
			new_soldier.soldier_mesh.position.x -= modifier
			new_soldier.soldier_mesh.position.z += modifier *  2
		if has_bl == false:
			new_soldier.soldier_mesh.position.x += modifier
			new_soldier.soldier_mesh.position.z -= modifier
		if has_br == false:
			new_soldier.soldier_mesh.position.x -= modifier
			new_soldier.soldier_mesh.position.z -= modifier
		
		new_soldier.soldier_mesh.position.x = clampf(new_soldier.soldier_mesh.position.x, -modifier, modifier)
		new_soldier.soldier_mesh.position.z = clampf(new_soldier.soldier_mesh.position.z, -modifier, modifier*2)
	
	
	#setup signals
	new_soldier.connect("on_soldier_clicked", soldier_selected)
	new_soldier.connect("on_move_requested", move_soldier_to)
	new_soldier.connect("move_complete", soldier_moved)
	#new_soldier.arrow_mouse_entered.connect(darken_world)
	#new_soldier.arrow_mouse_exited.connect(lighten_world)
	
	#if has_up == false:
		#new_soldier.global_position.z += modifier
	#if has_down == false:
		#new_soldier.global_position.z -= modifier
	#if has_left == false:
		#new_soldier.global_position.x += modifier
	#if has_right == false:
		#new_soldier.global_position.x -= modifier
	#var c1 : Callable = soldier_selected
	#c1 = c1.bind(new_soldier, 1)



var sel_soldier : base_visual_soldier
func assign_current_soldier(soldier: base_visual_soldier):
	sel_soldier = soldier




var soldier_data : Dictionary = {
	
	0 : {
		"owner_id" : 0,
		"position_id" : 0,
		"trail" : []
	}
	
}

var trail_data: Dictionary

func _ready() -> void:
	player_data.clear()
	soldier_data.clear()
	gen_player_data()



func get_soldier_possible_move_dir(soldier_id: int, move_distance: int = 1) -> Array:
	#if id is valid,
	if soldier_data.has(soldier_id):
		var pos_id = soldier_data[soldier_id]["position_id"]
		
		var directions = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
		var possible_dir = []
		
		#check for each 4 directions
		for dir in directions:
			var ref_id = pos_id
			var can_connect = true
			
			#if a point exists and is connected in that direction,
			#repeating for however many tiles it will move for
			for x in move_distance:
				if check_if_point_exist_and_connected(ref_id, dir) == true and check_if_point_unoccupied(ref_id, dir) == true:
					ref_id = astar.get_closest_point(astar.get_point_position(ref_id) + dir)
				else:
					can_connect = false
			
			if can_connect == true:
				possible_dir.append(dir)
		
		#update the soldier_data with the final possible moves
		return possible_dir
	
	#return an empty array if id is invalid
	else:
		return []
		
#trigger when a visual soldier is pressed
func soldier_selected(soldier : base_visual_soldier, length = 2):
	#selected node
	#current_selection = soldier
	#setup visuals
	
	soldier.is_selected = true
	add_selection(soldier)
	#for s in all_soldiers:
		#if s == soldier:
			#soldier.is_selected = true
		#else:
			#soldier.is_selected = false
			
	
	#setup arrows
	if length == 0:
		pass
		
	else:
		var possible_dir = get_soldier_possible_move_dir(soldier.soldier_id, length)
		
		for dir in possible_dir:
			soldier.spawn_arrow(dir, length)
				
				
func check_if_point_exist_and_connected(from_id: int, to_direction: Vector3) -> bool:
	var point_is_connected = false
	
	var starting_pos = astar.get_point_position(from_id)
	var detected_point = astar.get_closest_point(starting_pos + to_direction)
	if astar.get_point_position(detected_point) == (starting_pos + to_direction):
		if astar.are_points_connected(from_id, detected_point) == true:
			point_is_connected = true
	
	return point_is_connected

func check_if_point_unoccupied(from_id: int, to_direction: Vector3) -> bool:
	var point_unoccupied = true
	
	var starting_pos = astar.get_point_position(from_id)
	var detected_point = astar.get_closest_point(starting_pos + to_direction)
	if astar.get_point_position(detected_point) == (starting_pos + to_direction):
		for x in soldier_data:
			if soldier_data[x]["position_id"] == detected_point:
				point_unoccupied = false
	
	return point_unoccupied


func move_soldier_to(direction: Vector3,length: int,soldier: base_visual_soldier):
	var data: Dictionary = soldier_data[soldier.soldier_id]
	var starting_id = data["position_id"]
	var destination_position: Vector3 = astar.get_point_position(starting_id)

	#if data["trail"].is_empty():
		#data["trail"].append(starting_id)

	for x in length:
		destination_position += direction

	var destination_id = astar.get_closest_point(destination_position)

	# Includes starting point, intermediate points, and destination.
	var travelled_path: PackedInt64Array = astar.get_id_path(
		starting_id,
		destination_id
	)

	# Skip index 0 because it is the starting position.
	for x in range(1, travelled_path.size()):
		var current_point: int = travelled_path[x]
		data["position_id"] = current_point
		
		var pos1_vec = Vector2(astar.get_point_position(travelled_path[x]).x, astar.get_point_position(travelled_path[x]).z)
		var pos2_vec = Vector2(astar.get_point_position(travelled_path[x-1]).x, astar.get_point_position(travelled_path[x-1]).z)
		var path = order_vector2(pos1_vec, pos2_vec)
		on_soldier_move(soldier, path, pos1_vec)

	soldier.move_animation(astar.get_point_position(destination_id))
	
func order_vector2(a: Vector2, b: Vector2) -> Array[Vector2]:
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		return [a, b]
	return [b, a]
	
#should divide data update and visual update
func on_soldier_move(soldier : base_visual_soldier, path : Array[Vector2], entered_point : Vector2):
	var data: Dictionary = soldier_data[soldier.soldier_id]
	var met_ally = false
	
	#trail data holds array[vector2], point is vector2
	for point in path:
		for key in trail_data.keys():
			if key.has(point):
				for s_id in trail_data[key]:
					if soldier_data[s_id]["owner_id"] != data["owner_id"]:
						for s in all_soldiers:
							if s.soldier_id == s_id:
								s.reset_trail(Vector3(point.x, 1, point.y))
								queued_reset_trails.append(s)
					elif point == entered_point:
						met_ally = true
						
	if queued_reset_trails.is_empty() == false:
		for s in queued_reset_trails:
			for t in soldier_data[s.soldier_id]["trail"]:
				if trail_data[t].size() > 1:
					trail_data[t].erase(s.soldier_id)
				else:
					trail_data.erase(t)
					
			soldier_data[s.soldier_id]["trail"].clear()
				
	
	#register new trail data
	if data["trail"].has(path) == false:
		data["trail"].append(path)
	
	if trail_data.has(path) == false:
		trail_data[path] = [soldier.soldier_id]
	else:
		if trail_data[path].has(soldier.soldier_id) == false:
			trail_data[path].append(soldier.soldier_id)
		
	

	if met_ally == true:
		#check if trail made a closed branch
		var all_cells : Array[Vector2]
		
		for key in tile_data.keys():
			for pos in tile_data[key]["coordinates"]:
				all_cells.append(Vector2(pos.x,pos.z))
		
		#find the two cells that the path is splitting
		var cell_width = get_cell_size(target_gridmap)
		var adj_cell1 : Vector2
		var adj_cell2 : Vector2
		
		if path[0].x == path[1].x:
			adj_cell1 = Vector2(path[0].x + (cell_width/2), (path[0].y + path[1].y)/2)
			adj_cell2 = Vector2(path[0].x - (cell_width/2), (path[0].y + path[1].y)/2)
		else:
			adj_cell1 = Vector2((path[0].x + path[1].x)/2, path[0].y + (cell_width/2))
			adj_cell2 = Vector2((path[0].x + path[1].x)/2, path[0].y - (cell_width/2))
		#then check if the cell is in an closed branch or a open branch
		var closed_cells : Array
		print("debug 1", all_cells)
		print("debug 2", adj_cell1, adj_cell2)
		
		if all_cells.has(adj_cell1):
			var result= simulate_floodfill(adj_cell1, all_cells)
			if result != null:
				closed_cells = result
		if all_cells.has(adj_cell2):
			var result= simulate_floodfill(adj_cell2, all_cells)
			if result != null:
				closed_cells = result
		
		var ref_y = tile_data.keys().pick_random().y
		for cell in closed_cells:
			var vector3ed_cell = Vector3(cell.x, ref_y, cell.y)
			if tile_data.has(vector3ed_cell):
				#queued_tiles.append(vector3ed_cell)
				for tile in temp_tile_saver:
					if tile.my_entry == vector3ed_cell:
						queued_tiles.append(tile)


func simulate_floodfill(starting_cell: Vector2, reference: Array):
	var visited : Array
	var queue: Array = [starting_cell]
	
	visited.append(starting_cell)
	print("ff debug 1", starting_cell)
	print("ff debug 2",  reference)
	
	#var c = Color(randf_range(0,1),randf_range(0,1),randf_range(0,1),1)
	var target_trails : Array[base_visual_soldier] = []
	
	while queue.is_empty() == false:
		var tile = queue.pop_front()
		#DebugDraw3D.draw_sphere(Vector3(tile.x,1,tile.y),0.5,c,1)
		
		for direction in [
			Vector2.RIGHT,
			Vector2.LEFT,
			Vector2.UP,
			Vector2.DOWN
		]:
			var cell_width := get_cell_size(target_gridmap)
			var adjacent = tile + direction * cell_width
			
			if visited.has(adjacent) == false:
				if has_trail_between(tile, adjacent, target_trails) == false:
					#if the reference pool (typically all tiles in map) has the adjacent tile, continue looping
					if reference.has(adjacent) == true:
						visited.append(adjacent)
						queue.append(adjacent)
						
					#otherwise, aka if it hit a open outlet, stop looping; this is an open branch
					else:
						return null
	
	queued_reset_trails.append_array(target_trails)
	
	return visited
	
func has_trail_between(a: Vector2, b: Vector2, trail_ids : Array[base_visual_soldier] = []) -> bool:
	var trail_a: Vector2
	var trail_b: Vector2
	
	var cell_width = get_cell_size(target_gridmap)
	#need to normalize dir
	var direction = (b - a) / cell_width
	
	if direction == Vector2.RIGHT:
		trail_a = Vector2(a.x + (cell_width/2), a.y - (cell_width/2))
		trail_b = Vector2(a.x + (cell_width/2), a.y + (cell_width/2))
	elif direction == Vector2.LEFT:
		trail_a = Vector2(a.x-(cell_width/2), a.y -(cell_width/2))
		trail_b = Vector2(a.x-(cell_width/2), a.y + (cell_width/2))
	elif direction == Vector2.DOWN:
		trail_a = Vector2(a.x - (cell_width/2), a.y + (cell_width/2))
		trail_b = Vector2(a.x + (cell_width/2), a.y + (cell_width/2))
	elif direction == Vector2.UP:
		trail_a = Vector2(a.x - (cell_width/2), a.y - (cell_width/2))
		trail_b = Vector2(a.x + (cell_width/2), a.y - (cell_width/2))
	else:
		return false
	
	var virtual_trail = order_vector2(trail_a, trail_b)
	
	if trail_data.has(virtual_trail) == true:
		for id in trail_data[virtual_trail]:
			for s in all_soldiers:
				if s.soldier_id == id:
					if trail_ids.has(s) == false:
						trail_ids.append(s)
		
	return trail_data.has(virtual_trail)
	
	
var queued_tiles : Array
var queued_reset_trails : Array[base_visual_soldier]

func soldier_moved(soldier : base_visual_soldier):
	var data: Dictionary = soldier_data[soldier.soldier_id]
	if data["trail"].is_empty():
		soldier.reset_trail()
	
	for s in queued_reset_trails:
		for t in soldier_data[s.soldier_id]["trail"]:
			if trail_data[t].size() > 1:
				trail_data[t].erase(s.soldier_id)
			else:
				trail_data.erase(t)
					
		s.reset_trail()
		soldier_data[s.soldier_id]["trail"].clear()
	
	for tile in queued_tiles:
		if tile_data[tile.my_entry]["owner"] != data["owner_id"]:
			tile.update_region_color(player_data[data["owner_id"]]["color"])
			tile_data[tile.my_entry]["owner"] = data["owner_id"]
			tile_data[tile.my_entry]["color"] = player_data[data["owner_id"]]["color"]
			
			await get_tree().create_timer(0.05).timeout
	
	
	queued_tiles.clear()
	queued_reset_trails.clear()
	
	remove_selection(soldier)
	



	
var max_player = 2

var current_player_id = 0

var player_data = {
	1 : {
		"coin" : 0,
		"soldier_count" : 0,
		"soldier_ids" : [],
		"color": Color.RED
	},
	
}



var player_color_data= {
	0: Color.RED,
	1: Color.DODGER_BLUE,
	2: Color.WEB_GREEN,
	3: Color.ORANGE
}

func gen_player_data():
	for x in max_player:
		player_data[x] = {
			"coin": 0,
			"soldier_count": 0,
			"soldier_ids": [],
			"color": player_color_data[x]
		}
		



#later detach to input component
var max_selection : int = 2
var current_selection : Array[Node]

func add_selection(target : Node):
	if current_selection.is_empty() == true:
		darken_world()
		
	if max_selection > current_selection.size():
		current_selection.append(target)
	else:
		remove_last_selection()
		current_selection.append(target)
		
	if target.get("is_selected") != null:
		target.is_selected = true

func remove_selection(target : Node):
	if target.get("is_selected") != null:
		target.is_selected = false
	current_selection.erase(target)
	
	if current_selection.is_empty() == true:
		lighten_world()
		
func remove_last_selection():
	if current_selection.size() > 0:
		var target : Node = current_selection[current_selection.size()-1]
		if target.get("is_selected") != null:
			target.is_selected = false
		current_selection.erase(target)
	if current_selection.is_empty() == true:
		lighten_world()
		
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("r_click"):
		print("dhidh")
		remove_last_selection()


@onready var world_environment: WorldEnvironment = $"../WorldEnvironment"
@onready var omni_light_3d: OmniLight3D = $"../OmniLight3D"
@onready var omni_light_3d_2: OmniLight3D = $"../OmniLight3D2"
@onready var directional_light_3d: DirectionalLight3D = $"../DirectionalLight3D"

func darken_world():
	print("sssssss")
	var t = create_tween()
	t.tween_property(world_environment.environment, "adjustment_contrast", 1.10, 0.1)
	
	var t2 = create_tween()
	t2.tween_property(directional_light_3d, "light_energy", 0.7, 0.2)
	
func lighten_world():
	print("sssssss")
	var t = create_tween()
	t.tween_property(world_environment.environment, "adjustment_contrast", 1.08, 0.1)
	
	var t2 = create_tween()
	t2.tween_property(directional_light_3d, "light_energy", 1, 0.1)
	
