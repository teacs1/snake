# 贪吃蛇 Snake — Godot 4.6 学习项目

## 这是什么

一个用 Godot 4.6 引擎写的经典贪吃蛇（Snake）游戏。基于网格移动，方向键/WASD 控制，吃苹果增长并加速速度，撞墙或撞自己则游戏结束。**支持穿墙模式**——蛇可以从一边穿到另一边。

## 项目配置

- **引擎版本：** Godot 4.6（Forward Plus 渲染）
- **窗口大小：** 880 × 780
- **网格：** 20 列 × 15 行，每格 40px
- **网格偏移：** 左上角 (40, 100)
- **渲染方式：** 纯 `ColorRect` 节点拼接，无需图片资源

## 目录结构

```
sanke/
├── PROJECT_SUMMARY.md          ← 本文件
├── LEARNING_GUIDE.md           ← 学习指南
├── project.godot               ← Godot 项目配置
├── icon.svg                    ← 应用图标
├── scenes/
│   └── main.tscn               ← 主场景（节点布局）
└── scripts/
    └── game_manager.gd         ← 全部游戏逻辑（约 300 行）
```

## 技术架构

### 游戏循环（`_process` 累加器）

```
每帧 → _move_accumulator += delta
     → 当累计 >= 0.18 秒 → 执行 _move_snake() → 蛇移动一格
```

不依赖 `Timer` 节点，`_process` 是 Godot 最底层的帧回调，100% 可靠。每吃 5 个苹果提速一次（减 0.02 秒，最低 0.05 秒）。

### 输入处理（`_input` 事件驱动）

```
方向键/WASD 按下 → _input(event) → match event.keycode → _handle_dir(dir)
                                                         → _set_direction(dir)
Enter 按下 → 开始新游戏（无论当前是开始画面还是游戏结束）
```

不轮询、不依赖 Input Map，使用物理按键码直接匹配。`event.is_echo()` 过滤长按重复事件。

### 渲染

蛇身和苹果全部用动态创建的 `ColorRect` 节点实时绘制。蛇头带白色"眼睛"指示当前方向。每次移动时销毁旧节点、创建新节点重绘。蛇身颜色从蛇头到蛇尾渐变（绿 → 深绿）。

### 穿墙功能

蛇碰到网格边界时不会死亡，而是从对面穿出（X/Y 坐标取模环绕）。这是默认行为，无需开关。

### 核心常量

| 常量 | 值 | 含义 |
|---|---|---|
| `CELL_SIZE` | 40 | 每格像素 |
| `GRID_COLS` | 20 | 网格列数 |
| `GRID_ROWS` | 15 | 网格行数 |
| `GRID_LEFT` | 40 | 网格左上角 X 偏移 |
| `GRID_TOP` | 100 | 网格左上角 Y 偏移 |

### 函数一览

| 函数 | 作用 |
|---|---|
| `_ready()` | 初始化网格 + 显示开始画面 |
| `_process(delta)` | 累加时间，驱动蛇移动 |
| `_input(event)` | 处理方向键 / Enter 输入 |
| `_setup_grid()` | 设置背景和食物初始位置 |
| `_show_start_screen()` | 显示"按方向键开始"画面 |
| `new_game()` | 重置所有状态，开始新游戏 |
| `_handle_dir(dir)` | 若游戏未开始则启动，然后设方向 |
| `_set_direction(dir)` | 设置转向（禁止 180° 掉头） |
| `_move_snake()` | 计算新蛇头 → 穿墙 → 碰撞检测 → 移动 |
| `_spawn_food()` | 随机生成苹果（不在蛇身上） |
| `_redraw_snake()` | 重绘蛇身 |
| `_draw_eyes(seg)` | 给蛇头画眼睛（根据方向定位） |
| `_clear_snake_nodes()` | 清除所有蛇身节点 |
| `_game_over()` | 显示游戏结束画面 |

## 已知问题 / 修复

| 问题 | 原因 | 修复 |
|---|---|---|
| 方向键不移动 / 蛇像暂停 | Timer 信号在调试模式下不可靠 | 改用 `_process` 累加器驱动 |
| 按键边缘检测失效 | `is_physical_key_pressed` 轮询漏检 | 改用 `_input(event)` 事件驱动 |
| 丢帧导致按键不响应 | 轮询模式跨帧状态字典未重置 | 移除轮询，无需该字典 |

## 运行方式

用 Godot 4.6.x 打开本项目目录下的 `project.godot`，按 **F5** 运行。
游戏窗口出现后**点击使其获取焦点**，按方向键或 WASD 开始，Enter 重新开始。
