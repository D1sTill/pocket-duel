# Pocket Duel Arena — pixelcore 沙盒原型

用 pixelcore v0.2.0 的零依赖 WebGL2 引擎手搓的双人格斗场景原型，跟 Godot 工程互不干扰
（`pixelproto/.gdignore` 已让 Godot 跳过整个目录）。

## 怎么跑

两种方式，任选：

1. **单文件**（推荐，双击即玩）：`dist/pocket-duel-arena.html`，浏览器直接打开，无需服务器、无需联网。
2. **源码**：在本目录起一个静态服务器（`npx serve .` 或 `python -m http.server`），打开 `index.html`。
   注意：改动 `main.js` / `plan-*.json` 后必须用源码方式看效果，单文件是打包快照。

## 操作

| 动作 | P1 | P2 |
| --- | --- | --- |
| 左右移动 | A / D | ← / → |
| 跳跃 | W | ↑ |
| 蹲伏 | S | ↓ |
| 轻拳 | F | J |
| 踢腿 | G | K |
| 技能（耗 40 能量） | H | L |
| 防御 | T | I |

回合重置 `R`，改键面板 `M`（也可点底部按钮切场景，或按 `1` `2` `3`）。

## 改键

按 `M` 打开 KEY BINDINGS → 点某一行 → 按你想要的键。Esc 关闭，F5 恢复默认。
键位存在 `localStorage['pocketduel.keys.v2']`，刷新浏览器仍保留；两个动作不能绑同一个键。

## 场景与多层平台

三张场景都在 640×360 内部分辨率下排布（出图 2 倍 = 1280×720）：

- **天台 ROOFTOP**：左侧三级台 blockA→blockB→roofC，每级高 38px，跳跃顶点约 50px，能一级级跳上房顶；
  右侧还有箱堆两级。夜景 key 光 + 2 盏暖灯 + 月亮 + 53 扇窗光。
- **FIGHT CLUB**：地下拳馆，拳台 apron 抬高 16px、左侧木箱、右侧天桥 catwalk 与阁楼 loft，两盏吊灯。
- **BAMBOO**：清晨竹林，竹竿竖列 + 叶团 + 岩石台 + 神社屋顶平台 + 石灯笼。

角色碰撞体 14×30，跳速 300 / 重力 900，支持土狼时间、输入缓冲、可变跳跃高度（早松手早下落）。

## 调试开关（URL 参数）

| 参数 | 作用 |
| --- | --- |
| `?stage=roof\|club\|bamboo` | 指定开局场景 |
| `?bot=1` | P2 交给机器人（追击 + 近身出招 + 对空起跳），用来验证战斗闭环 |
| `?auto=1` | P1 自动向左 + 定时起跳，用来验证四层台阶真的能爬上去 |
| `?keys=1` | 开局直接打开改键面板（截图用） |

无头验证（不开窗口、跑固定 tick）：

```bash
node <pixelcore>/scripts/node-run.mjs main.js --params auto=1 --ticks 400 --trace 20 --fields x1,y1
node <pixelcore>/scripts/node-run.mjs main.js --params bot=1  --ticks 800 --trace 160 --fields hp1,hp2,over
```

实测：`auto=1` 时 y 从 296 → 252 → 220 → 180 → 139，四层全上；`bot=1` 时 hp1 在 ~640 tick 内归零并自动开下一回合。

## 出图

```bash
set CHROME=C:\Program Files\Google\Chrome\Application\chrome.exe
set PX_GPU=swiftshader
node <pixelcore>/scripts/shot.mjs index.html --out shots/roof.png --step 60 --view final --scale 2 --hud --params "stage=roof"
```

`shots/` 里已有：`roof.png`、`club.png`、`bamboo.png`、`roof-levels.png`（爬到第二层）、`roof-fight.png`（对打特效）、`keys.png`（改键面板）。

## 文件

- `main.js` —— 全部逻辑：键位表 + 改键、三场景构建、格斗判定、HUD、设置面板、调试开关
- `plan-roof.json` / `plan-club.json` / `plan-bamboo.json` —— pixelcore 的 plan（形状 / 材质 / 灯光 / 调色板）
- `engine/` —— pixelcore 引擎源码（146 个 ES module，别手改，升级时整目录替换）
- `DECISIONS.md` —— 这张图的 frame spec（帧、平面、光、调色板的具体数字）
- `dist/pocket-duel-arena.html` —— 打包出来的单文件版本

## 和 Godot 工程的关系

这套东西**不是** Godot 资源，也不进 Godot 的打包：它是「美术与手感的验证台」。
确定满意的场景构图、配色、灯位和手感数值（跳速 / 重力 / 判定帧）之后，在 Godot 里用 `ColorRect` 背景 +
`TileMapLayer` 平台 + 现有 64×64 帧图集复刻同样的数字，比直接改 Godot 场景迭代快得多。
