extends Node3D

@onready var visual_path_3d: Path3D = $visual_path_3d


func add_point(new_point: Vector3):
		var idx = visual_path_3d.curve.point_count
		var start_pos:Vector3 = visual_path_3d.curve.get_point_position(idx-1)
		visual_path_3d.curve.add_point(start_pos)
		
		var tween : Tween
		tween = get_tree().create_tween()
		tween.tween_property(visual_path_3d.curve, "point_" + str(idx) + "/position", new_point, 0.2)
