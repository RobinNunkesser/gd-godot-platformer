class_name TileMapLoader
extends Node2D

const PlatformerConfig = preload("res://scripts/config.gd")

const TEX_GROUND := preload("res://assets/kenney/terrain_grass_block.png")
const TEX_BRICK := preload("res://assets/kenney/brick_brown.png")
const TEX_QUESTION := preload("res://assets/kenney/block_coin.png")
const TEX_SPENT := preload("res://assets/kenney/block_empty.png")
const TEX_FLAG := preload("res://assets/kenney/flag_green_a.png")

signal coin_collected(col: int, row: int)
signal goal_reached

var level_width_cols: int = 0
var level_height_rows: int = 0
var flagpole_col: int = 198
var question_blocks: Dictionary = {}

func clear() -> void:
	for child in get_children():
		child.queue_free()
	question_blocks.clear()
	level_width_cols = 0
	level_height_rows = 0


func load_level_from_file(path: String) -> bool:
	clear()
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("Could not open level file: " + path)
		return false

	var content := file.get_as_text()
	file.close()

	var raw_lines := content.strip_edges().split("\n")
	var lines: Array[String] = []
	for l in raw_lines:
		var trimmed := l.strip_edges()
		if trimmed.length() > 0:
			lines.append(trimmed)

	level_height_rows = lines.size()
	level_width_cols = 0
	for l in lines:
		if l.length() > level_width_cols:
			level_width_cols = l.length()

	var ts := PlatformerConfig.TILE_SIZE

	for row in range(level_height_rows):
		var line := lines[row]
		for col in range(line.length()):
			var char := line[col]
			var pos := Vector2(col * ts, row * ts)
			_create_tile(char, col, row, pos, ts)

	return true

func _create_tile(char: String, col: int, row: int, pos: Vector2, ts: float) -> void:
	match char:
		"X":
			_create_solid_block(pos, ts, Color("#d97334"), "Ground")
		"S":
			_create_solid_block(pos, ts, Color("#bf4026"), "Brick")
		"?", "Q":
			_create_question_block(pos, ts, col, row)
		"<", ">", "[", "]":
			_create_solid_block(pos, ts, Color("#10b981"), "Pipe")
		"F", "|":
			flagpole_col = col
			_create_flagpole(pos, ts)

func _create_solid_block(pos: Vector2, ts: float, color: Color, name_prefix: String) -> void:
	var body := StaticBody2D.new()
	body.name = name_prefix + "_" + str(pos.x) + "_" + str(pos.y)
	body.position = pos + Vector2(ts / 2.0, ts / 2.0)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(ts, ts)
	shape.shape = rect
	body.add_child(shape)

	var visual := Sprite2D.new()
	visual.texture = TEX_GROUND if name_prefix == "Ground" else TEX_BRICK
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tex_sz := visual.texture.get_size()
	visual.scale = Vector2(ts / maxf(1.0, tex_sz.x), ts / maxf(1.0, tex_sz.y))
	body.add_child(visual)

	add_child(body)

func _create_question_block(pos: Vector2, ts: float, col: int, row: int) -> void:
	var body := StaticBody2D.new()
	body.name = "QuestionBlock_" + str(col) + "_" + str(row)
	body.position = pos + Vector2(ts / 2.0, ts / 2.0)
	body.add_to_group("question_blocks")
	body.set_meta("col", col)
	body.set_meta("row", row)
	body.set_meta("hit", false)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(ts, ts)
	shape.shape = rect
	body.add_child(shape)

	var visual := Sprite2D.new()
	visual.name = "Visual"
	visual.texture = TEX_QUESTION
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tex_sz := visual.texture.get_size()
	visual.scale = Vector2(ts / maxf(1.0, tex_sz.x), ts / maxf(1.0, tex_sz.y))
	body.add_child(visual)

	question_blocks[Vector2i(col, row)] = body
	add_child(body)

func _create_flagpole(pos: Vector2, ts: float) -> void:
	var area := Area2D.new()
	area.name = "GoalFlag"
	area.position = pos + Vector2(ts / 2.0, ts / 2.0)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(ts * 0.4, ts)
	shape.shape = rect
	area.add_child(shape)

	var visual := Sprite2D.new()
	visual.texture = TEX_FLAG
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tex_sz := visual.texture.get_size()
	visual.scale = Vector2(ts / maxf(1.0, tex_sz.x), ts / maxf(1.0, tex_sz.y))
	area.add_child(visual)

	area.body_entered.connect(_on_flag_body_entered)
	add_child(area)

func _on_flag_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		goal_reached.emit()

func hit_block(block: StaticBody2D) -> void:
	if not block or block.get_meta("hit", false):
		return

	block.set_meta("hit", true)
	var col: int = block.get_meta("col", -1)
	var row: int = block.get_meta("row", -1)

	var visual_node := block.get_node_or_null("Visual")
	if visual_node is Sprite2D:
		(visual_node as Sprite2D).texture = TEX_SPENT
	elif visual_node is ColorRect:
		(visual_node as ColorRect).color = Color("#64748b")

	# Sanfte Bounce-Animation
	var tween := create_tween()
	var orig_y := block.position.y
	tween.tween_property(block, "position:y", orig_y - 10.0, 0.08)
	tween.tween_property(block, "position:y", orig_y, 0.08)

	coin_collected.emit(col, row)
