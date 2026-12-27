extends Node

const MAX_CHARGE := 100.0
const DRAIN_PER_SEC := 10.0
const REFILL_COST := 25
const CHARGE_EPSILON := 0.001

var charge: float = MAX_CHARGE
var is_active: bool = false
var is_open: bool = false
var _wait_for_release: bool = false

func _process(delta: float) -> void:
	if not is_active:
		_set_open(false)
		return
	var lmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if _wait_for_release:
		if not lmb_down:
			_wait_for_release = false
		_set_open(false)
		return
	_set_open(lmb_down)
	if not is_open:
		return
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
	if SmokerManager.is_active:
		SmokerManager.deactivate()
	is_active = true
	_wait_for_release = true
	_set_open(false)
	if Globals.selected_hive != null:
		Globals.select_hive(null)
	EventBus.umbrella_mode_changed.emit(true)

func deactivate() -> void:
	if not is_active:
		return
	is_active = false
	_wait_for_release = false
	_set_open(false)
	EventBus.umbrella_mode_changed.emit(false)

func _set_open(open: bool) -> void:
	if is_open == open:
		return
	is_open = open
	EventBus.umbrella_open_changed.emit(open)

func try_refill() -> bool:
	if charge >= MAX_CHARGE - CHARGE_EPSILON:
		return false
	if Globals.coins < REFILL_COST:
		EventBus.error_sound_requested.emit()
		return false
	Globals.coins_update(-REFILL_COST)
	charge = MAX_CHARGE
	EventBus.umbrella_charge_changed.emit(charge)
	return true

func _drain_charge(amount: float) -> void:
	if amount <= 0.0:
		return
	var new_charge := maxf(charge - amount, 0.0)
	if is_equal_approx(new_charge, charge):
		return
	charge = new_charge
	EventBus.umbrella_charge_changed.emit(charge)
	if charge <= CHARGE_EPSILON:
		charge = 0.0
		deactivate()

func is_protecting() -> bool:
	return is_active and is_open and charge > CHARGE_EPSILON

func get_dome_state() -> Dictionary:
	if not is_protecting() or not is_inside_tree():
		return {}
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("get_umbrella_dome_state"):
		return scene.get_umbrella_dome_state()
	return {}

func is_point_in_dome(point: Vector2, center: Vector2, radii: Vector2) -> bool:
	if radii.x <= 0.0 or radii.y <= 0.0:
		return false
	# Dome is the upper half of the ellipse: below the rim it does not cover anything.
	if point.y > center.y:
		return false
	var q := Vector2((point.x - center.x) / radii.x, (point.y - center.y) / radii.y)
	return q.length_squared() <= 1.0

func does_dome_overlap_rect(center: Vector2, radii: Vector2, rect: Rect2) -> bool:
	if radii.x <= 0.0 or radii.y <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var rx := radii.x
	var ry := radii.y
	# Horizontal gap between the dome center and the rect's x-interval.
	var dx := maxf(maxf(rect.position.x - center.x, center.x - rect.end.x), 0.0)
	if dx > rx:
		return false
	# Rain-shadow / overlap test: the canopy intercepts drops falling on its
	# horizontal span, so the rect is protected when its lower edge lies at or
	# below the canopy surface at the covered x closest to the dome center.
	# This also works when the dome is above the rect (higher / not touching).
	var offset := clampf(dx / rx, 0.0, 1.0)
	var canopy_surface_y := center.y - ry * sqrt(maxf(1.0 - offset * offset, 0.0))
	return rect.end.y >= canopy_surface_y

func is_point_protected(world_point: Vector2, hive) -> bool:
	if not is_protecting():
		return false
	if hive == null or not is_instance_valid(hive) or not (hive is CanvasItem):
		return false
	var dome := get_dome_state()
	if dome.is_empty():
		return false
	return is_point_in_dome(world_point, dome["center"], dome["radii"])

func is_hive_protected(hive) -> bool:
	if not is_protecting():
		return false
	if hive == null or not is_instance_valid(hive) or not (hive is Control):
		return false
	var control := hive as Control
	if control.size.x <= 0.0 or control.size.y <= 0.0:
		return false
	var dome := get_dome_state()
	if dome.is_empty():
		return false
	var hive_rect: Rect2 = control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	return does_dome_overlap_rect(dome["center"], dome["radii"], hive_rect)
