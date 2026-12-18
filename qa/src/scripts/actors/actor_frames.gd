class_name ActorFrames
extends RefCounted
## 运行时生成角色四方向帧表：256×128，8 列 × 4 行，帧 32×32。

const FRAME := 32
const ROW := {"down": 0, "left": 1, "right": 2, "up": 3}
const ANIMS := ["idle", "walk", "shoot"]

static var _cache: Dictionary = {}


static func get_frames(path: String) -> SpriteFrames:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for dir in ROW.keys():
		for anim in ANIMS:
			var name := "%s_%s" % [anim, dir]
			sf.add_animation(name)
			sf.set_animation_speed(name, {"idle": 2.0, "walk": 8.0, "shoot": 12.0}[anim])
			sf.set_animation_loop(name, anim != "shoot")
			var cols: Array = []
			match anim:
				"idle": cols = [0, 1]
				"walk": cols = [2, 3, 4, 5]
				_: cols = [6, 7]
			for col in cols:
				sf.add_frame(name, _atlas(tex, int(col), int(ROW[dir])))
	_cache[path] = sf
	return sf


static func _atlas(tex: Texture2D, col: int, row: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
	return a


static func row_of(dir: String) -> int:
	return int(ROW.get(dir, 0))
