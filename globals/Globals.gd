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

const WEATHER_SUNNY := "sunny"
const WEATHER_CLOUDY := "cloudy"
const WEATHER_RAIN := "rain"
const WEATHER_STORM := "storm"

# Probability weights (percent-like, normalized automatically).
const WEATHER_CHANCE := {
	"sunny": 15.0,
	"cloudy": 40.0,
	"rain": 30.0,
	"storm": 15.0,
}

# Default effect values for any weather type. New weather types only need an entry in WEATHER_EFFECTS.
const WEATHER_DEFAULT_EFFECTS := {
	"name": "",
	"short_effect": "",
	"icon": "",
	"symbol": "?",
	"honey_mult": 1.0,
	"stress_tap_mult": 1.0,
	"bee_hide": false,
	"stress_per_sec": 0.0,
	"umbrella_stress_per_sec": 0.0,
	"smoker_works": true,
	"stress_decay_mult": 1.0,
	"merge_allowed": true,
	"rain_visual": false,
	"lightning": false,
	"tint": Color(1, 1, 1, 1),
	"stress_reset_on_end": false,
	"next_overrides": {},
}

# Extensible weather registry: gameplay effects, visuals, forecast text and next-day rules.
const WEATHER_EFFECTS := {
	"sunny": {
		"name": "Солнечно",
		"short_effect": "Мёд +25%, стресс от тапов −10%",
		"icon": "res://assets/weather_sun.png",
		"symbol": "☀",
		"honey_mult": 1.25,
		"stress_tap_mult": 0.9,
		"tint": Color(1.06, 1.01, 0.92, 1.0),
	},
	"cloudy": {
		"name": "Облачно",
		"short_effect": "Без изменений",
		"icon": "res://assets/weather_cloudy.png",
		"symbol": "☁",
		"tint": Color(0.90, 0.92, 0.96, 1.0),
	},
	"rain": {
		"name": "Дождь",
		"short_effect": "Мёд −20%, стресс от тапов +10%",
		"icon": "res://assets/weather_rain.png",
		"symbol": "☂",
		"honey_mult": 0.8,
		"stress_tap_mult": 1.1,
		"rain_visual": true,
		"tint": Color(0.72, 0.78, 0.90, 1.0),
	},
	"storm": {
		"name": "Гроза",
		"short_effect": "Пчёлы прячутся, стресс +3/с, зонт −4/с",
		"icon": "res://assets/weather_storm.png",
		"symbol": "⛈",
		"stress_tap_mult": 1.5,
		"bee_hide": true,
		"stress_per_sec": 3.0,
		"umbrella_stress_per_sec": -4.0,
		"smoker_works": false,
		"merge_allowed": false,
		"rain_visual": true,
		"lightning": true,
		"tint": Color(0.52, 0.56, 0.70, 1.0),
		"stress_reset_on_end": true,
		"next_overrides": {"sunny": 0.5},
	},
}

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
var weather_today: String = ""
var weather_tomorrow: String = ""
var weather_effects: Dictionary = WEATHER_DEFAULT_EFFECTS.duplicate(true)
var _honey_fraction: float = 0.0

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
	if weather_today.is_empty():
		weather_today = WEATHER_CLOUDY
	weather_effects = get_weather_effects_for(weather_today)
	if weather_tomorrow.is_empty():
		var excluded_storm: Array[String] = [WEATHER_STORM]
		weather_tomorrow = _pick_weighted_weather(excluded_storm)
	weather_forecast = weather_tomorrow

func _process(delta: float) -> void:
	advance_day_time(delta)

func advance_day_time(delta: float) -> void:
	var prev_time := day_time
	var rate := NIGHT_START / DAY_DURATION if day_time < NIGHT_START else (1.0 - NIGHT_START) / NIGHT_DURATION
	day_time = fmod(day_time + delta * rate, 1.0)
	if day_time < 0.0:
		day_time += 1.0
	if day_time < prev_time:
		_advance_weather_on_new_day()
	var now_night := day_time >= NIGHT_START and day_time < DAWN_START
	if now_night != is_night:
		is_night = now_night
		EventBus.day_night_changed.emit(is_night)

func _advance_weather_on_new_day() -> void:
	var previous := weather_today
	var previous_def: Dictionary = WEATHER_EFFECTS.get(previous, {})
	if bool(previous_def.get("stress_reset_on_end", false)):
		reset_all_hive_stress()
	day_count += 1
	if weather_tomorrow.is_empty():
		weather_tomorrow = _pick_weighted_weather()
	weather_today = weather_tomorrow
	weather_effects = get_weather_effects_for(weather_today)
	weather_tomorrow = pick_next_weather(weather_today)
	weather_forecast = weather_tomorrow
	EventBus.weather_changed.emit(weather_today)

func set_weather_today_debug(weather_type: String) -> bool:
	if not WEATHER_EFFECTS.has(weather_type):
		return false
	if weather_today == weather_type:
		return true
	var previous_def: Dictionary = WEATHER_EFFECTS.get(weather_today, {})
	if bool(previous_def.get("stress_reset_on_end", false)):
		reset_all_hive_stress()
	weather_today = weather_type
	weather_effects = get_weather_effects_for(weather_type)
	weather_forecast = weather_tomorrow
	EventBus.weather_changed.emit(weather_today)
	return true

func debug_advance_day() -> void:
	_advance_weather_on_new_day()
	day_time = 0.05
	if is_night:
		is_night = false
		EventBus.day_night_changed.emit(false)

func _pick_weighted_weather(excluded: Array[String] = []) -> String:
	var total := 0.0
	for key in WEATHER_CHANCE:
		if excluded.has(str(key)):
			continue
		total += maxf(float(WEATHER_CHANCE[key]), 0.0)
	if total <= 0.0:
		for key in WEATHER_CHANCE:
			if not excluded.has(str(key)):
				return str(key)
		if not WEATHER_EFFECTS.is_empty():
			return str(WEATHER_EFFECTS.keys()[0])
		return ""
	var roll := randf() * total
	var last_key := ""
	for key in WEATHER_CHANCE:
		if excluded.has(str(key)):
			continue
		var weight := maxf(float(WEATHER_CHANCE[key]), 0.0)
		if weight <= 0.0:
			continue
		last_key = str(key)
		roll -= weight
		if roll < 0.0:
			return last_key
	return last_key

func pick_next_weather(current_weather: String) -> String:
	var current_def: Dictionary = WEATHER_EFFECTS.get(current_weather, {})
	var overrides: Dictionary = current_def.get("next_overrides", {})
	var excluded: Array[String] = []
	for candidate in overrides:
		if not WEATHER_EFFECTS.has(candidate):
			continue
		if randf() < float(overrides[candidate]):
			return str(candidate)
		excluded.append(str(candidate))
	return _pick_weighted_weather(excluded)

func get_weather_effects_for(weather_type: String) -> Dictionary:
	var effects: Dictionary = WEATHER_DEFAULT_EFFECTS.duplicate(true)
	var definition: Dictionary = WEATHER_EFFECTS.get(weather_type, {})
	for key in definition:
		effects[key] = definition[key]
	return effects

func get_weather_effect(key: String, default_value = null):
	return weather_effects.get(key, default_value)

func is_weather_flag(key: String) -> bool:
	return bool(weather_effects.get(key, false))

func get_weather_display_name(weather_type: String) -> String:
	var definition: Dictionary = WEATHER_EFFECTS.get(weather_type, {})
	var title := str(definition.get("name", ""))
	return title if not title.is_empty() else weather_type

func get_weather_short_effect(weather_type: String) -> String:
	var definition: Dictionary = WEATHER_EFFECTS.get(weather_type, {})
	var text := str(definition.get("short_effect", ""))
	if not text.is_empty():
		return text
	var effects := get_weather_effects_for(weather_type)
	var parts: Array[String] = []
	var honey_mult := float(effects.get("honey_mult", 1.0))
	if not is_equal_approx(honey_mult, 1.0):
		var pct := int(round((honey_mult - 1.0) * 100.0))
		parts.append("Мёд %+d%%" % pct)
	var tap_mult := float(effects.get("stress_tap_mult", 1.0))
	if not is_equal_approx(tap_mult, 1.0):
		var pct := int(round((tap_mult - 1.0) * 100.0))
		parts.append("стресс от тапов %+d%%" % pct)
	if bool(effects.get("bee_hide", false)):
		parts.append("пчёлы прячутся")
	if float(effects.get("stress_per_sec", 0.0)) > 0.0:
		parts.append("стресс +%d/с" % int(round(float(effects.get("stress_per_sec", 0.0)))))
	return "Без изменений" if parts.is_empty() else ", ".join(PackedStringArray(parts))

func get_weather_icon_path(weather_type: String) -> String:
	var definition: Dictionary = WEATHER_EFFECTS.get(weather_type, {})
	return str(definition.get("icon", ""))

func get_weather_symbol(weather_type: String) -> String:
	var definition: Dictionary = WEATHER_EFFECTS.get(weather_type, {})
	return str(definition.get("symbol", "?"))

func reset_all_hive_stress() -> void:
	for hive in get_hives():
		if hive != null and is_instance_valid(hive) and hive.has_method("reset_stress"):
			hive.reset_stress()

# Adds honey with the current weather honey_mult; fractional remainder is accumulated.
func add_weather_honey(base_amount: int) -> void:
	if base_amount <= 0:
		honey_points_update(base_amount)
		return
	var mult := float(weather_effects.get("honey_mult", 1.0))
	if is_equal_approx(mult, 1.0):
		honey_points_update(base_amount)
		return
	_honey_fraction += float(base_amount) * maxf(mult, 0.0)
	var whole := int(floor(_honey_fraction + 0.000001))
	if whole <= 0:
		return
	_honey_fraction = maxf(_honey_fraction - float(whole), 0.0)
	honey_points_update(whole)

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
