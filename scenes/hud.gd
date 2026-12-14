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

var hive_info_label: Label
var upgrade_hive_button: Button

func _ready() -> void:
	EventBus.honey_changed.connect(honey_update)
	EventBus.coin_changed.connect(coins_update)
	EventBus.bee_changed.connect(bee_update)
	EventBus.beehive_changed.connect(beehive_update)
	EventBus.hive_selected.connect(hive_selected_update)
	EventBus.hive_cells_changed.connect(hive_cells_update)
	
	create_hive_ui()
	bee_update(Globals.current_bee)
	hive_selected_update(Globals.selected_hive)

func create_hive_ui() -> void:
	var hive_info_box := HBoxContainer.new()
	hive_info_box.name = "HiveInfo"
	hive_info_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	
	hive_info_label = Label.new()
	hive_info_label.name = "HiveInfoLabel"
	hive_info_label.add_theme_font_size_override("font_size", 20)
	hive_info_label.text = "L0  0/0"
	hive_info_box.add_child(hive_info_label)
	
	upgrade_hive_button = Button.new()
	upgrade_hive_button.name = "UpgradeHiveButton"
	upgrade_hive_button.text = "Upgrade Hive"
	upgrade_hive_button.pressed.connect(_on_upgrade_hive_pressed)
	hive_info_box.add_child(upgrade_hive_button)
	
	$BeehiveUI/DataInt.add_child(hive_info_box)

func _on_upgrade_hive_pressed() -> void:
	Globals.upgrade_hive(Globals.selected_hive)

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
	upgrade_hive_button.disabled = hive == null or hive.level >= Globals.HIVE_CAPACITY.size()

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

func bee_update(bee: int):
	bee_counter_label.text = str(bee)
	for i in bee_level_labels.size():
		bee_level_labels[i].text = str(Globals.bee_counts.get(i + 1, 0))

func beehive_update(beehive: int):
	beehive_counter_label.text = str(beehive)
