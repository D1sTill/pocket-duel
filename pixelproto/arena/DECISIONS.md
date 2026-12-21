# Decisions — 双人格斗沙盒原型（pixelcore）

One page, written before any code: the frame spec of SKILL.md, with numbers. Places are shares of the frame, sizes
shares of its shorter side (or px with the frame they are for).

- **Deliverable:** game — 三张可切场景（天台 / 地下拳馆 / 竹林）的可玩原型，640×360 内部分辨率、`--scale 2` 出 1280×720；
  交付 `index.html` + `main.js` + 三份 `plan-*.json` + 单文件 `dist/pocket-duel-arena.html`。

- **Budget:** 原型 90 分钟。前 45 % 打通管线（plan → bake → 平台角色 → 对打判定），后 45 % 调光调色与输入。

- **Frame:** 640×360（16:9，按 32px 格对齐的 8px 子格排布）。最小可读单位是角色身体 42px 高（约较短边的 12 %），
  台阶高 38px（10.5 %）——一跳（顶点约 50px）刚好能上，是这张图的核心读法。输出 1280×720（scale 2，像素不糊）。

- **Opening view:** 锁定镜头，`start` 天台 `[0.5, 0.8]`；首屏必须同时看到：两名角色、左侧三级台blockA/blockB/roofC、
  右侧箱堆、月亮与窗光群。

- **Input:** 用户口述规则（三层平台 + 跳跃上房顶 + 双人键位表 + 可改键），文字为权威；无参考图，
  美术方向由 plan 自带 palette 决定。主体一句话：夜间天台上的四层阶梯格斗场，角色小、空间大。

- **Planes:** `play`（碰撞层，value 34–96）、`bg1`（22–62）、`bg2`（16–46）、`sky`（40–70，七段渐变带）。
  最暗在天台地面的 `cast:'slab'` 切面与building背光面，最亮在月亮与窗光。

- **Shapes:** 6–20 个质量块：blockA/blockB/roofC 三级台（0.02–0.18 × 0.72/0.62/0.52）、地面板（1×0.17）、
  crateA/crateB 右侧箱堆、5 栋背景楼、月亮（圆）、13 颗星、53 扇窗（8px 方块，满天星式散布）。
  边缘：play 层 `outline` 硬边，bg 层无描边靠 value 分离。

- **Forms:** 全部 flat + 平面（pitch 0，正面视角）；月亮与箱体 relief 一级；楼体无 ridged。

- **Materials:** 砖/水泥用 5 级 ramp（dark→light），重复单元 8px 方砖、水平缝对齐地面；窗光用暖 ramp 第 4–5 级 `emis`；
  地面 `cast:'slab'` 接自阴影；天空 7 带 ramp，无 cast。

- **Light:** key `azimuth 90 / elevation 70 / behind false`，暖白 0xffe4b4，天台 intensity 1.15；fill near 0.34 / far 0.44；
  2 盏暖灯（x 0.30 y 0.61 r 0.62、x 0.72 y 0.60 r 0.5）落在角色与墙面；空气 haze 0.06→0.28；
  月亮自发光 + 圆盘；窗光按 8px 网格实算后再吸附到 palette。

- **Motion:** 常驻 actor 两名（P1/P2）；挥拳 3 帧起手 + 4 帧判定 + 6 帧收招；被击火花 16 tick；KO 闪 150 tick。
  场景本身静止（plan 无 motion），只有灯光半径在受击时轻微脉动。

- **Palette:** 4 条主 ramp（slate / brick / cement / windowWarm）+ sky 7 带 + accent `0xf2cf6b`（腰带/比分，出现率 <2 %）；
  总数 <64，三张场景各自独立 palette（不做跨场景共享）。

- **Sound:** 无（原型不出声，留 `SFX` 占位）。

- **Anchor:** none

- **Regions to check:** ① 三级台侧壁（必须读出"能踩的台阶"，不是装饰）② 天台地面切面（底 1/3 允许压暗）
  ③ 月亮圆边（不能糊成方块）④ 窗光群（8px 对齐，不允许半像素）⑤ HUD 血条（左右对称，压住天空但不遮人）。

- **Out of scope:** 不出 spritesheet、不做帧动画序列图、不做卷轴镜头、不做联网、不做音效、不写进 Godot 工程
  （`pixelproto/.gdignore` 已隔离）。
