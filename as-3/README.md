# 魔法学院 · 三钥匙试炼（Godot 4.7 / 2D 平台跳跃）

一个可完整通关的横版关卡：方向重力魔杖、白色格纹动态平台、三钥匙门禁、画框对话、死亡重生。
全部机制都做成**独立可复用场景**，位置 / 旋转 / 缩放由编辑器场景树决定，脚本里没有硬编码坐标。

## 操作

| 输入 | 动作 |
| --- | --- |
| A / D 或 ← / → | 沿当前重力平面切向移动（竖墙时即沿墙上下） |
| Space | 沿 `-gravity_dir` 跳跃（土狼时间 0.10s + 跳跃缓冲 0.12s） |
| 鼠标 | 瞄准：魔杖方向 = 玩家位置 → 鼠标世界坐标（`get_global_mouse_position()`） |
| 鼠标左键（按住） | 进入 AIMING：每帧刷新落点虚线预览，**不产生位移** |
| 鼠标左键（松开） | 用松开瞬间的鼠标位置重新判定：命中蓝色平面 → 平滑吸附 + 定向重力切换；未命中 → 只给失败反馈 |
| E | 与画框交谈 / 拾取按键式钥匙 / 关闭对话 |

## 目录

```
scenes/     每个机制一个可实例化场景（Player / BluePlane / WhiteXPlatform / Key / Hazard / Painting / ExitGate / EnemyPatrol / StoneBlock / HUD / Level）
scripts/    与场景同名的 GDScript，关键逻辑均有中文注释
tools/      验收工具（见下）
_captures/  在真实运行中抓取的截图
```

## 可复用组件

| 场景 | 关键 @export | 说明 |
| --- | --- | --- |
| `Player.tscn` | move_speed / jump_speed / gravity_strength / coyote_time / jump_buffer / wand_range / snap_duration / preview_enabled | 圆形碰撞体，旋转重力时不卡角；内含 `WandPreview` 虚线预览子节点 |
| `BluePlane.tscn` | size / glow_color / show_normal_arrow | **平面外法线固定为本地 -Y**，旋转节点即可决定朝向 |
| `WhiteXPlatform.tscn` | size / exist_time / blink_time / gone_time / start_offset / cell_world | 白色格纹 + × 叠加；格纹按世界尺寸平铺，缩放不拉伸 |
| `Key.tscn` | auto_pickup / prompt_text | true=靠近自动拾取，false=按 E 拾取 |
| `Hazard.tscn` | size / spikes | 尖刺或深渊判定，接触即死 |
| `Painting.tscn` | frame_size / speaker / lines / unlock_keys / lines_after_unlock | 靠近提示 + 按 E 对话；台词按钥匙数切换 |
| `ExitGate.tscn` | required_keys / size | 三枚钥匙孔封印，集齐后自动解封 |
| `StoneBlock.tscn` | size / stone_color | 通用石台/地板，可旋转成竖墙或天花板 |
| `KillWall.tscn` | size / block_player / show_runes / wall_color / rune_color | 致死边界：只判定致死、默认不阻挡；接触即走 `GameState.kill_player()` |
| `EnemyPatrol.tscn` | speed / patrol_axis / gravity_dir / start_direction / turn_at_edge / loop_patrol | 射线巡边，横向/竖向都能用 |
| `HUD.tscn` | — | 钥匙计数、重力状态、交互提示、对话框、通关面板 |

### 蓝色平面的朝向

平面法线永远是节点本地 **-Y**，玩家射线读取命中点的世界法线，因此同一个 `BluePlane.tscn` 就够了：

- `rotation = 0` → 横放，重力上下反转，可走天花板；
- `rotation = ±90°` → 竖放，重力变水平，可贴墙行走；
- `rotation = 任意角度` → 斜放，角色沿法线斜向贴附。

### 白色格纹平台

循环为「存在 1s → 闪烁 0.2s（整块板子做亮度/透明度脉冲）→ 消失 1s」，消失时禁用碰撞体，玩家可直接穿过。
多块板子用 `start_offset` 错开节奏。

## 魔杖状态机：按住瞄准 → 松开执行

```
IDLE ──按住左键──▶ AIMING ──松开左键──▶ 用松开瞬间的鼠标重新判定
 ▲                    │                    ├─ 命中蓝色平面 → 吸附位移 + 切重力 → IDLE
 └────────────────────┴─ 死亡/暂停/失焦/松开丢失 ─▶ 取消瞄准（不位移）→ IDLE
```

- 状态由 `player.wand_state`（`WandState.IDLE / AIMING`）维护，`is_aiming()` / `can_aim()` 对外暴露。
- **按下不放只是瞄准**，位移只发生在松开瞬间；吸附 Tween 播放期间忽略新的按下。
- 松开瞬间会重新做一次射线（不复用按下时缓存的落点），但与虚线共用 `landing_position()`。
- 按住期间可以正常左右移动与跳跃，虚线每帧跟随刷新。
- 兜底：每帧检查 `Input.is_action_pressed("use_wand")`，若已松开却没收到松开事件（失焦等）则**只取消不位移**；
  另外 `focus_exited` / `mouse_exited` / `GameState.player_died` 都会立即取消瞄准。
- 虚线只在 AIMING 显示，IDLE 隐藏；松开后立即隐藏，不留在位移动画期间。

### 落点一致性

- **瞄准**：`player.aim_direction()` 每帧返回「玩家位置 → 鼠标世界坐标」的单位向量，魔杖与预览共用它。
- **同一条射线**：`player.cast_wand(dir)` 返回 `{hit, valid, point, normal, collider}`，预览和真正施法都调用它。
- **同一套落点公式**：`player.landing_position(hit_point, hit_normal)`（= 命中点 + 法线 × (角色半径 + 2px)），
  预览与 `_attach_to_plane()` 共用，所以"虚线指哪，人就落到哪"。
- **预览节点**：`Player/WandPreview`（`scripts/wand_preview.gd`），世界坐标绘制、跟随玩家、不受相机影响；
  只在 AIMING 期间显示。
- **视觉分段**：玩家→命中点的虚线（青蓝色）；命中点→落点的短虚线（金色）+ 落点圆环与十字标记。
  未命中或超出 `wand_range` 时整条虚线变灰、不显示落点标记；施法失败时短暂变红。
- **反馈**：命中成功时落点标记放大 + 扩散光环脉冲；失败时虚线变红。
- **状态清理**：死亡重生、完成吸附、游戏暂停时预览立即清空，不残留旧路径。
- **对话不是梗阻（12.3）**：画框对话期间照常可以移动、跳跃、按住左键瞄准、松开位移；
  `is_aim_blocked()` 只看 `get_tree().paused`。

> 虚线实现说明：需求推荐"Line2D + 虚线纹理平铺（方案 A）"，实测在本项目（Godot 4.7 + 运行时生成的纹理）
> 下 Line2D 的 `LINE_TEXTURE_TILE` 不显示虚线，因此改用需求中允许的**方案 B**：
> `_draw()` + `draw_dashed_line()`，并获得逐段配色、外发光与随角色尺寸缩放的落点标记。

## 致死墙与边界兜底

- **`KillWall.tscn`**：根节点 `Area2D`（只做致死判定，不推挤玩家），`@export size` 决定区域；
  `block_player = true` 时才额外生成 `StaticBody2D` 子节点负责挡路。
  死亡直接调用 `GameState.kill_player()`，与尖刺 `Hazard` **完全同一条链路**（回出生点 + 钥匙进度清零 + HUD 归零）。
- **只在不可贴附的边界使用**：蓝色平面所在墙面一律用普通 `StoneBlock`；
  普通墙体碰撞不会致死，判断只看 `"kill_wall"` 分组，不存在"撞任意 StaticBody2D 就死"的写法。
- **吸附兜底**：`_attach_to_plane()` 在 Tween 开始（对目标落点）和结束（对实际位置）各做一次
  `overlaps_kill_wall()` 形状查询；若重叠则判定死亡而不是卡进墙里。该函数对外公开，便于调试。
- **顶部致死边界**：`Level/KillWalls/TopBoundary` 为 2660×90 的石梁（红色符文 + 下排尖刺 + 脉冲警示），
  横跨 x = -100…2560 覆盖整个可活动区域，且其 y 区间内没有任何蓝色平面；另有 `BottomBoundary` 兜住坠落出界。
- **重力不会自动恢复（12.1）**：脱离蓝色平面后 `gravity_dir` 保持最后一次锚定方向，视觉旋转也不回正，
  直到再次对另一块蓝色平面施法。9.5 的自动恢复（Tween / 距离阈值 / 计时器）已整体删除。
- **四周都有边界（12.2）**：上下左右四条 `KillWall` 在角上互相重叠，覆盖整个可活动区域；
  玩家沿任意方向飞出都会被接住并回出生点，内部可通行区域没有致死墙。
- **没有手动复位键**：相关输入与玩家脚本里的重置函数均已删除（2.2 里"提供重置键"那条作废）。
- **返回垫**：因为重力不再自动恢复，每条路线都得能用魔杖命中另一块蓝平面切回向下。
  关卡为此加了 `BluePlaneReturnA`(1000,780)、`BluePlaneReturnB`(1960,780) 两块悬在地面上方的水平蓝平面：
  上表面法线朝上，吸附后重力即恢复向下。

## 巡逻小怪 EnemyPatrol 怎么用（本次未放入主场景）

1. 在场景面板里把 `res://scenes/EnemyPatrol.tscn` 拖到关卡节点下（例如 `Level/Solidity` 的兄弟节点）。
2. 在检查器里把它的 `position` 拖到你想要巡逻的平台上方，让它落在平台表面。
3. 设置朝向：
   - 站在**水平**平台：`gravity_dir = (0, 1)`（默认），`patrol_axis = AUTO` → 沿水平方向巡逻；
   - 贴**竖墙**（墙在角色右侧）：`gravity_dir = (1, 0)` → 切线变成竖直，小怪沿墙上下巡逻；
   - 墙在左侧用 `(-1, 0)`；斜平台填对应的法线方向即可。
4. 调整手感：`speed`（默认 60）、`start_direction`（1 / -1）、`turn_at_edge`（到边缘是否转身）、`loop_patrol`（false 则到边缘就停）。
5. 它自带 `EdgeRay` / `WallRay` 自动巡边，不需要手动摆端点；碰到玩家会调用 `GameState.kill_player()`，复用同一套死亡重生逻辑。

## 关卡路线（Level.tscn）

出生点 → 跳过尖刺 → `BluePlaneCeiling`（横放）上天花板取 **钥匙 1** →
用 `BluePlaneReturnA` 返回垫把重力切回向下 → `BluePlaneWall`（竖放）沿墙取 **钥匙 2** → 再用返回垫落地 →
越过深渊（三块白色格纹平台，注意 1s/0.2s/1s 节奏）→ `BluePlaneDiagonal`（斜放）附近取 **钥匙 3** → 集齐 3 把解锁 `ExitGate` → 通关。
重力不会自动恢复：每次换向都要主动再对一块蓝平面施法；飞出边界会被 KillWall 接住并回出生点。
死亡（尖刺 / 深渊 / 边界）会回到出生点并清空全部钥匙进度，HUD 同步归零。

## 验收工具

```powershell
# 机制验收：直接实例化真实场景，用输入/物理帧 + 真实鼠标事件驱动并读回断言（138 项）
godot --headless --path . res://tools/verify_mechanics.tscn

# 截图：窗口模式下运行真实关卡，抓取 11 张状态图到 _captures/（含按住瞄准、无效虚线、松开吸附结果、顶部致死边界）
godot --path . res://tools/capture.tscn
```

`tools/setup_project.gd` 是一次性项目配置脚本（输入映射 / 自动加载 / 主场景 / 窗口），已经执行过，改配置后可重跑。

## 说明

- 美术全部为程序化绘制占位（石墙、拱窗、烛台、漂浮书本、小巫师、钥匙、尖刺、画框、门禁），可后续替换为正式素材，不影响机制。
- Godot 4.7 的 `up_direction` + 自定义 `gravity_dir` 方案让 `is_on_floor()` 在墙面/天花板下依然语义正确；全局重力始终未被修改。
