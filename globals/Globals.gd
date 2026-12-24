extends Node

const RESET_BEE_COUNT := -10
const BEE_CELL_COST := {1: 1, 2: 1, 3: 2}
const HIVE_CAPACITY := [10, 15, 22, 30]
const HIVE_UPGRADE_COST := {1: 150, 2: 400, 3: 1000}

const DAY_DURATION := 100.0
const NIGHT_DURATION := 30.0
const NIGHT_START := 0.55
const DAWN_START := 0.95
const EVENING_PHASE_START := 0.40
const MORNING_PHASE_END := 0.0
const SLEEP_THRESHOLD_MAX := 0.53
const WAKE_THRESHOLD_MIN := 0.93
const WAKE_THRESHOLD_MAX := 1.0

const WEATHER_LIST: Array[String] = ["Солнечно", "Облачно", "Дождь", "Ветер", "Туман", "Гроза"]

# Stress system tuning (future sources/relief can be enabled via multipliers).
const STRESS_MAX := 100.0
const STRESS_DECAY_PER_SEC := 2.0
const STRESS_DECAY_DELAY := 1.0
const STRESS_TAP_BASE := 0.8
const STRESS_TAP_PER_BEE := 0.15
const STRESS_TAP_RATE_WINDOW := 1.5
const STRESS_TAP_RATE_BONUS_PER_TPS := 0.1
const STRESS_TAP_RATE_MAX_MULT := 1.6
const STRESS_SMOKE_RELIEF_PER_SEC := 15.0
const STRESS_OVERSTRESS_RECOVERY := 70.0
const STRESS_BEE_LOSS_MIN_PCT := 0.10
const STRESS_BEE_LOSS_MAX_PCT := 0.20
const STRESS_SOURCE_MULTIPLIERS := {
	"tap": 1.0,
	"weather": 0.0,
	"night": 0.0,
	"overcrowding": 0.0,
}
const STRESS_RELIEF_MULTIPLIERS := {
	"natural": 1.0,
	"smoker": 1.0,
	"upgrade": 0.0,
	"calming_bee": 0.0,
}

var day_count: int = 0
var weather_forecast: String = ""

var honey_points := 0
var for_sell_honey := 10

var day_time: float = 0.05
var is_night: bool = false

var coins := 0
var coins_for_purchase := 10

var current_bee := 0
var bee_counts := {1: 0, 2: 0, 3: 0}
var max_bee := 10
var bee_speed := randf_range(1.2, 2.0)
var min_bee_speed := 0.0

var beehive := 0
var max_beehive := 5
var selected_hive = null

var is_dragging = false

func _ready() -> void:
	if weather_forecast.is_empty():
		weather_forecast = _pick_weather()

func _process(delta: float) -> void:
	advance_day_time(delta)

func advance_day_time(delta: float) -> void:
	var prev_time := day_time
	var rate := NIGHT_START / DAY_DURATION if day_time < NIGHT_START else (1.0 - NIGHT_START) / NIGHT_DURATION
	day_time = fmod(day_time + delta * rate, 1.0)
	if day_time < 0.0:
		day_time += 1.0
	if day_time < prev_time:
		day_count += 1
		weather_forecast = _pick_weather()
	var now_night := day_time >= NIGHT_START and day_time < DAWN_START
	if now_night != is_night:
		is_night = now_night
		EventBus.day_night_changed.emit(is_night)

func _pick_weather() -> String:
	if WEATHER_LIST.is_empty():
		return ""
	return WEATHER_LIST[randi() % WEATHER_LIST.size()]

func honey_points_update(amount: int):
	honey_points += amount
	EventBus.honey_changed.emit(honey_points)

func coins_update(amount: int):
	coins += amount
	EventBus.coin_changed.emit(coins)
	
func bee_update(amount: int, level: int = 1):
	current_bee += amount
	if bee_counts.has(level):
		bee_counts[level] += amount
	EventBus.bee_changed.emit(current_bee)

func beehive_update(amount: int):
	beehive += amount
	EventBus.beehive_changed.emit(beehive)

func bee_cell_cost(level: int) -> int:
	return BEE_CELL_COST.get(level, 1)

func get_hives() -> Array:
	return get_tree().get_nodes_in_group("beehive")

func total_capacity() -> int:
	var total := 0
	for hive in get_hives():
		total += hive.capacity
	return total

func total_used() -> int:
	var total := 0
	for hive in get_hives():
		total += hive.used_cells
	return total

func get_last_hive():
	var hives := get_hives()
	if hives.is_empty():
		return null
	return hives[hives.size() - 1]

func can_buy_hive() -> bool:
	if beehive >= max_beehive:
		return false
	var last_hive = get_last_hive()
	return last_hive == null or last_hive.used_cells >= last_hive.capacity

func select_hive(hive):
	selected_hive = hive
	EventBus.hive_selected.emit(hive)
	hive_cells_update(hive)

func hive_cells_update(hive):
	if hive == null:
		EventBus.hive_cells_changed.emit(0, 0)
	elif hive == selected_hive:
		EventBus.hive_cells_changed.emit(hive.used_cells, hive.capacity)

func upgrade_hive(hive):
	if hive == null:
		return
	if hive.level >= HIVE_CAPACITY.size():
		return
	if hive.used_cells < hive.capacity:
		return
	var cost: int = HIVE_UPGRADE_COST.get(hive.level, 0)
	if coins < cost:
		return
	coins_update(-cost)
	hive.level += 1
	hive.capacity = HIVE_CAPACITY[hive.level - 1]
	hive_cells_update(hive)
