extends TextureButton
class_name Beehive

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@export var particle := preload("uid://ct7oxmlgd00cn")

var bee_points_updater := 1
var is_picking := false

var level := 1
var capacity := 10
var used_cells := 0
var bees: Array = []

func _ready() -> void:
	capacity = Globals.HIVE_CAPACITY[level - 1]
	if Globals.selected_hive == null:
		Globals.select_hive(self)

func add_bee(bee) -> void:
	if bee == null:
		return
	bees.append(bee)
	used_cells += Globals.bee_cell_cost(bee.level)
	Globals.hive_cells_update(self)

func remove_bee(bee) -> void:
	if bee == null:
		return
	if bees.has(bee):
		bees.erase(bee)
		used_cells -= Globals.bee_cell_cost(bee.level)
		used_cells = maxi(used_cells, 0)
		Globals.hive_cells_update(self)

func can_add_bee(bee_level: int) -> bool:
	return used_cells + Globals.bee_cell_cost(bee_level) <= capacity

func upgrade_hive() -> void:
	Globals.upgrade_hive(self)

func honey_spawn(pos: Vector2) -> void:
	var honey = particle.instantiate()
	honey.global_position = pos
	honey.emitting = true
	add_child(honey)

func _on_mouse_entered() -> void:
	if is_picking == false:
		animation_player.play("zoom")
		await animation_player.animation_finished

func _on_mouse_exited() -> void:
	if is_picking == false:
		await get_tree().create_timer(0.2).timeout
		animation_player.play("resize")

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and is_picking == false:
		if event.button_mask == MOUSE_BUTTON_LEFT and event.is_pressed():
			Globals.select_hive(self)
			Globals.honey_points_update(bee_points_updater)
			EventBus.tap_sound_requested.emit()
			honey_spawn(get_local_mouse_position())
			await get_tree().create_timer(0.2).timeout
			animation_player.play("drag")

	
