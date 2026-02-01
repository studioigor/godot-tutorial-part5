extends Node

# Preloaded sound effects
var sounds: Dictionary = {}

# Music player
var music_player: AudioStreamPlayer

# SFX players pool for polyphony
var sfx_players: Array[AudioStreamPlayer] = []
const MAX_SFX_PLAYERS: int = 8

# Footstep timer to prevent spam
var _footstep_cooldown: float = 0.0
const FOOTSTEP_INTERVAL: float = 0.3


func _ready() -> void:
	_setup_music_player()
	_setup_sfx_players()
	_load_sounds()
	play_music("res://assets/audio/music/dungeon_ambient.mp3", -5.0)


func _process(delta: float) -> void:
	_footstep_cooldown = maxf(0.0, _footstep_cooldown - delta)


func _setup_music_player() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	music_player.volume_db = -10.0
	music_player.finished.connect(_on_music_finished)
	add_child(music_player)


func _on_music_finished() -> void:
	if music_player.stream != null:
		music_player.play()


func _setup_sfx_players() -> void:
	for i in range(MAX_SFX_PLAYERS):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		sfx_players.append(player)


func _load_sounds() -> void:
	var sfx_path := "res://assets/audio/sfx/"
	var sound_files := [
		"player_attack",
		"enemy_attack",
		"player_damage",
		"enemy_damage",
		"death",
		"pickup",
		"quest_complete",
		"footstep",
		"trap_activate",
		"level_transition"
	]

	for sound_name: String in sound_files:
		var path: String = sfx_path + sound_name + ".mp3"
		if ResourceLoader.exists(path):
			sounds[sound_name] = load(path)


func play_sfx(sound_name: String, volume_db: float = 0.0) -> void:
	if not sounds.has(sound_name):
		return

	# Find available player
	for player in sfx_players:
		if not player.playing:
			player.stream = sounds[sound_name]
			player.volume_db = volume_db
			player.play()
			return

	# All players busy - use first one (interrupt oldest)
	sfx_players[0].stream = sounds[sound_name]
	sfx_players[0].volume_db = volume_db
	sfx_players[0].play()


func play_footstep() -> void:
	if _footstep_cooldown <= 0.0:
		play_sfx("footstep", -5.0)
		_footstep_cooldown = FOOTSTEP_INTERVAL


func play_music(track_path: String, volume_db: float = -10.0) -> void:
	if ResourceLoader.exists(track_path):
		music_player.stream = load(track_path)
		music_player.volume_db = volume_db
		music_player.play()


func stop_music() -> void:
	music_player.stop()
