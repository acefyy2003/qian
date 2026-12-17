class_name Pickup
extends Area2D
## 拾取物：现金、医疗包、护甲、弹药、任务包裹。

signal picked(pickup: Pickup)

var kind := "cash"
var amount := 50
var weapon_id := "pistol"
var mission_item := false
var bob_t := 0.0
var _sprite: Sprite2D
var _base_y := 0.0
var _collected := false

const TEXTURES := {
	"cash": "res://assets/art/cash.png",
	"health": "res://assets/art/health.png",
	"armor": "res://assets/art/armor.png",
	"ammo": "res://assets/art/ammo.png",
	"package": "res://assets/art/crate.png",
	"evidence": "res://assets/art/ammo.png",
}


func setup(k: String, pos: Vector2, amt: int = 50, wid: String = "pistol") -> Pickup:
	kind = k
	amount = amt
	weapon_id = wid
	global_position = pos
	return self


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 26.0
	shape.shape = c
	add_child(shape)
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEXTURES.get(kind, TEXTURES["cash"]))
	_sprite.scale = Vector2(1.3, 1.3) if kind != "package" else Vector2(0.8, 0.8)
	_sprite.z_index = 3
	add_child(_sprite)
	var glow := Sprite2D.new()
	glow.texture = preload("res://assets/art/glow.png")
	glow.scale = Vector2(0.35, 0.35)
	glow.modulate = Color(1.0, 0.9, 0.55, 0.35)
	glow.blend_mode = CanvasItem.BLEND_MODE_ADD
	glow.z_index = 2
	add_child(glow)
	_base_y = 0.0
	body_entered.connect(_on_body_entered)
	add_to_group("pickups")


func _process(delta: float) -> void:
	bob_t += delta
	if _sprite:
		_sprite.position.y = sin(bob_t * 3.0) * 4.0
		_sprite.rotation = sin(bob_t * 1.5) * 0.08


func _on_body_entered(body: Node) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	collected_by(body)


func collected_by(player: Node) -> void:
	match kind:
		"cash":
			Game.add_money(amount)
		"health":
			Game.heal(amount)
			Game.say(Loc.t("notify.health", {"n": amount}), Color(0.6, 0.9, 0.6))
			Audio.sfx("pickup", -4.0)
		"armor":
			Game.add_armor(amount)
			Game.say(Loc.t("notify.armor", {"n": amount}), Color(0.55, 0.75, 0.95))
			Audio.sfx("pickup", -4.0)
		"ammo":
			Game.add_ammo(weapon_id, amount)
			Game.say(Loc.t("notify.ammo", {"n": amount}), Color(0.9, 0.85, 0.6))
			Audio.sfx("pickup", -4.0)
		"package", "evidence":
			Audio.sfx("pickup", -2.0)
			Game.say(Loc.t("notify.package"), Cfg.ACCENT)
	picked.emit(self)
	queue_free()
