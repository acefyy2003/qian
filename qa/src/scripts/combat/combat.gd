class_name Combat
extends RefCounted
## 共享战斗工具：射线命中判定。

const MASK_WORLD := 1
const MASK_PLAYER := 2
const MASK_VEHICLE := 4
const MASK_NPC := 8


static func hitscan(world: World2D, from: Vector2, dir: Vector2, dist: float, damage: float,
		mask: int, exclude: Array = []) -> Dictionary:
	if world == null:
		return {"hit": false, "point": from + dir * dist, "collider": null, "normal": Vector2.ZERO}
	var q := PhysicsRayQueryParameters2D.create(from, from + dir * dist, mask)
	q.exclude = exclude
	q.collide_with_areas = false
	var res := world.direct_space_state.intersect_ray(q)
	if res.is_empty():
		return {"hit": false, "point": from + dir * dist, "collider": null, "normal": Vector2.ZERO}
	var col = res.get("collider")
	if col != null and col.has_method("take_damage"):
		col.take_damage(damage, dir, from)
	elif col != null and col.has_method("take_hit"):
		col.call("take_hit", damage, dir)
	return {
		"hit": true,
		"point": res.get("position", from),
		"collider": col,
		"normal": res.get("normal", Vector2.ZERO),
	}


static func has_line_of_sight(world: World2D, from: Vector2, to: Vector2, mask: int = MASK_WORLD) -> bool:
	var q := PhysicsRayQueryParameters2D.create(from, to, mask)
	q.collide_with_areas = false
	var res := world.direct_space_state.intersect_ray(q)
	return res.is_empty()
