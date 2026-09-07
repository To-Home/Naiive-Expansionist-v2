extends Node3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

@onready var coin_spawn: Node3D = $CoinSpawn
@onready var coin_holder: Node3D = $CoinHolder

func add_coin():
	var newcoin : visual_coin = preload("res://contents/coin/visual_coin.tscn").instantiate()
	#coin_spawn.position.x = 0
	#coin_spawn.position.x += 3 * float(snappedi(coin_holder.get_child_count(), 10))/10

		
	coin_holder.add_child(newcoin)
	newcoin.global_position = coin_spawn.global_position
	

func remove_coin():
	if coin_holder.get_child_count() > 0:
		var target : visual_coin = coin_holder.get_children().back()
		target.reparent(self)
		var t : Tween = self.create_tween()
		t.tween_property(target, "position", Vector3(target.position.x, target.position.y + 100, target.position.z), 0.3)
		
		await get_tree().create_timer(0.35).timeout
		
		target.queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		add_coin()
		
	if event.is_action_pressed("r_click"):
		remove_coin()
