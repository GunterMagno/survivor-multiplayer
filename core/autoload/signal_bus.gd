extends Node

signal game_started
signal game_paused(is_paused: bool)
signal game_resumed
signal scene_load_started(scene_id: StringName)
signal scene_load_progress(progress: float)
signal scene_loaded(scene_id: StringName)
signal scene_load_failed(scene_id: StringName, reason: String)
signal settings_changed(section: StringName, key: StringName, value)
signal save_completed(slot: int)
signal save_failed(slot: int, reason: String)
signal score_changed(score: int)
signal health_changed(current: int, maximum: int)
signal local_player_ready(player: Player3D)
signal wave_status_changed(wave: int, phase: StringName, seconds_remaining: int)
signal upgrade_selected(upgrade_id: String)
signal upgrade_selection_rejected(reason: String)

signal toast_requested(message: String, level: int)
signal network_peer_joined(id: int)
signal network_peer_left(id: int)
signal network_status_changed(status: String)
