extends Node3D

## Main playable 3D Isometric Lumber Toycoon scene (Fase 2B Milestone 1).
## Reuses SawmillIsland geometry & IsoCamera, wires interactive 3D trees,
## spinning 3D sawmill machines, traveling 3D wood items, LoadingDock3D truck,
## and crisp world-projected status pills + Top Pill HUD.

const TREE_SCENE: PackedScene = preload("res://scenes/world3d/tree_spot_3d.tscn")
const MACHINE_SCENE: PackedScene = preload("res://scenes/world3d/machine_station_3d.tscn")
const DOCK_SCENE: PackedScene = preload("res://scenes/world3d/loading_dock_3d.tscn")
const WOOD_ITEM_SCENE: PackedScene = preload("res://scenes/world3d/wood_item_3d.tscn")
const WORKER_SCENE: PackedScene = preload("res://scenes/world3d/worker_3d.tscn")

const BELT_Y: float = 0.86

@onready var island: Node3D = $SawmillIsland
@onready var actors_root: Node3D = $Actors
@onready var items_root: Node3D = $Items
@onready var world_ui_layer: Control = $HudLayer/WorldUI
@onready var fx_layer: Control = $HudLayer/FxLayer

@onready var cash_label: Label = $HudLayer/TopBar/CashPill/CashLabel
@onready var rep_label: Label = $HudLayer/TopBar/RepPill/RepLabel
@onready var stock_label: Label = $HudLayer/TopBar/StockPill/StockLabel
@onready var eco_label: Label = $HudLayer/TopBar/EcoPill/EcoLabel
@onready var boost_label: Label = $HudLayer/TopBar/BoostPill/BoostLabel
@onready var weather_pill: PanelContainer = $HudLayer/WeatherPill
@onready var weather_label: Label = $HudLayer/WeatherPill/WeatherLabel
@onready var branch_pill: PanelContainer = $HudLayer/TopBar/BranchPill
@onready var branch_label: Label = $HudLayer/TopBar/BranchPill/BranchLabel
@onready var rain_particles: CPUParticles3D = $RainParticles
@onready var toast_panel: PanelContainer = $HudLayer/ToastPanel
@onready var toast_label: Label = $HudLayer/ToastPanel/ToastLabel

@onready var recipe_drawer: PanelContainer = $HudLayer/RecipeDrawer
@onready var upgrade_drawer: PanelContainer = $HudLayer/UpgradeDrawer
@onready var order_drawer: PanelContainer = $HudLayer/OrderBoardDrawer

@onready var tab_forest: Button = $HudLayer/BottomDock/HBox/ForestBtn
@onready var tab_machines: Button = $HudLayer/BottomDock/HBox/MachinesBtn
@onready var tab_recipes: Button = $HudLayer/BottomDock/HBox/RecipesBtn
@onready var tab_orders: Button = $HudLayer/BottomDock/HBox/OrdersBtn
@onready var tab_workers: Button = $HudLayer/BottomDock/HBox/WorkersBtn
@onready var steam_quick_btn: Button = $HudLayer/SideActions/SteamBtn
@onready var briquette_quick_btn: Button = $HudLayer/SideActions/BriquetteBtn
@onready var mute_btn: Button = $HudLayer/SideActions/MuteBtn
@onready var save_btn: Button = $HudLayer/SideActions/SaveBtn
@onready var menu_btn: Button = $HudLayer/SideActions/MenuBtn
@onready var reset_cam_btn: Button = $HudLayer/SideActions/ResetCamBtn

var _camera: Camera3D = null
var _iso_camera_rig: Node3D = null
var _trees: Array[Node3D] = []
var _machines: Dictionary = {}
var _loading_dock: Node3D = null
var _machine_labels: Dictionary = {}
var _machine_bars: Dictionary = {}
var _tree_bars: Array[ProgressBar] = []
var _spawned_workers: Dictionary = {&"lumberjack": 0, &"carrier": 0, &"forester": 0}
var _active_tab: StringName = &""
var _toast_tween: Tween = null
var _weather_cooldown: float = 55.0
var _world_env: Environment = null
var _sun_light: DirectionalLight3D = null
var _workers_root: Array[Node3D] = []


func _ready() -> void:
	# Hide Fase 2A standalone overlay and preview truck inside SawmillIsland
	var old_overlay: Node = island.get_node_or_null("Overlay")
	if old_overlay is CanvasLayer:
		(old_overlay as CanvasLayer).visible = false
	_remove_preview_truck()

	_iso_camera_rig = island.get_node("IsoCamera") as Node3D
	_camera = _iso_camera_rig.get_node("PitchPivot/Camera3D") as Camera3D
	# Ensure at least 1 active 3D lumberjack chops automatically even on older saves
	if GameState.get_worker_level(&"lumberjack") < 1:
		GameState.worker_levels[&"lumberjack"] = 1
		EventBus.worker_upgraded.emit(&"lumberjack", 1)
	var env_node: WorldEnvironment = island.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node:
		_world_env = env_node.environment
	_sun_light = island.get_node_or_null("SunLight") as DirectionalLight3D

	_spawn_trees()
	_spawn_machines()
	_spawn_dock()
	_sync_workers()

	toast_panel.visible = false
	recipe_drawer.visible = false
	upgrade_drawer.visible = false
	order_drawer.visible = false

	tab_forest.pressed.connect(func() -> void: _toggle_tab(&"forest"))
	tab_machines.pressed.connect(func() -> void: _toggle_tab(&"machines"))
	tab_recipes.pressed.connect(func() -> void: _toggle_tab(&"recipes"))
	tab_orders.pressed.connect(func() -> void: _toggle_tab(&"orders"))
	tab_workers.pressed.connect(func() -> void: _toggle_tab(&"workers"))
	recipe_drawer.connect("close_requested", _close_all_drawers)
	upgrade_drawer.connect("close_requested", _close_all_drawers)
	order_drawer.connect("close_requested", _close_all_drawers)
	order_drawer.connect("order_claimed", func(reward_cash: int, reward_rep: int) -> void:
		if _loading_dock:
			EventBus.floating_cash_3d_requested.emit(_loading_dock.global_position + Vector3(0, 3.0, 0), "+$%d ★%d" % [reward_cash, reward_rep], Color("#4ade80"))
		EventBus.toast_requested.emit("Kontrak selesai! +$%d & +★%d" % [reward_cash, reward_rep], Color("#4ade80"))
	)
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
	reset_cam_btn.pressed.connect(func() -> void: _iso_camera_rig.call("reset_view"))
	mute_btn.pressed.connect(func() -> void:
		AudioManager.toggle_mute()
		_refresh_hud()
		EventBus.play_sfx.emit(&"click")
	)
	save_btn.pressed.connect(func() -> void:
		if SaveManager.save_game():
			EventBus.toast_requested.emit("Progress tersimpan!", Color("#4ade80"))
		else:
			EventBus.toast_requested.emit("Gagal menyimpan progress", Color("#f87171"))
	)
	menu_btn.pressed.connect(func() -> void:
		SaveManager.save_game()
		SaveManager.set_auto_save_enabled(false)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)

	EventBus.cash_changed.connect(func(_v: int) -> void: _refresh_hud())
	EventBus.reputation_changed.connect(func(_v: int) -> void: _refresh_hud())
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _refresh_hud())
	EventBus.eco_status_changed.connect(func(_r: float, _cert: bool) -> void: _refresh_hud())
	EventBus.boiler_boost_changed.connect(func(_a: bool, _rem: float, _dur: float) -> void: _refresh_hud())
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void: _sync_workers())
	EventBus.orders_updated.connect(_refresh_hud)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.prestige_completed.connect(_on_prestige_completed)
	EventBus.toast_requested.connect(_show_toast)
	EventBus.floating_cash_3d_requested.connect(_spawn_floating_cash_3d)

	_update_eco_ratio()
	_refresh_hud()
	_show_offline_summary_if_any()


func _show_offline_summary_if_any() -> void:
	var summary: Dictionary = SaveManager.consume_offline_summary()
	var off_cash: int = int(summary.get("cash", 0))
	var off_sec: int = int(summary.get("seconds", 0))
	if off_cash > 0 and off_sec >= 30:
		GameState.earn_cash(off_cash)
		var mins: int = maxi(1, int(round(float(off_sec) / 60.0)))
		EventBus.toast_requested.emit("Selamat datang kembali! Offline %dm: +$%d" % [mins, off_cash], Color("#4ade80"))


func _remove_preview_truck() -> void:
	var props: Node = island.get_node_or_null("Props")
	if not props:
		return
	for child in props.get_children():
		# Truck model in SawmillIsland has 21 child MeshInstance3Ds/Nodes on ROAD_Z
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


func _process(delta: float) -> void:
	_tick_weather_scheduler(delta)
	if not _camera:
		return

	# Project world-anchored status pills above machines & trees
	for mid: StringName in _machines.keys():
		var m: Node3D = _machines[mid]
		var world_top: Vector3 = m.global_position + Vector3(0.0, 3.05 if mid == &"boiler" else 2.65, 0.0)
		var screen_pos: Vector2 = _camera.unproject_position(world_top)
		var badge: Label = _machine_labels[mid]
		var bar: ProgressBar = _machine_bars[mid]
		badge.text = String(m.call("get_status_text"))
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
	var item: Node3D = WOOD_ITEM_SCENE.instantiate() as Node3D
	items_root.add_child(item)
	item.call("setup", item_id, _get_wood_tint())
	item.call("travel_along", points, duration, on_arrived)


func _on_log_harvested(origin_pos: Vector3, _tier_id: StringName) -> void:
	GameState.add_item(&"raw_log", 1)
	var debarker: Node3D = _machines[&"debarker"]
	var entry: Vector3 = Vector3(-5.2, BELT_Y, -0.2)
	var dest: Vector3 = Vector3(debarker.global_position.x, BELT_Y, debarker.global_position.z)
	_spawn_traveling_item(&"raw_log", [origin_pos, entry, dest], 0.95, func() -> void:
		debarker.call("enqueue_item", &"raw_log", 1)
	)


func _on_debarker_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	var sawmill: Node3D = _machines[&"sawmill"]
	var dest: Vector3 = Vector3(sawmill.global_position.x, BELT_Y, sawmill.global_position.z)
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.72, func() -> void:
		sawmill.call("enqueue_item", item_id, 1)
	)


func _on_debarker_byproduct(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	var boiler: Node3D = _machines[&"boiler"]
	var dest: Vector3 = Vector3(boiler.global_position.x, BELT_Y, boiler.global_position.z)
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.85, func() -> void:
		boiler.call("enqueue_item", item_id, 1)
	)


func _on_sawmill_output(source_pos: Vector3, item_id: StringName, count: int) -> void:
	var planer: Node3D = _machines[&"planer"]
	var dest: Vector3 = Vector3(planer.global_position.x, BELT_Y, planer.global_position.z)
	for i in range(count):
		var timer: SceneTreeTimer = get_tree().create_timer(float(i) * 0.2)
		timer.timeout.connect(func() -> void:
			_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.72, func() -> void:
				planer.call("enqueue_item", item_id, 1)
			)
		)


func _on_sawmill_byproduct(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	var press: Node3D = _machines[&"sawdust_press"]
	var dest: Vector3 = Vector3(press.global_position.x, BELT_Y, press.global_position.z)
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.85, func() -> void:
		press.call("enqueue_item", item_id, 1)
	)


func _on_planer_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	var ws: Node3D = _machines[&"workshop"]
	var dest: Vector3 = Vector3(ws.global_position.x, BELT_Y, ws.global_position.z)
	_spawn_traveling_item(item_id, [Vector3(source_pos.x, BELT_Y, source_pos.z), dest], 0.72, func() -> void:
		ws.call("enqueue_item", item_id, 1)
	)


func _on_mdf_output(source_pos: Vector3, item_id: StringName, _count: int) -> void:
	var ws: Node3D = _machines[&"workshop"]
	var corner: Vector3 = Vector3(ws.global_position.x, BELT_Y, source_pos.z)
	var dest: Vector3 = Vector3(ws.global_position.x, BELT_Y, ws.global_position.z)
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
	_active_tab = tab_id
	EventBus.play_sfx.emit(&"click")
	if tab_id == &"recipes":
		upgrade_drawer.visible = false
		order_drawer.visible = false
		recipe_drawer.visible = true
		recipe_drawer.call("refresh")
	elif tab_id == &"orders":
		recipe_drawer.visible = false
		upgrade_drawer.visible = false
		order_drawer.visible = true
		order_drawer.call("refresh")
	else:
		recipe_drawer.visible = false
		order_drawer.visible = false
		upgrade_drawer.call("open_mode", tab_id)


func _close_all_drawers() -> void:
	_active_tab = &""
	recipe_drawer.visible = false
	upgrade_drawer.visible = false
	order_drawer.visible = false


func _sync_workers() -> void:
	var spawn_caps: Dictionary = {&"lumberjack": 3, &"carrier": 2, &"forester": 2}
	for wid: StringName in EconomyDB.WORKER_ORDER:
		var target_count: int = mini(GameState.get_worker_level(wid), int(spawn_caps.get(wid, 2)))
		var current_count: int = int(_spawned_workers.get(wid, 0))
		while current_count < target_count:
			var w: Node3D = WORKER_SCENE.instantiate() as Node3D
			actors_root.add_child(w)
			var patrol: Array[Vector3] = []
			if wid == &"lumberjack":
				w.global_position = Vector3(-9.5, 0.08, 1.5 + float(current_count) * 1.1)
			elif wid == &"carrier":
				w.global_position = Vector3(-4.2, 0.18, 2.2)
				patrol = [
					Vector3(-4.2, 0.18, 2.2),
					Vector3(9.4, 0.18, 2.2),
					Vector3(9.4, 0.18, -2.5),
					Vector3(-4.2, 0.18, -2.5)
				]
			else:
				w.global_position = Vector3(-11.0, 0.08, -2.0)
				patrol = [
					Vector3(-12.2, 0.08, -3.5),
					Vector3(-8.2, 0.08, -3.8),
					Vector3(-8.2, 0.08, 3.2),
					Vector3(-12.0, 0.08, 3.2)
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
	_spawned_workers = {&"lumberjack": 0, &"carrier": 0, &"forester": 0}
	_weather_cooldown = 55.0
	_refresh_hud()


func _refresh_hud() -> void:
	cash_label.text = "$%d" % GameState.cash
	rep_label.text = "★ %d" % GameState.reputation
	stock_label.text = "Log %d • Kupas %d • Papan %d • Halus %d • Kulit %d • Serbuk %d • MDF %d" % [
		GameState.get_item_count(&"raw_log"),
		GameState.get_item_count(&"debarked_log"),
		GameState.get_item_count(&"rough_plank"),
		GameState.get_item_count(&"smooth_plank"),
		GameState.get_item_count(&"bark"),
		GameState.get_item_count(&"sawdust"),
		GameState.get_item_count(&"mdf")
	]
	var eco_pct: int = int(round(GameState.eco_ratio * 100.0))
	eco_label.text = "ECO %d%%" % eco_pct
	eco_label.modulate = Color("#4ade80") if GameState.eco_certified else Color("#fbbf24")
	if GameState.boiler_timer > 0.0:
		boost_label.text = "STEAM %.0fs" % GameState.boiler_timer
		boost_label.modulate = Color("#fb923c")
		steam_quick_btn.text = "STEAM %.0fs" % GameState.boiler_timer
		steam_quick_btn.disabled = true
	else:
		boost_label.text = "Boiler Siap"
		boost_label.modulate = Color(0.85, 0.85, 0.85, 0.9)
		var bark_cnt: int = GameState.get_item_count(&"bark")
		steam_quick_btn.text = "Boiler (%d/3)" % bark_cnt
		steam_quick_btn.disabled = bark_cnt < EconomyDB.BOILER_BARK_COST
	var bark_all: int = GameState.get_item_count(&"bark")
	briquette_quick_btn.text = "Briket (%d/3)" % bark_all
	briquette_quick_btn.disabled = bark_all < EconomyDB.BRIQUETTE_BARK_COST
	var ready_orders: int = GameState.count_claimable_orders()
	tab_orders.text = "Pesanan (%d)" % ready_orders if ready_orders > 0 else "Pesanan"
	branch_pill.visible = GameState.prestige_count > 0
	if GameState.prestige_count > 0:
		branch_label.text = "Cabang #%d (+%d%%)" % [GameState.prestige_count + 1, int(GameState.prestige_count * EconomyDB.PRESTIGE_BONUS_PER_LEVEL * 100.0)]
	mute_btn.text = "Audio: OFF" if GameState.muted else "Audio: ON"


func _create_world_badge(initial_text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = initial_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94, 1.0))
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.13, 0.82)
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
