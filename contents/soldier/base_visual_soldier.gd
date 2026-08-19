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
	arrow_tween.tween_property(arrows, "scale", Vector3(0.8,0.8,0.8), 0.5).set_trans(Tween.TRANS_ELASTIC).from(Vector3(0.01,0.01,0.01))
	
	
func deselected():
	_on_area_3d_mouse_exited()
	
	if arrow_tween != null:
		arrow_tween.kill()	
		
	arrow_tween = get_tree().create_tween()
	arrow_tween.tween_property(arrows, "scale", Vector3(0.01,0.01,0.01), 0.2)
	
	for child in arrows.get_children():
		child.queue_free()


func _on_area_3d_select_requested() -> void:
	on_soldier_clicked.emit(self)


signal on_soldier_clicked(target : base_visual_soldier)


func spawn_arrow(direction: Vector3, length : int):
	var new_arrow: base_visual_arrow = preload("res://contents/soldier/base_visual_arrow.tscn").instantiate()
	arrows.add_child(new_arrow)
	new_arrow.material = cone.material
	new_arrow.dir = direction
	new_arrow.length = length
	new_arrow.position = direction*length*0.8
	if length > 1:
		new_arrow.scale.x = length
		#new_arrow.arrow_root.visible = true
		#new_arrow.arrow_root.size.x = length - 1
		#new_arrow.arrow_root.position.x = -(float(length)-1)/2
	
	#var tempmesh: CSGCylinder3D = cone.duplicate()
	#self.add_child(tempmesh)
	#var temp = cone.material.duplicate(true	)
	#tempmesh.material = temp
	#temp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	#temp.albedo_color.a = 0.2
	#
	#tempmesh.position = direction*length
	#tempmesh.position.y = cone.position.y
	#tempmesh.scale *= 0.8
	
	new_arrow.connect("on_arrow_pressed_to_dir", request_move)
	
	if direction.x == 1:
		new_arrow.rotation_degrees.y = 0
	if direction.x == -1:
		new_arrow.rotation_degrees.y = -180
		
	if direction.z == 1:
		new_arrow.rotation_degrees.y = -90
	if direction.z == -1:
		new_arrow.rotation_degrees.y = 90
		
	new_arrow.position.y = 0.3
	new_arrow.length = length


signal on_move_requested(dir: Vector3, length: int, me : base_visual_soldier)

func request_move(dir: Vector3, length: int):
	on_move_requested.emit(dir, length, self)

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
func draw_trail(target_pos : Vector3):
	var startpos = self.global_position
	var dir : Vector3 = target_pos - startpos
	var segment: float = 5
	var distance = dir / segment
	
	var new_trails = []
	for x in segment:
		var loc = self.global_position + (distance * x)
		var new_tile : MeshInstance3D = preload("res://assets_3d/tiles/000_cube_0.tscn").instantiate()
		if x != 0:
			new_tile.visible = false
			new_trails.append(new_tile)
			
		if x != 0:# and x != segment - 1:
			if dir.x != 0:
				new_tile.scale = Vector3(1,1,0.2)
			elif dir.z != 0:
				new_tile.scale = Vector3(0.2,1,1)
		else:
			new_tile.scale = Vector3(0.2,1,0.2)
			
		trail_meshes.append(new_tile)
		self.add_sibling(new_tile)
		new_tile.global_position.x = loc.x
		new_tile.global_position.z = loc.z
		new_tile.global_position.y = self.global_position.y - 0.1
		
		var mat : StandardMaterial3D = new_tile.get_surface_override_material(0).duplicate(true)
		mat.albedo_color = mycolor
		new_tile.set_surface_override_material(0,mat)
		
		
	for x in new_trails:
		await get_tree().create_timer((move_time)/(segment)).timeout
		x.visible = true

func reset_trail():
	var target = trail_meshes.duplicate(true)
	trail_meshes.clear()
	for mesh in target:
		mesh.queue_free()
		await get_tree().create_timer(0.01).timeout
	

func _on_area_3d_input_event(camera: Node, event: InputEvent, event_position: Vector3, normal: Vector3, shape_idx: int) -> void:
	if event.is_action_pressed("l_click"):
		on_soldier_clicked.emit(self)
