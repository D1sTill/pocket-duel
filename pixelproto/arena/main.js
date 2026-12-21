// @ts-check
// POCKET DUEL — pixelcore 双人格斗测试沙盒
// 三张关卡（天台 / 拳馆 / 竹林）各由一份 plan.json 驱动：画面、光照、碰撞网格同源。
// 双人共用一套格斗逻辑：轻击 / 踢腿 / 技能 / 防御，四段垂直层级，可跳上房顶。
// 键位可改（M 打开设置面板），存 localStorage。
import planRoof from './plan-roof.json' with { type: 'json' };
import planClub from './plan-club.json' with { type: 'json' };
import planBamboo from './plan-bamboo.json' with { type: 'json' };
import {
  createApp, setFrame, withUrlEnv, bakeScene, blockoutScene, planGrid,
  rampFrom, buildPalette, registerPalette, hexToLinear,
  shapeMask, shapeFn, formRelief, formPlane, patternOf, paintSurface,
  createTilemap, createMoverWorld, createPlatformer, Z,
  font, FONT_UI, FONT_BOLD, FONT_TINY, scaleFont,
} from './engine/pixelcore.js';

const W = 640, H = 360;
const S = setFrame(W, H), px = S.px;

// ============================================================================================================
// 1. 输入：双人独立键位 + 改键
// ============================================================================================================
const ACTIONS = ['left', 'right', 'jump', 'down', 'light', 'kick', 'skill', 'block'];
const LABELS = { left: 'LEFT', right: 'RIGHT', jump: 'JUMP', down: 'CROUCH', light: 'LIGHT', kick: 'KICK', skill: 'SKILL', block: 'BLOCK' };
const DEFAULTS = {
  p1: { left: 'KeyA', right: 'KeyD', jump: 'KeyW', down: 'KeyS', light: 'KeyF', kick: 'KeyG', skill: 'KeyH', block: 'KeyT' },
  p2: { left: 'ArrowLeft', right: 'ArrowRight', jump: 'ArrowUp', down: 'ArrowDown', light: 'KeyJ', kick: 'KeyK', skill: 'KeyL', block: 'KeyI' },
};
const STORE_KEY = 'pocketduel.keys.v2';
function loadKeys() {
  try {
    const raw = localStorage.getItem(STORE_KEY);
    if (raw) { const k = JSON.parse(raw); if (k && k.p1 && k.p2) return k; }
  } catch (e) { /* 首次运行 */ }
  return JSON.parse(JSON.stringify(DEFAULTS));
}
const KEYS = loadKeys();
function saveKeys() { try { localStorage.setItem(STORE_KEY, JSON.stringify(KEYS)); } catch (e) { /* ignore */ } }

const downCodes = new Set();
const pressedCodes = new Set();
const buffer = { p1: /** @type {any} */ ({}), p2: /** @type {any} */ ({}) };
let TICK = 0;
let rebind = /** @type {{p: string, a: string} | null} */ (null);
let settingsOpen = false;
let onGlobalKey = /** @type {((code: string) => void) | null} */ (null);

const GAME_CODES = new Set([
  'ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 'Space', 'Tab', 'KeyA', 'KeyD', 'KeyW', 'KeyS',
  'KeyF', 'KeyG', 'KeyH', 'KeyT', 'KeyJ', 'KeyK', 'KeyL', 'KeyI', 'Digit1', 'Digit2', 'Digit3', 'KeyR', 'KeyM',
]);

function markBuffer(code) {
  for (const p of ['p1', 'p2']) for (const a of ACTIONS) if (KEYS[p][a] === code) buffer[p][a] = 9;
}

addEventListener('keydown', (e) => {
  if (GAME_CODES.has(e.code)) e.preventDefault();
  if (rebind) {
    if (e.code === 'Escape') { rebind = null; return; }
    if (e.code === 'F5') return;
    for (const p of ['p1', 'p2']) for (const a of ACTIONS) if (KEYS[p][a] === e.code) KEYS[p][a] = '';
    KEYS[rebind.p][rebind.a] = e.code;
    saveKeys();
    rebind = null;
    return;
  }
  if (!downCodes.has(e.code)) { pressedCodes.add(e.code); markBuffer(e.code); }
  downCodes.add(e.code);
  if (onGlobalKey) onGlobalKey(e.code);
}, { passive: false });
addEventListener('keyup', (e) => { downCodes.delete(e.code); });
addEventListener('blur', () => { downCodes.clear(); });

/** 每个玩家一个 PlatformerInput 适配器 */
function makePad(id) {
  return {
    down(a) { const c = KEYS[id][a]; return !!c && downCodes.has(c); },
    pressed(a) { const c = KEYS[id][a]; return !!c && pressedCodes.has(c); },
    buffered(a) { return (buffer[id][a] || 0) > 0; },
    consume(a) { buffer[id][a] = 0; },
    axisX() { return (this.down('right') ? 1 : 0) - (this.down('left') ? 1 : 0); },
    axisY() { return (this.down('down') ? 1 : 0) - (this.down('jump') ? 1 : 0); },
  };
}
const PADS = { p1: makePad('p1'), p2: makePad('p2') };

// ---- 单人练习用的机器人（?bot=1）：只驱动 P2，确定性出招，便于无人值守截图 ----
const BOT = new URLSearchParams(location.search).get('bot') === '1';
/** ?clean=1：只出场景美术（不画角色 / HUD / 特效），用于导出到 Godot 的背景图 */
const CLEAN = new URLSearchParams(location.search).get('clean') === '1';
const bot = { down: new Set(), pressed: new Set(), buffer: /** @type {any} */ ({}), cool: 0, n: 0, hold: 0 };
const BOTPAD = {
  down(a) { return bot.down.has(a); },
  pressed(a) { return bot.pressed.has(a); },
  buffered(a) { return (bot.buffer[a] || 0) > 0; },
  consume(a) { bot.buffer[a] = 0; },
  axisX() { return (bot.down.has('right') ? 1 : 0) - (bot.down.has('left') ? 1 : 0); },
  axisY() { return (bot.down.has('down') ? 1 : 0) - (bot.down.has('jump') ? 1 : 0); },
};
/** 近身三连 / 拉开距离 / 对手在高处就跳 */
function botTick(me, foe) {
  bot.down.clear();
  bot.pressed.clear();
  const dx = foe.ctl.anim.x - me.ctl.anim.x;
  const dy = foe.ctl.anim.y - me.ctl.anim.y;
  if (Math.abs(dx) > 30) bot.down.add(dx > 0 ? 'right' : 'left');
  const wantJump = dy < -24 || (Math.abs(dy) > 60 && dy < 0);
  if (bot.hold > 0) { bot.down.add('jump'); bot.hold--; }
  if (wantJump && me.ctl.anim.grounded && bot.cool <= 0) { bot.pressed.add('jump'); bot.buffer.jump = 9; bot.hold = 14; bot.down.add('jump'); }
  if (Math.abs(dy) > 60 && dy > 0 && me.ctl.anim.grounded) bot.down.add('down');
  if (bot.cool > 0) { bot.cool--; return; }
  if (Math.abs(dx) < 36) {
    const seq = ['light', 'light', 'kick', 'light', 'kick', 'skill'];
    const a = me.energy >= 40 ? seq[bot.n % seq.length] : (bot.n % 2 ? 'light' : 'kick');
    bot.pressed.add(a);
    bot.buffer[a] = 9;
    bot.n++;
    bot.cool = 26;
  } else if (bot.n % 7 === 3 && Math.abs(dx) < 90) {
    bot.pressed.add('kick');
    bot.buffer.kick = 9;
    bot.n++;
    bot.cool = 34;
  }
}

// ---- 自走测试（?auto=1）：P1 一路向左、定时起跳，用来验证四层台阶都能上去 ----
const AUTO = new URLSearchParams(location.search).get('auto') === '1';
const auto = { down: new Set(), pressed: new Set(), buffer: /** @type {any} */ ({}), hold: 0 };
const AUTOPAD = {
  down(a) { return auto.down.has(a); },
  pressed(a) { return auto.pressed.has(a); },
  buffered(a) { return (auto.buffer[a] || 0) > 0; },
  consume(a) { auto.buffer[a] = 0; },
  axisX() { return (auto.down.has('right') ? 1 : 0) - (auto.down.has('left') ? 1 : 0); },
  axisY() { return 0; },
};
function autoTick(me) {
  auto.down.clear();
  auto.pressed.clear();
  auto.down.add('left');
  // 起跳要按住：平台角色是可变跳跃高度，松手就截断
  if (auto.hold > 0) { auto.down.add('jump'); auto.hold--; }
  if (me.ctl.anim.grounded && me.ctl.anim.tick % 40 === 0) {
    auto.pressed.add('jump');
    auto.buffer.jump = 9;
    auto.hold = 14;
    auto.down.add('jump');
  }
}

// ============================================================================================================
// 2. 三张关卡：plan → 分层画面 + 碰撞网格
// ============================================================================================================
const SKIN = rampFrom([0x2c1810, 0x6e4030, 0xb07858, 0xdcaa84, 0xf6dcc0], 6);
const TOP = rampFrom([0x3a4250, 0x6c7684, 0xa4aeba, 0xdfe4ea], 6);
const LEGS = rampFrom([0x0e1016, 0x232832, 0x3c4452], 5);
const ACCENT = rampFrom([0x0e3a40, 0x1c8a8c, 0x6fe0c8], 5);
const HAIR = rampFrom([0x3a100a, 0x9a3418, 0xe0702c], 5);
const EXTRA_RAMPS = [SKIN, TOP, LEGS, ACCENT, HAIR];

/** @param {any} plan @param {string} name */
function buildStage(plan, name) {
  const PLAY = (plan.planes.find((p) => p.depth === 0 && p.name !== 'sky') ?? {}).name;
  const isSlab = (s) => s.plane === PLAY && s.material?.cast === 'slab' && s.figure !== true;
  const B = blockoutScene(plan, { view: [W, H], figures: false });
  const ART = blockoutScene({ ...plan, shapes: plan.shapes.filter((s) => !isSlab(s)) }, { view: [W, H], figures: false });
  const GRID = planGrid(plan, [W, H], { slopes: true });
  const slabs = plan.shapes.filter(isSlab).sort((a, b) => b.shape.box[2] * b.shape.box[3] - a.shape.box[2] * a.shape.box[3]);
  const slab = slabs[0];
  const GROUND = plan.palette.ramps[slab.material.ramp];
  const GBODY = Math.min(GROUND.length - 2, Math.max(1, slab.material.body ?? GROUND.length >> 1));

  /** 地面 / 台阶的切面：横向层理，顶面朝上收光 */
  const ground = {
    name: 'ground',
    /** @param {any} ctx */
    paint(ctx) {
      const P = ctx.layers.surface, s = ctx.surface, seed = ctx.seed;
      const body = shapeMask(s.solid, s.w, s.h);
      const crust = shapeFn(0, 0, s.w, s.h, (x, y) => (s.solid[y * s.w + x] && s.up[y * s.w + x] <= 2 ? 1 : 0));
      paintSurface(P, body,
        formRelief({ surface: s, round: px(8), bumps: [[0.02 / S.k, S.len(9)], [0.06 / S.k, S.len(4)]], seed }),
        { ramp: GROUND, body: GBODY, pattern: patternOf('courses', { cell: [px(34), px(6)], seed: seed + 1 }), wear: 0, occ: 255, seed: seed + 1 },
        { z: Z.SURFACE });
      paintSurface(P, crust, formPlane({ pitch: 60 }), { ramp: GROUND, body: GBODY + 1, occ: 255 }, { z: Z.SURFACE, ztest: false });
    },
  };

  const MAP = createTilemap(GRID, { inset: 4 });
  const baked = bakeScene({ grid: GRID, layers: B.stack.layers, stages: [ground, ...ART.stages], view: [W, H], size: B.size, seed: B.seed });
  const palette = buildPalette({ colors: B.colors, ramps: EXTRA_RAMPS });
  const ENV = withUrlEnv(B.stack.apply({ ...B.env, palette: 'plan', areas: [], bloom: { halo: 0 }, lights: { dither: 0.02 } }));
  const LIGHTS = (B.lamps || []).map((/** @type {any} */ l) => ({ ...l, lin: hexToLinear(l.color) }));

  return { name, plan, B, ART, GRID, MAP, baked, palette, ENV, LIGHTS, GROUND, GBODY };
}

const STAGES = {
  roof: buildStage(planRoof, 'roof'),
  club: buildStage(planClub, 'club'),
  bamboo: buildStage(planBamboo, 'bamboo'),
};
const STAGE_ORDER = ['roof', 'club', 'bamboo'];
const STAGE_LABEL = { roof: 'ROOFTOP', club: 'FIGHT CLUB', bamboo: 'BAMBOO' };

/** 某个 x 处可以站的地面：[x, 地面顶 y] @param {any} GRID @param {number} x */
function standAt(GRID, x) {
  for (let e = 2, tx = Math.max(e, Math.min(GRID.w - 1 - e, x >> 3)); tx < GRID.w - e; tx++) {
    for (let ty = 1; ty < GRID.h; ty++) {
      if (GRID.kinds[ty * GRID.w + tx] === 1 && GRID.kinds[(ty - 1) * GRID.w + tx] === 0) return [tx * 8 + 4, ty * 8];
    }
  }
  return [x, GRID.pxH - 8];
}

// ============================================================================================================
// 3. 格斗
// ============================================================================================================
const BODY_H = 42, BODY_W = 14;
const ATTACKS = {
  light: { startup: 3, active: 3, recover: 7, dmg: 4, kb: 70, stun: 11, reach: [12, -34, 22, 20], cost: 0 },
  kick:  { startup: 6, active: 4, recover: 13, dmg: 7, kb: 150, stun: 17, reach: [15, -28, 30, 18], cost: 0 },
  skill: { startup: 10, active: 5, recover: 17, dmg: 13, kb: 210, stun: 26, reach: [15, -38, 34, 28], cost: 40 },
};
const COL = {
  p1: { gi: 0xc8452e, giLo: 0x7a2a1c, skin: 0xe0a878, belt: 0xf2cf6b, hair: 0x33201a },
  p2: { gi: 0x3f7fd4, giLo: 0x26507f, skin: 0xd09a68, belt: 0xd8e6f0, hair: 0x1b1c24 },
};
const START_HP = 100, START_ENERGY = 30, ROUND_SECONDS = 99;
const IDLE_PAD = {
  down: () => false, pressed: () => false, buffered: () => false, consume: () => {}, axisX: () => 0, axisY: () => 0,
};

/** @param {any} ST */
function makeSim(ST) {
  /** @type {any} */
  const sim = { ST, world: null, f: {}, spark: [], hitstop: 0, ko: null, time: ROUND_SECONDS, over: false, message: '', messageT: 0 };

  /** @param {string} id @param {number} sx */
  function makeFighter(id, sx) {
    const [gx, gy] = standAt(ST.GRID, sx);
    const ctl = createPlatformer(sim.world, gx - BODY_W / 2, gy - 30, {
      feel: { BODY_W, BODY_H: 30, RUN_MAX: 130, RUN_ACCEL: 820, RUN_DECEL: 1000, JUMP_SPEED: 300, GRAVITY: 900, MAX_FALL: 460 },
    });
    /** @type {any} */
    const f = {
      id, ctl, hp: START_HP, energy: START_ENERGY, atk: null, atkTick: 0, hitDone: false,
      stun: 0, crouch: false, block: false, facing: id === 'p1' ? 1 : -1,
      pad: (BOT && id === 'p2') ? BOTPAD : (AUTO && id === 'p1') ? AUTOPAD : PADS[id], flash: 0, wins: 0,
    };
    // 输入包装：硬直 / 蹲下 / 防御时限制行动
    f.view = {
      down: (a) => (f.stun > 0 ? false : f.pad.down(a)),
      pressed: (a) => (f.stun > 0 ? false : f.pad.pressed(a)),
      buffered: (a) => (f.stun > 0 ? false : f.pad.buffered(a)),
      consume: (a) => f.pad.consume(a),
      axisX: () => (f.stun > 0 || f.crouch ? 0 : f.pad.axisX()),
      axisY: () => (f.stun > 0 ? 0 : f.pad.axisY()),
    };
    return f;
  }

  sim.reset = () => {
    sim.world = createMoverWorld(ST.MAP);
    sim.f.p1 = makeFighter('p1', Math.round(W * 0.36));
    sim.f.p2 = makeFighter('p2', Math.round(W * 0.64));
    sim.f.p1.facing = 1;
    sim.f.p2.facing = -1;
    sim.spark.length = 0;
    sim.time = ROUND_SECONDS;
    sim.ko = null;
    sim.over = false;
    sim.message = 'FIGHT!';
    sim.messageT = 70;
    sim.hitstop = 0;
  };

  const bodyBox = (/** @type {any} */ f) => {
    const A = f.ctl.anim;
    const h = f.crouch ? 28 : BODY_H;
    return { x: A.x - BODY_W / 2, y: A.y - h, w: BODY_W, h };
  };

  /** @param {any} f @param {string} name */
  function startAttack(f, name) {
    const d = ATTACKS[name];
    if (d.cost && f.energy < d.cost) return;
    f.energy = Math.max(0, f.energy - d.cost);
    f.atk = name;
    f.atkTick = 0;
    f.hitDone = false;
  }

  /** @param {any} f @param {any} other @param {string} name */
  function applyHit(f, other, name) {
    const d = ATTACKS[name];
    const dir = Math.sign(other.ctl.anim.x - f.ctl.anim.x) || f.facing;
    const guard = other.block && other.facing === -dir;
    let dmg = d.dmg, kb = d.kb, stun = d.stun;
    if (guard) {
      dmg = Math.max(1, Math.round(d.dmg * 0.22));
      kb = Math.round(d.kb * 0.35);
      stun = Math.max(6, d.stun >> 1);
      other.energy = Math.min(100, other.energy + 3);
    }
    other.hp = Math.max(0, other.hp - dmg);
    other.stun = stun;
    other.ctl.body.vx = dir * kb;
    if (!guard && d.dmg >= 10) other.ctl.body.vy = -130;
    f.energy = Math.min(100, f.energy + 8);
    if (!guard) other.energy = Math.min(100, other.energy + 5);
    other.flash = 4;
    sim.hitstop = d.dmg >= 10 ? 5 : 3;
    const bb = bodyBox(other);
    sim.spark.push({ x: bb.x + bb.w / 2, y: bb.y + 12, t: 0, life: 16, big: d.dmg >= 10 });
    if (other.hp <= 0) {
      sim.ko = { who: other.id, t: 150 };
      sim.message = 'K.O.';
      sim.messageT = 150;
      sim.over = true;
    }
  }

  /** @param {any} f @param {any} other @param {number} dt */
  function fighterTick(f, other, dt) {
    const A = f.ctl.anim;
    if (f.flash > 0) f.flash--;
    if (f.stun > 0) f.stun--;
    if (sim.over) { f.ctl.update(dt, IDLE_PAD); return; }

    f.crouch = A.grounded && f.stun === 0 && !f.atk && f.pad.down('down');
    f.block = A.grounded && f.stun === 0 && !f.atk && f.pad.down('block');

    if (!f.atk && f.stun === 0 && A.grounded) {
      if (f.pad.pressed('light')) startAttack(f, 'light');
      else if (f.pad.pressed('kick')) startAttack(f, 'kick');
      else if (f.pad.pressed('skill')) startAttack(f, 'skill');
    }
    if (f.atk) {
      const d = ATTACKS[f.atk];
      if (!f.hitDone && f.atkTick >= d.startup && f.atkTick < d.startup + d.active) {
        const [dx, dy, w, h] = d.reach;
        const box = { x: f.facing > 0 ? A.x + dx : A.x - dx - w, y: A.y + dy, w, h };
        const b2 = bodyBox(other);
        if (box.x < b2.x + b2.w && box.x + box.w > b2.x && box.y < b2.y + b2.h && box.y + box.h > b2.y) {
          applyHit(f, other, f.atk);
          f.hitDone = true;
        }
      }
      f.atkTick++;
      if (f.atkTick >= d.startup + d.active + d.recover) f.atk = null;
    }
    if (!f.atk && f.stun === 0) {
      if (f.pad.down('right') && !f.pad.down('left')) f.facing = 1;
      else if (f.pad.down('left') && !f.pad.down('right')) f.facing = -1;
      else if (A.x < other.ctl.anim.x - 2) f.facing = 1;
      else if (A.x > other.ctl.anim.x + 2) f.facing = -1;
    }

    f.ctl.update(dt, f.view);

    if (A.y > H + 80) {
      const [gx, gy] = standAt(ST.GRID, Math.round(W * (f.id === 'p1' ? 0.36 : 0.64)));
      if (f.ctl.place) f.ctl.place(gx - BODY_W / 2, gy - 30);
      else { f.ctl.body.x = gx - BODY_W / 2; f.ctl.body.y = gy - 30; }
    }
  }

  function separate() {
    const a = sim.f.p1.ctl.anim, b = sim.f.p2.ctl.anim;
    const dx = b.x - a.x;
    if (Math.abs(dx) < BODY_W + 6 && Math.abs(a.y - b.y) < 30) {
      const push = ((BODY_W + 6 - Math.abs(dx)) / 2 + 0.4) * 0.5;
      const s = Math.sign(dx) || 1;
      sim.f.p1.ctl.body.x -= s * push;
      sim.f.p2.ctl.body.x += s * push;
    }
  }

  /** @param {number} dt */
  sim.step = (dt) => {
    for (const s of sim.spark) s.t++;
    for (let i = sim.spark.length - 1; i >= 0; i--) if (sim.spark[i].t > sim.spark[i].life) sim.spark.splice(i, 1);
    if (sim.messageT > 0) sim.messageT--;

    if (sim.ko) {
      sim.ko.t--;
      sim.f.p1.ctl.update(dt, IDLE_PAD);
      sim.f.p2.ctl.update(dt, IDLE_PAD);
      if (sim.ko.t <= 0) {
        const winner = sim.ko.who === 'p1' ? 'p2' : 'p1';
        const wins = sim.f[winner].wins + 1;
        sim.reset();
        sim.f[winner].wins = wins;
      }
      return;
    }
    if (sim.hitstop > 0) { sim.hitstop--; return; }

    sim.time = Math.max(0, sim.time - dt);
    if (sim.time <= 0) {
      const a = sim.f.p1.hp, b = sim.f.p2.hp;
      sim.ko = { who: a >= b ? 'p2' : 'p1', t: 150 };
      sim.message = a === b ? 'DRAW' : 'TIME UP';
      sim.messageT = 150;
      sim.over = true;
      return;
    }

    sim.world.update(dt);
    if (BOT) botTick(sim.f.p2, sim.f.p1);
    if (AUTO) autoTick(sim.f.p1);
    fighterTick(sim.f.p1, sim.f.p2, dt);
    fighterTick(sim.f.p2, sim.f.p1, dt);
    separate();
  };

  sim.reset();
  return sim;
}

// ============================================================================================================
// 4. 画角色（batch 原语，跟着引擎光照走）
// ============================================================================================================
/** @param {any} r @param {any} f */
function drawFighter(r, f) {
  const A = f.ctl.anim;
  const b = r.batch;
  const c = COL[f.id];
  const x = Math.round(A.x), y = Math.round(A.y);
  const dir = f.facing;
  const HGT = f.crouch ? 30 : 42;
  const top = y - HGT;
  const hipY = top + HGT * 0.55;
  const shY = top + HGT * 0.28;
  const headY = top + HGT * 0.13;
  const tint = f.flash > 0 ? 0xffd9c4 : null;

  r.fx.ellipse(x, y - 1, 11, 3, 0x000000, 0.3);

  const phase = A.tick * 0.34 + (f.id === 'p1' ? 0 : 1.7);
  const run = A.state === 'run';
  const swing = run ? Math.sin(phase) * 4.5 : 0;
  const bob = run ? Math.abs(Math.cos(phase)) * 1.6 : 0;
  const air = !A.grounded;
  const legCol = tint || c.giLo;
  const armCol = tint || c.skin;

  if (f.atk === 'kick' && f.atkTick > 1) {
    b.capsule(x - 3, hipY - bob, x - 6, y - 1, 3.8, 3.0, legCol);
    b.capsule(x + 2, hipY - bob, x + dir * 24, y - 18, 3.8, 2.8, legCol);
    b.capsule(x + dir * 19, y - 21, x + dir * 24, y - 16, 4.2, 3.2, tint || 0x1a1a20);
  } else if (air) {
    b.capsule(x - 3, hipY - bob, x - 6, y - 6, 3.8, 3.0, legCol);
    b.capsule(x + 3, hipY - bob, x + 8, y - 5, 3.8, 3.0, legCol);
  } else {
    b.capsule(x - 3, hipY - bob, x - 4 + swing, y - 1, 3.8, 3.0, legCol);
    b.capsule(x + 3, hipY - bob, x + 4 - swing, y - 1, 3.8, 3.0, legCol);
  }

  b.capsule(x, shY + 3, x - (f.atk === 'light' ? dir * 2 : 0), hipY - bob + 1, 6.6, 5.6, tint || c.gi);
  b.rect(x - 6, hipY - bob - 3, 12, 3, tint || c.belt);
  b.circle(x, headY - bob + 2, 7, tint || c.skin);
  b.capsule(x - 6, headY - bob - 1, x + 6, headY - bob - 2, 3.4, 3.4, tint || c.hair);

  const handY = shY + 7 - bob;
  if (f.atk === 'skill') {
    const reach = Math.min(1, f.atkTick / 6);
    const hx = x + dir * (6 + 14 * reach);
    b.capsule(x - 5, shY + 2 - bob, hx - 4, handY, 3.6, 2.8, armCol);
    b.capsule(x + 5, shY + 2 - bob, hx, handY + 2, 3.6, 2.8, armCol);
  } else if (f.atk === 'light') {
    const reach = Math.min(1, Math.max(0, (f.atkTick - 1) / 3));
    b.capsule(x + dir * 3, shY + 3 - bob, x + dir * (5 + 14 * reach), shY + 3 - bob, 3.6, 2.8, armCol);
    b.capsule(x - dir * 3, shY + 3 - bob, x - dir * 5, handY + 3, 3.6, 2.8, armCol);
  } else if (f.block) {
    b.capsule(x + dir * 3, shY - bob, x + dir * 10, shY + 9 - bob, 3.6, 3.2, armCol);
    b.capsule(x + dir * 1, shY + 8 - bob, x + dir * 10, shY + 2 - bob, 3.6, 3.2, armCol);
  } else {
    b.capsule(x - 5, shY + 2 - bob, x - 6 - swing * 0.4, handY, 3.6, 2.8, armCol);
    b.capsule(x + 5, shY + 2 - bob, x + 6 + swing * 0.4, handY, 3.6, 2.8, armCol);
  }

  if (f.atk === 'skill' && f.atkTick < ATTACKS.skill.startup) {
    const k = f.atkTick / ATTACKS.skill.startup;
    r.fx.glow(x + dir * 12, shY + 3, 7 + 9 * k, 0x7fe8ff, 0.35 + 0.35 * k);
  }
}

// ============================================================================================================
// 5. HUD 与改键面板
// ============================================================================================================
const INK = 0xf4ead4, DIM = 0x94a0b0;
const FONT_BIG = scaleFont(FONT_BOLD, 2);

const BTN_STAGE = STAGE_ORDER.map((id, i) => ({ id, x: 250 + i * 96, y: 332, w: 90, h: 16 }));
const SET_ROWS = [];
ACTIONS.forEach((a, i) => {
  SET_ROWS.push({ p: 'p1', a, x: 120, y: 96 + i * 26, w: 172, h: 22 });
  SET_ROWS.push({ p: 'p2', a, x: 348, y: 96 + i * 26, w: 172, h: 22 });
});

function keyName(code) {
  if (!code) return '---';
  return code.replace(/^Key/, '').replace(/^Digit/, '').replace(/^Arrow/, '').replace(/^Numpad/, 'NUM');
}

/** @param {any} ui @param {any} sim @param {string} stageName */
function drawHud(ui, sim, stageName) {
  const f1 = sim.f.p1, f2 = sim.f.p2;
  const barW = 208, barH = 11;

  ui.rect(12, 10, barW, barH, 0x05070b, 0.9);
  ui.rect(13, 11, (barW - 2) * (f1.hp / START_HP), barH - 2, f1.hp > 30 ? 0x62c86a : 0xd4543a);
  ui.rect(12, 24, barW * 0.6, 3, 0x05070b, 0.9);
  ui.rect(13, 25, (barW * 0.6 - 2) * (f1.energy / 100), 1, 0x7fd8f0);

  ui.rect(W - 12 - barW, 10, barW, barH, 0x05070b, 0.9);
  ui.rect(W - 12 - barW + 1, 11, (barW - 2) * (f2.hp / START_HP), barH - 2, f2.hp > 30 ? 0x62c86a : 0xd4543a);
  ui.rect(W - 12 - barW * 0.6, 24, barW * 0.6, 3, 0x05070b, 0.9);
  ui.rect(W - 12 - barW * 0.6 + 1, 25, (barW * 0.6 - 2) * (f2.energy / 100), 1, 0x7fd8f0);

  font.draw(ui, 'P1', 14, 32, { font: FONT_TINY, color: 0xf0d8a8 });
  font.draw(ui, 'P2', W - 26, 32, { font: FONT_TINY, color: 0xa8d0f0 });
  font.draw(ui, String(Math.ceil(sim.time)), W / 2, 4, { font: FONT_BIG, color: INK, align: 'center', shadow: 0x000000 });
  font.draw(ui, STAGE_LABEL[stageName], W / 2, 30, { font: FONT_TINY, color: DIM, align: 'center' });
  if (f1.wins || f2.wins) font.draw(ui, `${f1.wins}-${f2.wins}`, W / 2 - 46, 20, { font: FONT_TINY, color: 0xf2cf6b });

  if (sim.messageT > 0 && sim.message) {
    const a = Math.min(1, sim.messageT / 20);
    const tw = sim.message.length * 12;
    ui.rect(W / 2 - tw - 8, 142, tw * 2 + 16, 38, 0x000000, 0.6 * a);
    font.draw(ui, sim.message, W / 2, 148, { font: FONT_BIG, color: 0xfff3d6, align: 'center', shadow: 0x120a04 });
  }

  ui.rect(0, H - 26, W, 26, 0x05070b, 0.72);
  font.draw(ui, 'P1 WASD + F G H T     P2 ARROWS + J K L I     R ROUND     M KEYS', 10, H - 20, { font: FONT_TINY, color: DIM });

  for (const btn of BTN_STAGE) {
    const on = btn.id === stageName;
    ui.rect(btn.x, btn.y, btn.w, btn.h, on ? 0x1d2a3a : 0x0a0e14, 0.92);
    ui.rect(btn.x, btn.y, btn.w, 1, on ? 0x5f9fd0 : 0x212a36);
    font.draw(ui, `${STAGE_ORDER.indexOf(btn.id) + 1} ${STAGE_LABEL[btn.id]}`, btn.x + btn.w / 2, btn.y + 5, { font: FONT_TINY, color: on ? 0xcfe6ff : 0x6f7d8e, align: 'center' });
  }
}

/** @param {any} ui */
function drawSettings(ui) {
  ui.rect(0, 0, W, H, 0x05070b, 0.86);
  const x0 = 96, y0 = 40, pw = 448, ph = 296;
  ui.rect(x0, y0, pw, ph, 0x0d1219, 0.98);
  ui.rect(x0, y0, pw, 2, 0x3d6f9a);
  font.draw(ui, 'KEY BINDINGS', x0 + 16, y0 + 12, { font: FONT_BOLD, color: 0xd8ecff });
  font.draw(ui, 'CLICK A ROW THEN PRESS A KEY   ESC CLOSE   F5 DEFAULTS', x0 + 16, y0 + 24, { font: FONT_TINY, color: 0x6f8ea8 });
  font.draw(ui, 'PLAYER 1', 120, 82, { font: FONT_TINY, color: 0xf0b070 });
  font.draw(ui, 'PLAYER 2', 348, 82, { font: FONT_TINY, color: 0x80b8f0 });

  for (const row of SET_ROWS) {
    const active = rebind && rebind.p === row.p && rebind.a === row.a;
    ui.rect(row.x, row.y, row.w, row.h, active ? 0x2a3f57 : 0x121a24, 1);
    ui.rect(row.x, row.y, 1, row.h, row.p === 'p1' ? 0x8a4c2c : 0x2c5a8a);
    font.draw(ui, LABELS[row.a], row.x + 8, row.y + 7, { font: FONT_TINY, color: 0x9fb0c0 });
    font.draw(ui, active ? 'PRESS A KEY' : keyName(KEYS[row.p][row.a]), row.x + row.w - 8, row.y + 7, { font: FONT_TINY, color: active ? 0xffd880 : 0xe4eef8, align: 'right' });
  }
  font.draw(ui, 'TWO ACTIONS CANNOT SHARE A KEY', x0 + 16, y0 + ph - 16, { font: FONT_TINY, color: 0x5d7386 });
}

// ============================================================================================================
// 6. 场景
// ============================================================================================================
let activeSim = /** @type {any} */ (null);
let activeScene = 'roof';
let switching = false;

/** @param {any} app */
function handleClicks(app) {
  const P = app.input.pointer;
  if (!P || !P.pressed) return;
  const cx = P.x, cy = P.y;
  if (settingsOpen) {
    for (const row of SET_ROWS) {
      if (cx >= row.x && cx <= row.x + row.w && cy >= row.y && cy <= row.y + row.h) { rebind = { p: row.p, a: row.a }; return; }
    }
    return;
  }
  for (const btn of BTN_STAGE) {
    if (cx >= btn.x && cx <= btn.x + btn.w && cy >= btn.y && cy <= btn.y + btn.h && btn.id !== activeScene && !switching) {
      switching = true;
      app.switchTo(btn.id).finally(() => { switching = false; });
      return;
    }
  }
}

/** @param {string} stageName */
function makeScene(stageName) {
  const ST = STAGES[stageName];
  return (/** @type {any} */ app) => {
    const sim = makeSim(ST);
    return {
      camera: { x: 0, y: 0 },
      enter() {
        activeSim = sim;
        activeScene = stageName;
        registerPalette('plan', ST.palette);
        app.renderer.setEnvironment(ST.ENV);
        app.renderer.preloadPalette('plan');
        app.setLayers(ST.baked);
        sim.reset();
      },
      update(/** @type {number} */ dt) {
        handleClicks(app);
        if (settingsOpen) return;
        sim.step(dt);
      },
      render(/** @type {any} */ r) {
        r.batch.style({ z: Z.ACTOR, outline: 0x090b10, shade: 'round', occ: 0 });
        r.fx.style({ blend: 'add', lit: false, z: 0, gain: 1 });
        for (const l of ST.LIGHTS) r.addLight({ x: l.x, y: l.y, color: l.lin, intensity: 1, radius: l.radius });
        if (!CLEAN && sim.f.p1) { drawFighter(r, sim.f.p1); drawFighter(r, sim.f.p2); }
        if (CLEAN) return;
        for (const s of sim.spark) {
          const k = s.t / s.life, a = 1 - k;
          const rad = (s.big ? 10 : 6) * (0.5 + k);
          r.fx.glow(s.x, s.y, rad * 2, s.big ? 0xffd27a : 0xfff0c0, 0.4 * a);
          r.fx.star(s.x, s.y, rad, 0xffffff, a);
          for (let i = 0; i < 4; i++) {
            const ang = i * 1.57 + 0.4;
            r.fx.band(s.x, s.y, s.x + Math.cos(ang) * rad * 2.4, s.y + Math.sin(ang) * rad * 2.4, 2, 0.5, 0xffb060, a * 0.75);
          }
        }
      },
      drawUi(/** @type {any} */ ui) {
        drawHud(ui, sim, stageName);
        if (settingsOpen) drawSettings(ui);
      },
      inspect() {
        const A1 = sim.f.p1.ctl.anim, A2 = sim.f.p2.ctl.anim;
        return {
          stage: stageName,
          hp1: Math.round(sim.f.p1.hp), hp2: Math.round(sim.f.p2.hp),
          e1: Math.round(sim.f.p1.energy), e2: Math.round(sim.f.p2.energy),
          p1: { x: Math.round(A1.x), y: Math.round(A1.y), state: A1.state, grounded: !!A1.grounded, atk: sim.f.p1.atk },
          p2: { x: Math.round(A2.x), y: Math.round(A2.y), state: A2.state, grounded: !!A2.grounded, atk: sim.f.p2.atk },
          time: Math.ceil(sim.time), over: sim.over, settings: settingsOpen,
          x1: Math.round(A1.x), y1: Math.round(A1.y), x2: Math.round(A2.x), y2: Math.round(A2.y), tk: A1.tick,
        };
      },
      boxes() {
        const b1 = sim.f.p1.ctl.anim, b2 = sim.f.p2.ctl.anim;
        return [
          { name: 'p1', role: 'hero', state: sim.f.p1.atk || b1.state, x: b1.x - BODY_W / 2, y: b1.y - BODY_H, w: BODY_W, h: BODY_H },
          { name: 'p2', state: sim.f.p2.atk || b2.state, x: b2.x - BODY_W / 2, y: b2.y - BODY_H, w: BODY_W, h: BODY_H },
        ];
      },
    };
  };
}

// ============================================================================================================
// 7. 启动
// ============================================================================================================
const canvas = /** @type {HTMLCanvasElement} */ (document.getElementById('view'));
const startStage = STAGES[/** @type {keyof typeof STAGES} */ (new URLSearchParams(location.search).get('stage') || 'roof')] ? (new URLSearchParams(location.search).get('stage') || 'roof') : 'roof';

const app = await createApp({
  canvas, width: W, height: H, seed: 1,
  scenes: { roof: makeScene('roof'), club: makeScene('club'), bamboo: makeScene('bamboo') },
  initial: /** @type {any} */ (startStage),
  input: { preset: 'platformer' },
  rendererOptions: { depth: STAGES.roof.B.stack.depth },
  audio: { manifest: {}, storageKey: 'pocketduel.audio' },
  onTick() {
    TICK++;
    pressedCodes.clear();
    for (const p of ['p1', 'p2']) for (const a of ACTIONS) if (buffer[p][a] > 0) buffer[p][a]--;
  },
});

onGlobalKey = (code) => {
  if (settingsOpen) {
    if (code === 'Escape') { settingsOpen = false; rebind = null; }
    if (code === 'F5') { Object.assign(KEYS, JSON.parse(JSON.stringify(DEFAULTS))); saveKeys(); }
    return;
  }
  if (code === 'KeyM') { settingsOpen = true; rebind = null; return; }
  if (code === 'KeyR' && !switching && activeSim) { activeSim.reset(); return; }
  const pick = { Digit1: 'roof', Digit2: 'club', Digit3: 'bamboo' }[code];
  if (pick && pick !== activeScene && !switching) {
    switching = true;
    app.switchTo(pick).finally(() => { switching = false; });
  }
};

app.start();
canvas.tabIndex = 0;
canvas.focus();
if (new URLSearchParams(location.search).get('keys') === '1') settingsOpen = true;
const __px = /** @type {any} */ (globalThis).__px;
if (__px) __px.game = () => ({ stage: activeScene, settings: settingsOpen, keys: KEYS });
