extends Node
## 音频管理：SFX 池、音乐交叉淡入淡出、环境声。

const SFX_FILES := {
	"pistol": "res://assets/audio/shot_pistol.wav",
	"smg": "res://assets/audio/shot_smg.wav",
	"shotgun": "res://assets/audio/shot_shotgun.wav",
	"rifle": "res://assets/audio/shot_rifle.wav",
	"reload": "res://assets/audio/reload.wav",
	"hit": "res://assets/audio/hit.wav",
	"hit_wall": "res://assets/audio/hit_wall.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"footstep_0": "res://assets/audio/footstep_0.wav",
	"footstep_1": "res://assets/audio/footstep_1.wav",
	"pickup": "res://assets/audio/pickup.wav",
	"cash": "res://assets/audio/cash.wav",
	"click": "res://assets/audio/ui_click.wav",
	"ui_click": "res://assets/audio/ui_click.wav",
	"throw": "res://assets/audio/reload.wav",
	"mission_complete": "res://assets/audio/mission_complete.wav",
	"mission_fail": "res://assets/audio/mission_fail.wav",
	"death": "res://assets/audio/death.wav",
	"levelup": "res://assets/audio/levelup.wav",
	"thunder": "res://assets/audio/thunder.wav",
}

const MUSIC_FILES := {
	"menu": "res://assets/audio/music_menu.ogg",
	"city": "res://assets/audio/music_city.ogg",
	"chase": "res://assets/audio/music_chase.ogg",
}

const POOL_SIZE := 20

var _streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_index := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer
var _current_music := ""
var _ambient: AudioStreamPlayer
var _sfx_scale := 1.0


func _ready() -> void:
	for k in SFX_FILES.keys():
		_streams[k] = load(SFX_FILES[k])
	for k in MUSIC_FILES.keys():
		_music_streams[k] = load(MUSIC_FILES[k])
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	_music_a.volume_db = -80.0
	add_child(_music_a)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	_music_b.volume_db = -80.0
	add_child(_music_b)
	_music_active = _music_a
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Ambient"
	_ambient.stream = load("res://assets/audio/ambient_city.wav")
	_ambient.volume_db = -18.0
	add_child(_ambient)


func refresh_volume() -> void:
	pass


func sfx(id: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(id):
		return
	var p := _pool[_pool_index]
	_pool_index = (_pool_index + 1) % _pool.size()
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch * _sfx_scale, 0.3, 2.5)
	p.play()


func sfx_at(id: String, pos: Vector2, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	## 简易距离衰减（世界坐标）
	if not _streams.has(id):
		return
	var listener := _listener_position()
	var dist := listener.distance_to(pos)
	if dist > 1400.0:
		return
	var atten := clampf(1.0 - dist / 1400.0, 0.0, 1.0)
	sfx(id, volume_db + linear_to_db(maxf(atten, 0.05)), pitch)


func _listener_position() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2.ZERO
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2.ZERO
	return cam.get_screen_center_position()


func music(id: String, fade: float = 1.0) -> void:
	if id == _current_music:
		return
	_current_music = id
	if not _music_streams.has(id):
		stop_music(fade)
		return
	var old := _music_active
	var nxt := _music_b if _music_active == _music_a else _music_a
	nxt.stream = _music_streams[id]
	nxt.volume_db = -40.0
	nxt.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(nxt, "volume_db", 0.0, fade)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.chain().tween_callback(old.stop)
	_music_active = nxt


func stop_music(fade: float = 0.8) -> void:
	_current_music = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -60.0, fade)
			tw.tween_callback(p.stop)


func start_ambient() -> void:
	if not _ambient.playing:
		_ambient.play()


func stop_ambient() -> void:
	_ambient.stop()
