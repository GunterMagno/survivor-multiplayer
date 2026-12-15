extends Node

const SFX_POOL_SIZE := 8
const UI_POOL_SIZE := 4
const MUSIC_POOL_SIZE := 2
const AUDIO_BANK = preload("res://data/audio/audio_bank.tres")

var _events := {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _music_players: Array[AudioStreamPlayer] = []
var _current_music := 0
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_create_pools()
	_load_events()
	apply_settings()
	SignalBus.settings_changed.connect(_on_settings_changed)
	LogManager.info("Audio ready", &"audio")


func play(event_id: StringName, volume_offset_db: float = 0.0) -> void:
	if not _events.has(event_id):
		LogManager.warn("Unknown audio event: %s" % event_id, &"audio")
		return
	var event: Dictionary = _events[event_id]
	if event.get("bus", &"SFX") == &"Music":
		play_music(event_id, event.get("volume_db", 0.0) + volume_offset_db)
		return
	var pool := _ui_pool if event.get("bus", &"SFX") == &"UI" else _sfx_pool
	if pool.is_empty():
		return
	var player := _find_idle(pool)
	player.stream = event.get("stream")
	player.bus = event.get("bus", &"SFX")
	player.volume_db = event.get("volume_db", 0.0) + volume_offset_db
	player.pitch_scale = event.get("pitch_scale", 1.0) * randf_range(
		1.0 - event.get("pitch_jitter", 0.0),
		1.0 + event.get("pitch_jitter", 0.0)
	)
	player.play()


func play_music(event_id: StringName, volume_db: float = 0.0) -> void:
	if not _events.has(event_id):
		LogManager.warn("Unknown music event: %s" % event_id, &"audio")
		return
	var event: Dictionary = _events[event_id]
	var next_index := 1 - _current_music
	var next := _music_players[next_index]
	next.stream = event.get("stream")
	next.volume_db = -80.0
	next.play()
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(next, "volume_db", volume_db, 0.8)
	var old := _music_players[_current_music]
	if old.playing:
		_music_tween.tween_property(old, "volume_db", -80.0, 0.8)
		_music_tween.tween_callback(old.stop)
	_current_music = next_index


func stop_music(fade_seconds: float = 0.8) -> void:
	var player := _music_players[_current_music]
	if not player.playing:
		return
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(player, "volume_db", -80.0, fade_seconds)
	_music_tween.tween_callback(player.stop)


func set_bus_volume(bus_name: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(String(bus_name))
	if index == -1:
		LogManager.warn("Unknown audio bus: %s" % bus_name, &"audio")
		return
	var clamped := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(clamped) if clamped > 0.0 else -80.0)


func apply_settings() -> void:
	set_bus_volume(&"Master", SettingsManager.get_audio_volume(&"master"))
	set_bus_volume(&"Music", SettingsManager.get_audio_volume(&"music"))
	set_bus_volume(&"SFX", SettingsManager.get_audio_volume(&"sfx"))
	set_bus_volume(&"UI", SettingsManager.get_audio_volume(&"ui"))


func _ensure_buses() -> void:
	for bus_name in [&"Music", &"SFX", &"UI", &"Voice"]:
		var index := AudioServer.get_bus_index(String(bus_name))
		if index != -1:
			continue
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, String(bus_name))
		AudioServer.set_bus_send(index, &"Master")


func _create_pools() -> void:
	for index in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%d" % index
		player.bus = &"SFX"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx_pool.append(player)
	for index in UI_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "UIPlayer%d" % index
		player.bus = &"UI"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_ui_pool.append(player)
	for index in MUSIC_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % index
		player.bus = &"Music"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_music_players.append(player)


func _load_events() -> void:
	for event: Resource in AUDIO_BANK.get("events"):
		register_event(
			event.get("id"),
			event.get("stream"),
			event.get("bus"),
			event.get("volume_db"),
			event.get("pitch_scale"),
			event.get("pitch_jitter")
		)


func _find_idle(pool: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	for player in pool:
		if not player.playing:
			return player
	return pool[0]


func _on_settings_changed(section: StringName, _key: StringName, _value: Variant) -> void:
	if section == &"audio" or section == &"all":
		apply_settings()


func register_event(event_id: StringName, stream: AudioStream, bus: StringName = &"SFX", volume_db: float = 0.0, pitch_scale: float = 1.0, pitch_jitter: float = 0.0) -> void:
	_events[event_id] = {
		"stream": stream,
		"bus": bus,
		"volume_db": volume_db,
		"pitch_scale": pitch_scale,
		"pitch_jitter": pitch_jitter,
	}
