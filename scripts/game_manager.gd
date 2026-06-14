extends Node2D

## 贪吃蛇主游戏逻辑
##
## 基于网格的经典贪吃蛇游戏。
## 网格 20×15，每格 40px；方向键/WASD 控制，Enter 重新开始。
## 支持穿墙模式：蛇碰到边界会从对面穿出。
## 使用 ColorRect 节点渲染，兼容性更好。

# ─── 网格常量 ───────────────────────────────────────────────
const CELL_SIZE := 40
const GRID_COLS := 20
const GRID_ROWS := 15
const GRID_LEFT := 40
const GRID_TOP := 100

# ─── 方向枚举 ───────────────────────────────────────────────
enum Direction { UP, DOWN, LEFT, RIGHT }

# ─── 蛇 ─────────────────────────────────────────────────────
var snake: Array[Vector2i] = []
var direction := Direction.RIGHT
var next_direction := Direction.RIGHT
var growing := false

# ─── 食物 ────────────────────────────────────────────────────
var food_pos := Vector2i.ZERO

# ─── 游戏状态 ────────────────────────────────────────────────
var score := 0
var game_running := false
var game_over := false

# ─── 移动计时（_process 累加器驱动，替代 Timer）────────────
var _move_accumulator: float = 0.0
var _move_interval: float = 0.18

# ─── 节点引用 ────────────────────────────────────────────────
@onready var score_label: Label = $CanvasLayer/ScoreLabel
@onready var game_over_label: Label = $CanvasLayer/GameOverLabel
@onready var start_label: Label = $CanvasLayer/StartLabel
w@onready var snake_container: Node2D = $SnakeContainer
@onready var food_sprite: ColorRect = $FoodSprite
@onready var grid_bg: ColorRect = $GridBg


# ═══════════════════════════════════════════════════════════
# 生命周期
# ═══════════════════════════════════════════════════════════

func _ready() -> void:
	_setup_grid()
	_show_start_screen()


# ═══════════════════════════════════════════════════════════
# 网格背景
# ═══════════════════════════════════════════════════════════

func _setup_grid() -> void:
	var w := GRID_COLS * CELL_SIZE
	var h := GRID_ROWS * CELL_SIZE
	# 背景
	grid_bg.position = Vector2(GRID_LEFT - 2, GRID_TOP - 2)
	grid_bg.size = Vector2(w + 4, h + 4)
	grid_bg.color = Color(0.08, 0.18, 0.08)
	# 食物精灵（初始隐藏）
	food_sprite.visible = false


# ═══════════════════════════════════════════════════════════
# 开始 / 重置
# ═══════════════════════════════════════════════════════════

func _show_start_screen() -> void:
	_clear_snake_nodes()
	snake.clear()
	game_running = false
	game_over = false
	_move_accumulator = 0.0
	food_sprite.visible = false
	game_over_label.hide()
	start_label.show()
	score_label.text = "Score: 0"


func new_game() -> void:
	_clear_snake_nodes()
	snake.clear()

	var start_x := GRID_COLS / 2
	var start_y := GRID_ROWS / 2
	for i in range(3):
		snake.append(Vector2i(start_x - i, start_y))

	direction = Direction.RIGHT
	next_direction = Direction.RIGHT
	growing = false

	score = 0
	game_running = true
	game_over = false

	score_label.text = "Score: 0"
	game_over_label.hide()
	start_label.hide()

	_move_interval = 0.18
	_move_accumulator = 0.0
	_redraw_snake()
	_spawn_food()


# ═══════════════════════════════════════════════════════════
# 游戏循环（_process 累加器驱动，不依赖 Timer）
# ═══════════════════════════════════════════════════════════

func _process(delta: float) -> void:
	if not game_running:
		return
	_move_accumulator += delta
	if _move_accumulator >= _move_interval:
		_move_accumulator -= _move_interval
		_move_snake()


# ═══════════════════════════════════════════════════════════
# 输入（_input 事件驱动）
# ═══════════════════════════════════════════════════════════

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.is_pressed() or event.is_echo():
		return

	# 方向键 / WASD
	match event.keycode:
		KEY_UP, KEY_W:
			_handle_dir(Direction.UP)
		KEY_DOWN, KEY_S:
			_handle_dir(Direction.DOWN)
		KEY_LEFT, KEY_A:
			_handle_dir(Direction.LEFT)
		KEY_RIGHT, KEY_D:
			_handle_dir(Direction.RIGHT)

	# Enter / Space（ui_accept）
	if event.is_action("ui_accept"):
		if game_over:
			new_game()
		elif not game_running:
			new_game()


func _handle_dir(new_dir: Direction) -> void:
	if not game_running:
		new_game()
	_set_direction(new_dir)


func _set_direction(new_dir: Direction) -> void:
	# 禁止 180° 掉头
	if (new_dir == Direction.UP and direction != Direction.DOWN) or \
	   (new_dir == Direction.DOWN and direction != Direction.UP) or \
	   (new_dir == Direction.LEFT and direction != Direction.RIGHT) or \
	   (new_dir == Direction.RIGHT and direction != Direction.LEFT):
		next_direction = new_dir


func _move_snake() -> void:
	direction = next_direction
	var head: Vector2i = snake[0]
	var new_head: Vector2i

	match direction:
		Direction.UP:
			new_head = Vector2i(head.x, head.y - 1)
		Direction.DOWN:
			new_head = Vector2i(head.x, head.y + 1)
		Direction.LEFT:
			new_head = Vector2i(head.x - 1, head.y)
		Direction.RIGHT:
			new_head = Vector2i(head.x + 1, head.y)

	# 穿墙：超出边界时从对面穿出
	if new_head.x < 0:
		new_head.x = GRID_COLS - 1
	elif new_head.x >= GRID_COLS:
		new_head.x = 0
	if new_head.y < 0:
		new_head.y = GRID_ROWS - 1
	elif new_head.y >= GRID_ROWS:
		new_head.y = 0

	# 自身碰撞
	for i in range(snake.size()):
		if snake[i] == new_head:
			_game_over()
			return

	# 移动
	snake.push_front(new_head)

	if new_head == food_pos:
		score += 1
		score_label.text = "Score: " + str(score)
		_spawn_food()
		if score % 5 == 0:
			_move_interval = max(0.05, _move_interval - 0.02)
	else:
		snake.pop_back()

	_redraw_snake()


# ═══════════════════════════════════════════════════════════
# 食物
# ═══════════════════════════════════════════════════════════

func _spawn_food() -> void:
	if snake.size() >= GRID_COLS * GRID_ROWS:
		food_sprite.visible = false
		return

	while true:
		var pos := Vector2i(randi() % GRID_COLS, randi() % GRID_ROWS)
		if pos not in snake:
			food_pos = pos
			food_sprite.position = Vector2(GRID_LEFT + pos.x * CELL_SIZE, GRID_TOP + pos.y * CELL_SIZE)
			food_sprite.size = Vector2(CELL_SIZE, CELL_SIZE)
			food_sprite.color = Color.RED
			food_sprite.visible = true
			return


# ═══════════════════════════════════════════════════════════
# 渲染蛇（用 ColorRect 节点）
# ═══════════════════════════════════════════════════════════

func _clear_snake_nodes() -> void:
	for child in snake_container.get_children():
		child.queue_free()


func _redraw_snake() -> void:
	_clear_snake_nodes()

	for i in range(snake.size()):
		var seg := snake[i]
		var rect := ColorRect.new()
		rect.position = Vector2(GRID_LEFT + seg.x * CELL_SIZE, GRID_TOP + seg.y * CELL_SIZE)
		rect.size = Vector2(CELL_SIZE, CELL_SIZE)

		if i == 0:
			# 蛇头
			rect.color = Color(0.05, 0.85, 0.05)
			snake_container.add_child(rect)
			_draw_eyes(seg)
		else:
			var t := float(i) / snake.size()
			var g := lerpf(0.6, 0.35, t)
			rect.color = Color(0.1, g, 0.1)
			snake_container.add_child(rect)


func _draw_eyes(seg: Vector2i) -> void:
	var cx := GRID_LEFT + seg.x * CELL_SIZE
	var cy := GRID_TOP + seg.y * CELL_SIZE
	var eye_size := 6
	var eye := ColorRect.new()
	eye.size = Vector2(eye_size, eye_size)
	eye.color = Color.WHITE

	match direction:
		Direction.UP:
			eye.position = Vector2(cx + 7, cy + 7)
			snake_container.add_child(eye)
			var e2 := eye.duplicate()
			e2.position = Vector2(cx + 27, cy + 7)
			snake_container.add_child(e2)
		Direction.DOWN:
			eye.position = Vector2(cx + 7, cy + 27)
			snake_container.add_child(eye)
			var e2 := eye.duplicate()
			e2.position = Vector2(cx + 27, cy + 27)
			snake_container.add_child(e2)
		Direction.LEFT:
			eye.position = Vector2(cx + 7, cy + 7)
			snake_container.add_child(eye)
			var e2 := eye.duplicate()
			e2.position = Vector2(cx + 7, cy + 27)
			snake_container.add_child(e2)
		Direction.RIGHT:
			eye.position = Vector2(cx + 27, cy + 7)
			snake_container.add_child(eye)
			var e2 := eye.duplicate()
			e2.position = Vector2(cx + 27, cy + 27)
			snake_container.add_child(e2)


# ═══════════════════════════════════════════════════════════
# 游戏结束
# ═══════════════════════════════════════════════════════════

func _game_over() -> void:
	game_running = false
	game_over = true
	game_over_label.text = "游戏结束\n得分: %d\n按 ENTER 重新开始" % score
	game_over_label.show()
