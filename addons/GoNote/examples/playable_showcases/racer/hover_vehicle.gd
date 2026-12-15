extends RefCounted
## Fixed-step hover racing on the continuous, fully guarded circuit.
enum Event { PHASE, PAD_MATCH, PAD_MISS, WALL, LAP }
const NORMAL_SPEED = 90.0
const BOOST_SPEED = 130.0
const HOVER_HEIGHT = .9
const HULL_MARGIN = 1.5
var _track
var _feedback: Callable
var _pad_lap: Array[int] = []
var _wall_cooldown = 0.0
var _pad_speed = 0.0
var _previous_progress = 0.0
var _next_checkpoint = 1
var _boost_exhausted = false
var distance = 0.0
var lateral = 0.0
var speed = 0.0
var energy = 35.0
var heading = 0.0
var lateral_velocity = 0.0
var boost_blend = 0.0
var pad_pulse = 0.0
var impact_pulse = 0.0
var phase_pulse = 0.0
var lap_pulse = 0.0
var sim_time = 0.0
var phase = 0
var laps = 0
var pad_matches = 0
var pad_misses = 0
var wall_hits = 0
var boosting = false
var position = Vector3.ZERO
var velocity = Vector3.ZERO
var frame
var progress: float:
	get: return distance
var checkpoint: int:
	get: return _next_checkpoint-1

func _init(track, feedback: Callable):
	_track=track; _feedback=feedback
	_pad_lap.resize(track.pads.size()); _pad_lap.fill(-1)
	frame=track.sample(0); position=frame.at(0,HOVER_HEIGHT)

func step(dt: float, input: Dictionary):
	sim_time += dt
	pad_pulse=move_toward(pad_pulse,0,dt*2.5)
	impact_pulse=move_toward(impact_pulse,0,dt*3)
	phase_pulse=move_toward(phase_pulse,0,dt*4)
	lap_pulse=move_toward(lap_pulse,0,dt)
	_wall_cooldown-=dt; _pad_speed=maxf(0,_pad_speed-dt)
	if input.phase:
		phase=1-phase; phase_pulse=1; _feedback.call(Event.PHASE,position,frame.up,1)
	if sim_time < 1.5: return
	if not input.boost: _boost_exhausted=false
	elif not boosting and energy < 3: _boost_exhausted=true
	boosting=input.boost and not _boost_exhausted and (energy>0 if boosting else energy>=3) and speed>10
	if boosting:
		energy=maxf(0,energy-dt*40)
		if energy<=0: boosting=false; _boost_exhausted=true
	elif energy<25: energy=minf(25,energy+dt*3.5)
	boost_blend=lerpf(boost_blend,1 if boosting else 0,1-exp(-dt*(11 if boosting else 5)))
	var target = BOOST_SPEED if boosting else (108.0 if _pad_speed>0 else NORMAL_SPEED)
	if input.throttle>.01: speed=move_toward(speed,target*input.throttle,dt*(64 if boosting else 31))
	else: speed=move_toward(speed,0,dt*9)
	if input.brake>0: speed=move_toward(speed,0,dt*76*input.brake)
	_previous_progress=progress
	_step_ground(dt,input)
	_update_progress()
	_check_pads()

func _step_ground(dt: float,input: Dictionary):
	var curvature: float = _track.curvature(distance)
	var yaw_rate: float = input.steer*lerpf(.50,.72,clampf(speed/90,0,1))
	heading=clampf(heading+(yaw_rate-curvature*speed)*dt,-.48,.48)*exp(-dt*1.6)
	lateral_velocity=lerpf(lateral_velocity,sin(heading)*speed,1-exp(-dt*7))
	distance=fposmod(distance+maxf(0,cos(heading)*speed)*dt,_track.length)
	lateral+=lateral_velocity*dt
	frame=_track.sample(distance)
	var limit: float = frame.width*.5-HULL_MARGIN
	if absf(lateral)>limit:
		var side=signf(lateral)
		lateral=side*limit; lateral_velocity=-side*minf(absf(lateral_velocity)*.12,2)
		heading=clampf(heading,-.1,.1); speed=maxf(0,speed-dt*48)
		if _wall_cooldown<=0:
			_wall_cooldown=.15; impact_pulse=.7; wall_hits+=1
			_feedback.call(Event.WALL,frame.at(side*(limit+1),.7),-frame.right*side,clampf(speed/75,.25,1))
	position=frame.at(lateral,HOVER_HEIGHT)
	velocity=frame.forward*(cos(heading)*speed)+frame.right*lateral_velocity

func _check_pads():
	for i in _track.pads.size():
		var pad=_track.pads[i]
		if _pad_lap[i]==laps or not _crossed(_previous_progress,progress,pad.distance,_track.length) or absf(lateral-pad.lateral)>3.7: continue
		_pad_lap[i]=laps
		if phase==pad.phase:
			energy=minf(100,energy+26); _pad_speed=.85; pad_pulse=1; pad_matches+=1
			_feedback.call(Event.PAD_MATCH,position,frame.up,1)
		else:
			speed*=.84; impact_pulse=.35; pad_misses+=1
			_feedback.call(Event.PAD_MISS,position,frame.up,.5)

func _update_progress():
	if _next_checkpoint<=7 and _crossed(_previous_progress,progress,_track.length*_next_checkpoint/8,_track.length): _next_checkpoint+=1
	if _previous_progress>_track.length*.95 and progress<_track.length*.05 and _next_checkpoint==8:
		laps+=1; _next_checkpoint=1; lap_pulse=1; _feedback.call(Event.LAP,position,frame.up,1)

static func _crossed(a: float,b: float,gate: float,length: float) -> bool:
	return gate>a and gate<=b if b>=a else a-b>length*.5 and (gate>a or gate<=b)

func place(at_distance: float, at_lateral: float=0, at_speed: float=0):
	distance=fposmod(at_distance,_track.length); lateral=at_lateral; speed=at_speed; heading=0; lateral_velocity=0
	boosting=false; _boost_exhausted=false
	frame=_track.sample(distance); position=frame.at(lateral,HOVER_HEIGHT); velocity=frame.forward*speed
	_previous_progress=progress; _next_checkpoint=clampi(int(progress/_track.length*8)+1,1,8)
	sim_time=maxf(sim_time,2)
