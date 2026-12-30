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
		"unlock_cost": 0,
		"requires": &"",
		"base_cost": 25,
		"cost_growth": 1.75,
		"speed_per_level": 0.25,
		"max_level": 10,
		"buffer_capacity": 0
	},
	&"debarker": {
		"name": "Debarker (Kupas)",
		"base_time": 2.0,
		"unlock_cost": 15,
		"worker_cost": 10,
		"requires": &"",
		"base_cost": 40,
		"cost_growth": 1.7,
		"speed_per_level": 0.22,
		"max_level": 10,
		"buffer_capacity": 4
	},
	&"sawmill": {
		"name": "Sawmill (Belah)",
		"base_time": 2.5,
		"unlock_cost": 45,
		"worker_cost": 20,
		"requires": &"debarker",
		"base_cost": 60,
		"cost_growth": 1.72,
		"speed_per_level": 0.22,
		"max_level": 10,
		"buffer_capacity": 4
	},
	&"planer": {
		"name": "Planer (Halus)",
		"base_time": 2.0,
		"unlock_cost": 110,
		"worker_cost": 35,
		"requires": &"sawmill",
		"base_cost": 75,
		"cost_growth": 1.72,
		"speed_per_level": 0.22,
		"max_level": 10,
		"buffer_capacity": 4
	},
	&"workshop": {
		"name": "Workshop Rakit",
		"base_time": 3.0,
		"unlock_cost": 220,
		"worker_cost": 60,
		"requires": &"planer",
		"base_cost": 100,
		"cost_growth": 1.75,
		"speed_per_level": 0.24,
		"max_level": 10,
		"buffer_capacity": 4
	},
	&"boiler": {
		"name": "Steam Boiler",
		"base_time": 15.0,
		"unlock_cost": 160,
		"worker_cost": 30,
		"requires": &"debarker",
		"base_cost": 80,
		"cost_growth": 1.8,
		"speed_per_level": 0.15,
		"max_level": 8,
		"buffer_capacity": 6
	},
	&"sawdust_press": {
		"name": "Press MDF",
		"base_time": 3.5,
		"unlock_cost": 240,
		"worker_cost": 45,
		"requires": &"sawmill",
		"base_cost": 95,
		"cost_growth": 1.75,
		"speed_per_level": 0.2,
		"max_level": 8,
		"buffer_capacity": 6
	},
	&"truck": {
		"name": "Truk Pengiriman",
		"base_time": 4.0,
		"unlock_cost": 0,
		"requires": &"",
		"base_cost": 65,
		"cost_growth": 1.7,
		"speed_per_level": 0.2,
		"max_level": 10,
		"buffer_capacity": 12
	}
}

const WORKER_ORDER: Array[StringName] = [
	&"lumberjack",
	&"operator",
	&"carrier",
	&"warehouse_worker",
	&"forester"
]

const WORKERS: Dictionary = {
	&"lumberjack": {
		"name": "Logger (Penebang)",
		"role_desc": "Menebang pohon 3D otomatis",
		"base_cost": 90,
		"cost_growth": 1.85,
		"base_interval": 4.0,
		"max_level": 8,
		"sprite": "res://assets/sprites/worker_lumberjack.svg"
	},
	&"operator": {
		"name": "Operator Mesin",
		"role_desc": "+15% efisiensi semua mesin / lv",
		"base_cost": 120,
		"cost_growth": 1.82,
		"base_interval": 2.0,
		"max_level": 8,
		"sprite": "res://assets/sprites/worker_lumberjack.svg"
	},
	&"carrier": {
		"name": "Truk Kayu (Log Hauler)",
		"role_desc": "Tunggu penuh (4→6→8 log) sebelum antar",
		"base_cost": 65,
		"cost_growth": 1.8,
		"base_interval": 1.6,
		"max_level": 8,
		"sprite": "res://assets/sprites/worker_carrier.svg"
	},
	&"warehouse_worker": {
		"name": "Warehouse Worker",
		"role_desc": "+15% kecepatan muat & gudang / lv",
		"base_cost": 100,
		"cost_growth": 1.8,
		"base_interval": 2.5,
		"max_level": 8,
		"sprite": "res://assets/sprites/worker_carrier.svg"
	},
	&"forester": {
		"name": "Forester (Penanam)",
		"role_desc": "Tanam bibit (+35% tumbuh / lv)",
		"base_cost": 110,
		"cost_growth": 1.85,
		"base_interval": 3.5,
		"max_level": 6,
		"sprite": "res://assets/sprites/worker_forester.svg"
	}
}

const MANAGER_ORDER: Array[StringName] = [
	&"forest",
	&"debarker",
	&"sawmill",
	&"planer",
	&"workshop",
	&"logistics"
]

const MANAGERS: Dictionary = {
	&"forest": {
		"name": "Bima (Mandor Hutan)",
		"division": "Forest Camp",
		"base_cash_cost": 150,
		"base_gem_cost": 2,
		"speed_bonus_per_level": 0.25,
		"max_level": 5,
		"sprite": "res://assets/sprites/worker_forester.svg"
	},
	&"debarker": {
		"name": "Sari (Kepala Kupas)",
		"division": "Debarker",
		"base_cash_cost": 200,
		"base_gem_cost": 3,
		"speed_bonus_per_level": 0.30,
		"max_level": 5,
		"sprite": "res://assets/sprites/worker_lumberjack.svg"
	},
	&"sawmill": {
		"name": "Andi (Ahli Gergaji)",
		"division": "Sawmill",
		"base_cash_cost": 280,
		"base_gem_cost": 4,
		"speed_bonus_per_level": 0.30,
		"max_level": 5,
		"sprite": "res://assets/sprites/worker_lumberjack.svg"
	},
	&"planer": {
		"name": "Dina (Finishing)",
		"division": "Planer",
		"base_cash_cost": 360,
		"base_gem_cost": 4,
		"speed_bonus_per_level": 0.30,
		"max_level": 5,
		"sprite": "res://assets/sprites/worker_carrier.svg"
	},
	&"workshop": {
		"name": "Raka (Pengrajin)",
		"division": "Workshop",
		"base_cash_cost": 450,
		"base_gem_cost": 5,
		"speed_bonus_per_level": 0.32,
		"max_level": 5,
		"sprite": "res://assets/sprites/worker_lumberjack.svg"
	},
	&"logistics": {
		"name": "Tono (Logistik)",
		"division": "Dock & Order",
		"base_cash_cost": 500,
		"base_gem_cost": 5,
		"speed_bonus_per_level": 0.25,
		"max_level": 5,
		"sprite": "res://assets/sprites/worker_carrier.svg"
	}
}

const ERA_ORDER: Array[StringName] = [&"early", &"mid", &"late", &"empire"]

const ERAS: Dictionary = {
	&"early": {
		"name": "Early Game",
		"min_lifetime": 0,
		"min_rep": 0,
		"reward_cash": 0,
		"reward_gems": 0
	},
	&"mid": {
		"name": "Mid Game",
		"min_lifetime": 400,
		"min_rep": 15,
		"reward_cash": 120,
		"reward_gems": 5
	},
	&"late": {
		"name": "Late Game",
		"min_lifetime": 2000,
		"min_rep": 50,
		"reward_cash": 400,
		"reward_gems": 12
	},
	&"empire": {
		"name": "Lumber Empire!",
		"min_lifetime": 5000,
		"min_rep": 100,
		"reward_cash": 1000,
		"reward_gems": 25
	}
}

const ACHIEVEMENT_ORDER: Array[StringName] = [
	&"first_log",
	&"first_sale",
	&"cash_500",
	&"cash_5000",
	&"sawmill_lv5",
	&"toy_maker",
	&"order_10",
	&"zero_waste",
	&"eco_hero",
	&"team_5",
	&"era_mid",
	&"lumber_empire"
]

const ACHIEVEMENTS: Dictionary = {
	&"first_log": {"name": "Penebang Pemula", "desc": "Tebang 5 pohon pertama", "metric": &"logs_chopped", "target": 5, "cash": 40, "xp": 25, "gems": 2},
	&"first_sale": {"name": "Penjualan Pertama", "desc": "Raih pendapatan $100", "metric": &"lifetime_earned", "target": 100, "cash": 50, "xp": 30, "gems": 2},
	&"cash_500": {"name": "Usaha Berkembang", "desc": "Raih pendapatan $500", "metric": &"lifetime_earned", "target": 500, "cash": 120, "xp": 50, "gems": 4},
	&"cash_5000": {"name": "Juragan Kayu", "desc": "Raih pendapatan $5.000", "metric": &"lifetime_earned", "target": 5000, "cash": 500, "xp": 120, "gems": 10},
	&"sawmill_lv5": {"name": "Gergaji Super", "desc": "Upgrade Sawmill ke Lv.5", "metric": &"sawmill_level", "target": 5, "cash": 200, "xp": 80, "gems": 6},
	&"toy_maker": {"name": "Pengrajin Mainan", "desc": "Buat 10 produk di Workshop", "metric": &"items_crafted", "target": 10, "cash": 150, "xp": 60, "gems": 5},
	&"order_10": {"name": "Raja Kontrak", "desc": "Selesaikan 10 pesanan pelanggan", "metric": &"orders_completed", "target": 10, "cash": 250, "xp": 100, "gems": 8},
	&"zero_waste": {"name": "Zero-Waste Hero", "desc": "Olah 5 Briket atau MDF", "metric": &"byproducts_pressed", "target": 5, "cash": 140, "xp": 60, "gems": 5},
	&"eco_hero": {"name": "Hutan Lestari", "desc": "Capai Reputasi ★50", "metric": &"reputation", "target": 50, "cash": 200, "xp": 80, "gems": 6},
	&"team_5": {"name": "Tim Kompak", "desc": "Total level semua pekerja >= 5", "metric": &"total_worker_levels", "target": 5, "cash": 180, "xp": 70, "gems": 5},
	&"era_mid": {"name": "Menuju Skala Besar", "desc": "Capai Company Level 5", "metric": &"company_level", "target": 5, "cash": 300, "xp": 100, "gems": 8},
	&"lumber_empire": {"name": "Lumber Empire!", "desc": "Lakukan Ekspansi Cabang #1", "metric": &"prestige_count", "target": 1, "cash": 800, "xp": 200, "gems": 20}
}

const LOG_YARD_CAPS: Array[int] = [4, 6, 8, 10, 12, 15]
const LOG_YARD_COSTS: Array[int] = [20, 45, 90, 160, 280]
const WAREHOUSE_BASE_CAPACITY: int = 60
const WAREHOUSE_CAPACITY_PER_LEVEL: int = 25
const WAREHOUSE_BASE_COST: int = 90
const WAREHOUSE_COST_GROWTH: float = 1.72
const PROFIT_BONUS_BASE_COST: int = 120
const PROFIT_BONUS_COST_GROWTH: float = 1.8
const PROFIT_BONUS_PER_LEVEL: float = 0.12
const SPEED_BOOST_DURATION: float = 30.0
const SPEED_BOOST_COOLDOWN: float = 60.0
const SPEED_BOOST_MULTIPLIER: float = 2.0
const ORDER_REROLL_COOLDOWN: float = 10.0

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


func get_machine_unlock_cost(machine_id: StringName) -> int:
	var info: Dictionary = MACHINES.get(machine_id, {})
	return int(info.get("unlock_cost", info.get("base_cost", 50)))


func get_machine_requirement(machine_id: StringName) -> StringName:
	var info: Dictionary = MACHINES.get(machine_id, {})
	return StringName(String(info.get("requires", "")))


func get_machine_worker_cost(machine_id: StringName, current_level: int) -> int:
	var info: Dictionary = MACHINES.get(machine_id, {})
	var base: float = float(info.get("worker_cost", 20))
	return int(round(base * pow(1.75, max(0, current_level))))


func get_machine_upgrade_cost(machine_id: StringName, current_level: int) -> int:
	var info: Dictionary = MACHINES.get(machine_id, {})
	if info.is_empty():
		return 999999
	if current_level <= 0:
		return get_machine_unlock_cost(machine_id)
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
	if level <= 0:
		return 0
	var info: Dictionary = MACHINES.get(machine_id, {})
	var base_cap: int = int(info.get("buffer_capacity", 4))
	if base_cap <= 0:
		return 0
	return mini(16, base_cap + (max(0, level - 1) * 2))


func get_log_yard_capacity(level: int) -> int:
	var idx: int = clampi(level - 1, 0, LOG_YARD_CAPS.size() - 1)
	return LOG_YARD_CAPS[idx]


func get_log_yard_upgrade_cost(current_level: int) -> int:
	if current_level >= LOG_YARD_CAPS.size():
		return 0
	var idx: int = clampi(current_level - 1, 0, LOG_YARD_COSTS.size() - 1)
	return LOG_YARD_COSTS[idx]


func get_log_truck_capacity(carrier_level: int) -> int:
	if carrier_level <= 1:
		return 4
	if carrier_level == 2:
		return 6
	return 8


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


func xp_for_level(level: int) -> int:
	return int(round(60.0 * pow(1.42, max(0, level - 1))))


func get_warehouse_capacity(level: int) -> int:
	return WAREHOUSE_BASE_CAPACITY + max(0, level - 1) * WAREHOUSE_CAPACITY_PER_LEVEL


func get_warehouse_upgrade_cost(current_level: int) -> int:
	return int(round(float(WAREHOUSE_BASE_COST) * pow(WAREHOUSE_COST_GROWTH, max(0, current_level - 1))))


func get_profit_bonus_cost(current_level: int) -> int:
	return int(round(float(PROFIT_BONUS_BASE_COST) * pow(PROFIT_BONUS_COST_GROWTH, max(0, current_level - 1))))


func get_manager_cash_cost(manager_id: StringName, current_level: int) -> int:
	var info: Dictionary = MANAGERS.get(manager_id, {})
	var base: float = float(info.get("base_cash_cost", 200))
	return int(round(base * pow(2.1, max(0, current_level))))


func get_manager_gem_cost(manager_id: StringName, current_level: int) -> int:
	var info: Dictionary = MANAGERS.get(manager_id, {})
	return int(info.get("base_gem_cost", 2)) + current_level * 2


func get_production_rate_per_min(machine_id: StringName, level: int, speed_mult: float = 1.0) -> float:
	if level <= 0:
		return 0.0
	var duration: float = get_machine_process_time(machine_id, level) / maxf(0.1, speed_mult)
	if duration <= 0.0:
		return 0.0
	var output_qty: float = 2.0 if machine_id == &"sawmill" else 1.0
	return (60.0 / duration) * output_qty
