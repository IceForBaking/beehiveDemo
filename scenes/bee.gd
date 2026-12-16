class_name Bee extends Area2D

@onready var audio_stream_player: AudioStreamPlayer2D = $AudioStreamPlayer2D

@export var update_from_bee := 1
@export var level : int = 1
@export var merge_purchase : int = 1
@export var center : Vector2 = Vector2()

var bee_name: String = ""
var is_dragging = false
var is_merging = false
var hive = null
var tooltip: Label = null
var tooltip_hovered := false

var time := 0.0
var speed := randf_range(1.2, 2.0)  
var a_size := randf_range(-200, 200) 
var b_size := randf_range(-100, 100)  
var offset = Vector2(0,0)

func _ready() -> void:
	audio_stream_player.pitch_scale = randf_range(0.5, 1.2)
	tooltip = get_node_or_null("Tooltip")
	var button = get_node_or_null("Button")
	if button != null:
		button.mouse_entered.connect(_on_button_mouse_entered)
		button.mouse_exited.connect(_on_button_mouse_exited)

func get_display_name() -> String:
	if bee_name.is_empty():
		return "Пчела %d ур." % level
	return bee_name

func _show_tooltip() -> void:
	if tooltip == null:
		return
	if bee_name.is_empty():
		tooltip.text = get_display_name()
	else:
		tooltip.text = "%s, %d ур." % [bee_name, level]
	tooltip.reset_size()
	tooltip.visible = true
	_update_tooltip_transform()

func _hide_tooltip() -> void:
	if tooltip != null:
		tooltip.visible = false

func _update_tooltip_transform() -> void:
	if tooltip == null or not tooltip.visible:
		return
	tooltip.global_position = global_position + Vector2(12, -30)
	tooltip.rotation = -rotation

func _on_button_mouse_entered() -> void:
	tooltip_hovered = true
	if not is_dragging and not is_merging:
		_show_tooltip()

func _on_button_mouse_exited() -> void:
	tooltip_hovered = false
	_hide_tooltip()

func _process(delta):
	if is_merging:
		_hide_tooltip()
		return
	print(is_dragging)
	if is_dragging:
		_hide_tooltip()
		monitoring = true
		position = get_global_mouse_position() - offset
	else:
		monitoring = false
		randomize()
		time += delta * Globals.bee_speed
		var x = a_size * sin(time)
		var y = b_size * sin(time) * cos(time)
		position = center + Vector2(x, y)
		
		var dx = a_size * cos(time) * Globals.bee_speed
		var dy = b_size * (cos(time)*cos(time) - sin(time)*sin(time)) * Globals.bee_speed
		
		if Vector2(dx, dy).length() > 0:
			rotation = Vector2(dx, dy).angle()
		
		_update_tooltip_transform()
			
func merg_obj(other_merge_obj):
	await MergeManager.merge_bees(self, other_merge_obj)
		
func _on_timer_timeout() -> void:
	Globals.honey_points_update(update_from_bee)
	
func _on_button_button_down() -> void:
	z_index = 1
	is_dragging = true
	offset = get_global_mouse_position() - global_position
	_hide_tooltip()

func _on_button_button_up() -> void:
	z_index = 0
	is_dragging = false
	if tooltip_hovered and not is_merging:
		_show_tooltip()

func _on_area_entered(area: Area2D) -> void:
	if is_merging or MergeManager.is_merging_all:
		return
	if area.is_in_group("merge") and Globals.coins >= merge_purchase and level < MergeManager.max_level:
		if area.is_merging:
			return
		area.is_dragging = true
		if area.level == level:
			if area.get_instance_id() > get_instance_id():
				return
			call_deferred("merg_obj", area)
