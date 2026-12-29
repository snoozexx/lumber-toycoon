extends Control

## Temporary Fase 1 bootstrap verification scene.
## Will be replaced by res://scenes/game_world.tscn in Fase 2.

@onready var status_label: Label = $CenterContainer/VBoxContainer/StatusLabel


func _ready() -> void:
	var checks_passed: int = 0

	# 1. Verify EconomyDB lookup & upgrade math
	var debarker_cost_1: int = EconomyDB.get_machine_upgrade_cost(&"debarker", 1)
	assert(debarker_cost_1 == 40, "Debarker Lv.1 upgrade cost mismatch")
	var debarker_time_1: float = EconomyDB.get_machine_process_time(&"debarker", 1)
	assert(is_equal_approx(debarker_time_1, 2.0), "Debarker Lv.1 base time mismatch")
	checks_passed += 1

	# 2. Verify inventory add/consume
	GameState.add_item(&"smooth_plank", 4)
	assert(GameState.get_item_count(&"smooth_plank") == 4, "Inventory add failed")
	assert(GameState.consume_items({&"smooth_plank": 2}), "Inventory consume failed")
	assert(GameState.get_item_count(&"smooth_plank") == 2, "Inventory remainder mismatch")
	checks_passed += 1

	# 3. Verify cash earn, machine upgrade & bark boiler boost
	GameState.earn_cash(50)
	assert(GameState.upgrade_machine(&"debarker"), "Debarker upgrade should succeed")
	assert(GameState.get_machine_level(&"debarker") == 2, "Debarker level should be 2")
	assert(GameState.cash == 10, "Cash after $40 upgrade should be $10")
	GameState.add_item(&"bark", 3)
	assert(GameState.activate_boiler_boost(), "Boiler boost should activate with 3 bark")
	assert(is_equal_approx(GameState.get_global_speed_multiplier(), 1.25), "Boiler speed mult should be 1.25")
	checks_passed += 1

	# 4. Verify save serialization round-trip
	var snapshot: Dictionary = GameState.to_dict()
	GameState.reset_state(false)
	assert(GameState.cash == 0 and GameState.get_machine_level(&"debarker") == 1, "Reset failed")
	GameState.from_dict(snapshot)
	assert(GameState.cash == 10 and GameState.get_machine_level(&"debarker") == 2, "Restore failed")
	assert(GameState.get_item_count(&"smooth_plank") == 2, "Inventory restore failed")
	checks_passed += 1

	# Reset back to clean starting state after verification
	GameState.reset_state(false)

	var summary: String = "[BOOT CHECK PASS] %d/4 checks OK | Godot 4.8 | Autoloads ready | %d items | %d recipes | %d machines" % [
		checks_passed,
		EconomyDB.ITEMS.size(),
		EconomyDB.RECIPES.size(),
		EconomyDB.MACHINES.size()
	]
	print(summary)
	if status_label:
		status_label.text = summary
