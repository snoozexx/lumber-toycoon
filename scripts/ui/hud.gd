extends CanvasLayer

## Top HUD bar + toast feedback for Lumber Toycoon.

@onready var cash_label: Label = $TopBar/HBox/CashLabel
@onready var rep_label: Label = $TopBar/HBox/RepLabel
@onready var wood_label: Label = $TopBar/HBox/WoodLabel
@onready var log_label: Label = $TopBar/HBox/StockBox/LogLabel
@onready var debarked_label: Label = $TopBar/HBox/StockBox/DebarkedLabel
@onready var plank_label: Label = $TopBar/HBox/StockBox/PlankLabel
@onready var smooth_label: Label = $TopBar/HBox/StockBox/SmoothLabel
@onready var bark_label: Label = $TopBar/HBox/StockBox/BarkLabel
@onready var sawdust_label: Label = $TopBar/HBox/StockBox/SawdustLabel
@onready var mdf_label: Label = $TopBar/HBox/StockBox/MdfLabel
@onready var eco_label: Label = $TopBar/HBox/EcoLabel
@onready var boost_label: Label = $TopBar/HBox/BoostLabel
@onready var toast_panel: PanelContainer = $ToastPanel
@onready var toast_label: Label = $ToastPanel/ToastLabel

var _toast_tween: Tween = null


func _ready() -> void:
	toast_panel.visible = false

	EventBus.cash_changed.connect(func(_v: int) -> void: _refresh_all())
	EventBus.reputation_changed.connect(func(_v: int) -> void: _refresh_all())
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _refresh_all())
	EventBus.active_wood_tier_changed.connect(func(_t: StringName) -> void: _refresh_all())
	EventBus.eco_status_changed.connect(func(_r: float, _cert: bool) -> void: _refresh_all())
	EventBus.boiler_boost_changed.connect(_on_boiler_changed)
	EventBus.toast_requested.connect(_show_toast)
	EventBus.state_loaded.connect(_refresh_all)

	_refresh_all()


func _refresh_all() -> void:
	cash_label.text = "$%d" % GameState.cash
	rep_label.text = "★ %d" % GameState.reputation

	var tier_info: Dictionary = EconomyDB.WOOD_TIERS.get(GameState.active_wood_tier, EconomyDB.WOOD_TIERS[&"pine"])
	wood_label.text = "Zona: %s" % String(tier_info.get("name", "Pinus"))

	log_label.text = "Log %d" % GameState.get_item_count(&"raw_log")
	debarked_label.text = "Kupas %d" % GameState.get_item_count(&"debarked_log")
	plank_label.text = "Papan %d" % GameState.get_item_count(&"rough_plank")
	smooth_label.text = "Halus %d" % GameState.get_item_count(&"smooth_plank")
	bark_label.text = "Kulit %d" % GameState.get_item_count(&"bark")
	sawdust_label.text = "Serbuk %d" % GameState.get_item_count(&"sawdust")
	mdf_label.text = "MDF %d" % GameState.get_item_count(&"mdf")

	var eco_pct: int = int(round(GameState.eco_ratio * 100.0))
	if GameState.eco_certified:
		eco_label.text = "ECO %d%% (+20%%)" % eco_pct
		eco_label.modulate = Color("#4ade80")
	else:
		eco_label.text = "ECO %d%%" % eco_pct
		eco_label.modulate = Color("#fbbf24")


func _on_boiler_changed(active: bool, remaining: float, _duration: float) -> void:
	if active:
		boost_label.text = "STEAM +25% (%.0fs)" % remaining
		boost_label.modulate = Color("#fb923c")
	else:
		boost_label.text = "Boiler: Siap"
		boost_label.modulate = Color(0.75, 0.72, 0.68, 0.9)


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
