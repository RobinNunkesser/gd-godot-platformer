class_name MainScene
extends Node2D

const PlatformerConfig = preload("res://scripts/config.gd")
const PlatformerStateManager = preload("res://scripts/state_manager.gd")
const TileMapLoader = preload("res://scripts/tilemap_loader.gd")
const PlatformerPlayer = preload("res://scripts/player.gd")

const ArcadeNav = preload("res://addons/arcade_ui/arcade_nav.gd")
const ArcadeMenuShell = preload("res://addons/arcade_ui/arcade_menu_shell.gd")
const ArcadeNameModal = preload("res://addons/arcade_ui/arcade_name_modal.gd")
const ArcadePauseOverlay = preload("res://addons/arcade_ui/arcade_pause_overlay.gd")
const ArcadeMatchOverOverlay = preload("res://addons/arcade_ui/arcade_match_over_overlay.gd")
const ArcadeRankings = preload("res://addons/arcade_ui/arcade_rankings.gd")
const ArcadeTouchOverlay = preload("res://addons/arcade_ui/arcade_touch_overlay.gd")

@onready var tilemap_loader: TileMapLoader = $TileMapLoader
@onready var player: PlatformerPlayer = $Player
@onready var camera: Camera2D = $Camera2D

# UI
@onready var lbl_score: Label = $CanvasLayer/HUD/ScoreContainer/ScoreValue
@onready var lbl_coins: Label = $CanvasLayer/HUD/CoinsContainer/CoinsValue
@onready var lbl_highscore: Label = $CanvasLayer/HUD/TopContainer/TopValue

@onready var overlay_start: Control = $CanvasLayer/StartOverlay
@onready var overlay_pause: Control = $CanvasLayer/PauseOverlay
@onready var overlay_gameover: Control = $CanvasLayer/GameOverOverlay
@onready var overlay_victory: Control = $CanvasLayer/VictoryOverlay

@onready var gameover_score: Label = $CanvasLayer/GameOverOverlay/Card/ScoreLabel
@onready var lbl_world: Label = $CanvasLayer/HUD/WorldContainer/Label2
@onready var victory_title: Label = $CanvasLayer/VictoryOverlay/Card/Title
@onready var victory_btn: Button = $CanvasLayer/VictoryOverlay/Card/RestartButton

const LEVELS: Array[String] = [
	"res://levels/level-1.txt",
	"res://levels/level-2.txt",
	"res://levels/level-3.txt",
	"res://levels/level-4.txt",
	"res://levels/level-5.txt",
]
var current_level_index: int = 0

var state_manager: PlatformerStateManager

var player_name: String = "PLAYER 1"
var last_end_was_victory: bool = false
var ui_canvas: CanvasLayer
var ui_shell: ArcadeMenuShell
var ui_lvl_btn: Button
var ui_name_btn: Button
var ui_lb_btn: Button
var ui_lb_label: Label
var ui_pause: ArcadePauseOverlay
var ui_match_over: ArcadeMatchOverOverlay
var ui_name_modal: ArcadeNameModal
var ui_touch: ArcadeTouchOverlay
var arcade_lb: ArcadeRankings
var rankings_eternal := false
var recorded_score := 0
var recorded_coins := 0

func _ready() -> void:
	state_manager = PlatformerStateManager.new()
	state_manager.score_changed.connect(_on_score_changed)
	state_manager.coins_changed.connect(_on_coins_changed)
	state_manager.state_changed.connect(_on_state_changed)

	tilemap_loader.coin_collected.connect(_on_coin_collected)
	tilemap_loader.goal_reached.connect(_on_goal_reached)
	player.block_hit_from_below.connect(_on_block_hit)

	load_level(0)
	camera.enabled = true
	camera.make_current()
	_bind_ui_buttons()
	_update_hud()
	_setup_arcade_ui()
	_enter_lobby()

func load_level(index: int) -> void:
	current_level_index = clamp(index, 0, LEVELS.size() - 1)
	var path: String = LEVELS[current_level_index]
	tilemap_loader.load_level_from_file(path)
	player.reset_position()
	camera.position.x = PlatformerConfig.START_X + 120.0
	camera.position.y = 360.0
	_update_hud()

func _bind_ui_buttons() -> void:
	$CanvasLayer/StartOverlay/Card/StartButton.pressed.connect(start_game)
	$CanvasLayer/PauseOverlay/Card/ResumeButton.pressed.connect(toggle_pause)
	$CanvasLayer/GameOverOverlay/Card/RestartButton.pressed.connect(restart_game)
	victory_btn.pressed.connect(on_victory_action)

func _process(delta: float) -> void:
	if state_manager.current_state == PlatformerStateManager.State.READY:
		if Input.is_action_just_pressed("jump") or Input.is_key_pressed(KEY_ENTER):
			start_game()

	if Input.is_action_just_pressed("pause"):
		toggle_pause()
	if Input.is_action_just_pressed("restart"):
		restart_game()

	if state_manager.current_state == PlatformerStateManager.State.PLAYING:
		var in_left := Input.is_action_pressed("move_left")
		var in_right := Input.is_action_pressed("move_right")
		var in_jump_pressed := Input.is_action_just_pressed("jump")
		var in_jump_held := Input.is_action_pressed("jump")

		player.update_kinematics(delta, in_left, in_right, in_jump_pressed, in_jump_held)

		# Fortschrittspunkte (Distanz nach rechts)
		var dist_score := int(player.position.x / 10.0)
		state_manager.add_progress_distance(dist_score)

		# Absturz in Abgrund prüfen
		if player.position.y > PlatformerConfig.DEATH_Y:
			state_manager.fall()

		# Kamera-Nachführung (sanftes Lerp)
		var target_cam_x := player.position.x + 120.0
		camera.position.x = lerp(camera.position.x, target_cam_x, 6.0 * delta)
		camera.position.y = 360.0 # Vertikal mittig stabilisiert

func start_game() -> void:
	_hide_all_overlays()
	state_manager.start()

func toggle_pause() -> void:
	state_manager.toggle_pause()

func restart_game() -> void:
	_hide_all_overlays()
	load_level(current_level_index)
	state_manager.reset()
	state_manager.start()

func on_victory_action() -> void:
	if current_level_index < LEVELS.size() - 1:
		current_level_index += 1
		load_level(current_level_index)
		_hide_all_overlays()
		state_manager.start()
	else:
		current_level_index = 0
		load_level(current_level_index)
		restart_game()

func _on_block_hit(block: StaticBody2D) -> void:
	tilemap_loader.hit_block(block)

func _on_coin_collected(_col: int, _row: int) -> void:
	state_manager.add_coin()

func _on_goal_reached() -> void:
	state_manager.win()

func _on_score_changed(_score: int) -> void:
	_update_hud()

func _on_coins_changed(_coins: int) -> void:
	_update_hud()

func _on_state_changed(new_state: String) -> void:
	match new_state:
		"PLAYING":
			_hide_all_overlays()
			if ui_shell: ui_shell.visible = false
			if ui_match_over: ui_match_over.visible = false
			if ui_touch: ui_touch.set_gameplay_active(true)
		"PAUSED":
			_hide_all_overlays()
			if ui_touch: ui_touch.set_gameplay_active(false)
			if ui_pause: ui_pause.open()
		"FALLEN":
			_hide_all_overlays()
			last_end_was_victory = false
			if ui_touch: ui_touch.set_gameplay_active(false)
			if arcade_lb:
				_record_level_result(false)
				_refresh_lb()
			if ui_match_over:
				ui_match_over.open("💀 GAME OVER 💀", "Score: %d" % state_manager.score, "▶ NEUSTART")
		"VICTORY":
			_hide_all_overlays()
			last_end_was_victory = true
			if ui_touch: ui_touch.set_gameplay_active(false)
			if arcade_lb:
				_record_level_result(true)
				_refresh_lb()
			var next_lbl := "▶ NÄCHSTES LEVEL" if current_level_index < LEVELS.size() - 1 else "▶ NEUSTART"
			if ui_match_over:
				ui_match_over.open("🏆 LEVEL %d GESCHAFFT! 🏆" % (current_level_index + 1), "Score: %d" % state_manager.score, next_lbl)
		"READY":
			recorded_score = 0
			recorded_coins = 0
			_enter_lobby()

func _record_level_result(won: bool) -> void:
	arcade_lb.record_result(player_name, {
		"score": state_manager.score - recorded_score,
		"coins": state_manager.coins - recorded_coins,
		"wins": int(won),
	})
	recorded_score = state_manager.score
	recorded_coins = state_manager.coins

func _setup_arcade_ui() -> void:
	ui_canvas = CanvasLayer.new()
	ui_canvas.layer = 30
	add_child(ui_canvas)

	arcade_lb = ArcadeRankings.new("platformer_2d")

	ui_shell = ArcadeMenuShell.new("RETRO PLATFORMER")
	ui_shell.set_singleplayer_mode(true, "LEVEL", "SPIELER", "HIGHSCORES")
	ui_shell.apply_theme_preset(ArcadeTheme.Preset.RETRO_GOLD)
	ui_canvas.add_child(ui_shell)
	ui_shell.start_requested.connect(start_game)

	ui_lvl_btn = Button.new()
	ui_lvl_btn.custom_minimum_size = Vector2(420, 48)
	ui_lvl_btn.pressed.connect(func():
		load_level((current_level_index + 1) % LEVELS.size())
		_update_arena_ui()
		_update_summary()
	)
	ui_shell.arena_box.add_child(ui_lvl_btn)
	ui_shell.wire_subpage_focus(ArcadeMenuShell.Page.ARENA, [ui_lvl_btn])

	ui_name_btn = Button.new()
	ui_name_btn.custom_minimum_size = Vector2(420, 48)
	ui_name_btn.pressed.connect(func(): ui_name_modal.open(0, player_name))
	ui_shell.match_box.add_child(ui_name_btn)
	ui_shell.wire_subpage_focus(ArcadeMenuShell.Page.MATCH, [ui_name_btn])

	var lb_row := HBoxContainer.new()
	lb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lb_row.add_theme_constant_override("separation", 12)
	ui_shell.extra_box.add_child(lb_row)
	ui_lb_btn = Button.new()
	ui_lb_btn.text = "ANSICHT: HIGHSCORES"
	ui_lb_btn.custom_minimum_size = Vector2(180, 40)
	ui_lb_btn.pressed.connect(func():
		rankings_eternal = not rankings_eternal
		_refresh_lb()
	)
	lb_row.add_child(ui_lb_btn)
	var lb_reset := Button.new()
	lb_reset.text = "RESET"
	lb_reset.custom_minimum_size = Vector2(150, 40)
	lb_reset.pressed.connect(func():
		arcade_lb.reset_all()
		_refresh_lb()
	)
	lb_row.add_child(lb_reset)
	ui_lb_label = Label.new()
	ui_lb_label.custom_minimum_size = Vector2(540, 160)
	ui_lb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_shell.extra_box.add_child(ui_lb_label)
	ArcadeNav.wire_row_focus([ui_lb_btn, lb_reset], true)
	ui_shell.wire_subpage_focus(ArcadeMenuShell.Page.EXTRA, [ui_lb_btn])

	ui_pause = ArcadePauseOverlay.new()
	ui_canvas.add_child(ui_pause)
	ui_pause.resumed.connect(toggle_pause)
	ui_pause.restarted.connect(restart_game)
	ui_pause.returned_to_lobby.connect(func():
		state_manager.reset()
		_enter_lobby()
	)

	ui_match_over = ArcadeMatchOverOverlay.new()
	ui_canvas.add_child(ui_match_over)
	ui_match_over.rematch_pressed.connect(func():
		if last_end_was_victory:
			on_victory_action()
		else:
			restart_game()
	)
	ui_match_over.lobby_pressed.connect(func():
		state_manager.reset()
		_enter_lobby()
	)

	ui_name_modal = ArcadeNameModal.new()
	ui_canvas.add_child(ui_name_modal)
	ui_name_modal.name_confirmed.connect(func(_s: int, new_name: String):
		player_name = new_name
		_update_match_ui()
		_update_summary()
	)

	ui_touch = ArcadeTouchOverlay.new()
	ui_canvas.add_child(ui_touch)
	ui_touch.set_gameplay_active(false)

	_update_arena_ui()
	_update_match_ui()
	_refresh_lb()
	_update_summary()

func _update_arena_ui() -> void:
	if ui_lvl_btn:
		ui_lvl_btn.text = "LEVEL: 1-%d / %d" % [current_level_index + 1, LEVELS.size()]

func _update_match_ui() -> void:
	if ui_name_btn:
		ui_name_btn.text = "SPIELERNAME: %s (ÄNDERN)" % player_name

func _update_summary() -> void:
	if ui_shell:
		ui_shell.set_summary("%s | Level 1-%d" % [player_name, current_level_index + 1])

func _refresh_lb() -> void:
	if ui_shell and arcade_lb:
		ui_lb_btn.text = "ANSICHT: EWIG" if rankings_eternal else "ANSICHT: HIGHSCORES"
		var lb_box := ui_shell.extra_box.find_child("LbBox", true, false) as VBoxContainer
		if lb_box == null:
			var lb_scroll := ScrollContainer.new()
			lb_scroll.custom_minimum_size = Vector2(680, 220)
			lb_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			lb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ui_shell.extra_box.add_child(lb_scroll)
			lb_box = VBoxContainer.new()
			lb_box.name = "LbBox"
			lb_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lb_box.add_theme_constant_override("separation", 6)
			lb_scroll.add_child(lb_box)
		if ui_lb_label:
			ui_lb_label.visible = false
		arcade_lb.populate_view(lb_box, "score", {"score": "PUNKTE", "coins": "MÜNZEN", "wins": "LEVEL"}, rankings_eternal, -1)

func _enter_lobby() -> void:
	_hide_all_overlays()
	if ui_match_over: ui_match_over.visible = false
	if ui_touch: ui_touch.set_gameplay_active(false)
	if ui_shell:
		ui_shell.visible = true
		ui_shell.show_page(ArcadeMenuShell.Page.MAIN)

func _update_hud() -> void:
	if lbl_score:
		lbl_score.text = "%06d" % state_manager.score
	if lbl_coins:
		lbl_coins.text = "×%02d" % state_manager.coins
	if lbl_highscore:
		lbl_highscore.text = "%06d" % state_manager.highscore
	if lbl_world:
		lbl_world.text = "1-%d" % (current_level_index + 1)

func _hide_all_overlays() -> void:
	overlay_start.visible = false
	overlay_pause.visible = false
	overlay_gameover.visible = false
	overlay_victory.visible = false

func _show_overlay(overlay: Control) -> void:
	_hide_all_overlays()
	overlay.visible = true
