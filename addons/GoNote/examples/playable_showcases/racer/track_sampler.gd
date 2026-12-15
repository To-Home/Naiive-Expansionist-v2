extends RefCounted
## Distance-sampled Mold Bezier circuit; the same frames drive visuals and contacts.
class RoadFrame:
	var position: Vector3
	var forward: Vector3
	var right: Vector3
	var up: Vector3
	var width: float
	var bank: float
	var distance: float
	var rotation: Quaternion:
		get: return Basis(right, up, -forward).get_rotation_quaternion().normalized()
	func _init(p: Vector3, f: Vector3, r: Vector3, u: Vector3, w: float, b: float, d: float):
		position=p; forward=f; right=r; up=u; width=w; bank=b; distance=d
	func at(lateral: float, height: float) -> Vector3:
		return position + right*lateral + up*height
class TrackPad:
	var distance: float
	var lateral: float
	var phase: int
	func _init(d: float, l: float, p: int): distance=d; lateral=l; phase=p
var _main: Array[RoadFrame] = []
var _main_step: float
var length: float
var bay_start: float
var bay_end: float
var pads: Array[TrackPad] = []

func _init():
	const PLAN_SCALE = 1.0314044
	var points: Array[Vector3] = [Vector3(0,58,-200),Vector3(550,58,-200),Vector3(1120,90,270),
		Vector3(1120,108,600),Vector3(800,92,840),Vector3(550,76,740),Vector3(290,68,830),
		Vector3(-70,70,920),Vector3(-480,68,840),Vector3(-700,66,570),Vector3(-700,64,390)]
	var directions = [Vector3.RIGHT,Vector3.RIGHT,Vector3(1,0,1),Vector3(-1,0,1),Vector3.LEFT,
		Vector3.LEFT,Vector3.LEFT,Vector3.LEFT,Vector3(-14,0,-11),Vector3.FORWARD,Vector3.FORWARD]
	var outgoing = [82.5,347.23,128.7,108,110.4,112.81,152.14,104.43,87.07,27,283.8]
	var incoming = [485.2,82.5,214.25,128.7,180,110.4,112.81,152.14,196.33,163.69,27]
	var knots: Array[MoldBezierKnot] = []
	for i in points.size():
		points[i] = Vector3(points[i].x*PLAN_SCALE,points[i].y,points[i].z*PLAN_SCALE)
		var tangent: Vector3 = directions[i].normalized()
		knots.append(MoldBezierKnot.new(points[i],-tangent*incoming[i]*PLAN_SCALE,tangent*outgoing[i]*PLAN_SCALE))
	var curve = MoldCurve.bezier(knots,true)
	var table = curve.bake_distance_table(.015)
	length = table.length
	var raw = _bake(curve,table,26)
	var start_offset = 375*PLAN_SCALE
	bay_start = _distance_for_parameter(table,6.0/points.size())-start_offset
	bay_end = _distance_for_parameter(table,10.0/points.size())-start_offset
	for i in raw.size():
		var distance = i*_main_step
		var frame = _sample_frames(raw,_main_step,length,start_offset+distance)
		frame.distance = distance
		var from_transition = minf(absf(distance-bay_start),absf(distance-bay_end))
		var bank = frame.bank*smoothstep(60,150,from_transition)
		var up = (Vector3.UP-frame.forward*frame.forward.dot(Vector3.UP)).normalized()
		up = Quaternion(frame.forward,bank)*up
		frame.right = frame.forward.cross(up).normalized()
		frame.up = frame.right.cross(frame.forward).normalized()
		frame.bank = bank
		frame.width = _main_width(distance)
		_main.append(frame)
	var first = _main[0]
	_main[-1] = RoadFrame.new(first.position,first.forward,first.right,first.up,first.width,first.bank,length)
	pads = [TrackPad.new(210,0,0),TrackPad.new(620,-4,1),TrackPad.new(1100,4,0),TrackPad.new(1550,-3,0),
		TrackPad.new(bay_start-330,4,1),TrackPad.new(bay_start+(bay_end-bay_start)*.56,-3,0),
		TrackPad.new(bay_end+220,0,1),TrackPad.new(length-530,4,0),TrackPad.new(length-180,0,1)]
	pads.sort_custom(func(a,b): return a.distance < b.distance)

func _main_width(distance: float) -> float:
	if distance < 650: return lerpf(28,26,smoothstep(450,650,distance))
	if distance < 1450: return lerpf(26,22,smoothstep(1300,1450,distance))
	if distance < bay_start: return lerpf(22,26,smoothstep(bay_start-180,bay_start-80,distance))
	if distance < bay_end+300: return lerpf(26,24,smoothstep(bay_end+120,bay_end+300,distance))
	return lerpf(24,28,smoothstep(length-500,length-250,distance))

static func _distance_for_parameter(table, parameter: float) -> float:
	var lo = 0.0
	var hi: float = table.length
	for i in 28:
		var mid = (lo+hi)*.5
		if table.parameter_at_distance(mid) < parameter: lo=mid
		else: hi=mid
	return (lo+hi)*.5

func _bake(curve, table, width: float) -> Array[RoadFrame]:
	var n = ceili(table.length/2)
	_main_step = table.length/n
	var positions: Array[Vector3] = []
	var forward: Array[Vector3] = []
	var ups: Array[Vector3] = []
	ups.resize(n+1)
	for i in n+1:
		var t = table.parameter_at_distance(i*_main_step)
		positions.append(curve.evaluate(t))
		forward.append(curve.evaluate_tangent(t))
	ups[0] = (Vector3.UP-forward[0]*forward[0].dot(Vector3.UP)).normalized()
	for i in range(1,n+1):
		var transported = Quaternion(forward[i-1],forward[i])*ups[i-1]
		ups[i] = (transported-forward[i]*transported.dot(forward[i])).normalized()
	var closure = ups[n].signed_angle_to(ups[0],forward[0])
	var frames: Array[RoadFrame] = []
	for i in n+1:
		var up = Quaternion(forward[i],closure*i/n)*ups[i]
		var prev = (i-3+n)%n
		var next = (i+3)%n
		var turn = atan2(forward[prev].cross(forward[next]).dot(up),forward[prev].dot(forward[next]))
		var bank = clampf(-turn/(6*_main_step)*68,-.4,.4)
		up = Quaternion(forward[i],bank)*up
		var right = forward[i].cross(up).normalized()
		up = right.cross(forward[i]).normalized()
		frames.append(RoadFrame.new(positions[i],forward[i],right,up,width,bank,i*_main_step))
	var first = frames[0]
	frames[n] = RoadFrame.new(first.position,first.forward,first.right,first.up,width,first.bank,table.length)
	return frames

func sample(distance: float) -> RoadFrame:
	return _sample_frames(_main,_main_step,length,distance)

static func _sample_frames(frames: Array[RoadFrame], step: float, track_length: float, distance: float) -> RoadFrame:
	var d = fposmod(distance,track_length)
	var i = mini(int(d/step),frames.size()-2)
	var t = (d-i*step)/step
	var a = frames[i]
	var b = frames[i+1]
	var basis = Basis(a.rotation.slerp(b.rotation,t).normalized())
	return RoadFrame.new(a.position.lerp(b.position,t),-basis.z,basis.x,basis.y,lerpf(a.width,b.width,t),lerpf(a.bank,b.bank,t),d)

func project(point: Vector3, around: float, radius: float = 40) -> float:
	var lo = around-radius
	var hi = around+radius
	var best = around
	var best_square = INF
	var s = lo
	while s <= hi:
		var error = sample(s).position.distance_squared_to(point)
		if error < best_square: best_square=error; best=s
		s += 4
	lo=best-4; hi=best+4
	for i in 12:
		var a = lerpf(lo,hi,1.0/3)
		var b = lerpf(lo,hi,2.0/3)
		if sample(a).position.distance_squared_to(point) < sample(b).position.distance_squared_to(point): hi=b
		else: lo=a
	return fposmod((lo+hi)*.5,length)

func curvature(distance: float) -> float:
	var a = sample(distance-3)
	var b = sample(distance+3)
	return -atan2(a.forward.cross(b.forward).dot(a.up),a.forward.dot(b.forward))/6
