extends Node

var _failures := 0


func _ready() -> void:
	_run_weapon_state_test()


func _run_weapon_state_test() -> void:
	var stats := WeaponStats.new()
	stats.magazine_size = 2
	stats.fire_rate = 10.0
	stats.reload_time = 0.1

	var weapon := Weapon.new()
	weapon.stats = stats
	add_child(weapon)

	_check(weapon.try_fire(), "first shot uses ammo")
	_check(weapon.get_state()["ammo"] == 1, "magazine decreases after firing")
	_check(not weapon.try_fire(), "fire rate blocks an immediate second shot")
	await get_tree().create_timer(1.0).timeout
	_check(weapon.try_fire(), "weapon fires after its cadence interval")
	_check(weapon.get_state()["ammo"] == 0, "last round empties the magazine")
	_check(not weapon.try_fire(), "empty magazine blocks firing")
	_check(weapon.try_reload(), "empty magazine can be reloaded")
	_check(weapon.get_state()["is_reloading"], "reload state is exposed")
	_check(not weapon.try_fire(), "reloading blocks firing")
	await get_tree().create_timer(1.0).timeout
	_check(weapon.get_state()["ammo"] == 2, "reload refills the magazine")
	_check(not weapon.get_state()["is_reloading"], "reload finishes")

	print("Weapon state test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _check(condition: bool, description: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: %s" % description)
