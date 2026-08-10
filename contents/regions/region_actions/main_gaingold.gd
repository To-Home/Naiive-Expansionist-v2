extends region_action

class_name region_action_gaingold

@export var gain_amount = 3

#just an example; we don't even have the context node yet
func execute(region_key: Vector3, context : Node):
	var player = context.region_data[region_key]["owner"]
	player.gold += gain_amount
