extends Control

## Non-blocking 7-step FTUE Guided Tutorial Overlay (PRD PDF Hal. 3).
## Grants a one-time starter bonus (+$100 & +5 Gem) upon completion.

signal finished()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

const STEPS: Array[Dictionary] = [
	{
		"title": "1/7 • Selamat Datang!",
		"body": "Pabrik Lumber Toycoon kamu sudah berjalan! Lihat Logger 3D di hutan yang langsung menebang pohon secara otomatis."
	},
	{
		"title": "2/7 • Bangun Pabrik Bertahap",
		"body": "Di awal, truk menjual kayu mentah langsung dari hutan. Klik lahan konstruksi atau menu Produksi untuk membangun Debarker → Sawmill → Planer → Workshop satu per satu!"
	},
	{
		"title": "3/7 • Upgrade & Boost Mesin",
		"body": "Setelah mesin dibangun, klik mesin 3D atau buka menu Produksi untuk melihat kecepatan /menit, menaikkan level, atau mengaktifkan Boost 2×!"
	},
	{
		"title": "4/7 • Penjualan & Uang",
		"body": "Truk di Loading Dock otomatis mengangkut produk jadi untuk menghasilkan Cash ($), XP Level, dan membuka Era baru."
	},
	{
		"title": "5/7 • Pesanan Pelanggan",
		"body": "Buka tab Pesanan untuk klaim kontrak berhadiah Cash + XP + Gem. Gunakan tombol Ganti jika ingin order baru."
	},
	{
		"title": "6/7 • Kapasitas Gudang",
		"body": "Pantau tab Gudang agar mesin tidak berhenti karena penuh (! PENUH). Jual stok atau tambah slot kapasitas kapan saja."
	},
	{
		"title": "7/7 • Tim, Manager & Prestasi",
		"body": "Rekrut 5 peran Pekerja & kartu Manager di tab Tim, lalu klaim hadiah gratis di Prestasi! Ambil bonus pemulamu sekarang."
	}
]

const DONE_STEP: int = 99

@onready var card: PanelContainer = $Card
@onready var title_label: Label = $Card/VBox/TitleLabel
@onready var body_label: Label = $Card/VBox/BodyLabel
@onready var skip_btn: Button = $Card/VBox/Buttons/SkipBtn
@onready var next_btn: Button = $Card/VBox/Buttons/NextBtn

var _index: int = 0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#2563eb"), 3, 14))
	UiTheme.style_button(skip_btn, Color("#64748b"))
	skip_btn.pressed.connect(_skip_tutorial)
	next_btn.pressed.connect(_advance_step)


func start_if_needed(force: bool = false) -> void:
	if not force and GameState.tutorial_step >= DONE_STEP:
		visible = false
		return
	_index = clampi(0 if force else GameState.tutorial_step, 0, STEPS.size() - 1)
	GameState.tutorial_step = _index
	_render_step()
	visible = true


func _render_step() -> void:
	var st: Dictionary = STEPS[_index]
	title_label.text = String(st["title"])
	body_label.text = String(st["body"])
	if _index >= STEPS.size() - 1:
		next_btn.text = "Selesai (+$100 & +5 Gem)"
		UiTheme.style_button(next_btn, Color("#16a34a"))
	else:
		next_btn.text = "Lanjut"
		UiTheme.style_button(next_btn, Color("#2563eb"))


func _advance_step() -> void:
	EventBus.play_sfx.emit(&"click")
	if _index < STEPS.size() - 1:
		_index += 1
		GameState.tutorial_step = _index
		EventBus.tutorial_step_changed.emit(_index)
		_render_step()
		SaveManager.save_game()
		return

	# Complete tutorial — award starter bonus once
	var first_completion: bool = GameState.tutorial_step < DONE_STEP
	GameState.tutorial_step = DONE_STEP
	EventBus.tutorial_step_changed.emit(DONE_STEP)
	if first_completion:
		GameState.earn_cash(100)
		GameState.add_gems(5)
		EventBus.play_sfx.emit(&"achievement")
		EventBus.toast_requested.emit("Tutorial selesai! Bonus +$100 & +5 Gem!", Color("#4ade80"))
	SaveManager.save_game()
	visible = false
	finished.emit()


func _skip_tutorial() -> void:
	GameState.tutorial_step = DONE_STEP
	EventBus.tutorial_step_changed.emit(DONE_STEP)
	SaveManager.save_game()
	visible = false
	finished.emit()
