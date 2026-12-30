extends PanelContainer

## Achievement Panel (Fase D): displays all 12 achievements with live progress bars,
## claimable-first sorting, and free Cash + XP + Gems rewards.

signal close_requested()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var summary_label: Label = $VBox/Header/SummaryLabel
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_warm_drawer())
	UiTheme.style_button(close_btn, Color("#64748b"))
	close_btn.pressed.connect(func() -> void: close_requested.emit())

	EventBus.achievement_unlocked.connect(func(_id: StringName) -> void:
		if visible:
			_rebuild()
	)
	EventBus.achievement_claimed.connect(func(_id: StringName) -> void:
		if visible:
			_rebuild()
	)
	EventBus.state_loaded.connect(func() -> void:
		if visible:
			_rebuild()
	)
	_rebuild()


func refresh() -> void:
	_rebuild()


func _rebuild() -> void:
	for child in list_box.get_children():
		child.queue_free()

	var claimed_total: int = AchievementManager.claimed_ids.size()
	var claimable: int = AchievementManager.count_claimable()
	summary_label.text = "Prestasi: %d / %d selesai" % [claimed_total, EconomyDB.ACHIEVEMENT_ORDER.size()] + (" • %d siap diklaim!" % claimable if claimable > 0 else "")

	# Sort: claimable first, then active/locked, then claimed
	var ordered: Array[StringName] = []
	for id: StringName in EconomyDB.ACHIEVEMENT_ORDER:
		if AchievementManager.is_unlocked(id) and not AchievementManager.is_claimed(id):
			ordered.append(id)
	for id: StringName in EconomyDB.ACHIEVEMENT_ORDER:
		if not AchievementManager.is_unlocked(id):
			ordered.append(id)
	for id: StringName in EconomyDB.ACHIEVEMENT_ORDER:
		if AchievementManager.is_claimed(id):
			ordered.append(id)

	for ach_id: StringName in ordered:
		var info: Dictionary = EconomyDB.ACHIEVEMENTS.get(ach_id, {})
		var metric: StringName = StringName(String(info.get("metric", "")))
		var target: int = maxi(1, int(info.get("target", 1)))
		var cur: int = AchievementManager.get_metric_value(metric)
		var is_unlocked: bool = AchievementManager.is_unlocked(ach_id)
		var is_claimed: bool = AchievementManager.is_claimed(ach_id)
		var is_claimable: bool = is_unlocked and not is_claimed

		var border_col: Color = Color("#eab308") if is_claimable else (Color("#16a34a") if is_claimed else Color("#c8a97e"))
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(204, 134)
		card.add_theme_stylebox_override("panel", UiTheme.card_cream(border_col, 3 if is_claimable else 2, 12))
		if is_claimed:
			card.modulate = Color(0.86, 0.92, 0.86, 0.92)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var title: Label = Label.new()
		title.text = String(info.get("name", ach_id))
		title.add_theme_font_size_override("font_size", 12)
		title.add_theme_color_override("font_color", Color("#2b1e14"))
		title.clip_text = true
		vb.add_child(title)

		var desc: Label = Label.new()
		desc.text = String(info.get("desc", ""))
		desc.add_theme_font_size_override("font_size", 10)
		desc.add_theme_color_override("font_color", Color("#5c4430"))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		vb.add_child(desc)

		var bar: ProgressBar = ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.value = clampf((float(cur) / float(target)) * 100.0, 0.0, 100.0)
		UiTheme.style_progress(bar, Color("#16a34a") if is_unlocked else Color("#3b82f6"))
		vb.add_child(bar)

		var prog_lbl: Label = Label.new()
		prog_lbl.text = "%d / %d  •  +$%d +%dXP +%dG" % [mini(cur, target), target, int(info.get("cash", 0)), int(info.get("xp", 0)), int(info.get("gems", 0))]
		prog_lbl.add_theme_font_size_override("font_size", 9)
		prog_lbl.add_theme_color_override("font_color", Color("#334155"))
		prog_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(prog_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 11)
		if is_claimed:
			btn.text = "Selesai"
			btn.disabled = true
			UiTheme.style_button(btn, Color("#16a34a"))
		elif is_claimable:
			btn.text = "Klaim Hadiah!"
			UiTheme.style_button(btn, Color("#eab308"), Color("#1f2937"))
			var tid: StringName = ach_id
			btn.pressed.connect(func() -> void: AchievementManager.claim_achievement(tid))
		else:
			btn.text = "Belum Tercapai"
			btn.disabled = true
			UiTheme.style_button(btn, Color("#94a3b8"))
		vb.add_child(btn)

		list_box.add_child(card)
