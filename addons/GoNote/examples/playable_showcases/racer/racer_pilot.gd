extends RefCounted
## Demonstration driver uses the same steering, pedals and phase control as a player.
static func input(track, vehicle) -> Dictionary:
	var target_lateral = 0.0
	var phase = false
	var curvature: float = track.curvature(vehicle.distance)
	var ahead_curvature = maxf(absf(curvature),maxf(absf(track.curvature(vehicle.distance+35)),absf(track.curvature(vehicle.distance+75))))
	for pad in track.pads:
		var ahead = fposmod(pad.distance-vehicle.progress,track.length)
		if ahead<190:
			target_lateral=pad.lateral
			phase=vehicle.phase!=pad.phase and ahead<120
			break
	var desired_heading = clampf((target_lateral-vehicle.lateral)*.035,-.24,.24)
	var yaw_rate = lerpf(.5,.72,clampf(vehicle.speed/90,0,1))
	var steering = clampf((curvature*vehicle.speed+desired_heading*1.6+(vehicle.heading-desired_heading)*-4)/yaw_rate,-1,1)
	var target_speed = clampf(.57/maxf(ahead_curvature,.0001),65,130)
	var boost: bool = ahead_curvature<.0038 and vehicle.speed>75 and (vehicle.energy>60 or vehicle.boosting and vehicle.energy>5)
	var brake = clampf((vehicle.speed-target_speed-1)/22,0,1)
	return {"throttle":0 if brake>.1 else 1,"brake":brake,"steer":steering,"boost":boost,"phase":phase}
