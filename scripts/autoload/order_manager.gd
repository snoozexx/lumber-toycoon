extends Node

## Manages Customer Orders with anti-obsolete filtering, warehouse qty clamping
## (<= 60% of warehouse capacity), XP/Gem rewards, and reroll cooldown.

var reroll_cooldown: float = 0.0


func _process(delta: float) -> void:
	if reroll_cooldown > 0.0:
		reroll_cooldown = maxf(0.0, reroll_cooldown - delta)


func generate_order(is_rush: bool, kind: StringName = &"standard") -> Dictionary:
	var candidates: Array[StringName] = []
	if kind == &"bulk":
		candidates.append(&"briquette")
		candidates.append(&"mdf")
		candidates.append(&"crate")
	else:
		# Prioritize active recipe + unlocked recipes so orders never demand obsolete items
		for pid: StringName in EconomyDB.RECIPE_ORDER:
			if EconomyDB.is_recipe_unlocked(pid, GameState.reputation, GameState.unlocked_zones):
				candidates.append(pid)
	if candidates.is_empty():
		candidates.append(&"crate")

	var pick: StringName = candidates[randi() % candidates.size()]
	var max_safe_qty: int = maxi(2, int(floor(float(ProductionManager.get_warehouse_capacity()) * 0.6)))
	var desired_qty: int = randi_range(3, 6) if kind == &"bulk" else randi_range(2, 4)
	var qty: int = mini(desired_qty, max_safe_qty)

	var base_total: int = EconomyDB.get_item_base_price(pick) * qty
	var mult: float = EconomyDB.RUSH_ORDER_BONUS if is_rush else (1.25 if kind == &"bulk" else 1.15)
	var reward_cash: int = maxi(12, int(round(float(base_total) * mult)))
	var recipe: Dictionary = EconomyDB.get_recipe(pick)
	var reward_rep: int = maxi(3, int(recipe.get("rep_reward", 2)) * qty)
	var reward_xp: int = maxi(12, qty * 8 + (10 if is_rush else 0))
	var reward_gems: int = 2 if is_rush else (1 if kind == &"bulk" else (1 if randf() < 0.4 else 0))

	var order: Dictionary = {
		"id": GameState.next_order_id,
		"item_id": pick,
		"qty": qty,
		"kind": String(kind),
		"reward_cash": reward_cash,
		"reward_rep": reward_rep,
		"reward_xp": reward_xp,
		"reward_gems": reward_gems,
		"is_rush": is_rush,
		"time_remaining": EconomyDB.RUSH_ORDER_DURATION if is_rush else 0.0
	}
	GameState.next_order_id += 1
	return order


func reroll_order(index: int) -> bool:
	if reroll_cooldown > 0.0:
		return false
	if index < 0 or index >= GameState.active_orders.size():
		return false
	var old_order: Dictionary = GameState.active_orders[index]
	var is_rush: bool = bool(old_order.get("is_rush", false))
	var kind: StringName = StringName(String(old_order.get("kind", "rush" if is_rush else "standard")))
	GameState.active_orders[index] = generate_order(is_rush, kind)
	reroll_cooldown = EconomyDB.ORDER_REROLL_COOLDOWN
	EventBus.orders_updated.emit()
	EventBus.play_sfx.emit(&"click")
	return true
