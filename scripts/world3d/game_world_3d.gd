extends Node3D

## Main playable 3D Isometric Lumber Toycoon scene.
## Coordinates 3D sawmill island, machines, workers, warehouse bottleneck badges,
## warm cozy mobile-tycoon HUD, modals (Upgrade, Settings, Welcome Back!), and FTUE Tutorial.

const TREE_SCENE: PackedScene = preload("res://scenes/world3d/tree_spot_3d.tscn")
const MACHINE_SCENE: PackedScene = preload("res://scenes/world3d/machine_station_3d.tscn")
const DOCK_SCENE: PackedScene = preload("res://scenes/world3d/loading_dock_3d.tscn")
const LOG_TRUCK_SCENE: PackedScene = preload("res://scenes/world3d/log_carrier_truck_3d.tscn")
const WOOD_ITEM_SCENE: PackedScene = preload("res://scenes/world3d/wood_item_3d.tscn")
const WORKER_SCENE: PackedScene = preload("res://scenes/world3d/worker_3d.tscn")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")

const BELT_Y: float = 0.86
const VISUAL_WORKER_ROLES: Array[StringName] = [&"lumberjack", &"forester"]

@onready var island: Node3D = $SawmillIsland
@onready var actors_root: Node3D = $Actors
@onready var items_root: Node3D = $Items
@onready var world_ui_layer: Control = $HudLayer/WorldUI
@onready var fx_layer: Control = $HudLayer/FxLayer

@onready var cash_label: Label = $HudLayer/TopBar/CashPill/CashLabel
@onready var gems_label: Label = $HudLayer/TopBar/GemsPill/GemsLabel
@onready var xp_label: Label = $HudLayer/TopBar/XpPill/HBox/XpLabel
@onready var xp_bar: ProgressBar = $HudLayer/TopBar/XpPill/HBox/XpBar
@onready var rep_label: Label = $HudLayer/TopBar/RepPill/RepLabel
@onready var warehouse_label: Label = $HudLayer/TopBar/WarehousePill/WarehouseLabel
@onready var eco_label: Label = $HudLayer/TopBar/EcoPill/EcoLabel
@onready var era_label: Label = $HudLayer/TopBar/EraPill/EraLabel
@onready var branch_pill: PanelContainer = $HudLayer/TopBar/BranchPill
@onready var branch_label: Label = $HudLayer/TopBar/BranchPill/BranchLabel
@onready var speed_boost_btn: Button = $HudLayer/TopBar/SpeedBoostBtn
@onready var settings_btn: Button = $HudLayer/TopBar/SettingsBtn

@onready var weather_pill: PanelContainer = $HudLayer/WeatherPill
@onready var weather_label: Label = $HudLayer/WeatherPill/WeatherLabel
@onready var rain_particles: CPUParticles3D = $RainParticles
@onready var toast_panel: PanelContainer = $HudLayer/ToastPanel
@onready var toast_label: Label = $HudLayer/ToastPanel/ToastLabel

@onready var production_panel: PanelContainer = $HudLayer/ProductionPanel
@onready var recipe_drawer: PanelContainer = $HudLayer/RecipeDrawer
@onready var upgrade_drawer: PanelContainer = $HudLayer/UpgradeDrawer
@onready var order_drawer: PanelContainer = $HudLayer/OrderBoardDrawer
@onready var warehouse_panel: PanelContainer = $HudLayer/WarehousePanel
@onready var achievement_panel: PanelContainer = $HudLayer/AchievementPanel

@onready var upgrade_modal: Control = $HudLayer/UpgradeModal
@onready var settings_modal: Control = $HudLayer/SettingsModal
@onready var offline_modal: Control = $HudLayer/OfflineRewardModal
@onready var tutorial_overlay: Control = $HudLayer/TutorialOverlay

@onready var tab_production: Button = $HudLayer/BottomDock/HBox/ProductionBtn
@onready var tab_recipes: Button = $HudLayer/BottomDock/HBox/RecipesBtn
@onready var tab_orders: Button = $HudLayer/BottomDock/HBox/OrdersBtn
@onready var tab_warehouse: Button = $HudLayer/BottomDock/HBox/WarehouseBtn
@onready var tab_team: Button = $HudLayer/BottomDock/HBox/TeamBtn
@onready var tab_expansion: Button = $HudLayer/BottomDock/HBox/ExpansionBtn
@onready var tab_achievements: Button = $HudLayer/BottomDock/HBox/AchievementsBtn

@onready var steam_quick_btn: Button = $HudLayer/SideActions/SteamBtn
@onready var briquette_quick_btn: Button = $HudLayer/SideActions/BriquetteBtn

var _camera: Camera3D = null
var _iso_camera_rig: Node3D = null
var _trees: Array[Node3D] = []
var _machines: Dictionary = {}
var _loading_dock: Node3D = null
var _log_truck: Node3D = null
var _machine_labels: Dictionary = {}
var _machine_bars: Dictionary = {}
var _tree_bars: Array[ProgressBar] = []
var _spawned_workers: Dictionary = {&"lumberjack": 0, &"forester": 0}
var _active_tab: StringName = &""
var _toast_tween: Tween = null
var _weather_cooldown: float = 55.0
var _world_env: Environment = null
var _sun_light: DirectionalLight3D = null
var _workers_root: Array[Node3D] = []


func _ready() -> void:
	var old_overlay: Node = island.get_node_or_null("Overlay")
	if old_overlay is CanvasLayer:
		(old_overlay as CanvasLayer).visible = false
	_remove_preview_truck()

	_iso_camera_rig = island.get_node("IsoCamera") as Node3D
	_camera = _iso_camera_rig.get_node("PitchPivot/Camera3D") as Camera3D

	# Ensure at least 1 active 3D lumberjack & 1 log carrier truck exist even on older saves
	if GameState.get_worker_level(&"lumberjack") < 1:
		GameState.worker_levels[&"lumberjack"] = 1
		EventBus.worker_upgraded.emit(&"lumberjack", 1)
	if GameState.get_worker_level(&"carrier") < 1:
		GameState.worker_levels[&"carrier"] = 1
		EventBus.worker_upgraded.emit(&"carrier", 1)

	var env_node: WorldEnvironment = island.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node:
		_world_env = env_node.environment
	_sun_light = island.get_node_or_null("SunLight") as DirectionalLight3D

	UiTheme.style_button(settings_btn, Color("#475569"))
	UiTheme.style_button(speed_boost_btn, Color("#0284c7"))
	UiTheme.style_button(steam_quick_btn, Color("#ea580c"))
	UiTheme.style_button(briquette_quick_btn, Color("#d97706"))
	UiTheme.style_progress(xp_bar, Color("#38bdf8"))
	_refresh_dock_tabs()

	_spawn_trees()
	_spawn_machines()
	_spawn_dock()
	_spawn_log_truck()
	_seed_existing_piles()
	_sync_workers()

	toast_panel.visible = false
	_close_all_drawers()

	# Bottom dock tab connections
	tab_production.pressed.connect(func() -> void: _toggle_tab(&"production"))
	tab_recipes.pressed.connect(func() -> void: _toggle_tab(&"recipes"))
	tab_orders.pressed.connect(func() -> void: _toggle_tab(&"orders"))
	tab_warehouse.pressed.connect(func() -> void: _toggle_tab(&"warehouse"))
	tab_team.pressed.connect(func() -> void: _toggle_tab(&"workers"))
	tab_expansion.pressed.connect(func() -> void: _toggle_tab(&"expansion"))
	tab_achievements.pressed.connect(func() -> void: _toggle_tab(&"achievements"))

	# Drawers close / cross-navigation
	production_panel.connect("close_requested", _close_all_drawers)
	production_panel.connect("upgrade_requested", _open_upgrade_modal)
	production_panel.connect("recipes_requested", func() -> void: _toggle_tab(&"recipes"))
	recipe_drawer.connect("close_requested", _close_all_drawers)
	upgrade_drawer.connect("close_requested", _close_all_drawers)
	upgrade_drawer.connect("machine_upgrade_requested", _open_upgrade_modal)
	warehouse_panel.connect("close_requested", _close_all_drawers)
	achievement_panel.connect("close_requested", _close_all_drawers)
	order_drawer.connect("close_requested", _close_all_drawers)
	order_drawer.connect("order_claimed", func(reward_cash: int, reward_rep: int) -> void:
		if _loading_dock:
			EventBus.floating_cash_3d_requested.emit(_loading_dock.global_position + Vector3(0, 3.0, 0), "+$%d ★%d" % [reward_cash, reward_rep], Color("#4ade80"))
		EventBus.toast_requested.emit("Kontrak selesai! +$%d & +★%d" % [reward_cash, reward_rep], Color("#4ade80"))
	)

	# TopBar & Quick side actions
	speed_boost_btn.pressed.connect(func() -> void:
		if not GameState.activate_speed_boost():
			EventBus.toast_requested.emit("Speed Boost masih cooldown!", Color("#fbbf24"))
	)
	settings_btn.pressed.connect(func() -> void:
		EventBus.play_sfx.emit(&"click")
		settings_modal.call("open_modal")
	)
	settings_modal.connect("reset_camera_requested", func() -> void: _iso_camera_rig.call("reset_view"))
	settings_modal.connect("replay_tutorial_requested", func() -> void: tutorial_overlay.call("start_if_needed", true))

	steam_quick_btn.pressed.connect(func() -> void:
		if not GameState.activate_boiler_boost():
			EventBus.toast_requested.emit("Butuh %d Kulit Kayu untuk Overdrive!" % EconomyDB.BOILER_BARK_COST, Color("#fbbf24"))
	)
	briquette_quick_btn.pressed.connect(func() -> void:
		if GameState.press_briquette():
			EventBus.toast_requested.emit("1 Briket Kayu siap dikirim!", Color("#fbbf24"))
		else:
			EventBus.toast_requested.emit("Butuh %d Kulit Kayu!" % EconomyDB.BRIQUETTE_BARK_COST, Color("#fbbf24"))
	)

	# Global signals
	EventBus.cash_changed.connect(func(_v: int) -> void: _refresh_hud())
	EventBus.gems_changed.connect(func(_v: int) -> void: _refresh_hud())
	EventBus.xp_changed.connect(func(_x: int, _n: int, _l: int) -> void: _refresh_hud())
	EventBus.level_up.connect(func(_l: int, _c: int, _g: int) -> void:
		EventBus.play_sfx.emit(&"level_up")
		_refresh_hud()
	)
	EventBus.reputation_changed.connect(func(_v: int) -> void: _refresh_hud())
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _refresh_hud())
	EventBus.warehouse_changed.connect(func(_u: int, _cap: int) -> void: _refresh_hud())
	EventBus.eco_status_changed.connect(func(_r: float, _cert: bool) -> void: _refresh_hud())
	EventBus.era_changed.connect(func(_e: StringName) -> void: _refresh_hud())
	EventBus.boiler_boost_changed.connect(func(_a: bool, _rem: float, _dur: float) -> void: _refresh_hud())
	EventBus.speed_boost_changed.connect(func(_a: bool, _rem: float, _cd: float) -> void: _refresh_speed_boost_btn())
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void: _sync_workers())
	EventBus.orders_updated.connect(_refresh_hud)
	EventBus.achievement_unlocked.connect(func(_id: StringName) -> void:
		EventBus.play_sfx.emit(&"achievement")
		_refresh_hud()
	)
	EventBus.achievement_claimed.connect(func(_id: StringName) -> void: _refresh_hud())
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.prestige_completed.connect(_on_prestige_completed)
	EventBus.toast_requested.connect(_show_toast)
	EventBus.floating_cash_3d_requested.connect(_spawn_floating_cash_3d)

	_update_eco_ratio()
	_refresh_hud()
	_refresh_speed_boost_btn()
	_start_onboarding_or_offline()


func _start_onboarding_or_offline() -> void:
	var summary: Dictionary = SaveManager.consume_offline_summary()
	var off_cash: int = int(summary.get("cash", 0))
	var off_sec: int = int(summary.get("seconds", 0))
	if off_cash > 0 and off_sec >= 30:
		offline_modal.connect("claimed", func(_amt: int) -> void:
			tutorial_overlay.call("start_if_needed", false)
		, CONNECT_ONE_SHOT)
		offline_modal.call("show_reward", summary)
	else:
		tutorial_overlay.call("start_if_needed", false)


func _open_upgrade_modal(machine_id: StringName) -> void:
	upgrade_modal.call("open_for_machine", machine_id, Callable(self, "_boost_machine"), Callable(self, "_manual_feed_machine"))


func _boost_machine(machine_id: StringName) -> void:
	var m: Node3D = _machines.get(machine_id) as Node3D
	if m and m.has_method("apply_manual_boost"):
		m.call("apply_manual_boost", 3.0)


func _manual_feed_machine(machine_id: StringName) -> bool:
	var m: Node3D = _machines.get(machine_id) as Node3D
	if m and m.has_method("manual_feed_one"):
		return bool(m.call("manual_feed_one"))
	return false


func _remove_preview_truck() -> void:
	var props: Node = island.get_node_or_null("Props")
	if not props:
		return
	for child in props.get_children():
		if child is Node3D and is_equal_approx((child as Node3D).position.z, 7.4):
			child.queue_free()


func _spawn_trees() -> void:
	var slots: Array = island.get("TREE_SLOTS")
	for slot in slots:
		var tree: Node3D = TREE_SCENE.instantiate() as Node3D
		actors_root.add_child(tree)
		tree.global_position = slot
		tree.connect("log_harvested", _on_log_harvested)
		tree.connect("state_changed", _update_eco_ratio)
		_trees.append(tree)

		var bar: ProgressBar = _create_mini_bar(Color("#4ade80"), 46.0)
		bar.visible = false
		world_ui_layer.add_child(bar)
		_tree_bars.append(bar)


func _spawn_machines() -> void:
	var pads: Dictionary = island.get("STATION_PADS")
	var defs: Array = [
		[&"debarker", "Debarker", Color("#d9772b")],
		[&"sawmill", "Sawmill", Color("#3b82f6")],
		[&"planer", "Planer", Color("#14b8a6")],
		[&"workshop", "Workshop", Color("#f59e0b")],
		[&"boiler", "Boiler", Color("#ef4444")],
		[&"sawdust_press", "Press MDF", Color("#8b5cf6")]
	]
	for d in defs:
		var mid: StringName = d[0]
		var m_name: String = d[1]
		var m_color: Color = d[2]
		var machine: Node3D = MACHINE_SCENE.instantiate() as Node3D
		machine.set("machine_id", mid)
		machine.set("display_name", m_name)
		actors_root.add_child(machine)
		machine.global_position = pads[mid]
		machine.connect("upgrade_requested", _open_upgrade_modal)

		if mid == &"debarker":
			machine.connect("output_ready", _on_debarker_output)
			machine.connect("byproduct_ready", _on_debarker_byproduct)
		elif mid == &"sawmill":
			machine.connect("output_ready", _on_sawmill_output)
			machine.connect("byproduct_ready", _on_sawmill_byproduct)
		elif mid == &"planer":
			machine.connect("output_ready", _on_planer_output)
		elif mid == &"workshop":
			machine.connect("output_ready", _on_workshop_output)
		elif mid == &"sawdust_press":
			machine.connect("output_ready", _on_mdf_output)

		_machines[mid] = machine

		var badge: Label = _create_world_badge(m_name)
		world_ui_layer.add_child(badge)
		_machine_labels[mid] = badge

		var bar: ProgressBar = _create_mini_bar(m_color, 72.0)
		world_ui_layer.add_child(bar)
		_machine_bars[mid] = bar


func _spawn_dock() -> void:
	var pads: Dictionary = island.get("STATION_PADS")
	_loading_dock = DOCK_SCENE.instantiate() as Node3D
	_loading_dock.set("road_z", float(island.get("ROAD_Z")))
	actors_root.add_child(_loading_dock)
	_loading_dock.global_position = pads[&"loading_dock"]

	var badge: Label = _create_world_badge("Loading Dock")
	world_ui_layer.add_child(badge)
	_machine_labels[&"loading_dock"] = badge

	var bar: ProgressBar = _create_mini_bar(Color("#4ade80"), 78.0)
	world_ui_layer.add_child(bar)
	_machine_bars[&"loading_dock"] = bar


func _spawn_log_truck() -> void:
	var yard_pos: Vector3 = island.get("LOG_YARD_POS")
	var drop_pos: Vector3 = island.get("FACTORY_DROP_POS")
	var dock_drop: Vector3 = Vector3(_loading_dock.global_position.x - 3.0, yard_pos.y, yard_pos.z)
	_log_truck = LOG_TRUCK_SCENE.instantiate() as Node3D
	actors_root.add_child(_log_truck)
	_log_truck.call("setup", yard_pos, drop_pos, dock_drop)
	_log_truck.connect("logs_delivered", _on_truck_delivered_logs)

	var y_badge: Label = _create_world_badge("Tumpukan Jalan: 0 log")
	world_ui_layer.add_child(y_badge)
	_machine_labels[&"log_yard"] = y_badge


func _seed_existing_piles() -> void:
	if _log_truck:
		_log_truck.call("reset_yard", GameState.get_item_count(&"raw_log"))
	var seed_map: Dictionary = {
		&"sawmill": &"debarked_log",
		&"planer": &"rough_plank",
		&"workshop": &"smooth_plank",
		&"boiler": &"bark",
		&"sawdust_press": &"sawdust"
	}
	for mid: StringName in seed_map.keys():
		if GameState.is_machine_built(mid) and _machines.has(mid):
			var qty: int = GameState.get_item_count(seed_map[mid])
			if qty > 0:
				_machines[mid].call("add_staged_input", qty)


func _on_truck_delivered_logs(count: int, to_debarker: bool) -> void:
	if to_debarker and GameState.is_machine_built(&"debarker"):
		_machines[&"debarker"].call("add_staged_input", count)
		EventBus.play_sfx.emit(&"click")
	elif _loading_dock:
		_loading_dock.call("receive_raw_logs", count)
		EventBus.play_sfx.emit(&"click")


func _process(delta: float) -> void:
	_tick_weather_scheduler(delta)
	if not _camera:
		return

	# Project world-anchored status pills with bottleneck colors
	for mid: StringName in _machines.keys():
		var m: Node3D = _machines[mid]
		var world_top: Vector3 = m.global_position + Vector3(0.0, 3.05 if mid == &"boiler" else 2.65, 0.0)
		var screen_pos: Vector2 = _camera.unproject_position(world_top)
		var badge: Label = _machine_labels[mid]
		var bar: ProgressBar = _machine_bars[mid]
		badge.text = String(m.call("get_status_text"))
		var st: StringName = ProductionManager.get_machine_status(mid)
		if not GameState.is_machine_built(mid):
			var unlock_cost: int = EconomyDB.get_machine_unlock_cost(mid)
			if not GameState.is_machine_unlockable(mid):
				badge.modulate = Color("#cbd5e1")
			elif GameState.cash >= unlock_cost:
				badge.modulate = Color("#86efac")
			else:
				badge.modulate = Color("#fde68a")
		elif not GameState.has_machine_worker(mid):
			badge.modulate = Color("#7dd3fc")
		elif mid == &"boiler":
			badge.modulate = Color("#fed7aa") if GameState.boiler_timer > 0.0 else Color.WHITE
		elif st == ProductionManager.STATUS_WAREHOUSE_FULL:
			badge.modulate = Color("#fca5a5")
		elif st == ProductionManager.STATUS_WAIT_INPUT:
			badge.modulate = Color("#fde68a")
		else:
			badge.modulate = Color.WHITE
		badge.position = screen_pos - Vector2(badge.size.x * 0.5, 22.0)
		bar.value = float(m.call("get_progress_ratio")) * 100.0
		bar.visible = bar.value > 0.5
		bar.position = screen_pos - Vector2(bar.size.x * 0.5, 2.0)

	if _loading_dock:
		var dock_top: Vector3 = _loading_dock.global_position + Vector3(0.0, 3.25, 0.0)
		var dp: Vector2 = _camera.unproject_position(dock_top)
		var d_badge: Label = _machine_labels[&"loading_dock"]
		var d_bar: ProgressBar = _machine_bars[&"loading_dock"]
		d_badge.text = String(_loading_dock.call("get_status_text"))
		d_badge.position = dp - Vector2(d_badge.size.x * 0.5, 22.0)
		d_bar.value = float(_loading_dock.call("get_progress_ratio")) * 100.0
		d_bar.visible = d_bar.value > 0.5
		d_bar.position = dp - Vector2(d_bar.size.x * 0.5, 2.0)

	if _log_truck:
		var yard_pos: Vector3 = island.get("LOG_YARD_POS")
		var yp: Vector2 = _camera.unproject_position(yard_pos + Vector3(-1.0, 2.1, -0.5))
		var y_badge: Label = _machine_labels[&"log_yard"]
		y_badge.text = String(_log_truck.call("get_status_text"))
		y_badge.modulate = Color("#fed7aa")
		y_badge.position = yp - Vector2(y_badge.size.x * 0.5, 16.0)

	for i in range(_trees.size()):
		var t: Node3D = _trees[i]
		var bar: ProgressBar = _tree_bars[i]
		var prog: float = float(t.call("get_overlay_progress"))
		if prog >= 0.0:
			var tp: Vector2 = _camera.unproject_position(t.global_position + Vector3(0.0, 3.3, 0.0))
			bar.visible = true
			bar.value = prog * 100.0
			bar.position = tp - Vector2(bar.size.x * 0.5, 0.0)
		else:
			bar.visible = false


func _get_wood_tint() -> Color:
	var tier_info: Dictionary = EconomyDB.WOOD_TIERS.get(GameState.active_wood_tier, EconomyDB.WOOD_TIERS[&"pine"])
	return tier_info.get("wood_tint", Color.WHITE)


func _spawn_traveling_item(item_id: StringName, points: Array[Vector3], duration: float, on_arrived: Callable) -> void:
	# Cap simultaneous visual meshes for smooth WebGL 2 framerate
	if items_root.get_child_count() >= 24:
		if on_arrived.is_valid():
			on_arrived.call()
		return
	var item: Node3D = WOOD_ITEM_SCENE.instantiate() as Node3D
	items_root.add_child(item)
	item.call("setup", item_id, _get_wood_tint())
	item.call("travel_along", points, duration, on_arrived)


func _on_log_harvested(origin_pos: Vector3, _tier_id: StringName) -> void:
	GameState.add_item(&"raw_log", 1)
	if _log_truck:
		var yard_dest: Vector3 = Vector3(_log_truck.call("get_yard_drop_pos"))
		_spawn_traveling_item(&"raw_log", [origin_pos, yard_dest], 0.95, func() -> void:
			_log_truck.call("add_yard_log", 1)
		)


func _on_debarker_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	if not GameState.is_machine_built(&"sawmill"):
		var dock_dest: Vector3 = Vector3(_loading_dock.global_position.x, BELT_Y, _loading_dock.global_position.z)
		_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dock_dest], 1.0, Callable())
		return
	var sawmill: Node3D = _machines[&"sawmill"]
	var dest: Vector3 = Vector3(sawmill.call("get_input_pile_world_pos"))
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.72, func() -> void:
		sawmill.call("enqueue_item", item_id, 1)
	)


func _on_debarker_byproduct(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	if not GameState.is_machine_built(&"boiler"):
		return
	var boiler: Node3D = _machines[&"boiler"]
	var dest: Vector3 = Vector3(boiler.call("get_input_pile_world_pos"))
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.85, func() -> void:
		boiler.call("enqueue_item", item_id, 1)
	)


func _on_sawmill_output(source_pos: Vector3, item_id: StringName, count: int) -> void:
	var to_planer: bool = GameState.is_machine_built(&"planer")
	var target_node: Node3D = _machines[&"planer"] if to_planer else _loading_dock
	var dest: Vector3 = Vector3(target_node.call("get_input_pile_world_pos")) if to_planer else Vector3(target_node.global_position.x, BELT_Y, target_node.global_position.z)
	for i in range(count):
		var timer: SceneTreeTimer = get_tree().create_timer(float(i) * 0.2)
		timer.timeout.connect(func() -> void:
			if to_planer:
				_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.72, func() -> void:
					target_node.call("enqueue_item", item_id, 1)
				)
			else:
				_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.95, Callable())
		)


func _on_sawmill_byproduct(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	if not GameState.is_machine_built(&"sawdust_press"):
		return
	var press: Node3D = _machines[&"sawdust_press"]
	var dest: Vector3 = Vector3(press.call("get_input_pile_world_pos"))
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.85, func() -> void:
		press.call("enqueue_item", item_id, 1)
	)


func _on_planer_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	if not GameState.is_machine_built(&"workshop"):
		var dock_dest: Vector3 = Vector3(_loading_dock.global_position.x, BELT_Y, _loading_dock.global_position.z)
		_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dock_dest], 0.85, Callable())
		return
	var ws: Node3D = _machines[&"workshop"]
	var dest: Vector3 = Vector3(ws.call("get_input_pile_world_pos"))
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.72, func() -> void:
		ws.call("enqueue_item", item_id, 1)
	)


func _on_mdf_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	if not GameState.is_machine_built(&"workshop"):
		var dock_dest: Vector3 = Vector3(_loading_dock.global_position.x, BELT_Y, _loading_dock.global_position.z)
		_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dock_dest], 1.0, Callable())
		return
	var ws: Node3D = _machines[&"workshop"]
	var corner: Vector3 = Vector3(ws.global_position.x, BELT_Y, source_pos.z)
	var dest: Vector3 = Vector3(ws.call("get_input_pile_world_pos"))
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), corner, dest], 1.15, func() -> void:
		ws.call("enqueue_item", item_id, 1)
	)


func _on_workshop_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	var dest: Vector3 = Vector3(_loading_dock.global_position.x, BELT_Y, _loading_dock.global_position.z)
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.78, Callable())


func _update_eco_ratio() -> void:
	if _trees.is_empty():
		return
	var alive: int = 0
	for tree: Node3D in _trees:
		if bool(tree.call("is_alive_for_eco")):
			alive += 1
	GameState.update_eco_ratio(float(alive) / float(_trees.size()))


func _toggle_tab(tab_id: StringName) -> void:
	if _active_tab == tab_id:
		_close_all_drawers()
		return
	_close_all_drawers()
	_active_tab = tab_id
	_refresh_dock_tabs()
	EventBus.play_sfx.emit(&"click")
	match tab_id:
		&"production":
			production_panel.visible = true
			production_panel.call("refresh")
		&"recipes":
			recipe_drawer.visible = true
			recipe_drawer.call("refresh")
		&"orders":
			order_drawer.visible = true
			order_drawer.call("refresh")
		&"warehouse":
			warehouse_panel.visible = true
			warehouse_panel.call("refresh")
		&"achievements":
			achievement_panel.visible = true
			achievement_panel.call("refresh")
		_:
			upgrade_drawer.call("open_mode", tab_id)


func _close_all_drawers() -> void:
	_active_tab = &""
	production_panel.visible = false
	recipe_drawer.visible = false
	upgrade_drawer.visible = false
	order_drawer.visible = false
	warehouse_panel.visible = false
	achievement_panel.visible = false
	_refresh_dock_tabs()


func _refresh_dock_tabs() -> void:
	var tab_map: Dictionary = {
		&"production": tab_production,
		&"recipes": tab_recipes,
		&"orders": tab_orders,
		&"warehouse": tab_warehouse,
		&"workers": tab_team,
		&"expansion": tab_expansion,
		&"achievements": tab_achievements
	}
	for key: StringName in tab_map.keys():
		var btn: Button = tab_map[key] as Button
		var active: bool = (_active_tab == key)
		var bg: Color = Color("#eab308") if active else Color("#f2e8d1")
		UiTheme.style_button(btn, bg, Color("#2b1e14"))


func _sync_workers() -> void:
	var spawn_caps: Dictionary = {&"lumberjack": 3, &"forester": 2}
	for wid: StringName in VISUAL_WORKER_ROLES:
		var target_count: int = mini(GameState.get_worker_level(wid), int(spawn_caps.get(wid, 2)))
		var current_count: int = int(_spawned_workers.get(wid, 0))
		while current_count < target_count:
			var w: Node3D = WORKER_SCENE.instantiate() as Node3D
			actors_root.add_child(w)
			var patrol: Array[Vector3] = []
			if wid == &"lumberjack":
				w.global_position = Vector3(-19.5, 0.08, 1.5 + float(current_count) * 1.1)
			else:
				w.global_position = Vector3(-20.5, 0.08, -2.0)
				patrol = [
					Vector3(-22.2, 0.08, -3.5),
					Vector3(-18.0, 0.08, -3.8),
					Vector3(-18.0, 0.08, 3.2),
					Vector3(-22.0, 0.08, 3.2)
				]
			w.call("setup", wid, _trees, patrol)
			_workers_root.append(w)
			current_count += 1
		_spawned_workers[wid] = current_count


func _tick_weather_scheduler(delta: float) -> void:
	if GameState.active_weather != &"clear":
		_refresh_weather_banner()
		return
	_weather_cooldown -= delta
	if _weather_cooldown <= 0.0:
		_weather_cooldown = randf_range(70.0, 105.0)
		var next_ev: StringName = &"rain" if randf() < 0.55 else &"toy_fever"
		GameState.set_weather(next_ev)


func _on_weather_changed(event_id: StringName, _remaining: float) -> void:
	rain_particles.emitting = event_id == &"rain"
	if _world_env:
		var target_bg: Color = Color(0.19, 0.34, 0.18, 1)
		var target_amb: float = 0.24
		if event_id == &"rain":
			target_bg = Color(0.13, 0.22, 0.16, 1)
			target_amb = 0.18
		elif event_id == &"toy_fever":
			target_bg = Color(0.22, 0.36, 0.18, 1)
			target_amb = 0.28
		var t: Tween = create_tween()
		t.set_parallel(true)
		t.tween_property(_world_env, "background_color", target_bg, 1.0)
		t.tween_property(_world_env, "ambient_light_energy", target_amb, 1.0)
	if _sun_light:
		var target_energy: float = 0.62 if event_id == &"rain" else (1.18 if event_id == &"toy_fever" else 1.05)
		var tl: Tween = create_tween()
		tl.tween_property(_sun_light, "light_energy", target_energy, 1.0)
	_refresh_weather_banner()


func _refresh_weather_banner() -> void:
	if GameState.active_weather == &"clear":
		weather_pill.visible = false
		return
	weather_pill.visible = true
	if GameState.active_weather == &"rain":
		weather_label.text = "Hujan Lebat (Pohon 2× cepat) • %.0fs" % GameState.weather_timer
		weather_label.modulate = Color("#7dd3fc")
	elif GameState.active_weather == &"toy_fever":
		weather_label.text = "Demam Mainan (+50%% harga!) • %.0fs" % GameState.weather_timer
		weather_label.modulate = Color("#facc15")


func _on_prestige_completed(_new_count: int) -> void:
	for w: Node3D in _workers_root:
		if is_instance_valid(w):
			w.queue_free()
	_workers_root.clear()
	_spawned_workers = {&"lumberjack": 0, &"forester": 0}
	if _log_truck:
		_log_truck.call("reset_yard", 0)
	_weather_cooldown = 55.0
	_sync_workers()
	_refresh_hud()


func _refresh_speed_boost_btn() -> void:
	if GameState.speed_boost_timer > 0.0:
		speed_boost_btn.text = "2× (%ds)" % ceili(GameState.speed_boost_timer)
		speed_boost_btn.disabled = true
		UiTheme.style_button(speed_boost_btn, Color("#f59e0b"), Color("#1f2937"))
	elif GameState.speed_boost_cooldown > 0.0:
		speed_boost_btn.text = "CD (%ds)" % ceili(GameState.speed_boost_cooldown)
		speed_boost_btn.disabled = true
		UiTheme.style_button(speed_boost_btn, Color("#64748b"))
	else:
		speed_boost_btn.text = "Boost 2×"
		speed_boost_btn.disabled = false
		UiTheme.style_button(speed_boost_btn, Color("#0284c7"))


func _refresh_hud() -> void:
	cash_label.text = "$%d" % GameState.cash
	gems_label.text = "%d Gem" % GameState.gems
	rep_label.text = "★ %d" % GameState.reputation

	var needed: int = maxi(1, EconomyDB.xp_for_level(GameState.company_level))
	xp_label.text = "Lv.%d" % GameState.company_level
	xp_bar.value = clampf((float(GameState.xp) / float(needed)) * 100.0, 0.0, 100.0)

	var wh_used: int = ProductionManager.get_warehouse_used()
	var wh_cap: int = ProductionManager.get_warehouse_capacity()
	var wh_ratio: float = ProductionManager.get_warehouse_fill_ratio()
	warehouse_label.text = "Gudang %d/%d" % [wh_used, wh_cap]
	warehouse_label.modulate = Color("#f87171") if wh_ratio >= 0.92 else (Color("#fbbf24") if wh_ratio >= 0.75 else Color("#f1e9d8"))

	var eco_pct: int = int(round(GameState.eco_ratio * 100.0))
	eco_label.text = "ECO %d%%" % eco_pct
	eco_label.modulate = Color("#4ade80") if GameState.eco_certified else Color("#fbbf24")

	var era_info: Dictionary = EconomyDB.ERAS.get(GameState.current_era, EconomyDB.ERAS[&"early"])
	era_label.text = String(era_info.get("name", "Early Game"))

	var bark_cnt: int = GameState.get_item_count(&"bark")
	if not GameState.is_machine_built(&"boiler"):
		steam_quick_btn.text = "Boiler (Belum)"
		steam_quick_btn.disabled = true
	elif GameState.boiler_timer > 0.0:
		steam_quick_btn.text = "STEAM %.0fs" % GameState.boiler_timer
		steam_quick_btn.disabled = true
	else:
		steam_quick_btn.text = "Boiler (%d/3)" % bark_cnt
		steam_quick_btn.disabled = bark_cnt < EconomyDB.BOILER_BARK_COST
	briquette_quick_btn.text = "Briket (%d/3)" % bark_cnt
	briquette_quick_btn.disabled = bark_cnt < EconomyDB.BRIQUETTE_BARK_COST

	var ready_orders: int = GameState.count_claimable_orders()
	tab_orders.text = "Pesanan (%d)" % ready_orders if ready_orders > 0 else "Pesanan"

	var claimable_ach: int = AchievementManager.count_claimable()
	tab_achievements.text = "Prestasi (%d)" % claimable_ach if claimable_ach > 0 else "Prestasi"

	branch_pill.visible = GameState.prestige_count > 0
	if GameState.prestige_count > 0:
		branch_label.text = "Cabang #%d (+%d%%)" % [GameState.prestige_count + 1, int(GameState.prestige_count * EconomyDB.PRESTIGE_BONUS_PER_LEVEL * 100.0)]


func _create_world_badge(initial_text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = initial_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94, 1.0))
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.13, 0.85)
	bg.set_corner_radius_all(6)
	bg.content_margin_left = 7.0
	bg.content_margin_right = 7.0
	bg.content_margin_top = 2.0
	bg.content_margin_bottom = 2.0
	lbl.add_theme_stylebox_override("normal", bg)
	return lbl


func _create_mini_bar(fill_color: Color, bar_width: float) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(bar_width, 7.0)
	bar.size = Vector2(bar_width, 7.0)

	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.12, 0.15, 0.85)
	bg.set_corner_radius_all(3)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(3)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _spawn_floating_cash_3d(world_pos: Vector3, text: String, color: Color) -> void:
	if not _camera:
		return
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.modulate = color
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.05, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	var sp: Vector2 = _camera.unproject_position(world_pos)
	lbl.position = sp - Vector2(24, 12)
	fx_layer.add_child(lbl)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 52.0, 1.0) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 1.0)
	tween.chain().tween_callback(lbl.queue_free)


func _show_toast(message: String, color: Color) -> void:
	toast_label.text = message
	toast_label.modulate = color
	toast_panel.visible = true
	toast_panel.modulate = Color(1, 1, 1, 0)

	if _toast_tween and _toast_tween.is_running():
		_toast_tween.kill()

	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: toast_panel.visible = false)
