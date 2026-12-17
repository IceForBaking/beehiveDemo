extends GridContainer

@onready var spawn_point: Marker2D = %SpawnPoint
@onready var beehive_container: HBoxContainer = %BeehiveContainer
@onready var buy_bee_button: Button = %BuyBeeButton
@onready var beehive_buying_button: TextureRect = %BeehiveBuyingButton

var honey_seller := -10
var coins_update := 1
var coins_reset := -10
var bee_update := 1

var hold_time := 0

func _ready() -> void:
	EventBus.coin_changed.connect(_on_resources_changed)
	EventBus.bee_changed.connect(_on_resources_changed)
	EventBus.hive_selected.connect(_on_hive_selected)
	EventBus.hive_cells_changed.connect(_on_hive_cells_changed)
	update_buy_bee_button()

func spawn_point_updater(hive):
	spawn_point.position = Vector2(randf_range(0, beehive_container.size.x), randf_range(0, beehive_container.size.y))
	print(spawn_point.position)
	beehive_container.bee_spawn(hive)
	
func _on_buy_bee_button_pressed() -> void:
	var hive = Globals.selected_hive
	if hive == null:
		return
	if Globals.coins < Globals.coins_for_purchase:
		return
	if not hive.can_add_bee(1):
		return
	
	Globals.coins_update(coins_reset)
	Globals.bee_update(bee_update, 1)
	spawn_point_updater(hive)
	EventBus.buy_bee_sound_requested.emit()
	update_buy_bee_button()

func update_buy_bee_button() -> void:
	var hive = Globals.selected_hive
	buy_bee_button.disabled = hive == null or Globals.coins < Globals.coins_for_purchase or not hive.can_add_bee(1)

func _on_resources_changed(_value) -> void:
	update_buy_bee_button()

func _on_hive_selected(_hive) -> void:
	update_buy_bee_button()

func _on_hive_cells_changed(_used_cells, _capacity) -> void:
	update_buy_bee_button()

func _on_sell_honey_button_pressed() -> void:
	if Globals.honey_points >= Globals.for_sell_honey:
		#Globals.honey_points_update(honey_seller)
		#Globals.coins_update(coins_update)
		
		honey_seller = -Globals.honey_points + Globals.honey_points % 10
		coins_update = Globals.honey_points / 10
		Globals.honey_points_update(honey_seller)
		Globals.coins_update(coins_update)
		EventBus.sell_sound_requested.emit()
	else:
		EventBus.error_sound_requested.emit()

		

func _on_beehive_buying_button_check_max_beehives() -> void:
	update_buy_bee_button()
