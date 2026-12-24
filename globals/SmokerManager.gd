extends Node

const MAX_CHARGE := 100.0
const DRAIN_PER_SEC := 10.0
const REFILL_COST := 25
const CHARGE_EPSILON := 0.001
const CURSOR_HIT_FALLBACKS := false

var charge: float = MAX_CHARGE
var is_active: bool = false
var is_smoking: bool = false
var _wait_for_release: bool = false

func _process(delta: float) -> void:
	if not is_active:
		is_smoking = false
		return
	var lmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if _wait_for_release:
		if not lmb_down:
			_wait_for_release = false
		is_smoking = false
		return
	is_smoking = lmb_down
	if not is_smoking:
		return
	var hive := _get_hovered_hive()
	if hive != null and is_instance_valid(hive):
		hive.reduce_stress(Globals.STRESS_SMOKE_RELIEF_PER_SEC * delta, "smoker")
	_drain_charge(DRAIN_PER_SEC * delta)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and is_active:
		deactivate()
		get_viewport().set_input_as_handled()

func toggle_mode() -> void:
	if is_active:
		deactivate()
	else:
		activate()

func activate() -> void:
	if is_active:
		return
	if charge <= CHARGE_EPSILON:
		EventBus.error_sound_requested.emit()
		return
	is_active = true
	_wait_for_release = true
	is_smoking = false
	if Globals.selected_hive != null:
		Globals.select_hive(null)
	EventBus.smoker_mode_changed.emit(true)

func deactivate() -> void:
	if not is_active:
		return
	is_active = false
	is_smoking = false
	_wait_for_release = false
	EventBus.smoker_mode_changed.emit(false)

func try_refill() -> bool:
	if charge >= MAX_CHARGE - CHARGE_EPSILON:
		return false
	if Globals.coins < REFILL_COST:
		EventBus.error_sound_requested.emit()
		return false
	Globals.coins_update(-REFILL_COST)
	charge = MAX_CHARGE
	EventBus.smoker_charge_changed.emit(charge)
	return true

func _drain_charge(amount: float) -> void:
	if amount <= 0.0:
		return
	var new_charge := maxf(charge - amount, 0.0)
	if is_equal_approx(new_charge, charge):
		return
	charge = new_charge
	EventBus.smoker_charge_changed.emit(charge)
	if charge <= CHARGE_EPSILON:
		charge = 0.0
		deactivate()

func _get_hovered_hive() -> Beehive:
	var hovered := get_viewport().gui_get_hovered_control()
	var node: Node = hovered
	while node != null:
		if node is Beehive:
			return node as Beehive
		node = node.get_parent()
	if not CURSOR_HIT_FALLBACKS:
		return null
	for hive in Globals.get_hives():
		if hive != null and is_instance_valid(hive) and hive is Control:
			if (hive as Control).get_global_rect().has_point(hive.get_global_mouse_position()):
				return hive
	return null
