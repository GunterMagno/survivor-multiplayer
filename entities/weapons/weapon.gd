class_name Weapon
extends Node3D

signal ammo_changed(current: int, maximum: int)
signal reload_started(duration: float)
signal reload_finished
signal weapon_fired

const DEFAULT_MUZZLE_LOCAL := Vector3(0.0, 0.055, -0.43)

@export var stats: WeaponStats

var current_ammo := 0
var is_reloading := false
var fire_rate_multiplier := 1.0
var _reload_time_remaining := 0.0
var _next_fire_time_usec := 0
var _registered_fire_sound_id: StringName
var _muzzle_flash: OmniLight3D
var _muzzle_marker: Node3D
var _muzzle_flash_remaining := 0.0


static func create_from_stats(weapon_stats: WeaponStats) -> Weapon:
	if weapon_stats == null:
		push_error("Cannot create a weapon without WeaponStats.")
		return null
	if weapon_stats.weapon_scene == null:
		push_error("WeaponStats '%s' has no weapon scene." % weapon_stats.display_name)
		return null

	var weapon_node := weapon_stats.weapon_scene.instantiate()
	if weapon_node == null:
		push_error("Could not instantiate weapon scene for '%s'." % weapon_stats.display_name)
		return null
	if not weapon_node is Weapon:
		push_error("Weapon scene for '%s' must have a Weapon root." % weapon_stats.display_name)
		weapon_node.free()
		return null

	var weapon := weapon_node as Weapon
	weapon.stats = weapon_stats
	return weapon


func _ready() -> void:
	if stats == null:
		push_error("Weapon requires WeaponStats.")
		return
	if stats.magazine_size <= 0 or stats.fire_rate <= 0.0:
		push_error("WeaponStats '%s' must have a positive magazine size and fire rate." % stats.display_name)
		return

	current_ammo = stats.magazine_size
	ammo_changed.emit(current_ammo, stats.magazine_size)
	_muzzle_marker = get_node_or_null("Muzzle") as Node3D
	_setup_muzzle_flash()
	_register_fire_sound()


func _process(delta: float) -> void:
	if is_reloading:
		_reload_time_remaining = maxf(0.0, _reload_time_remaining - delta)
		if _reload_time_remaining == 0.0:
			_finish_reload()
	if _muzzle_flash_remaining > 0.0:
		_muzzle_flash_remaining = maxf(0.0, _muzzle_flash_remaining - delta)
		if _muzzle_flash_remaining == 0.0:
			_muzzle_flash.visible = false


func try_fire() -> bool:
	if stats == null:
		push_error("Weapon cannot fire without WeaponStats.")
		return false
	var effective_fire_rate := stats.fire_rate * fire_rate_multiplier
	if is_reloading or current_ammo <= 0 or effective_fire_rate <= 0.0:
		return false

	var current_time_usec := Time.get_ticks_usec()
	if current_time_usec < _next_fire_time_usec:
		return false

	current_ammo -= 1
	_next_fire_time_usec = current_time_usec + roundi(1_000_000.0 / effective_fire_rate)
	ammo_changed.emit(current_ammo, stats.magazine_size)
	weapon_fired.emit()
	return true


func try_reload() -> bool:
	if stats == null:
		push_error("Weapon cannot reload without WeaponStats.")
		return false
	if is_reloading or current_ammo >= stats.magazine_size:
		return false
	if stats.reload_time <= 0.0:
		push_error("WeaponStats '%s' must have a positive reload time." % stats.display_name)
		return false

	is_reloading = true
	_reload_time_remaining = stats.reload_time
	reload_started.emit(stats.reload_time)
	return true


func get_state() -> Dictionary:
	return {
		"ammo": current_ammo,
		"magazine_size": stats.magazine_size if stats != null else 0,
		"is_reloading": is_reloading,
		"reload_remaining": _reload_time_remaining,
		"cooldown_remaining": maxf(
			0.0,
			float(_next_fire_time_usec - Time.get_ticks_usec()) / 1_000_000.0
		),
	}


func apply_authoritative_state(state: Dictionary) -> void:
	if stats == null:
		push_error("Weapon cannot apply state without WeaponStats.")
		return

	var previous_ammo := current_ammo
	var previous_reloading := is_reloading
	current_ammo = clampi(int(state.get("ammo", current_ammo)), 0, stats.magazine_size)
	is_reloading = bool(state.get("is_reloading", is_reloading))
	_reload_time_remaining = maxf(0.0, float(state.get("reload_remaining", 0.0)))
	_next_fire_time_usec = Time.get_ticks_usec() + roundi(
		maxf(0.0, float(state.get("cooldown_remaining", 0.0))) * 1_000_000.0
	)
	if current_ammo != previous_ammo:
		ammo_changed.emit(current_ammo, stats.magazine_size)
	if is_reloading and not previous_reloading:
		reload_started.emit(_reload_time_remaining)
	elif previous_reloading and not is_reloading:
		reload_finished.emit()


func play_fire_sound() -> void:
	if not _register_fire_sound():
		return

	AudioManager.play(stats.fire_sound.id)


func show_muzzle_flash() -> void:
	if _muzzle_flash == null:
		return
	_muzzle_flash_remaining = 0.045
	_muzzle_flash.visible = true


func get_muzzle_global_position() -> Vector3:
	if _muzzle_marker == null or not is_instance_valid(_muzzle_marker):
		_muzzle_marker = get_node_or_null("Muzzle") as Node3D
	if _muzzle_marker != null:
		return _muzzle_marker.global_position
	return global_transform * DEFAULT_MUZZLE_LOCAL


func _register_fire_sound() -> bool:
	if stats == null or stats.fire_sound == null:
		return false
	var event := stats.fire_sound
	if event.id == &"":
		push_error("WeaponStats '%s' has a fire sound without an event ID." % stats.display_name)
		return false
	if event.stream == null:
		push_error("WeaponStats '%s' has a fire sound event without an audio stream." % stats.display_name)
		return false
	if _registered_fire_sound_id == event.id:
		return true

	AudioManager.register_event(
		event.id,
		event.stream,
		event.bus,
		event.volume_db,
		event.pitch_scale,
		event.pitch_jitter
	)
	_registered_fire_sound_id = event.id
	return true


func _setup_muzzle_flash() -> void:
	_muzzle_flash = OmniLight3D.new()
	_muzzle_flash.position = (
		_muzzle_marker.position if _muzzle_marker != null else DEFAULT_MUZZLE_LOCAL
	)
	_muzzle_flash.light_color = Color(1.0, 0.68, 0.24)
	_muzzle_flash.light_energy = 1.5
	_muzzle_flash.omni_range = 1.5
	_muzzle_flash.visible = false
	add_child(_muzzle_flash)


func _finish_reload() -> void:
	is_reloading = false
	current_ammo = stats.magazine_size
	_reload_time_remaining = 0.0
	ammo_changed.emit(current_ammo, stats.magazine_size)
	reload_finished.emit()
