extends HBoxContainer

const BeeNameDataScript = preload("res://globals/BeeNameData.gd")

@export var beehive_scene := preload("uid://by5jamv1ubi0f")
@onready var spawn_point: Marker2D = %SpawnPoint

var bee_scene = preload("uid://mo4hdvyu6uif")

var beehive_update := 1

func bee_spawn(hive):
	var bee = bee_scene.instantiate()
	bee.hive = hive
	bee.bee_name = _generate_unique_bee_name(hive)
	get_parent().add_child(bee)
	if hive != null and is_instance_valid(hive):
		bee.place_at_spawn(Bee.get_hive_spawn_position(hive))
	else:
		bee.place_at_spawn(spawn_point.global_position)
	if hive != null:
		hive.add_bee(bee)
	return bee

func _generate_unique_bee_name(hive) -> String:
	var candidate: String = BeeNameDataScript.generate_name()
	if hive == null:
		return candidate
	var max_attempts: int = BeeNameDataScript.FIRST_SYLLABLES.size() * BeeNameDataScript.SECOND_SYLLABLES.size()
	var attempts := 0
	while attempts < max_attempts and _hive_has_bee_name(hive, candidate):
		candidate = BeeNameDataScript.generate_name()
		attempts += 1
	return candidate

func _hive_has_bee_name(hive, candidate: String) -> bool:
	for bee in hive.bees:
		if is_instance_valid(bee) and bee.bee_name == candidate:
			return true
	return false

func _on_shop_beehive_beehive_spawn() -> void:
	if SmokerManager.is_active or UmbrellaManager.is_active:
		return
	if not Globals.can_buy_hive():
		return
	if Globals.beehive == 0:
		var beehive = beehive_scene.instantiate()
		add_child(beehive)
		Globals.beehive_update(beehive_update)
		Globals.select_hive(beehive)
		EventBus.buy_hive_sound_requested.emit()
	elif Globals.beehive != Globals.max_beehive:
		var beehive = beehive_scene.instantiate()
		add_child(beehive)
		Globals.beehive_update(beehive_update)
		Globals.select_hive(beehive)
		EventBus.buy_hive_sound_requested.emit()

		
