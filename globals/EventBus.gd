extends Node

signal honey_changed(honey_points: int)
signal coin_changed(coins_point: int)
signal bee_changed(bee_point: int)
signal beehive_changed(beehive_point: int)
signal hive_selected(hive)
signal hive_cells_changed(used_cells: int, capacity: int)
signal tap_sound_requested
signal sell_sound_requested
signal buy_bee_sound_requested
signal buy_hive_sound_requested
signal upgrade_sound_requested(old_level: int)
signal merge_sound_requested(level: int)
signal merge_all_sound_requested
signal merge_all_pair_sound_requested(pair_index: int)
signal panel_sound_requested(open: bool)
signal error_sound_requested
signal hover_sound_requested
signal day_night_changed(is_night: bool)
signal hive_stress_changed(hive, stress: float)
signal hive_stress_collapsed(hive)
signal smoker_mode_changed(active: bool)
signal smoker_charge_changed(charge: float)
signal weather_changed(weather_type: String)
signal umbrella_mode_changed(active: bool)
signal umbrella_charge_changed(charge: float)
signal umbrella_open_changed(open: bool)
signal rain_glass_defaults_changed(rain_amount: float, blue_amount: float)
