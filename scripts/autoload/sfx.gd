extends Node

## 轻量音效管理：预载音效池 + 循环氛围音乐。

const SOUNDS := [
	"swing", "shoot", "hit", "hit_crit", "hurt", "pickup", "coin",
	"levelup", "explode", "death", "ui", "boss_roar", "revive", "win",
]

var streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _idx := 0
var _music: AudioStreamPlayer
var _music_path := "res://assets/audio/ambience.wav"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in SOUNDS:
		var p := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(p):
			streams[n] = load(p)
	for i in 16:
		var pl := AudioStreamPlayer.new()
		pl.volume_db = -6.0
		add_child(pl)
		_pool.append(pl)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -17.0
	add_child(_music)
	_music.finished.connect(_on_music_finished)


func play(sound: String, vol_db: float = 0.0, pitch: float = 1.0, variance: float = 0.07) -> void:
	if not GameData.sfx_on or not streams.has(sound):
		return
	var pl := _pool[_idx]
	_idx = (_idx + 1) % _pool.size()
	pl.stream = streams[sound]
	pl.volume_db = vol_db - 4.0
	pl.pitch_scale = maxf(0.2, pitch + randf_range(-variance, variance))
	pl.play()


func start_music() -> void:
	if not GameData.music_on or _music.playing:
		return
	if not ResourceLoader.exists(_music_path):
		return
	if _music.stream == null:
		_music.stream = load(_music_path)
	_music.play()


func stop_music() -> void:
	_music.stop()


func _on_music_finished() -> void:
	if GameData.music_on:
		_music.play()


func refresh_settings() -> void:
	if GameData.music_on:
		start_music()
	else:
		stop_music()
