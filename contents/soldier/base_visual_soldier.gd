extends Node3D

class_name base_visual_soldier

@export var mycolor : Color:
	set(value):
		mycolor = value
		
		if is_node_ready():
			update_outer_color()

@onready var soldier_mesh: Node3D = $SoldierMesh

@onready var inner_circle: CSGCylinder3D = $SoldierMesh/InnerCircle
@onready var cone: CSGCylinder3D = $SoldierMesh/Cone

@onready var omni_light_3d: OmniLight3D = $SoldierMesh/OmniLight3D

#reference code that the data manager will reference this visual node by.
#also the id that will be stored inside the soldier_dic
#avoid saving other 'data' in this scene as it is for display purposes only
var soldier_id : int

#var available_moves : Array
#var position_id : int


func _ready() -> void:
	update_outer_color()

@onready var outer_circle_subtract: CSGCylinder3D = $SoldierMesh/Cone/OuterCircleSubtract

func update_outer_color():

	
	var mat = cone.material
	mat.albedo_color = mycolor
	omni_light_3d.light_color = mycolor
	
	#outer_circle_subtract.material = mat
	#inner_circle.material = mat.duplicate(true)
	#
var size_tween : Tween
var pos_tween : Tween
var arrow_tween : Tween



func _on_area_3d_mouse_entered() -> void:

	if is_selected == false:
		var mat: StandardMaterial3D = cone.material
		mat.stencil_reference = 10
		print("entered!")
		size_tween = get_tree().create_tween()
		size_tween.tween_property(soldier_mesh, "scale", Vector3(2,2,2), 0.5).set_trans(Tween.TRANS_ELASTIC)


func _on_area_3d_mouse_exited() -> void:

	if is_selected == false:

		var mat: StandardMaterial3D = cone.material
		mat.stencil_reference = 0
		if size_tween != null:
			size_tween.kill()
		if pos_tween != null:
			pos_tween.kill()
		
			
		size_tween = get_tree().create_tween()
		size_tween.tween_property(soldier_mesh, "scale", Vector3(1,1,1), 0.1)
		
		pos_tween = get_tree().create_tween()
		pos_tween.tween_property(soldier_mesh, "position", Vector3.ZERO, 0.2)
		
		
		
@onready var arrows: Node = $arrows

var is_selected = false:
	set(value):
		is_selected = value
		if value == true:# and is_selected == false:
			selected()
		elif value == false:# and is_selected == true:
			deselected()
			
			
		
		
func selected():
	if size_tween != null:
		size_tween.kill()
	var mat: StandardMaterial3D = cone.material
	mat.stencil_reference = 10
	size_tween = get_tree().create_tween()
	size_tween.tween_property(soldier_mesh, "scale", Vector3(0.9,0.9,0.9), 0.1)
	pos_tween = get_tree().create_tween()
	pos_tween.tween_property(soldier_mesh, "position", Vector3(0,-1.3,0), 0.4).set_trans(Tween.TRANS_ELASTIC)	
	
	arrow_tween = get_tree().create_tween()
	arrow_tween.tween_property(arrows, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).from(Vector3(0.01,0.01,0.01))
	
	
func deselected():
	_on_area_3d_mouse_exited()
	
	if arrow_tween != null:
		arrow_tween.kill()	
		
	arrow_tween = get_tree().create_tween()
	arrow_tween.tween_property(arrows, "scale", Vector3(0.01,0.01,0.01), 0.2)
	
	reset_preview_trail()
	
	for child in arrows.get_children():
		child.queue_free()
	

func _on_area_3d_select_requested() -> void:
	on_soldier_clicked.emit(self)


signal on_soldier_clicked(target : base_visual_soldier)


func spawn_arrow(direction: Vector3, length : int):
	#var new_arrow: base_visual_arrow = preload("res://contents/soldier/base_visual_arrow.tscn").instantiate()
	#arrows.add_child(new_arrow)
	#new_arrow.material = cone.material
	#new_arrow.dir = direction
	#new_arrow.length = length
	#new_arrow.position = direction*length*0.8
	#new_arrow.connect("on_arrow_pressed_to_dir", request_move)
	#
	#if direction.x == 1:
		#new_arrow.rotation_degrees.y = 0
	#if direction.x == -1:
		#new_arrow.rotation_degrees.y = -180
		#
	#if direction.z == 1:
		#new_arrow.rotation_degrees.y = -90
	#if direction.z == -1:
		#new_arrow.rotation_degrees.y = 90
		#
	#new_arrow.position.y = 0.3
	#new_arrow.length = length
	
	
	var new_temp_soldier: temp_soldier = preload("res://contents/soldier/temp_soldier.tscn").instantiate()
	arrows.add_child(new_temp_soldier)
	new_temp_soldier.update_color(mycolor)
	new_temp_soldier.dir = direction
	new_temp_soldier.length = length
	new_temp_soldier.position = (direction * length)
	
	new_temp_soldier.connect("on_arrow_pressed_to_dir", request_move)
	new_temp_soldier.connect("on_arrow_mouse_entered", arrow_entered)
	new_temp_soldier.connect("on_arrow_mouse_exited", arrow_exited)

signal on_move_requested(dir: Vector3, length: int, me : base_visual_soldier)

func request_move(dir: Vector3, length: int):
	on_move_requested.emit(dir, length, self)

signal arrow_mouse_entered(arrow: temp_soldier, me : base_visual_soldier)
signal arrow_mouse_exited(arrow: temp_soldier, me : base_visual_soldier)

func arrow_entered(arrow: temp_soldier):
	print("dddddd")
	arrow_mouse_entered.emit()
	preview_trail(arrow.global_position)
	
func arrow_exited(arrow: temp_soldier):
	print("dddddd")
	arrow_mouse_exited.emit()
	
	reset_preview_trail()
	
var move_time = 0.2
signal move_complete
func move_animation(target_pos : Vector3):
	
	
	var t1 : Tween
	t1 = get_tree().create_tween()
	draw_trail(target_pos)
	t1.tween_property(self, "global_position", Vector3(target_pos.x,global_position.y,target_pos.z), move_time)#.set_trans(Tween.TRANS_ELASTIC)
	
	
	position.y = 0.6
	if arrow_tween != null:
		arrow_tween.kill()	
		
	arrow_tween = get_tree().create_tween()
	arrow_tween.tween_property(arrows, "scale", Vector3(0.01,0.01,0.01), 0.1)
	

	await get_tree().create_timer(0.3).timeout
	is_selected = false
	
	move_complete.emit(self)


var trail_meshes:Array[MeshInstance3D] = []

func draw_trail(target_pos : Vector3, anim_time = move_time):
	var startpos = self.global_position
	var dir : Vector3 = target_pos - startpos
	#var segment: float = 10
	#var distance = dir / segment
	#
	var box_width = 0.2
	
	var length : float = 1
	var box_size : Vector3 = Vector3.ZERO
	var box_pos : Vector3 = global_position
	box_pos.y -= 0.1
	
	if dir.x != 0:
		length = dir.x
		box_size = Vector3(length, 1, box_width)
		box_pos.x += length/2
	elif dir.z != 0:
		length = dir.z
		box_size = Vector3(box_width, 1, length)
		box_pos.z += length/2
		
	#var new_trails = []
	var last_trail : MeshInstance3D
	
	#last and first box
	for x in range(3):
		var new_tile : MeshInstance3D
		
		if x == 0 or x == 2:
			new_tile = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
		else:
			new_tile = preload("res://assets_3d/tiles/005_cube_midmid.tscn").instantiate()
			
		trail_meshes.append(new_tile)
		self.add_sibling(new_tile)
			
		if x == 0:
			new_tile.visible = true
			#new_trails.append(new_tile)
			new_tile.scale = Vector3(box_width,1,box_width)
			new_tile.global_position.x = self.global_position.x
			new_tile.global_position.z = self.global_position.z
			new_tile.global_position.y = self.global_position.y - 0.1
		elif x == 2:
			new_tile.visible = false
			#new_trails.append(new_tile)
			new_tile.scale = Vector3(box_width,1,box_width)
			new_tile.global_position.x = target_pos.x
			new_tile.global_position.z = target_pos.z
			new_tile.global_position.y = self.global_position.y - 0.1
			last_trail = new_tile
		else:
			new_tile.visible = true
			#new_trails.append(new_tile)
			new_tile.scale = Vector3(box_width,1,box_width)
			new_tile.global_position.x = self.global_position.x
			new_tile.global_position.z = self.global_position.z
			new_tile.global_position.y = self.global_position.y - 0.1
			
			var t = self.create_tween()
			t.tween_property(new_tile, "global_position", box_pos, anim_time)
			var t2 = self.create_tween()
			t2.tween_property(new_tile, "scale", box_size, anim_time)
			
		var mat : StandardMaterial3D = new_tile.get_surface_override_material(0).duplicate(true)
		mat.albedo_color = mycolor
		new_tile.set_surface_override_material(0,mat)
		
	
	
	await get_tree().create_timer(anim_time).timeout
	last_trail.visible = true
	
	
	#for x in segment:
		#var loc = self.global_position + (distance * x)
		#var new_tile : MeshInstance3D = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
		#if x != 0:
			#new_tile.visible = false
			#new_trails.append(new_tile)
			#
		#if x != 0 and x != segment - 1:
			#if dir.x != 0:
				#new_tile.scale = Vector3(0.2,1,0.2)
			#elif dir.z != 0:
				#new_tile.scale = Vector3(0.2,1,0.2)
		#else:
			#new_tile.scale = Vector3(0.2,1,0.2)
			#
		#trail_meshes.append(new_tile)
		#self.add_sibling(new_tile)
		#new_tile.global_position.x = loc.x
		#new_tile.global_position.z = loc.z
		#new_tile.global_position.y = self.global_position.y - 0.1
		#
		#var mat : StandardMaterial3D = new_tile.get_surface_override_material(0).duplicate(true)
		#mat.albedo_color = mycolor
		#new_tile.set_surface_override_material(0,mat)
		#
		
	#for x in new_trails:
		#await get_tree().create_timer((move_time)/(segment)).timeout
		#x.visible = true


func preview_trail(target_pos : Vector3, anim_time = 0):
	var startpos = self.global_position
	var dir : Vector3 = target_pos - startpos
	var box_width = 0.21
	
	var length : float = 1
	var box_size : Vector3 = Vector3.ZERO
	var box_pos : Vector3 = global_position
	box_pos.y -= 0.1
	
	if dir.x != 0:
		length = dir.x
		box_size = Vector3(length, 1.01, box_width)
		box_pos.x += length/2
	elif dir.z != 0:
		length = dir.z
		box_size = Vector3(box_width, 1.01, length)
		box_pos.z += length/2
		
	#var new_trails = []
	var last_trail : MeshInstance3D
	
	#last and first box
	for x in range(3):
		var new_tile : MeshInstance3D
		
		if x == 0 or x == 2:
			new_tile = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
		else:
			new_tile = preload("res://assets_3d/tiles/005_cube_midmid.tscn").instantiate()
			
		preview_trail_meshes.append(new_tile)
		self.add_sibling(new_tile)
			
		if x == 0:
			new_tile.visible = true
			#new_trails.append(new_tile)
			new_tile.scale = Vector3(box_width,1.01,box_width)
			new_tile.global_position.x = self.global_position.x
			new_tile.global_position.z = self.global_position.z
			new_tile.global_position.y = self.global_position.y - 0.1
		elif x == 2:
			new_tile.visible = false
			#new_trails.append(new_tile)
			new_tile.scale = Vector3(box_width,1.01,box_width)
			new_tile.global_position.x = target_pos.x
			new_tile.global_position.z = target_pos.z
			new_tile.global_position.y = self.global_position.y - 0.1
			last_trail = new_tile
		else:
			new_tile.visible = true
			#new_trails.append(new_tile)
			new_tile.scale = Vector3(box_width,1.01,box_width)
			new_tile.global_position.x = self.global_position.x
			new_tile.global_position.z = self.global_position.z
			new_tile.global_position.y = self.global_position.y - 0.1
			
			var t = self.create_tween()
			t.tween_property(new_tile, "global_position", box_pos, anim_time)
			var t2 = self.create_tween()
			t2.tween_property(new_tile, "scale", box_size, anim_time)
			
		var mat : StandardMaterial3D = new_tile.get_surface_override_material(0).duplicate(true)
		mat.albedo_color = mycolor.lightened(0.2)
		mat.emission_enabled = true
		mat.emission = mycolor.lightened(0.2)
		new_tile.set_surface_override_material(0,mat)
		
	
	
	await get_tree().create_timer(anim_time).timeout
	
	last_trail.visible = true
	


func reset_trail(cutpoint: Vector3 = Vector3.INF):
	
	
	var target = trail_meshes.duplicate(true)
	trail_meshes.clear()
	
	await get_tree().create_timer(move_time).timeout

	if cutpoint != Vector3.INF:
		target.sort_custom(func(a:MeshInstance3D, b:MeshInstance3D): return a.global_position.distance_to(cutpoint) < b.global_position.distance_to(cutpoint))
	
	for mesh in target:
		var t = self.create_tween()
		t.tween_property(mesh, "scale", Vector3(0.01,0.01,0.01), 0.2)
		await get_tree().create_timer(0.02).timeout
	
	await get_tree().create_timer(0.2 + (0.02 * target.size())).timeout
	
	for mesh in target:
		mesh.queue_free()

var preview_trail_meshes : Array[MeshInstance3D] = []

func reset_preview_trail():
	var target = preview_trail_meshes.duplicate(true)
	preview_trail_meshes.clear()

	for mesh in target:
		mesh.queue_free()



func _on_area_3d_input_event(camera: Node, event: InputEvent, event_position: Vector3, normal: Vector3, shape_idx: int) -> void:
	if event.is_action_pressed("l_click"):
		on_soldier_clicked.emit(self)
