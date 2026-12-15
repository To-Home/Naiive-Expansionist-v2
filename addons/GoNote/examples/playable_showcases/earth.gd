extends "res://examples/playable_showcases/shared/showcase_scene.gd"
## Discrete tangent-plane primitives, real land data, inertial quaternion orbit.
var orientation := Quaternion(Vector3.UP, 0.28) * Quaternion(Vector3.RIGHT, -0.16)
var spin := Vector3.ZERO
var dragging := false
var auto_rotate := true
var previous_ball := Vector3.ZERO
var pointer_start := Vector2.ZERO
var zoom_target := 8.4
var sites: Array[Dictionary] = []
const SITE_NAMES := ["Taipei", "Tokyo", "Osaka", "New Chitose Airport", "Copenhagen", "Singapore", "New York", "Munich", "Xi'an", "New Delhi", "Leh"]
var taipei_jump_time := -10.0
var taipei_jump_height := 0.0
var route_end := Vector3.ZERO
var selected_site := -1
var connection: MoldHandle
var globe_rim: MoldUiHandle
var reset_rim: MoldUiHandle
var play_rim: MoldUiHandle
var hint: Array[MoldUiHandle] = []
var has_dragged := false
var selected_time := -10.0
var meridian_mark: MoldUiHandle
var axis_pips:Array[MoldUiHandle]=[]
var station_pips:Array[MoldUiHandle]=[]
var bearing_dot:MoldUiHandle
var activity_rim:MoldUiHandle
var site_leader:MoldUiHandle

func configure_world(settings:MoldWorldSettings)->void:
	# Planar dots do not use automatic LOD. Pulsing halos would otherwise restart
	# the orthographic LOD scan for every static dot on every frame.
	settings.lod_backend=MoldWorldSettings.LodBackend.OFF

func build_scene() -> void:
	# Navy space, blue water, jade land; amber sites are the only warm accents.
	backdrop.set_color(Color("06192b"))
	backdrop.set_secondary_color(Color("0b2943"))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = zoom_target
	var dots: Array = JSON.parse_string(FileAccess.get_file_as_string("res://examples/playable_showcases/data/earth_points.json"))
	var state := MoldRenderState.new()
	state.face_cull = MoldRenderState.FaceCull.BACK
	for point in dots:
		var normal := Vector3(point[0], point[1], point[2]).normalized()
		var land: bool = point[3] == 1
		var color := Color("32e6ae") if land else Color("218cda")
		var dot_radius: float = point[4] if point.size() > 4 else 0.034
		var desc := MoldShape.disc(dot_radius) if land else MoldShape.rectangle(Vector2.ONE * 0.025)
		world.create_transformed(desc, normal * 3.0, Quaternion(Vector3.BACK, normal), Vector3.ONE, MoldStyle.opaque(color), state)
	bind_geometry("Rings")
	bind_geometry("Sites")
	for site in authored_children("Sites"):
		var pos := authored_position(site + "/Dot")
		sites.append({"pos":pos,"normal":pos.normalized(),"dot":authored_handle(site+"/Dot"),"halo":authored_handle(site+"/Halo"),"route":null})
	globe_rim = ui_shape(MoldShape.disc_rim(267,0.8,0.4,4.6),Vector2(640,360),Color(ICE,0.2))
	for i in 24:
		var angle := i * TAU / 24
		var pos := Vector2(640,360)+Vector2(sin(angle),cos(angle))*288
		var tick := ui_shape(MoldShape.rectangle(Vector2(1.2, 9 if i%3==0 else 3)),pos,Color(ICE,0.35 if i%3==0 else 0.16))
		tick.set_rotation(-angle)
	meridian_mark = ui_shape(MoldShape.disc(3),Vector2(640,72),GOLD)
	# A quiet, diagrammatic globe icon identifies the instrument without a label.
	ui_shape(MoldShape.disc_rim(17,1.5),Vector2(110,116),ICE)
	ui_shape(MoldShape.ellipse_rim(Vector2(16,34),1),Vector2(110,116),Color(ICE,.8))
	ui_shape(MoldShape.rectangle(Vector2(32,1)),Vector2(110,116),Color(ICE,.8))
	ui_shape(MoldShape.rectangle(Vector2(62,1)),Vector2(110,152),Color(ICE,.3))
	reset_rim = ui_shape(MoldShape.disc_rim(24,1.2),Vector2(106,592),Color(ICE,.4))
	rotation_icon(Vector2(106,592),10)
	play_rim = ui_shape(MoldShape.disc_rim(24,1.2),Vector2(170,592),Color(ICE,.4))
	for x in [-3,3]: ui_shape(MoldShape.rectangle(Vector2(2.5,13),1),Vector2(170+x,592),PALE)
	# Mouse body plus a moving drag trail. No icon fonts or lettered keycaps.
	hint.append(ui_shape(MoldShape.rectangle_rim(Vector2(18,28),1.5,0.8),Vector2(110,487),Color(ICE,.65)))
	hint.append(ui_shape(MoldShape.rectangle(Vector2(2,6),1),Vector2(110,479),GOLD))
	hint.append(ui_shape(MoldShape.rectangle(Vector2(44,1)),Vector2(110,514),Color(ICE,.3)))
	# These instruments show camera direction, angular speed and visible stations.
	# Their changing geometry carries information without labels or numeric glyphs.
	for axis in 3:
		var y:=245+axis*46
		var glyph:=ui_shape(MoldShape.regular_polygon_rim(3+axis,5,1),Vector2(91,y),Color(ICE,.55))
		glyph.set_rotation(axis*.3)
		for i in 9:
			axis_pips.append(ui_shape(MoldShape.rectangle(Vector2(3,7+absf(i-4)*1.6),.5),Vector2(113+i*7,y),Color(ICE,.18)))
	ui_shape(MoldShape.rectangle(Vector2(87,1)),Vector2(130,372),Color(ICE,.22))
	ui_shape(MoldShape.disc_rim(32,1),Vector2(1102,298),Color(ICE,.2))
	activity_rim=ui_shape(MoldShape.disc_rim(38,2,-PI*.5,.04),Vector2(1102,298),ICE)
	bearing_dot=ui_shape(MoldShape.disc(3.5),Vector2(1102,266),GOLD)
	ui_shape(MoldShape.line_2d(Vector3(-8,0,0),Vector3(8,0,0),1),Vector2(1102,298),Color(ICE,.5))
	ui_shape(MoldShape.line_2d(Vector3(0,-8,0),Vector3(0,8,0),1),Vector2(1102,298),Color(ICE,.5))
	for i in sites.size():station_pips.append(ui_shape(MoldShape.disc_rim(4,1.4),Vector2(1102+(i-(sites.size()-1)*0.5)*18,364),Color(ICE,.2)))
	site_leader=ui_shape(MoldShape.line_2d(Vector3.ZERO,Vector3.ONE,.8),Vector2.ZERO,Color(GOLD,.4),2)
	site_leader.set_visible(false)
	_update_orbit()

func _ball(point: Vector2) -> Vector3:
	var p := (hud_point(point)-Vector2(640,360))/(258.0*8.4/camera.size)
	p.y = -p.y
	if p.length_squared() > 1.0:
		p = p.normalized()
		return Vector3(p.x,p.y,0)
	return Vector3(p.x,p.y,sqrt(maxf(0,1-p.length_squared())))

func scene_pause_changed(value: bool) -> void:
	if value:
		dragging = false
		spin = Vector3.ZERO

func scene_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var point := hud_point(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if point.distance_to(Vector2(106,592))<27:
					orientation = Quaternion(Vector3.UP,0.28)*Quaternion(Vector3.RIGHT,-0.16)
					spin = Vector3.ZERO
					zoom_target = 8.4
				elif point.distance_to(Vector2(170,592))<27:
					auto_rotate = not auto_rotate
				elif point.distance_to(Vector2(640,360))<300*8.4/camera.size:
					dragging = true
					pointer_start = event.position
					previous_ball = _ball(event.position)
					spin = Vector3.ZERO
			else:
				if dragging and pointer_start.distance_to(event.position)<7: _pick_site(event.position)
				dragging = false
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_target = clampf(zoom_target + (-.35 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .35),7.3,10.5)
	elif event is InputEventMouseMotion and dragging:
		var next := _ball(event.position)
		var turn := Quaternion(next,previous_ball)
		orientation = (orientation*turn).normalized()
		if turn.get_angle() > .00001:
			spin = turn.get_axis()*minf(turn.get_angle()*45,2.4)
		previous_ball=next
		has_dragged=true

func _pick_site(point: Vector2) -> void:
	var best := 24.0
	var found := -1
	for i in sites.size():
		if sites[i].normal.dot(camera.position.normalized()) < .1: continue
		var dist: float = camera.unproject_position(sites[i].pos).distance_to(point)
		if dist < best: best=dist; found=i
	if found < 0: return
	selected_site=found
	selected_time=elapsed
	if connection: connection.set_visible(false)
	connection = null
	route_end = Vector3.ZERO
	if found == 0:
		taipei_jump_time = elapsed
		return
	route_end = sites[0].pos
	if sites[found].route:
		connection=sites[found].route
		connection.set_visible(true)
		connection.set_reveal(0)
		return
	var start: Vector3 = sites[found].pos
	var end: Vector3 = sites[0].pos
	var points: Array[MoldPolylinePoint]=[]
	for j in 33:
		var t := j/32.0
		var pos := start.normalized().slerp(end.normalized(),t)*(3.04+sin(t*PI)*.62)
		points.append(MoldPolylinePoint.new(pos,Color.WHITE))
	var path := MoldPolyline.new(points,.016,false,MoldPolyline.Join.ROUND,MoldPolyline.Cap.ROUND,4,MoldPolyline.Geometry.BILLBOARD)
	connection=world.create_polyline(path,MoldStyle.transparent(Color(GOLD,.8)))
	sites[found].route=connection
	connection.set_reveal(0)

func update_scene(delta: float) -> void:
	if demo_mode and not dragging:
		orientation = (Quaternion(Vector3.UP,delta*.14)*orientation).normalized()
	elif not dragging:
		if reduced_motion:spin=Vector3.ZERO
		if spin.length()>.005:
			orientation=(orientation*Quaternion(spin.normalized(),spin.length()*delta)).normalized()
			spin*=exp(-delta*3.7)
		elif auto_rotate and not reduced_motion:
			orientation=(Quaternion(Vector3.UP,delta*.055)*orientation).normalized()
	camera.size=lerpf(camera.size,zoom_target,1-exp(-delta*9))
	_update_orbit()
	# A screen-up ballistic hop reads clearly even with Taipei facing the camera.
	var jump_t := clampf((elapsed-taipei_jump_time)/0.7,0,1)
	taipei_jump_height = 4.0 * (0.08 if reduced_motion else 0.32) * jump_t * (1.0-jump_t)
	sites[0].dot.set_position(sites[0].pos + camera.basis.y * taipei_jump_height)
	globe_rim.set_scale(Vector2.ONE*8.4/camera.size)
	globe_rim.set_color(Color(ICE,.42 if dragging else .17))
	meridian_mark.set_position(Vector2(640,360)+Vector2(sin(elapsed*.08),-cos(elapsed*.08))*288)
	reset_rim.set_color(Color(ICE,.8 if hud_point(get_viewport().get_mouse_position()).distance_to(Vector2(106,592))<27 else .35))
	play_rim.set_color(GOLD if not auto_rotate else Color(ICE,.35))
	for i in hint.size():
		hint[i].set_visible(not has_dragged and elapsed<20)
		if i<2: hint[i].set_position(Vector2(110+sin(elapsed*1.6)*12,487 if i==0 else 479))
	for i in sites.size():
		var pulse := 1.0+.2*sin(elapsed*2+i)
		sites[i].halo.set_scale(Vector3.ONE*(1.9 if i==selected_site else pulse))
		var front:bool=sites[i].normal.dot(camera.position.normalized())>=.1
		station_pips[i].set_color(GOLD if i==selected_site else Color(ICE,.75 if front else .18))
	var direction:=camera.position.normalized()
	for axis in 3:
		var value:float=(direction[axis]+1)*.5*8
		for i in 9:
			axis_pips[axis*9+i].set_color(Color(ICE,.9 if absf(i-value)<.7 else .18))
	var bearing:=atan2(direction.x,direction.z)
	bearing_dot.set_position(Vector2(1102,298)+Vector2(sin(bearing),-cos(bearing))*32)
	activity_rim.set_shape(MoldShape.disc_rim(38,2,-PI*.5,.04+minf(spin.length()/2.4,1)*TAU*.93))
	var show_leader:bool=selected_site>=0 and sites[selected_site].normal.dot(direction)>=.1
	site_leader.set_visible(show_leader)
	if show_leader:
		var p:=hud_point(camera.unproject_position(sites[selected_site].pos))
		var end:=p.lerp(Vector2(1058,364),clampf((elapsed-selected_time)/.3,.001,1))
		site_leader.set_shape(MoldShape.line_2d(Vector3(p.x,p.y,0),Vector3(end.x,end.y,0),.8))
	if connection: connection.set_reveal(clampf((elapsed-selected_time)/.4,0,1))

func _update_orbit() -> void:
	camera.transform=Transform3D(Basis(orientation),orientation*Vector3(0,0,10))

func get_orbit_state()->Dictionary:
	var points:Array[Vector2]=[]
	var visible:Array[bool]=[]
	for site in sites:
		points.append(camera.unproject_position(site.pos))
		visible.append(site.normal.dot(camera.position.normalized())>=.1)
	return {"names":SITE_NAMES,"world_sites":sites.map(func(site): return site.pos),"route_end":route_end,"taipei_jump_height":taipei_jump_height,"orientation":orientation,"spin":spin,"dragging":dragging,"zoom":zoom_target,"selected":selected_site,"sites":points,"visible":visible,"auto_rotate":auto_rotate,"paused":paused,"reduced_motion":reduced_motion}
