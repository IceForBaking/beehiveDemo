extends Node2D

# Script-simulated rain (replaces CPUParticles2D rain) so that real drops can
# physically bounce off the open umbrella canopy instead of passing through it.

const DROP_COUNT := 420
const DROP_SPEED_MIN := 520.0
const DROP_SPEED_MAX := 760.0
const DROP_GRAVITY := 320.0
const DROP_WIND_X := 0.05
const DROP_SPREAD_DEG := 3.0
const DROP_SPAWN_TOP := 48.0
const DROP_SPAWN_MARGIN_X := 0.12
const DROP_DESPAWN_BOTTOM := 72.0
const DROP_DESPAWN_TOP := 360.0
const DROP_MAX_AGE := 4.0
const DROP_STREAK_FACTOR := 0.017
const DROP_STREAK_MIN := 5.0
const DROP_STREAK_MAX := 18.0
const DROP_WIDTH := 1.15
const DROP_ALPHA := 0.42
const DROP_BOUNCED_ALPHA := 0.55
const DROP_COLOR := Color(0.84, 0.90, 0.97)
const DROP_HEAD_RADIUS := 1.35
const DROP_TAIL_ALPHA_FACTOR := 0.35
const DROP_MID_ALPHA_FACTOR := 0.65
const DROP_HEAD_HIGHLIGHT_ALPHA := 0.55
const DROP_EDGE_FADE := 44.0

# Canopy collision (local ellipse, upper half only): rim fade threshold in
# normalized ellipse space (0 = rim center, negative = above the rim).
const UMBRELLA_DOME_RIM_Y := 0.0
const MAX_DROP_BOUNCES := 2
const BOUNCE_RESTITUTION_MIN := 0.08
const BOUNCE_RESTITUTION_MAX := 0.15
const DEFAULT_BOUNCE_RESTITUTION := 0.12
const MAX_BOUNCE_RESTITUTION := 0.5
const BOUNCE_TANGENT_RETENTION := 0.60
const BOUNCE_TANGENT_SCATTER_MIN := 28.0
const BOUNCE_TANGENT_SCATTER_MAX := 85.0
const BOUNCE_TANGENT_JITTER := 18.0

# Hive roof collision: a weak upward hop that fades out instead of sliding along
# the hive. The roof cap is the top 20 px of the 135 px hive sprite; the upper
# half of the ellipse fits strictly inside that cap band and spans the full width.
const HIVE_ROOF_HEIGHT_FRAC := 20.0 / 135.0
const HIVE_ROOF_CENTER_Y_FRAC := HIVE_ROOF_HEIGHT_FRAC
const HIVE_ROOF_RX_FRAC := 0.5
const HIVE_ROOF_RY_FRAC := HIVE_ROOF_HEIGHT_FRAC
const HIVE_ROOF_RIM_Y := 0.0
const HIVE_HOP_SPEED_X := 12.0
const HIVE_HOP_SPEED_MIN := 50.0
const HIVE_HOP_SPEED_MAX := 75.0
const HIVE_HOP_LIFE_MIN := 0.12
const HIVE_HOP_LIFE_MAX := 0.20
const HIVE_HOP_FADE_START := 0.3

const SPLASH_MIN := 2
const SPLASH_MAX := 3
const SPLASH_MAX_ALIVE := 200
const SPLASH_GRAVITY := 520.0
const SPLASH_LIFETIME_MIN := 0.16
const SPLASH_LIFETIME_MAX := 0.32
const SPLASH_SPEED_MIN := 40.0
const SPLASH_SPEED_MAX := 120.0
const SPLASH_STREAK_FACTOR := 0.016
const SPLASH_WIDTH := 1.0
const SPLASH_ALPHA := 0.55
const SPLASH_COLOR := Color(0.90, 0.95, 1.0)
const HIVE_SPLASH_MIN := 1
const HIVE_SPLASH_MAX := 2
const HIVE_SPLASH_SPEED_MIN := 22.0
const HIVE_SPLASH_SPEED_MAX := 65.0
const HIVE_SPLASH_LIFETIME_MIN := 0.10
const HIVE_SPLASH_LIFETIME_MAX := 0.20
const HIVE_SPLASH_RADIUS_MIN := 0.55
const HIVE_SPLASH_RADIUS_MAX := 1.0
const HIVE_SPLASH_ALPHA_SCALE := 0.7

const MAX_SIM_STEP := 0.05

class Drop:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var scale := 1.0
	var age := 0.0
	var bounces := 0
	var vanishing := false
	var hop_elapsed := 0.0
	var hop_life := 0.0
	var hop_contact_y := 0.0

class Splash:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var age := 0.0
	var lifetime := 0.2
	var radius := 1.2
	var alpha_scale := 1.0
	var confined := false
	var confine_rect := Rect2()

var emitting := false:
	set(value):
		if emitting == value:
			return
		emitting = value
		if emitting:
			_spawn_all_drops()
		else:
			_clear()
		queue_redraw()

var _view_size := Vector2(1152.0, 648.0)
var _drops: Array[Drop] = []
var _splashes: Array[Splash] = []
var _umbrella_active := false
var _umbrella_center := Vector2.ZERO
var _umbrella_radii := Vector2.ZERO
var _hive_roofs: Array = []
var _bounce_restitution := DEFAULT_BOUNCE_RESTITUTION
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_view_size = get_viewport_rect().size
	_rng.randomize()

func _process(delta: float) -> void:
	if not emitting:
		return
	var step := minf(delta, MAX_SIM_STEP)
	_update_splashes(step)
	for drop in _drops:
		var prev_pos := drop.pos
		drop.age += step
		drop.vel.y += DROP_GRAVITY * step
		drop.pos += drop.vel * step
		if drop.vanishing:
			drop.hop_elapsed += step
			# Never let a hopping drop sink below its roof contact point.
			drop.pos.y = minf(drop.pos.y, drop.hop_contact_y)
			if drop.hop_elapsed >= drop.hop_life:
				_respawn_drop(drop)
			continue
		var hit_umbrella := false
		if _umbrella_active:
			hit_umbrella = _collide_with_umbrella(drop)
		if not hit_umbrella and not _hive_roofs.is_empty():
			_collide_with_hives(drop, prev_pos)
		if _should_respawn(drop):
			_respawn_drop(drop)
	queue_redraw()

func set_view_size(size: Vector2) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_view_size = size

func set_umbrella_dome(center: Vector2, radii: Vector2) -> void:
	_umbrella_active = radii.x > 0.0 and radii.y > 0.0
	_umbrella_center = center
	_umbrella_radii = radii

func clear_umbrella_dome() -> void:
	_umbrella_active = false

func set_hive_roofs(rects: Array) -> void:
	_hive_roofs.clear()
	for rect in rects:
		if not (rect is Rect2):
			continue
		var r: Rect2 = rect
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		var roof_height := r.size.y * HIVE_ROOF_HEIGHT_FRAC
		_hive_roofs.append({
			"center": Vector2(
				r.position.x + r.size.x * 0.5,
				r.position.y + r.size.y * HIVE_ROOF_CENTER_Y_FRAC
			),
			"radii": Vector2(
				r.size.x * HIVE_ROOF_RX_FRAC,
				r.size.y * HIVE_ROOF_RY_FRAC
			),
			"rect": Rect2(r.position.x, r.position.y, r.size.x, roof_height),
		})

func set_bounce_restitution(value: float) -> void:
	_bounce_restitution = clampf(value, 0.0, MAX_BOUNCE_RESTITUTION)

func get_bounce_restitution() -> float:
	return _bounce_restitution

func _clear() -> void:
	_drops.clear()
	_splashes.clear()
	_umbrella_active = false
	_hive_roofs.clear()

func _spawn_all_drops() -> void:
	_drops.clear()
	_splashes.clear()
	for i in DROP_COUNT:
		var drop := Drop.new()
		_respawn_drop(drop)
		# Preprocess: spread drops along the fall path for immediate full rain.
		var y := _rng.randf_range(-DROP_SPAWN_TOP, _view_size.y + DROP_DESPAWN_BOTTOM)
		var fall_time := clampf(y, 0.0, _view_size.y) / maxf(drop.vel.y, 1.0)
		drop.pos = Vector2(
			drop.pos.x + drop.vel.x * fall_time,
			y
		)
		drop.vel.y += DROP_GRAVITY * fall_time
		drop.age = fall_time
		_drops.append(drop)

func _respawn_drop(drop: Drop) -> void:
	var width := _view_size.x
	var margin := width * DROP_SPAWN_MARGIN_X
	drop.pos = Vector2(
		_rng.randf_range(-margin, width + margin),
		_rng.randf_range(-DROP_SPAWN_TOP, -8.0)
	)
	var speed := _rng.randf_range(DROP_SPEED_MIN, DROP_SPEED_MAX)
	var spread := deg_to_rad(_rng.randf_range(-DROP_SPREAD_DEG, DROP_SPREAD_DEG))
	drop.vel = Vector2(DROP_WIND_X, 1.0).normalized().rotated(spread) * speed
	drop.scale = _rng.randf_range(0.5, 1.0)
	drop.age = 0.0
	drop.bounces = 0
	drop.vanishing = false
	drop.hop_elapsed = 0.0
	drop.hop_life = 0.0
	drop.hop_contact_y = 0.0

func _should_respawn(drop: Drop) -> bool:
	var width := _view_size.x
	var margin := width * DROP_SPAWN_MARGIN_X
	return (
		drop.age > DROP_MAX_AGE
		or drop.pos.y > _view_size.y + DROP_DESPAWN_BOTTOM
		or drop.pos.y < -DROP_DESPAWN_TOP
		or drop.pos.x < -margin
		or drop.pos.x > width + margin
	)

func _collide_with_umbrella(drop: Drop) -> bool:
	var rx := _umbrella_radii.x
	var ry := _umbrella_radii.y
	if rx <= 0.0 or ry <= 0.0:
		return false
	var rel := drop.pos - _umbrella_center
	var q := Vector2(rel.x / rx, rel.y / ry)
	# Only the upper canopy dome catches drops; below the rim they fall freely.
	if q.y > UMBRELLA_DOME_RIM_Y:
		return false
	var q_len_sq := q.length_squared()
	if q_len_sq >= 1.0:
		return false
	var normal: Vector2
	var q_len := sqrt(q_len_sq)
	if q_len > 0.0001:
		normal = Vector2(q.x / rx, q.y / ry).normalized()
	else:
		normal = Vector2.UP
		q_len = 0.0001
	var vn := drop.vel.dot(normal)
	if vn >= 0.0:
		return false
	# Contact point projected onto the canopy surface (no tunnelling inside).
	var contact := _umbrella_center + Vector2(q.x / q_len * rx, q.y / q_len * ry)
	drop.pos = contact
	var impact_speed := -vn
	var tangent := Vector2(-normal.y, normal.x)
	if drop.bounces >= MAX_DROP_BOUNCES:
		_spawn_splash(contact, normal, tangent, impact_speed)
		_respawn_drop(drop)
		return true
	var tangent_vel := drop.vel - normal * vn
	var side := 1.0
	if q.x < -0.05:
		side = -1.0
	elif q.x <= 0.05:
		side = 1.0 if _rng.randf() >= 0.5 else -1.0
	var restitution_scale := _bounce_restitution / DEFAULT_BOUNCE_RESTITUTION
	var restitution := _rng.randf_range(BOUNCE_RESTITUTION_MIN, BOUNCE_RESTITUTION_MAX) * restitution_scale
	restitution = clampf(restitution, 0.0, MAX_BOUNCE_RESTITUTION)
	var bounced_vel := tangent_vel * BOUNCE_TANGENT_RETENTION
	bounced_vel += normal * impact_speed * restitution
	bounced_vel += tangent * side * _rng.randf_range(BOUNCE_TANGENT_SCATTER_MIN, BOUNCE_TANGENT_SCATTER_MAX)
	bounced_vel += tangent * _rng.randf_range(-BOUNCE_TANGENT_JITTER, BOUNCE_TANGENT_JITTER)
	drop.vel = bounced_vel
	drop.bounces += 1
	_spawn_splash(contact, normal, tangent * side, impact_speed)
	return true

func _collide_with_hives(drop: Drop, prev_pos: Vector2) -> bool:
	for roof in _hive_roofs:
		var center: Vector2 = roof["center"]
		var radii: Vector2 = roof["radii"]
		var rx: float = radii.x
		var ry: float = radii.y
		if rx <= 0.0 or ry <= 0.0:
			continue
		var contact := Vector2.ZERO
		var hit := false
		# Swept test: did the drop cross the roof surface from above during this step?
		# Prevents fast drops from tunnelling through the thin roof cap onto the body.
		var u := (drop.pos.x - center.x) / rx
		if absf(u) <= 1.0 and drop.pos.y >= prev_pos.y:
			var surface_y := center.y - ry * sqrt(maxf(1.0 - u * u, 0.0))
			if prev_pos.y <= surface_y and drop.pos.y >= surface_y:
				contact = Vector2(drop.pos.x, surface_y)
				hit = true
		# Fallback: drop is already inside the upper half of the roof ellipse.
		if not hit:
			var rel := drop.pos - center
			var q := Vector2(rel.x / rx, rel.y / ry)
			if q.y > HIVE_ROOF_RIM_Y:
				continue
			var q_len_sq := q.length_squared()
			if q_len_sq >= 1.0:
				continue
			var q_len := sqrt(q_len_sq)
			var normal: Vector2
			if q_len > 0.0001:
				normal = Vector2(q.x / rx, q.y / ry).normalized()
			else:
				normal = Vector2.UP
				q_len = 0.0001
			if drop.vel.dot(normal) >= 0.0:
				continue
			contact = center + Vector2(q.x / q_len * rx, q.y / q_len * ry)
		# Contact must stay on the roof cap (never on the front wall/body).
		var roof_rect: Rect2 = roof["rect"]
		contact.x = clampf(contact.x, roof_rect.position.x, roof_rect.end.x)
		contact.y = clampf(contact.y, roof_rect.position.y, roof_rect.end.y)
		u = clampf((contact.x - center.x) / rx, -1.0, 1.0)
		var side := 1.0
		if u < -0.05:
			side = -1.0
		elif u <= 0.05:
			side = 1.0 if _rng.randf() >= 0.5 else -1.0
		var impact_speed := maxf(drop.vel.y, 0.0)
		_spawn_splash(contact, Vector2.UP, Vector2(side, 0.0), impact_speed, true, roof_rect)
		_start_hive_hop(drop, contact)
		return true
	return false

func _start_hive_hop(drop: Drop, contact: Vector2) -> void:
	# Weak upward hop with no tangent velocity so the drop never slides along the hive.
	drop.vanishing = true
	drop.hop_elapsed = 0.0
	drop.hop_life = _rng.randf_range(HIVE_HOP_LIFE_MIN, HIVE_HOP_LIFE_MAX)
	drop.hop_contact_y = contact.y
	drop.pos = contact
	drop.vel = Vector2(
		_rng.randf_range(-HIVE_HOP_SPEED_X, HIVE_HOP_SPEED_X),
		-_rng.randf_range(HIVE_HOP_SPEED_MIN, HIVE_HOP_SPEED_MAX)
	)

func _spawn_splash(contact: Vector2, normal: Vector2, scatter_tangent: Vector2, impact_speed: float, weak: bool = false, confine_rect: Rect2 = Rect2()) -> void:
	if _splashes.size() >= SPLASH_MAX_ALIVE:
		return
	var tangent_dir := Vector2(-normal.y, normal.x)
	var count := _rng.randi_range(HIVE_SPLASH_MIN, HIVE_SPLASH_MAX) if weak else _rng.randi_range(SPLASH_MIN, SPLASH_MAX)
	var speed_min := HIVE_SPLASH_SPEED_MIN if weak else SPLASH_SPEED_MIN
	var speed_max := HIVE_SPLASH_SPEED_MAX if weak else SPLASH_SPEED_MAX
	var lifetime_min := HIVE_SPLASH_LIFETIME_MIN if weak else SPLASH_LIFETIME_MIN
	var lifetime_max := HIVE_SPLASH_LIFETIME_MAX if weak else SPLASH_LIFETIME_MAX
	var radius_min := HIVE_SPLASH_RADIUS_MIN if weak else 1.0
	var radius_max := HIVE_SPLASH_RADIUS_MAX if weak else 1.8
	var hint := scatter_tangent.normalized() if scatter_tangent.length_squared() > 0.001 else tangent_dir
	var has_confine := confine_rect.size.x > 0.0 and confine_rect.size.y > 0.0
	for i in count:
		if _splashes.size() >= SPLASH_MAX_ALIVE:
			return
		var dir := (
			normal * _rng.randf_range(0.5, 1.0)
			+ tangent_dir * _rng.randf_range(-0.9, 0.9)
			+ hint * 0.35
		)
		if dir.length_squared() < 0.0001:
			dir = normal
		dir = dir.normalized()
		var splash := Splash.new()
		if has_confine:
			splash.pos = Vector2(
				clampf(contact.x + _rng.randf_range(-1.0, 1.0), confine_rect.position.x, confine_rect.end.x),
				clampf(contact.y, confine_rect.position.y, confine_rect.end.y)
			)
			splash.confined = true
			splash.confine_rect = confine_rect
		else:
			splash.pos = contact + normal * _rng.randf_range(0.0, 2.0)
		splash.vel = dir * _rng.randf_range(speed_min, speed_max) * clampf(impact_speed / 700.0, 0.6, 1.15)
		if has_confine:
			# Roof splashes never start moving downward below the roof surface.
			splash.vel.y = minf(splash.vel.y, 0.0)
		splash.lifetime = _rng.randf_range(lifetime_min, lifetime_max)
		splash.radius = _rng.randf_range(radius_min, radius_max)
		splash.alpha_scale = HIVE_SPLASH_ALPHA_SCALE if weak else 1.0
		_splashes.append(splash)

func _inside_rect_inclusive(point: Vector2, rect: Rect2) -> bool:
	return (
		point.x >= rect.position.x
		and point.x <= rect.end.x
		and point.y >= rect.position.y
		and point.y <= rect.end.y
	)

func _update_splashes(step: float) -> void:
	for i in range(_splashes.size() - 1, -1, -1):
		var splash := _splashes[i]
		splash.age += step
		if splash.age >= splash.lifetime:
			_splashes.remove_at(i)
			continue
		splash.vel.y += SPLASH_GRAVITY * step
		splash.pos += splash.vel * step
		if splash.confined and not _inside_rect_inclusive(splash.pos, splash.confine_rect):
			_splashes.remove_at(i)

func _draw() -> void:
	if not emitting:
		return
	var height := _view_size.y
	for drop in _drops:
		var speed := drop.vel.length()
		if speed < 1.0:
			continue
		var dir := drop.vel / speed
		var streak := clampf(speed * DROP_STREAK_FACTOR, DROP_STREAK_MIN, DROP_STREAK_MAX) * (0.5 + 0.5 * drop.scale)
		var alpha := DROP_BOUNCED_ALPHA if drop.bounces > 0 else DROP_ALPHA
		if drop.vanishing:
			var hop_progress := clampf(drop.hop_elapsed / maxf(drop.hop_life, 0.0001), 0.0, 1.0)
			alpha *= 1.0 - smoothstep(HIVE_HOP_FADE_START, 1.0, hop_progress)
		alpha *= clampf((drop.pos.y + DROP_SPAWN_TOP) / DROP_EDGE_FADE, 0.0, 1.0)
		alpha *= clampf((height + DROP_DESPAWN_BOTTOM - drop.pos.y) / DROP_EDGE_FADE, 0.0, 1.0)
		if alpha <= 0.0:
			continue
		_draw_drop(drop, dir, streak, alpha)
	for splash in _splashes:
		var life := clampf(1.0 - splash.age / splash.lifetime, 0.0, 1.0)
		var color := Color(SPLASH_COLOR.r, SPLASH_COLOR.g, SPLASH_COLOR.b, life * SPLASH_ALPHA * splash.alpha_scale)
		var splash_dir := splash.vel.normalized() if splash.vel.length_squared() > 0.0001 else Vector2.DOWN
		draw_line(splash.pos - splash_dir * splash.vel.length() * SPLASH_STREAK_FACTOR, splash.pos, color, SPLASH_WIDTH * splash.radius, true)
		draw_circle(splash.pos, splash.radius * 0.55, color, true, -1.0, true)

func _draw_drop(drop: Drop, dir: Vector2, streak: float, alpha: float) -> void:
	var width := DROP_WIDTH * (0.65 + 0.35 * drop.scale)
	var tail := drop.pos - dir * streak
	# Soft, fading tail: two thin low-alpha segments instead of one bright stick.
	var tail_color := Color(DROP_COLOR.r, DROP_COLOR.g, DROP_COLOR.b, alpha * DROP_TAIL_ALPHA_FACTOR)
	var mid_color := Color(DROP_COLOR.r, DROP_COLOR.g, DROP_COLOR.b, alpha * DROP_MID_ALPHA_FACTOR)
	draw_line(tail, drop.pos - dir * streak * 0.35, tail_color, width * 0.65, true)
	draw_line(drop.pos - dir * streak * 0.40, drop.pos, mid_color, width, true)
	# Round water head with a small highlight.
	var head_radius := DROP_HEAD_RADIUS * (0.7 + 0.3 * drop.scale)
	var head_color := Color(DROP_COLOR.r, DROP_COLOR.g, DROP_COLOR.b, alpha)
	draw_circle(drop.pos, head_radius, head_color, true, -1.0, true)
	var highlight_color := Color(1.0, 1.0, 1.0, alpha * DROP_HEAD_HIGHLIGHT_ALPHA)
	draw_circle(drop.pos - dir * head_radius * 0.25, head_radius * 0.42, highlight_color, true, -1.0, true)
