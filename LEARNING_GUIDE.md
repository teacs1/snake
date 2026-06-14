# 学习指南 — 从 Java 到 Godot（贪吃蛇项目）

这个贪吃蛇项目虽然小，但覆盖了 Godot 开发中你会反复遇到的几个核心模式。
你有两年 Java 经验，下面从你的已知知识出发，带你理解每个部分。

---

## 一、场景文件 `.tscn` 怎么读

`main.tscn` 描述的是游戏世界的节点树，相当于 Java 的"对象图"：

```
Main (Node2D)               ← 根节点，挂载 game_manager.gd 脚本
├─ GridBg (ColorRect)       ← 深绿色背景方块
├─ SnakeContainer (Node2D)  ← 蛇身体的容器（运行时动态加子节点）
├─ FoodSprite (ColorRect)   ← 红色苹果
└─ CanvasLayer (CanvasLayer) ← 浮动层（不受相机缩放影响）
   ├─ TitleLabel            ← 标题文字 "贪吃蛇 Snake"
   ├─ ScoreLabel            ← 分数（字号 22）
   ├─ StartLabel            ← "按方向键 / WASD 开始游戏"
   └─ GameOverLabel         ← "游戏结束"（默认隐藏，居中锚点）
```

**关键理解：** 在 Godot 里，你**先搭场景树，再写脚本**。像 Java 里你先画类图再写代码，这里你先放节点再挂脚本。

每个 `[node name="X" type="Y" parent="."]` 就是一个对象实例。
`parent="."` 表示它的父节点是根节点，`parent="CanvasLayer"` 表示它是 CanvasLayer 的子节点。

**`CanvasLayer`** 是一个独立渲染层——它的子节点永远在屏幕最前面，不受父节点的位置/旋转/缩放影响。适合放 UI（分数、标题）。

---

## 二、生命周期 — 对照 Java

| 时机 | Java | GDScript |
|---|---|---|
| 对象创建 | `new SnakeGame()` | 场景加载时自动创建 |
| 初始化 | 构造函数 | `_ready()` |
| 每帧更新 | `while(true)` 循环 | `_process(delta)` |
| 输入事件 | `KeyListener` / `onKeyPress` | `_input(event)` |
| 销毁对象 | GC / `obj.close()` | `queue_free()` |

在 `game_manager.gd` 里看这三兄弟：

```gdscript
func _ready():              # 启动时自动调用一次（≈ 构造函数 + main()）
    _setup_grid()
    _show_start_screen()

func _process(delta):       # 每帧自动调用（≈ 游戏主循环）
    if not game_running: return
    _move_accumulator += delta
    if _move_accumulator >= _move_interval:
        _move_snake()

func _input(event):         # 按键时自动调用（≈ 事件监听）
    if not event is InputEventKey: return
    match event.keycode:
        KEY_UP, KEY_W: _handle_dir(Direction.UP)
        ...
```

**注意：** `_ready()` 发生在 `@onready var` 变量赋值之后，所以用 `@onready` 标记的节点引用一定可用。

---

## 三、`_process` 累加器 — 核心设计模式

这个模式是 Godot 游戏中最常用的技巧之一，替代 `Timer` 节点。

```gdscript
var _move_accumulator = 0.0    # 攒时间
var _move_interval = 0.18      # 每 0.18 秒动一次

func _process(delta):
    if not game_running:
        return
    _move_accumulator += delta  # 累加这一帧过去的时间（秒）
    if _move_accumulator >= _move_interval:
        _move_accumulator -= _move_interval  # 消耗掉一个间隔
        _move_snake()           # 蛇移动一格
```

类比 Java：

```java
double accumulator = 0;
double interval = 0.18;

void gameLoop(double deltaTime) {
    if (!gameRunning) return;
    accumulator += deltaTime;
    if (accumulator >= interval) {
        accumulator -= interval;
        moveSnake();
    }
}
```

**为什么这样好：** 不依赖任何外部节点或信号。`_process` 是 Godot 最底层的帧回调，100% 可靠。这也是很多商业 Godot 游戏的实际做法。

**速度递增：** 每吃 5 个苹果，`_move_interval` 减少 0.02 秒，最低到 0.05 秒——游戏越来越快。

---

## 四、`_input` 事件驱动 — 替代轮询

原来的代码每帧去"问"键盘："你按了没？"这叫**轮询**。现在改用**事件驱动**，Godot 会在按键时主动通知你：

```gdscript
func _input(event):
    # 第一步：过滤 — 只关心键盘按键事件
    if not event is InputEventKey:
        return

    # 第二步：再过滤 — 只关心"按下"，不关心"松开"和"长按重复"
    if not event.is_pressed() or event.is_echo():
        return

    # 第三步：匹配 — 按的是哪个键
    match event.keycode:
        KEY_UP, KEY_W:
            _handle_dir(Direction.UP)
        KEY_DOWN, KEY_S:
            _handle_dir(Direction.DOWN)
        KEY_LEFT, KEY_A:
            _handle_dir(Direction.LEFT)
        KEY_RIGHT, KEY_D:
            _handle_dir(Direction.RIGHT)
```

**`match`** 是 GDScript 的 switch，支持多值合并（`KEY_UP, KEY_W` 表示两个键走同一个分支），也支持模式匹配和类型匹配。

**`event.is_echo()`** 过滤掉长按时系统自动重复的按键事件，确保一次物理按键只触发一次游戏操作。

**Enter / Space 处理：** 通过 `event.is_action("ui_accept")` 判断，对应 Input Map 中的 `ui_accept` 动作。无论是游戏结束还是开始画面，按 Enter 都会触发 `new_game()`。

---

## 五、组合优于继承 — Godot 的核心哲学

做 Java 时你可能习惯：

```java
abstract class Entity { int x, y; void draw(); }
class Snake extends Entity { List<Segment> body; }
class Food extends Entity { int score; }
```

Godot 不这样玩。你**用节点拼出物体**：

- "蛇头" = 一个 `ColorRect`（绿色方块）+ 两个小 `ColorRect`（白色眼睛）
- "蛇身" = 多个 `ColorRect`（渐变色方块），塞进 `SnakeContainer` 下
- "苹果" = 一个 `ColorRect`（红色方块）

**不是"蛇是一个类"，而是"蛇是一组 ColorRect 节点的集合"。"苹果是一个类"也不对，苹果就只是一个 ColorRect 节点，改了颜色和位置。**

这就是 **场景组合（Scene Composition）** — 用节点搭建万物，而不是用类继承。

### 节点树 vs 对象图

```
Java:  SnakeGame 类
        ├── Snake 对象（含 body: ArrayList<Point>）
        └── Food 对象（含 position: Point）

Godot: Main (Node2D)
         ├── SnakeContainer (Node2D)
         │    ├── ColorRect（蛇头）
         │    ├── ColorRect（蛇身1）  ← 运行时动态创建
         │    ├── ColorRect（蛇身2）
         │    └── ...
         └── FoodSprite (ColorRect)
```

---

## 六、`@onready` 与变量初始化时机

这是一个 Java 开发者容易踩的坑：

```gdscript
# ❌ 错误：_ready() 还没执行，场景树还没构建
var score_label = $CanvasLayer/ScoreLabel   # 报错！null

# ✅ 正确：延迟到 _ready() 之前自动赋值
@onready var score_label = $CanvasLayer/ScoreLabel
```

`@onready` 告诉 Godot："等场景树建好之后再初始化这个变量"。相当于 Java 里的 `@PostConstruct` 或 `init()` 方法里的赋值。

在本项目中的使用：

```gdscript
@onready var score_label: Label = $CanvasLayer/ScoreLabel
@onready var game_over_label: Label = $CanvasLayer/GameOverLabel
@onready var start_label: Label = $CanvasLayer/StartLabel
@onready var snake_container: Node2D = $SnakeContainer
@onready var food_sprite: ColorRect = $FoodSprite
@onready var grid_bg: ColorRect = $GridBg
```

---

## 七、GDScript 语法速查

| 你想写 | GDScript | 备注 |
|---|---|---|
| 常量 | `const CELL_SIZE := 40` | `:=` 自动推导类型 |
| 变量 | `var score := 0` | 同上 |
| 类型标注 | `var snake: Array[Vector2i] = []` | 泛型数组 |
| 导出变量（Inspector） | `@export var speed := 1.0` | 类似 Java 注解 |
| 枚举 | `enum Direction { UP, DOWN, LEFT, RIGHT }` | 就是整数，从 0 开始 |
| 字符串插值 | `"得分: %d" % score` | 类似 C 的 `printf` 格式 |
| 字符串插入 | `"得分: {score}"` | 也可以用花括号插值 |
| 条件 | `if x > 0: ... elif x < 0: ... else: ...` | 无括号，冒号结尾 |
| for 循环 | `for i in range(n):` 或 `for item in array:` | 无 C 风格 `for(;;)` |
| while 循环 | `while true:` | 同上，冒号结尾 |
| match | `match x: 1: ... 2: ... _: ...` | `_` 是默认分支（default） |
| 三元/工具 | `max(a, b)` `min(a, b)` `lerpf(a, b, t)` `clamp(v, min, max)` | 内置函数 |
| 引用子节点 | `$SnakeContainer` | ≈ `get_node("SnakeContainer")` |
| 延迟初始化 | `@onready var x = $Node` | `_ready` 之前赋值 |
| 类继承 | `extends Node2D` | 每个脚本开头 |
| 创建节点 | `ColorRect.new()` | ≈ Java 的 `new ColorRect()` |
| 添加到场景 | `add_child(node)` | 必须加才显示 |
| 删除节点 | `queue_free()` | 下一帧安全删除 |
| 复制节点 | `node.duplicate()` | 深拷贝节点 |
| 类型判断 | `event is InputEventKey` | ≈ Java `instanceof` |
| 方法定义 | `func my_method(param: int) -> void:` | 返回类型写在 `->` 后 |

---

## 八、代码结构逐段导读

打开 `game_manager.gd`，从上到下看：

### 1. 常量和变量（第 10-43 行）

```gdscript
const CELL_SIZE := 40            # 常量，网格每格 40 像素
enum Direction { UP, DOWN, LEFT, RIGHT }  # 枚举，值 0,1,2,3
var snake: Array[Vector2i] = []  # 蛇身坐标数组
var direction := Direction.RIGHT  # 当前实际方向
var next_direction := Direction.RIGHT  # 下一帧要转的方向（缓冲转向）
var growing := false             # 是否正在增长（吃苹果后）
var food_pos := Vector2i.ZERO    # 食物位置
var score := 0                   # 当前得分
var game_running := false        # 游戏是否运行中
var game_over := false           # 游戏是否结束
var _move_accumulator: float = 0.0   # 时间累加器（下划线 = 私有约定）
var _move_interval: float = 0.18     # 移动间隔（秒）
```

Java 里你会写在 `class SnakeGame { ... }` 里面，Godot 就是脚本顶层。

**`Vector2i`** 是 Godot 的整数二维坐标类型，类似 Java 的 `Point`。`Vector2` 是浮点数版本。

**`snake: Array[Vector2i]`** — snake[0] 是蛇头，snake[last] 是蛇尾。

### 2. 节点引用（第 38-43 行）

```gdscript
@onready var score_label: Label = $CanvasLayer/ScoreLabel
```

`@onready` + `$` 路径语法 = 场景树节点的懒加载引用。

### 3. 生命周期（第 49-52 行）

```gdscript
func _ready() -> void:
    _setup_grid()
    _show_start_screen()
```

Godot 的起点。这里不启动游戏，只设置背景和显示开始画面。

### 4. 网格设置（第 59-68 行）

```gdscript
func _setup_grid() -> void:
    var w := GRID_COLS * CELL_SIZE  # 20*40 = 800
    var h := GRID_ROWS * CELL_SIZE  # 15*40 = 600
    grid_bg.position = Vector2(GRID_LEFT - 2, GRID_TOP - 2)
    grid_bg.size = Vector2(w + 4, h + 4)
```

网格背景比实际网格大 2px 作为边框。

### 5. 开始 / 重置（第 74-110 行）

- `_show_start_screen()` — 回到标题画面，清空蛇，停掉累加器
- `new_game()` — 重置一切，在网格中心创建 3 节蛇，生成食物，启动游戏

```gdscript
# 蛇初始位置：网格正中央，水平 3 节
var start_x := GRID_COLS / 2    # 10
var start_y := GRID_ROWS / 2    # 7
for i in range(3):
    snake.append(Vector2i(start_x - i, start_y))
# 结果：蛇头在 (10,7)，蛇身在 (9,7)，蛇尾在 (8,7)
```

### 6. 游戏循环（第 117-123 行）

`_process` 累积时间驱动 `_move_snake()`。这是游戏的心脏。

### 7. 输入（第 130-152 行）

`_input` 事件驱动。方向键 → 转向，Enter → 开始/重新开始。

注意 `_handle_dir` 的巧妙设计：按方向键时如果游戏还没开始，也会启动游戏。所以玩家按方向键 = 开始 + 转向 一步完成。

### 8. 转向逻辑（第 161-167 行）

```gdscript
func _set_direction(new_dir: Direction) -> void:
    if (new_dir == Direction.UP and direction != Direction.DOWN) or \
       (new_dir == Direction.DOWN and direction != Direction.UP) or \
       (new_dir == Direction.LEFT and direction != Direction.RIGHT) or \
       (new_dir == Direction.RIGHT and direction != Direction.LEFT):
        next_direction = new_dir
```

禁止 180 度掉头：如果你正在往右走，不能直接按左键回退。
使用 `next_direction`（而不是直接改 `direction`）做缓冲：同一帧内多次按键不会导致蛇在同一帧内移动多步。

### 9. 蛇移动 — 穿墙版（第 170-209 行）

这是游戏最核心的函数。逐行解读：

```gdscript
func _move_snake() -> void:
    direction = next_direction  # 应用缓冲的转向
    var head: Vector2i = snake[0]
    var new_head: Vector2i

    # 根据方向计算新蛇头位置
    match direction:
        Direction.UP:    new_head = Vector2i(head.x, head.y - 1)
        Direction.DOWN:  new_head = Vector2i(head.x, head.y + 1)
        Direction.LEFT:  new_head = Vector2i(head.x - 1, head.y)
        Direction.RIGHT: new_head = Vector2i(head.x + 1, head.y)

    # 【穿墙】取代原来的撞墙死亡
    if new_head.x < 0:        new_head.x = GRID_COLS - 1
    elif new_head.x >= GRID_COLS: new_head.x = 0
    if new_head.y < 0:        new_head.y = GRID_ROWS - 1
    elif new_head.y >= GRID_ROWS: new_head.y = 0

    # 自身碰撞检测（撞自己才死）
    for i in range(snake.size()):
        if snake[i] == new_head:
            _game_over()
            return

    # 头部插入新位置
    snake.push_front(new_head)

    # 吃苹果判断
    if new_head == food_pos:
        score += 1
        score_label.text = "Score: " + str(score)
        _spawn_food()
        if score % 5 == 0:
            _move_interval = max(0.05, _move_interval - 0.02)
    else:
        snake.pop_back()  # 没吃到就删尾巴

    _redraw_snake()
```

**穿墙原理：** 当蛇头超出网格边界时，将其坐标取模到对侧。例如 `new_head.x = -1` 变成 `GRID_COLS - 1 = 19`。

**自身碰撞：** 遍历蛇身的每一个格子，如果新蛇头的位置与其中任何一格重叠，则死亡。注意 `for i in range(snake.size())` 包括蛇头自己——但新蛇头坐标和旧蛇头坐标不同，所以不会误判。

**吃苹果：** 新蛇头位置等于食物位置 → 加分 + 生成新食物 + 不删尾巴（蛇变长）。每 5 分加速一次。

### 10. 食物生成（第 216-229 行）

```gdscript
func _spawn_food() -> void:
    if snake.size() >= GRID_COLS * GRID_ROWS:
        food_sprite.visible = false
        return  # 蛇满了，不生成食物，玩家赢了

    while true:
        var pos := Vector2i(randi() % GRID_COLS, randi() % GRID_ROWS)
        if pos not in snake:
            food_pos = pos
            food_sprite.position = Vector2(...)
            food_sprite.size = Vector2(CELL_SIZE, CELL_SIZE)
            food_sprite.color = Color.RED
            food_sprite.visible = true
            return
```

**`randi() % GRID_COLS`** — 生成 0 到 19 的随机整数。
**`pos not in snake`** — GDScript 的 `in` 操作符检查数组是否包含元素。
**`while true`** 循环保证食物一定出现在蛇不占用的格子里。

### 11. 渲染（第 236-294 行）

```gdscript
func _redraw_snake() -> void:
    _clear_snake_nodes()  # 删掉所有旧的 ColorRect

    for i in range(snake.size()):
        var seg := snake[i]
        var rect := ColorRect.new()
        rect.position = Vector2(GRID_LEFT + seg.x * CELL_SIZE, ...)
        rect.size = Vector2(CELL_SIZE, CELL_SIZE)

        if i == 0:
            rect.color = Color(0.05, 0.85, 0.05)  # 蛇头亮绿色
            snake_container.add_child(rect)
            _draw_eyes(seg)  # 画两个白色眼睛
        else:
            var t := float(i) / snake.size()
            var g := lerpf(0.6, 0.35, t)  # 从浅绿渐变到深绿
            rect.color = Color(0.1, g, 0.1)
            snake_container.add_child(rect)
```

**`lerpf(a, b, t)`** = 线性插值，`t=0` 返回 a，`t=1` 返回 b。这里让蛇身从蛇头（浅绿）渐变到蛇尾（深绿）。

**`_draw_eyes`** 根据当前方向在蛇头不同位置画两个小白方块，看起来像眼睛。

### 12. 游戏结束（第 301-305 行）

```gdscript
func _game_over() -> void:
    game_running = false
    game_over = true
    game_over_label.text = "游戏结束\n得分: %d\n按 ENTER 重新开始" % score
    game_over_label.show()
```

停止游戏循环，显示得分。按 Enter 调用 `new_game()` 重新开始。

---

## 九、已实现的功能

目前的贪吃蛇包含以下功能：

1. ✅ **基础游戏** — 方向键/WASD 控制，吃苹果增长
2. ✅ **速度递增** — 每吃 5 个苹果加速一次
3. ✅ **禁止 180° 掉头** — 不能直接反向走
4. ✅ **蛇头眼睛** — 小白方块指示方向
5. ✅ **蛇身渐变色** — 蛇头到蛇尾渐变
6. ✅ **输入缓冲** — 使用 `next_direction` 避免单帧多次转向
7. ✅ **穿墙模式** — 蛇从一边穿到另一边，不再撞墙死亡

## 十、建议你接着练的功能

这个贪吃蛇虽然功能齐全，但还有很多可以加的功能来练手：

1. ~~**边界穿墙**~~ ✅ **已实现！** — 蛇从左边出去进右边
2. **按 P 暂停** — `if Input.is_action_just_pressed("ui_pause"): get_tree().paused = !get_tree().paused`
3. **最高分记录** — 用 `FileAccess` 读写本地文件存储最高分
4. **蛇身纹理** — 蛇头蛇尾不同颜色或形状，或者加圆角
5. **不同难度** — 开局选速度（慢/中/快）或选择是否穿墙
6. **同屏幕双人** — 两条蛇各自用不同按键控制
7. **障碍物** — 网格中随机生成一些不可穿越的障碍方块
8. **音效** — 吃苹果音效、游戏结束音效

每改一个功能就是一次练习。挑 2-3 个试试，从最简单的开始（暂停）。

---

## 十一、推荐的学习资料

- **[官方 2D 游戏入门教程](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html)** — 太空射击，必做
- **[HeartBeast 的 YouTube 教程](https://www.youtube.com/@uheartbeast)** — 入门友好，讲解清晰
- **[GDQuest](https://www.gdquest.com/)** — 高质量免费/付费教程
- **[Godot 官方 Discord](https://discord.gg/4JBkykG)** — 英文社区，提问快
- **[Godot 文档 — GDScript 语法](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html)** — 随时查
- **[Godot 文档 — 2D 渲染](https://docs.godotengine.org/en/stable/tutorials/2d/index.html)** — 理解 CanvasItem 和绘制
