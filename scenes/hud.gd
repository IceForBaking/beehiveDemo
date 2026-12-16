extends CanvasLayer

@onready var honey_counter_label: Label = %HoneyCounterLabel
@onready var coins_counter_label: Label = %CoinsCounterLabel
@onready var bee_counter_label: Label = %BeeCounterLabel
@onready var beehive_counter_label: Label = %BeehiveCounterLabel
@onready var camera: Camera2D = %Camera2D

@onready var bee_level_labels: Array[Label] = [
	$HoneyShop/ColorRect/VBoxContainer/FoldableContainer/VBoxContainer/HBoxContainer/BeeCounterLabel,
	$HoneyShop/ColorRect/VBoxContainer/FoldableContainer/VBoxContainer/HBoxContainer2/BeeCounterLabel,
	$HoneyShop/ColorRect/VBoxContainer/FoldableContainer/VBoxContainer/HBoxContainer3/BeeCounterLabel,
]

@onready var beehive_shop: GridContainer = %BeehiveShop
@onready var hive_info_label: Label = %HiveInfoLabel
@onready var upgrade_hive_button: Button = %UpgradeHiveButton
@onready var merge_all_button: Button = $HoneyShop/ColorRect/VBoxContainer/FoldableContainer/VBoxContainer/Button

func _ready() -> void:
	EventBus.honey_changed.connect(honey_update)
	EventBus.coin_changed.connect(coins_update)
	EventBus.bee_changed.connect(bee_update)
	EventBus.beehive_changed.connect(beehive_update)
	EventBus.hive_selected.connect(hive_selected_update)
	EventBus.hive_cells_changed.connect(hive_cells_update)
	merge_all_button.pressed.connect(_on_merge_all_pressed)
	
	bee_update(Globals.current_bee)
	hive_selected_update(Globals.selected_hive)

func _on_upgrade_hive_pressed() -> void:
	Globals.upgrade_hive(Globals.selected_hive)

func _on_merge_all_pressed() -> void:
	if MergeManager.is_merging_all:
		return
	merge_all_button.disabled = true
	await MergeManager.merge_all()
	update_merge_all_button()

func hive_selected_update(hive) -> void:
	if hive == null:
		hive_cells_update(0, 0)
	else:
		hive_cells_update(hive.used_cells, hive.capacity)

func hive_cells_update(used_cells: int, capacity: int) -> void:
	var hive = Globals.selected_hive
	var hive_level := 0
	if hive != null:
		hive_level = hive.level
	hive_info_label.text = "L%d  %d/%d" % [hive_level, used_cells, capacity]
	update_upgrade_button()
	update_merge_all_button()
	update_selected_hive_counts()

func update_upgrade_button() -> void:
	var hive = Globals.selected_hive
	if hive == null or hive.level >= Globals.HIVE_CAPACITY.size():
		upgrade_hive_button.disabled = true
		return
	var cost: int = Globals.HIVE_UPGRADE_COST.get(hive.level, 0)
	upgrade_hive_button.disabled = hive.used_cells < hive.capacity or Globals.coins < cost

func update_merge_all_button() -> void:
	var plan := MergeManager.get_merge_plan(Globals.get_hives())
	var pair_count: int = plan["pairs"].size()
	var total_cost: int = plan["total_cost"]
	merge_all_button.text = "Merge All (%d pairs)" % pair_count
	merge_all_button.tooltip_text = "Стоимость: %d монет за %d пар (все ульи)" % [total_cost, pair_count]
	merge_all_button.disabled = pair_count == 0 or MergeManager.is_merging_all

func update_selected_hive_counts() -> void:
	var counts := {1: 0, 2: 0, 3: 0}
	var hive = Globals.selected_hive
	if hive != null:
		for bee in hive.bees:
			if counts.has(bee.level):
				counts[bee.level] += 1
	for i in bee_level_labels.size():
		bee_level_labels[i].text = str(counts.get(i + 1, 0))

func _input(event: InputEvent) -> void:
	
	if event is InputEventMouseButton:
		if event.button_index == 4 and camera.zoom < Vector2(2.0, 2.0):
			camera.zoom += Vector2(0.1, 0.1)
			
			if camera.zoom >= Vector2(1.4, 1.4):
				Globals.bee_speed  = 0.1
				
		elif event.button_index == 5 and camera.zoom > Vector2(1.0, 1.0):
			camera.zoom -= Vector2(0.1, 0.1)
			Globals.bee_speed  = randf_range(1.2, 2.0)

## Scroll into beehive container
	#if event is InputEventMouseMotion and camera.zoom > Vector2(1.2, 1.2):
		#if event.screen_velocity.x > 0:
	#if Input.is_action_pressed("ui_right") and camera.zoom > Vector2(1.2, 1.2):
			#camera.offset.x += 5.0
			#if camera.offset.x >= 78.0:
				#camera.offset.x = 78.0
	#elif Input.is_action_pressed("ui_left") and camera.zoom > Vector2(1.2, 1.2):
		#if event.velocity.x < 0:
			#camera.offset.x -= 5.0
			#if camera.offset.x <= -104.0:
				#camera.offset.x = -104.0
	#elif camera.zoom <= Vector2(1.2, 1.2):
		#camera.offset.x = 0.0

func honey_update(honey_points: int):
	honey_counter_label.text = str(honey_points)
	
func coins_update(coins: int):
	coins_counter_label.text = str(coins)
	update_upgrade_button()
	update_merge_all_button()

func bee_update(bee: int):
	bee_counter_label.text = str(bee)
	update_selected_hive_counts()
	update_merge_all_button()

func beehive_update(beehive: int):
	beehive_counter_label.text = str(beehive)
