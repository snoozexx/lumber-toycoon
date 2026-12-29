extends Node

## Immutable economic catalog, recipes, upgrade curves, and balance tables.

const WOOD_TIER_ORDER: Array[StringName] = [&"pine", &"oak", &"teak"]

const WOOD_TIERS: Dictionary = {
	&"pine": {
		"name": "Pinus",
		"multiplier": 1.0,
		"grow_time": 8.0,
		"unlock_cost": 0,
		"min_rep": 0,
		"foliage_color": Color("#388e3c"),
		"wood_tint": Color("#f5e1c0")
	},
	&"oak": {
		"name": "Ek (Oak)",
		"multiplier": 1.8,
		"grow_time": 14.0,
		"unlock_cost": 600,
		"min_rep": 25,
		"foliage_color": Color("#558b2f"),
		"wood_tint": Color("#d4a373")
	},
	&"teak": {
		"name": "Jati (Teak)",
		"multiplier": 3.0,
		"grow_time": 22.0,
		"unlock_cost": 2500,
		"min_rep": 80,
		"foliage_color": Color("#1b5e20"),
		"wood_tint": Color("#9c6644")
	}
}

const ITEMS: Dictionary = {
	&"raw_log": {
		"name": "Raw Log",
		"sell_price": 2,
		"sprite": "res://assets/sprites/raw_log.svg",
		"category": &"raw"
	},
	&"debarked_log": {
		"name": "Debarked Log",
		"sell_price": 4,
		"sprite": "res://assets/sprites/debarked_log.svg",
		"category": &"intermediate"
	},
	&"rough_plank": {
		"name": "Rough Plank",
		"sell_price": 3,
		"sprite": "res://assets/sprites/rough_plank.svg",
		"category": &"intermediate"
	},
	&"smooth_plank": {
		"name": "Smooth Plank",
		"sell_price": 5,
		"sprite": "res://assets/sprites/smooth_plank.svg",
		"category": &"intermediate"
	},
	&"bark": {
		"name": "Kulit Kayu",
		"sell_price": 1,
		"sprite": "res://assets/sprites/bark_chip.svg",
		"category": &"byproduct"
	},
	&"sawdust": {
		"name": "Serbuk Gergaji",
		"sell_price": 1,
		"sprite": "res://assets/sprites/sawdust.svg",
		"category": &"byproduct"
	},
	&"briquette": {
		"name": "Briket Kayu",
		"sell_price": 5,
		"sprite": "res://assets/sprites/briquette.svg",
		"category": &"byproduct"
	},
	&"mdf": {
		"name": "Papan MDF",
		"sell_price": 7,
		"sprite": "res://assets/sprites/mdf_board.svg",
		"category": &"intermediate"
	},
	&"plank_pack": {
		"name": "Pack Papan",
		"sell_price": 11,
		"sprite": "res://assets/sprites/smooth_plank.svg",
		"category": &"product"
	},
	&"crate": {
		"name": "Peti Kayu",
		"sell_price": 16,
		"sprite": "res://assets/sprites/crate.svg",
		"category": &"product"
	},
	&"chair": {
		"name": "Kursi Kayu",
		"sell_price": 38,
		"sprite": "res://assets/sprites/chair.svg",
		"category": &"product"
	},
	&"desk": {
		"name": "Meja Mini",
		"sell_price": 68,
		"sprite": "res://assets/sprites/desk.svg",
		"category": &"product"
	},
	&"toy_truck": {
		"name": "Mainan Truk",
		"sell_price": 58,
		"sprite": "res://assets/sprites/toy_truck.svg",
		"category": &"product"
	},
	&"toy_train": {
		"name": "Kereta Kayu",
		"sell_price": 86,
		"sprite": "res://assets/sprites/toy_train.svg",
		"category": &"product"
	},
	&"cabinet": {
		"name": "Lemari Buku",
		"sell_price": 150,
		"sprite": "res://assets/sprites/cabinet.svg",
		"category": &"product"
	},
	&"cabin_kit": {
		"name": "Kabin Kit",
		"sell_price": 290,
		"sprite": "res://assets/sprites/cabin_kit.svg",
		"category": &"product"
	}
}

const RECIPE_ORDER: Array[StringName] = [
	&"plank_pack",
	&"crate",
	&"chair",
	&"toy_truck",
	&"desk",
	&"toy_train",
	&"cabinet",
	&"cabin_kit"
]

const RECIPES: Dictionary = {
	&"plank_pack": {
		"name": "Pack Papan",
		"tier": 1,
		"inputs": {&"smooth_plank": 2},
		"sell_price": 11,
		"craft_time": 2.0,
		"rep_reward": 1,
		"min_rep": 0,
		"min_wood": &"pine"
	},
	&"crate": {
		"name": "Peti Kayu",
		"tier": 1,
		"inputs": {&"smooth_plank": 2},
		"sell_price": 16,
		"craft_time": 3.0,
		"rep_reward": 2,
		"min_rep": 0,
		"min_wood": &"pine"
	},
	&"chair": {
		"name": "Kursi Kayu",
		"tier": 2,
		"inputs": {&"smooth_plank": 4},
		"sell_price": 38,
		"craft_time": 4.0,
		"rep_reward": 4,
		"min_rep": 10,
		"min_wood": &"pine"
	},
	&"toy_truck": {
		"name": "Mainan Truk",
		"tier": 3,
		"inputs": {&"smooth_plank": 3, &"sawdust": 2},
		"sell_price": 58,
		"craft_time": 4.5,
		"rep_reward": 6,
		"min_rep": 20,
		"min_wood": &"pine"
	},
	&"desk": {
		"name": "Meja Mini",
		"tier": 2,
		"inputs": {&"smooth_plank": 6},
		"sell_price": 68,
		"craft_time": 5.5,
		"rep_reward": 6,
		"min_rep": 35,
		"min_wood": &"pine"
	},
	&"toy_train": {
		"name": "Kereta Kayu",
		"tier": 3,
		"inputs": {&"smooth_plank": 4, &"mdf": 1},
		"sell_price": 86,
		"craft_time": 5.5,
		"rep_reward": 9,
		"min_rep": 50,
		"min_wood": &"oak"
	},
	&"cabinet": {
		"name": "Lemari Buku",
		"tier": 4,
		"inputs": {&"smooth_plank": 10},
		"sell_price": 150,
		"craft_time": 7.0,
		"rep_reward": 12,
		"min_rep": 80,
		"min_wood": &"oak"
	},
	&"cabin_kit": {
		"name": "Kabin Kit",
		"tier": 4,
		"inputs": {&"smooth_plank": 16, &"mdf": 4},
		"sell_price": 290,
		"craft_time": 9.0,
		"rep_reward": 20,
		"min_rep": 120,
		"min_wood": &"teak"
	}
}

const MACHINE_ORDER: Array[StringName] = [
	&"axe",
	&"debarker",
	&"sawmill",
	&"planer",
	&"workshop",
	&"boiler",
	&"sawdust_press",
	&"truck"
]

const MACHINES: Dictionary = {
	&"axe": {
		"name": "Kapak Manual",
		"base_time": 1.5,
		"base_cost": 25,
		"cost_growth": 1.75,
		"speed_per_level": 0.25,
		"max_level": 10,
		"buffer_capacity": 0
	},
	&"debarker": {
		"name": "Debarker (Kupas)",
		"base_time": 2.0,
		"base_cost": 40,
		"cost_growth": 1.7,
		"speed_per_level": 0.22,
		"max_level": 10,
		"buffer_capacity": 8
	},
	&"sawmill": {
		"name": "Sawmill (Belah)",
		"base_time": 2.5,
		"base_cost": 60,
		"cost_growth": 1.72,
		"speed_per_level": 0.22,
		"max_level": 10,
		"buffer_capacity": 10
	},
	&"planer": {
		"name": "Planer (Halus)",
		"base_time": 2.0,
		"base_cost": 75,
		"cost_growth": 1.72,
		"speed_per_level": 0.22,
		"max_level": 10,
		"buffer_capacity": 12
	},
	&"workshop": {
		"name": "Workshop Rakit",
		"base_time": 3.0,
		"base_cost": 100,
		"cost_growth": 1.75,
		"speed_per_level": 0.24,
		"max_level": 10,
		"buffer_capacity": 16
	},
	&"boiler": {
		"name": "Steam Boiler",
		"base_time": 15.0,
		"base_cost": 80,
		"cost_growth": 1.8,
		"speed_per_level": 0.15,
		"max_level": 8,
		"buffer_capacity": 20
	},
	&"sawdust_press": {
		"name": "Press MDF",
		"base_time": 3.5,
		"base_cost": 95,
		"cost_growth": 1.75,
		"speed_per_level": 0.2,
		"max_level": 8,
		"buffer_capacity": 20
	},
	&"truck": {
		"name": "Truk Pengiriman",
		"base_time": 4.0,
		"base_cost": 65,
		"cost_growth": 1.7,
		"speed_per_level": 0.2,
		"max_level": 10,
		"buffer_capacity": 12
	}
}

const WORKER_ORDER: Array[StringName] = [&"lumberjack", &"carrier", &"forester"]

const WORKERS: Dictionary = {
	&"lumberjack": {
		"name": "Penebang Otomatis",
		"base_cost": 90,
		"cost_growth": 1.85,
		"base_interval": 4.0,
		"max_level": 8,
		"sprite": "res://assets/sprites/worker_lumberjack.svg"
	},
	&"carrier": {
		"name": "Operator Angkut",
		"base_cost": 65,
		"cost_growth": 1.8,
		"base_interval": 1.6,
		"max_level": 8,
		"sprite": "res://assets/sprites/worker_carrier.svg"
	},
	&"forester": {
		"name": "Penanam Bibit",
		"base_cost": 110,
		"cost_growth": 1.85,
		"base_interval": 3.5,
		"max_level": 6,
		"sprite": "res://assets/sprites/worker_forester.svg"
	}
}

const WEATHER_EVENTS: Dictionary = {
	&"clear": {
		"name": "Cerah",
		"duration": 0.0,
		"grow_mult": 1.0,
		"truck_mult": 1.0,
		"toy_price_mult": 1.0
	},
	&"rain": {
		"name": "Hujan Lebat",
		"duration": 35.0,
		"grow_mult": 2.0,
		"truck_mult": 0.85,
		"toy_price_mult": 1.0
	},
	&"toy_fever": {
		"name": "Demam Mainan!",
		"duration": 45.0,
		"grow_mult": 1.0,
		"truck_mult": 1.0,
		"toy_price_mult": 1.5
	}
}

const BOILER_BARK_COST: int = 3
const BOILER_BOOST_BONUS: float = 0.25
const BOILER_BOOST_BASE_DURATION: float = 15.0
const BRIQUETTE_BARK_COST: int = 3
const MDF_SAWDUST_COST: int = 4
const ECO_CERTIFIED_THRESHOLD: float = 0.80
const ECO_CERTIFIED_BONUS: float = 0.20
const RUSH_ORDER_BONUS: float = 1.40
const RUSH_ORDER_DURATION: float = 60.0
const PRESTIGE_MIN_LIFETIME: int = 5000
const PRESTIGE_MIN_REP: int = 100
const PRESTIGE_BONUS_PER_LEVEL: float = 0.50


func get_item_name(item_id: StringName) -> String:
	var info: Dictionary = ITEMS.get(item_id, {})
	return String(info.get("name", String(item_id)))


func get_item_sprite(item_id: StringName) -> String:
	var info: Dictionary = ITEMS.get(item_id, {})
	return String(info.get("sprite", "res://assets/sprites/raw_log.svg"))


func get_item_base_price(item_id: StringName) -> int:
	var info: Dictionary = ITEMS.get(item_id, {})
	return int(info.get("sell_price", 1))


func get_wood_multiplier(tier_id: StringName) -> float:
	var info: Dictionary = WOOD_TIERS.get(tier_id, WOOD_TIERS[&"pine"])
	return float(info.get("multiplier", 1.0))


func get_wood_grow_time(tier_id: StringName) -> float:
	var info: Dictionary = WOOD_TIERS.get(tier_id, WOOD_TIERS[&"pine"])
	return float(info.get("grow_time", 8.0))


func get_machine_upgrade_cost(machine_id: StringName, current_level: int) -> int:
	var info: Dictionary = MACHINES.get(machine_id, {})
	if info.is_empty():
		return 999999
	var base_cost: float = float(info.get("base_cost", 50))
	var growth: float = float(info.get("cost_growth", 1.75))
	return int(round(base_cost * pow(growth, max(0, current_level - 1))))


func get_machine_process_time(machine_id: StringName, level: int) -> float:
	var info: Dictionary = MACHINES.get(machine_id, {})
	if info.is_empty():
		return 2.0
	var base_time: float = float(info.get("base_time", 2.0))
	var speed_step: float = float(info.get("speed_per_level", 0.2))
	var speed_factor: float = 1.0 + speed_step * max(0, level - 1)
	return maxf(0.35, base_time / speed_factor)


func get_machine_buffer_capacity(machine_id: StringName, level: int) -> int:
	var info: Dictionary = MACHINES.get(machine_id, {})
	var base_cap: int = int(info.get("buffer_capacity", 8))
	if base_cap <= 0:
		return 0
	return base_cap + (max(0, level - 1) * 2)


func get_worker_hire_cost(worker_id: StringName, current_level: int) -> int:
	var info: Dictionary = WORKERS.get(worker_id, {})
	if info.is_empty():
		return 999999
	var base_cost: float = float(info.get("base_cost", 90))
	var growth: float = float(info.get("cost_growth", 1.85))
	return int(round(base_cost * pow(growth, max(0, current_level))))


func get_worker_interval(worker_id: StringName, level: int) -> float:
	var info: Dictionary = WORKERS.get(worker_id, {})
	var base_interval: float = float(info.get("base_interval", 4.0))
	if level <= 0:
		return 9999.0
	return maxf(0.6, base_interval / (1.0 + 0.35 * (level - 1)))


func get_boiler_duration(level: int) -> float:
	return BOILER_BOOST_BASE_DURATION + float(max(0, level - 1)) * 3.0


func get_recipe(product_id: StringName) -> Dictionary:
	return RECIPES.get(product_id, {})


func is_recipe_unlocked(product_id: StringName, rep: int, unlocked_zones: Array[StringName]) -> bool:
	var recipe: Dictionary = RECIPES.get(product_id, {})
	if recipe.is_empty():
		return false
	var min_rep: int = int(recipe.get("min_rep", 0))
	var min_wood: StringName = StringName(String(recipe.get("min_wood", "pine")))
	return rep >= min_rep and unlocked_zones.has(min_wood)
