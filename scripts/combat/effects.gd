class_name Effects
extends Node2D
## 轻量特效：曳光、枪口火焰、命中火花、血迹、爆炸、烟尘、震屏。

static var instance: Effects

const MUZZLE_TEX := preload("res://assets/art/kit/fx/fx_muzzle_flash.png")
const SMOKE_TEX := preload("res://assets/art/kit/fx/fx_smoke.png")
const IMPACT_TEX := preload("res://assets/art/kit/fx/fx_impact.png")
const EXPLOSION_TEX := preload("res://assets/art/kit/fx/fx_explosion.png")
const GLOW_TEX := preload("res://assets/art/glow.png")
const GLOW_RED := preload("res://assets/art/glow_red.png")
const SHADOW_TEX := preload("res://assets/art/shadow.png")
const FRAME_SIZES := {"muzzle": 32, "smoke": 32, "impact": 32, "explosion": 64}
static var _frame_cache: Dictionary = {}


static func first_frame(tex: Texture2D, size: int) -> Texture2D:
	var key := tex.resource_path + ":" + str(size)
	if _frame_cache.has(key):
		return _frame_cache[key]
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(0, 0, size, size)
	_frame_cache[key] = a
	return a

var _decals: Array[Node2D] = []
var _max_decals := 90


func _ready() -> void:
	instance = self
	z_index = 6
	y_sort_enabled = false


static func make_additive(ci: CanvasItem) -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ci.material = m


static func get_effects() -> Effects:
	return instance


static func shake(amount: float) -> void:
	if not Cfg.settings.get("screen_shake", true):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var p := tree.get_first_node_in_group("player")
	if p and p.has_method("add_shake"):
		p.add_shake(amount)


func tracer(from: Vector2, to: Vector2, color: Color = Color(0.95, 0.85, 0.55)) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.width = 2.0
	line.default_color = color
	line.z_index = 7
	add_child(line)
	var tw := create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.09)
	tw.tween_callback(line.queue_free)


func muzzle(pos: Vector2, dir: Vector2, scale_mul: float = 1.0) -> void:
	var s := Sprite2D.new()
	s.texture = first_frame(MUZZLE_TEX, 32)
	s.position = pos
	s.rotation = dir.angle() + PI * 0.5
	s.scale = Vector2.ONE * scale_mul
	s.z_index = 8
	Effects.make_additive(s)
	add_child(s)
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2.ONE * scale_mul * 1.5, 0.05)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.06)
	tw.tween_callback(s.queue_free)


func impact(pos: Vector2, normal: Vector2 = Vector2.UP) -> void:
	var s := Sprite2D.new()
	s.texture = first_frame(IMPACT_TEX, 32)
	s.position = pos
	s.scale = Vector2(0.35, 0.35)
	s.modulate = Color(0.95, 0.9, 0.8, 0.85)
	s.z_index = 7
	add_child(s)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector2(0.7, 0.7), 0.18)
	tw.tween_property(s, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(s.queue_free)


func blood(pos: Vector2, dir: Vector2 = Vector2.ZERO) -> void:
	if not Cfg.settings.get("blood", true):
		return
	for i in 3:
		var s := Sprite2D.new()
		s.texture = first_frame(SMOKE_TEX, 32)
		s.position = pos + dir * randf_range(4, 18) + Vector2(randf_range(-6, 6), randf_range(-6, 6))
		s.scale = Vector2.ONE * randf_range(0.18, 0.4)
		s.modulate = Color(0.55, 0.06, 0.06, 0.8)
		s.z_index = 7
		add_child(s)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "scale", s.scale * 1.6, 0.25)
		tw.tween_property(s, "modulate:a", 0.0, 0.35)
		tw.chain().tween_callback(s.queue_free)
	_decal(pos, Color(0.4, 0.05, 0.05, 0.55), randf_range(0.8, 1.4))


func _decal(pos: Vector2, color: Color, size_mul: float = 1.0) -> void:
	var d := Sprite2D.new()
	d.texture = first_frame(SMOKE_TEX, 32)
	d.position = pos
	d.scale = Vector2.ONE * size_mul
	d.modulate = color
	d.z_index = -4
	add_child(d)
	_decals.append(d)
	while _decals.size() > _max_decals:
		var old: Node2D = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func scorch(pos: Vector2) -> void:
	_decal(pos, Color(0.06, 0.05, 0.05, 0.65), 2.2)


func explosion(pos: Vector2) -> void:
	Audio.sfx_at("explosion", pos, 2.0)
	var burst := Sprite2D.new()
	burst.texture = first_frame(EXPLOSION_TEX, 64)
	burst.position = pos
	burst.z_index = 9
	add_child(burst)
	var btw := create_tween()
	btw.set_parallel(true)
	btw.tween_property(burst, "scale", Vector2(3.2, 3.2), 0.45)
	btw.tween_property(burst, "modulate:a", 0.0, 0.5)
	btw.chain().tween_callback(burst.queue_free)
	var flash := Sprite2D.new()
	flash.texture = GLOW_RED
	flash.position = pos
	flash.scale = Vector2(0.6, 0.6)
	Effects.make_additive(flash)
	flash.z_index = 9
	add_child(flash)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector2(3.2, 3.2), 0.4)
	tw.tween_property(flash, "modulate:a", 0.0, 0.5)
	tw.chain().tween_callback(flash.queue_free)
	for i in 6:
		smoke(pos + Vector2(randf_range(-24, 24), randf_range(-24, 24)), 1.4)
	shake(16.0)
	scorch(pos)


func smoke(pos: Vector2, scale_mul: float = 1.0) -> void:
	var s := Sprite2D.new()
	s.texture = first_frame(SMOKE_TEX, 32)
	s.position = pos
	s.scale = Vector2.ONE * (0.6 * scale_mul)
	s.modulate = Color(0.35, 0.35, 0.38, 0.55)
	s.z_index = 5
	add_child(s)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position", pos + Vector2(randf_range(-14, 14), -46), 1.4)
	tw.tween_property(s, "scale", Vector2.ONE * (2.2 * scale_mul), 1.4)
	tw.tween_property(s, "modulate:a", 0.0, 1.4)
	tw.chain().tween_callback(s.queue_free)


func fire_glow(pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = GLOW_RED
	s.position = pos + Vector2(0, -6)
	s.scale = Vector2(0.4, 0.4)
	Effects.make_additive(s)
	s.z_index = 6
	add_child(s)
	var tw := create_tween()
	tw.set_loops(6)
	tw.tween_property(s, "scale", Vector2(0.55, 0.55), 0.12)
	tw.tween_property(s, "scale", Vector2(0.32, 0.32), 0.12)
	tw.chain().tween_callback(s.queue_free)


func cash_burst(pos: Vector2) -> void:
	for i in 6:
		var s := Sprite2D.new()
		s.texture = preload("res://assets/art/cash.png")
		s.position = pos
		s.scale = Vector2(0.5, 0.5)
		s.z_index = 8
		add_child(s)
		var target := pos + Vector2(randf_range(-32, 32), randf_range(-48, -18))
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", target, 0.5)
		tw.tween_property(s, "modulate:a", 0.0, 0.6)
		tw.chain().tween_callback(s.queue_free)
