class_name Grenade
extends Node2D
## 破片手雷：投掷飞行 → 引信 → 范围爆炸。

var velocity := Vector2.ZERO
var fuse := 2.0
var damage := 140.0
var blast_radius := 170.0
var thrower: Node = null
var _t := 0.0
var _landed := false
var _visual: Sprite2D


func setup(from: Vector2, to: Vector2, fuse_s: float, dmg: float, radius: float, who: Node) -> Grenade:
	global_position = from
	fuse = fuse_s
	damage = dmg
	blast_radius = radius
	thrower = who
	var dist := from.distance_to(to)
	var flight := clampf(dist / 520.0, 0.35, 0.9)
	velocity = (to - from) / flight
	_t = 0.0
	return self


func _ready() -> void:
	z_index = 7
	_visual = Sprite2D.new()
	_visual.texture = preload("res://assets/art/kit/weapons/icon_grenade.png")
	_visual.scale = Vector2(0.7, 0.7)
	add_child(_visual)
	Audio.sfx("throw", -6.0, 1.1)


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.6:
		global_position += velocity * delta
		velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
		if _visual:
			_visual.rotation += delta * 12.0
	fuse -= delta
	if fuse <= 0.0:
		_explode()


func _explode() -> void:
	if not is_inside_tree():
		return
	Effects.instance.explosion(global_position)
	for p in get_tree().get_nodes_in_group("peds"):
		if p is Pedestrian and not p.dead:
			var d: float = p.global_position.distance_to(global_position)
			if d < blast_radius:
				var falloff := 1.0 - d / blast_radius
				p.take_damage(damage * falloff, (p.global_position - global_position).normalized(), thrower)
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v is Vehicle and not v.destroyed_flag:
			var dv: float = v.global_position.distance_to(global_position)
			if dv < blast_radius:
				v.take_damage(damage * (1.0 - dv / blast_radius) * 2.0)
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Player and not p.dead:
			var dp: float = p.global_position.distance_to(global_position)
			if dp < blast_radius:
				p.take_damage(damage * 0.45 * (1.0 - dp / blast_radius), Vector2.ZERO, thrower)
	queue_free()
