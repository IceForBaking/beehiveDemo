extends Node

const BeeNameDataScript = preload("res://globals/BeeNameData.gd")
const MERGE_PARTICLE_SCENE := preload("res://particles/honey_prt.tscn")

const MERGE_ANIM_DURATION := 0.25
const MERGE_ALL_DELAY := 0.08
const MERGE_PARTICLE_AMOUNT := 18
const MERGE_PARTICLE_LIFETIME := 0.45
const MERGE_PARTICLE_VELOCITY_MIN := 70.0
const MERGE_PARTICLE_VELOCITY_MAX := 180.0
const MERGE_PARTICLE_HUE_MIN := -0.5
const MERGE_PARTICLE_HUE_MAX := 0.5

var max_level : int = 3

var merge_purchase : Dictionary = {
	"level_2": 40,
	"level_3": 80
}

var merge_obg : Array[PackedScene] = [
	preload("res://scenes/bee.tscn"),
	preload("res://scenes/bee2.tscn"),
	preload("res://scenes/bee3.tscn"),
]

var is_merging_all : bool = false

func spawn_merge_obj(pos : Vector2, current_level : int):
	if current_level < merge_obg.size():
		var new_merge_obg = merge_obg[current_level].instantiate()
		new_merge_obg.global_position = pos
		
		call_deferred("add_child_to_game", new_merge_obg, pos)
		return new_merge_obg
	return null
	
func add_child_to_game(merge_obj_node, spawn_pos: Vector2 = Vector2.INF):
	get_tree().current_scene.add_child(merge_obj_node)
	if spawn_pos != Vector2.INF and merge_obj_node.has_method("place_at_spawn"):
		merge_obj_node.place_at_spawn(spawn_pos)

func get_merge_cost(level: int) -> int:
	if level >= max_level:
		return 0
	return merge_purchase.get("level_%d" % (level + 1), 0)

func get_merge_plan(hives) -> Dictionary:
	var pairs: Array = []
	var total_cost := 0
	if hives == null or hives.is_empty():
		return {"pairs": pairs, "total_cost": total_cost}
	
	var available_coins: int = Globals.coins
	for level in range(1, max_level):
		var cost := get_merge_cost(level)
		if cost <= 0:
			continue
		if available_coins < cost:
			break
		
		for hive in hives:
			if hive == null or not is_instance_valid(hive):
				continue
			var bees_at_level: Array = []
			for bee in hive.bees:
				if is_instance_valid(bee) and bee.level == level and not bee.is_merging and bee.is_awake():
					bees_at_level.append(bee)
			
			var i := 0
			while i + 1 < bees_at_level.size() and available_coins >= cost:
				pairs.append([bees_at_level[i], bees_at_level[i + 1]])
				available_coins -= cost
				total_cost += cost
				i += 2
			
			if available_coins < cost:
				break
		
		if available_coins < cost:
			break
	
	return {"pairs": pairs, "total_cost": total_cost}

func play_merge_animation(bee_a, bee_b, merge_position: Vector2) -> void:
	if not is_instance_valid(bee_a) or not is_instance_valid(bee_b):
		return
	
	bee_a.is_merging = true
	bee_b.is_merging = true
	
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(bee_a, "global_position", merge_position, MERGE_ANIM_DURATION)
	tween.tween_property(bee_b, "global_position", merge_position, MERGE_ANIM_DURATION)
	await tween.finished
	
	if is_instance_valid(bee_a):
		bee_a.is_merging = false
		bee_a.is_dragging = false
	if is_instance_valid(bee_b):
		bee_b.is_merging = false
		bee_b.is_dragging = false
	
	_spawn_merge_particles(merge_position)

func _spawn_merge_particles(pos: Vector2) -> void:
	var current_scene = get_tree().current_scene
	if current_scene == null:
		return
	
	var particles = MERGE_PARTICLE_SCENE.instantiate()
	particles.amount = MERGE_PARTICLE_AMOUNT
	particles.lifetime = MERGE_PARTICLE_LIFETIME
	particles.initial_velocity_min = MERGE_PARTICLE_VELOCITY_MIN
	particles.initial_velocity_max = MERGE_PARTICLE_VELOCITY_MAX
	particles.hue_variation_min = MERGE_PARTICLE_HUE_MIN
	particles.hue_variation_max = MERGE_PARTICLE_HUE_MAX
	particles.one_shot = true
	current_scene.add_child(particles)
	particles.global_position = pos
	particles.emitting = true
	
	get_tree().create_timer(MERGE_PARTICLE_LIFETIME + 0.2).timeout.connect(
		func():
			if is_instance_valid(particles):
				particles.queue_free()
	)

func is_weather_merge_allowed() -> bool:
	return bool(Globals.weather_effects.get("merge_allowed", true))

func can_merge_now() -> bool:
	if Globals.is_night or SmokerManager.is_active or UmbrellaManager.is_active:
		return false
	return is_weather_merge_allowed()

func merge_bees(bee_a, bee_b) -> bool:
	if not can_merge_now():
		return false
	if not is_instance_valid(bee_a) or not is_instance_valid(bee_b):
		return false
	if not bee_a.is_awake() or not bee_b.is_awake():
		return false
	if bee_a == bee_b:
		return false
	if bee_a.is_merging or bee_b.is_merging:
		return false
	if bee_a.level != bee_b.level:
		return false
	
	var level: int = bee_a.level
	if level >= max_level:
		return false
	var cost := get_merge_cost(level)
	if cost <= 0 or Globals.coins < cost:
		return false
	
	var merge_position: Vector2 = (bee_a.global_position + bee_b.global_position) * 0.5
	var target_hive = bee_a.hive if bee_a.hive != null else bee_b.hive
	var spawn_pos: Vector2 = merge_position
	if target_hive != null and is_instance_valid(target_hive):
		spawn_pos = Bee.get_hive_spawn_position(target_hive)
	
	if not is_merging_all:
		EventBus.merge_sound_requested.emit(level)
	
	await play_merge_animation(bee_a, bee_b, merge_position)
	
	if not is_instance_valid(bee_a) or not is_instance_valid(bee_b):
		return false
	if Globals.coins < cost:
		return false
	
	var new_bee = spawn_merge_obj(spawn_pos, level)
	if new_bee == null:
		return false
	
	if bee_a.bee_name.is_empty() or bee_b.bee_name.is_empty():
		new_bee.bee_name = BeeNameDataScript.generate_name()
	else:
		new_bee.bee_name = BeeNameDataScript.merge_names(bee_a.bee_name, bee_b.bee_name)
	
	if bee_a.hive != null and is_instance_valid(bee_a.hive):
		bee_a.hive.remove_bee(bee_a)
	if bee_b.hive != null and is_instance_valid(bee_b.hive):
		bee_b.hive.remove_bee(bee_b)
	
	Globals.coins_update(-cost)
	Globals.bee_update(-2, level)
	Globals.bee_update(1, level + 1)
	
	if target_hive != null and is_instance_valid(target_hive):
		new_bee.hive = target_hive
		target_hive.add_bee(new_bee)
	
	bee_a.queue_free()
	bee_b.queue_free()
	return true

func merge_all() -> void:
	if is_merging_all or not can_merge_now():
		return
	is_merging_all = true
	await _run_merge_all(Globals.get_hives())
	is_merging_all = false

func _run_merge_all(hives) -> void:
	if hives == null or hives.is_empty():
		return
	
	var plan := get_merge_plan(hives)
	var pairs: Array = plan["pairs"]
	if pairs.is_empty():
		return
	EventBus.merge_all_sound_requested.emit()
	var merged_index := 0
	for i in range(pairs.size()):
		if not can_merge_now():
			break
		var pair = pairs[i]
		pairs[i] = null
		if pair == null or pair.size() < 2:
			break
		var bee_a = pair[0]
		var bee_b = pair[1]
		if not is_instance_valid(bee_a) or not is_instance_valid(bee_b):
			continue
		if bee_a.is_merging or bee_b.is_merging:
			continue
		var hive = bee_a.hive
		if hive == null or not is_instance_valid(hive):
			continue
		if bee_b.hive != hive:
			continue
		if not hive.bees.has(bee_a) or not hive.bees.has(bee_b):
			continue
		var cost := get_merge_cost(bee_a.level)
		if cost <= 0 or Globals.coins < cost:
			break
		
		var merged: bool = await merge_bees(bee_a, bee_b)
		pair = null
		bee_a = null
		bee_b = null
		hive = null
		if not merged:
			continue
		EventBus.merge_all_pair_sound_requested.emit(merged_index)
		merged_index += 1
		if i < pairs.size() - 1:
			await get_tree().create_timer(MERGE_ALL_DELAY).timeout
