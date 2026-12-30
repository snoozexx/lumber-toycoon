extends Control

## PRD 4.2 "Welcome Back!" Offline Reward Modal.
## Calculates & grants idle revenue only when player clicks "Klaim Reward".

signal claimed(cash_amount: int)

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var card: PanelContainer = $Center/Card
@onready var cash_label: Label = $Center/Card/VBox/CashLabel
@onready var wood_value: Label = $Center/Card/VBox/StatsBox/WoodRow/Value
@onready var time_value: Label = $Center/Card/VBox/StatsBox/TimeRow/Value
@onready var cap_note: Label = $Center/Card/VBox/CapNote
@onready var claim_btn: Button = $Center/Card/VBox/ClaimBtn

var _pending_cash: int = 0


func _ready() -> void:
	visible = false
	card.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#2563eb"), 3, 18))
	UiTheme.style_button(claim_btn, Color("#2563eb"))
	claim_btn.pressed.connect(_on_claim_pressed)


func show_reward(summary: Dictionary) -> void:
	_pending_cash = int(summary.get("cash", 0))
	var wood: int = int(summary.get("wood_produced", 0))
	var secs: int = int(summary.get("seconds", 0))
	var capped: bool = bool(summary.get("capped_by_warehouse", false))
	if _pending_cash <= 0 or secs < 30:
		return

	cash_label.text = "+$%d" % _pending_cash
	wood_value.text = "+%d" % wood
	time_value.text = _format_duration(secs)
	cap_note.visible = capped
	visible = true


func _on_claim_pressed() -> void:
	if _pending_cash > 0:
		var amount: int = _pending_cash
		_pending_cash = 0
		GameState.earn_cash(amount)
		EventBus.play_sfx.emit(&"coin")
		EventBus.toast_requested.emit("Reward offline diklaim: +$%d" % amount, Color("#4ade80"))
		claimed.emit(amount)
	visible = false


func _format_duration(total_seconds: int) -> String:
	var hrs: int = int(floor(float(total_seconds) / 3600.0))
	var mins: int = int(floor(float(total_seconds % 3600) / 60.0))
	var secs: int = total_seconds % 60
	if hrs > 0:
		return "%d jam %d mnt" % [hrs, mins]
	if mins > 0:
		return "%d menit" % mins
	return "%d detik" % secs
