// The geometry of stage 0. Pure numbers: nothing here knows of the screen.
// Metres everywhere. X is right, Z is down on the top view, Y is up, as in Godot.

import clip from 'polygon-clipping';
import { LIMITS } from './limits.js';
import { pour } from './slope.js';
import { leaning } from './wall.js';
import { follow, followed, meetsLeaning, slant } from './solid.js';
import { cutTop, flatTop, slopingTop } from './top.js';
import { span } from './bridge.js';

/** Heights a terrace can have over what it stands on. Above the last of them it goes on in whole layers. */
export const LAYER = LIMITS.layer;
export const STEPS = LIMITS.heights;
export const HIGHEST = LIMITS.highest;
const TALLEST = STEPS.at(-1);
/** Height keys go in steps of this. */
export const KEY_STEP = LIMITS.key_step;

/** The same ranges and colours as map_heights.gd in the game. */
export const CATEGORIES = [
  { key: 'step', title: 'Step', to: LIMITS.step_to, color: '#eceff2' },
  { key: 'jump', title: 'Jump', to: LIMITS.jump_to, color: '#5cc257' },
  { key: 'grab', title: 'Grab', to: LIMITS.grab_to, color: '#f2d440' },
  { key: 'layer', title: 'Layer', to: LIMITS.layer_to, color: '#ed8026' },
  { key: 'cliff', title: 'Cliff', to: Infinity, color: '#eb382e' },
  { key: 'climb', title: 'Climb', to: Infinity, color: '#3885eb' }, // No height: where a climb meets an edge.
  { key: 'bridge', title: 'Bridge', to: Infinity, color: '#b98cff' }, // Likewise where a bridge meets it.
];
export const CLIMB = CATEGORIES.findIndex((c) => c.key === 'climb');
export const BRIDGE = CATEGORIES.findIndex((c) => c.key === 'bridge');

/** A slope steeper than this is warned about, in degrees: the same as in the game. */
export const STEEPEST = LIMITS.steepest;
/** The part of a ramp or slope at each end where it eases in and out. */
const SOFT = 0.2;

/** A climb is at least two layers, and those may vary by a metre. */
export const LEAST_CLIMB = LIMITS.least_climb;
/** An area drawn to within this of an edge has reached it. */
const TOUCH = 0.1;
const PROUD = 0.08;

const FULL = 0.75; // How square a simple shape is: 0.55 is a circle, and 1 nearly a square.

const NEAR = 0.05; // How far beside an edge the surface is looked up.
const FLAT = 0.01; // Less than this is no drop,
const UNEVEN = 0.04; // and on a sloping top, where triangles only nearly follow each other, less than this.
export const PIECE = 1; // Metres between points on a curve.

export function category(drop) {
  return CATEGORIES.findIndex((c) => drop <= c.to + 0.02);
}

export function snapHeight(h) {
  if (h > TALLEST) return Math.min(Math.max(TALLEST, Math.round(h / LAYER) * LAYER), HIGHEST);
  return STEPS.reduce((best, s) => (Math.abs(s - h) < Math.abs(best - h) ? s : best));
}

export function stepHeight(h, way) {
  if (way > 0) return h >= TALLEST ? Math.min(h + LAYER, HIGHEST) : STEPS.find((s) => s > h);
  if (h > TALLEST) return h - LAYER;
  return [...STEPS].reverse().find((s) => s < h) ?? STEPS[0];
}

/** Handles of each point, as offsets from it. A smooth point works out its own. */
export function handles(points, closed = true) {
  const n = points.length;
  return points.map((p, i) => {
    if (p.kind === 'corner') return { in: [0, 0], out: [0, 0] };
    if (p.kind === 'free') return { in: p.in, out: p.out };
    const a = !closed && i === 0 ? p : points[(i + n - 1) % n];
    const b = !closed && i === n - 1 ? p : points[(i + 1) % n];
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const long = Math.hypot(dx, dz) || 1;
    const back = Math.hypot(p.x - a.x, p.z - a.z) / 3;
    const on = Math.hypot(b.x - p.x, b.z - p.z) / 3;
    return { in: [(-dx / long) * back, (-dz / long) * back], out: [(dx / long) * on, (dz / long) * on] };
  });
}

export function bezier(a, h1, h2, b, t) {
  const u = 1 - t;
  const w = [u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t];
  return [
    w[0] * a.x + w[1] * (a.x + h1[0]) + w[2] * (b.x + h2[0]) + w[3] * b.x,
    w[0] * a.z + w[1] * (a.z + h1[1]) + w[2] * (b.z + h2[1]) + w[3] * b.z,
  ];
}

/** A simple shape that just fills a box: four points, and between a circle and a square. */
export function rounded(x0, z0, x1, z1) {
  const [x, z] = [(x0 + x1) / 2, (z0 + z1) / 2];
  const [w, h] = [(Math.abs(x1 - x0) / 2) * FULL, (Math.abs(z1 - z0) / 2) * FULL];
  const [left, right, low, high] = [Math.min(x0, x1), Math.max(x0, x1), Math.min(z0, z1), Math.max(z0, z1)];
  return [
    { x: left, z, kind: 'free', in: [0, h], out: [0, -h] },
    { x, z: low, kind: 'free', in: [-w, 0], out: [w, 0] },
    { x: right, z, kind: 'free', in: [0, -h], out: [0, h] },
    { x, z: high, kind: 'free', in: [w, 0], out: [-w, 0] },
  ];
}

/** The curve as a run of short lines, closed or open. `from` says which point each one comes after, and `at` also how far on its way to the next. */
export function sample(points, closed = true) {
  const hs = handles(points, closed);
  const line = [];
  const from = [];
  const at = [];
  points.forEach((a, i) => {
    if (!closed && i === points.length - 1) {
      line.push([a.x, a.z]);
      from.push(i - 1);
      at.push(i);
      return;
    }
    const j = (i + 1) % points.length;
    const b = points[j];
    const h1 = hs[i].out;
    const h2 = hs[j].in;
    const straight = !h1[0] && !h1[1] && !h2[0] && !h2[1];
    const rough = Math.hypot(b.x - a.x, b.z - a.z) + Math.hypot(...h1) + Math.hypot(...h2);
    const many = straight ? 1 : Math.min(Math.max(Math.ceil(rough / PIECE), 4), 80);
    for (let k = 0; k < many; k++) {
      const p = bezier(a, h1, h2, b, k / many);
      const last = line[line.length - 1];
      if (last && Math.hypot(p[0] - last[0], p[1] - last[1]) < 1e-4) continue;
      line.push(p);
      from.push(i);
      at.push(i + k / many);
    }
  });
  return { line, from, at };
}

export function area(line) {
  let sum = 0;
  for (let i = 0, j = line.length - 1; i < line.length; j = i++) sum += line[j][0] * line[i][1] - line[i][0] * line[j][1];
  return sum / 2;
}

export function centroid(line) {
  const a = area(line);
  if (Math.abs(a) < 1e-6) return line[0];
  let x = 0;
  let z = 0;
  for (let i = 0, j = line.length - 1; i < line.length; j = i++) {
    const c = line[j][0] * line[i][1] - line[i][0] * line[j][1];
    x += (line[j][0] + line[i][0]) * c;
    z += (line[j][1] + line[i][1]) * c;
  }
  return [x / (6 * a), z / (6 * a)];
}

export function inside(line, x, z) {
  let yes = false;
  for (let i = 0, j = line.length - 1; i < line.length; j = i++) {
    const a = line[i];
    const b = line[j];
    if (a[1] > z !== b[1] > z && x < ((b[0] - a[0]) * (z - a[1])) / (b[1] - a[1]) + a[0]) yes = !yes;
  }
  return yes;
}

export function boxOf(line) {
  const box = [Infinity, Infinity, -Infinity, -Infinity];
  for (const [x, z] of line) {
    box[0] = Math.min(box[0], x);
    box[1] = Math.min(box[1], z);
    box[2] = Math.max(box[2], x);
    box[3] = Math.max(box[3], z);
  }
  return box;
}

/** Where along a-b the line c-d crosses it, 0 to 1, or -1. */
export function crossing(a, b, c, d) {
  const rx = b[0] - a[0];
  const rz = b[1] - a[1];
  const sx = d[0] - c[0];
  const sz = d[1] - c[1];
  const by = rx * sz - rz * sx;
  if (Math.abs(by) < 1e-9) return -1;
  const t = ((c[0] - a[0]) * sz - (c[1] - a[1]) * sx) / by;
  const u = ((c[0] - a[0]) * rz - (c[1] - a[1]) * rx) / by;
  return t >= 0 && t <= 1 && u >= 0 && u <= 1 ? t : -1;
}

export function crossesItself(line) {
  const n = line.length;
  for (let i = 0; i < n; i++) {
    for (let j = i + 2; j < n; j++) {
      if (i === 0 && j === n - 1) continue;
      if (crossing(line[i], line[(i + 1) % n], line[j], line[(j + 1) % n]) >= 0) return true;
    }
  }
  return false;
}

/** Metres along a closed line, and what is at each of them. */
export class Walk {
  constructor(line, way) {
    this.line = line;
    this.way = way;
    this.places = [0];
    for (let i = 0; i < line.length; i++) {
      const a = line[i];
      const b = line[(i + 1) % line.length];
      this.places.push(this.places[i] + Math.hypot(b[0] - a[0], b[1] - a[1]));
    }
    this.length = this.places[line.length];
  }

  /** Which corner comes before a place, and how far on its way to the next one it is. */
  find(place) {
    const s = ((place % this.length) + this.length) % this.length;
    let lo = 0;
    let hi = this.line.length - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (this.places[mid] <= s) lo = mid;
      else hi = mid - 1;
    }
    return [lo, (s - this.places[lo]) / (this.places[lo + 1] - this.places[lo] || 1)];
  }

  at(place) {
    const [lo, t] = this.find(place);
    const a = this.line[lo];
    const b = this.line[(lo + 1) % this.line.length];
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  }

  nearest(x, z) {
    let best = Infinity;
    let place = 0;
    this.line.forEach((a, i) => {
      const b = this.line[(i + 1) % this.line.length];
      const { t, off } = onto(a, b, x, z);
      if (off < best) {
        best = off;
        place = this.places[i] + t * (this.places[i + 1] - this.places[i]);
      }
    });
    return place;
  }

  /** Straight out from the line, evened out over `soft` metres so that corners turn gently. */
  out(place, soft) {
    const a = this.at(place - soft / 2);
    const b = this.at(place + soft / 2);
    const long = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
    return [((b[1] - a[1]) / long) * this.way, (-(b[0] - a[0]) / long) * this.way];
  }
}

export function onto(a, b, x, z) {
  const dx = b[0] - a[0];
  const dz = b[1] - a[1];
  const t = Math.min(Math.max(((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz || 1), 0), 1);
  const at = [a[0] + dx * t, a[1] + dz * t];
  return { t, at, off: Math.hypot(at[0] - x, at[1] - z) };
}

/** Straight out from a terrace's outline at the place nearest to x, z. */
export function normalAt(s, x, z, soft = 1) {
  const walk = new Walk(s.line, s.way);
  const place = walk.nearest(x, z);
  return { at: walk.at(place), out: walk.out(place, soft) };
}

const smooth = (t) => t * t * (3 - 2 * t);

/** Evenly steep, but for the ends, where it eases in and out. */
export function rise(t) {
  const steep = 1 / (1 - SOFT);
  if (t < SOFT) return (steep * t * t) / (2 * SOFT);
  if (t > 1 - SOFT) return 1 - (steep * (1 - t) * (1 - t)) / (2 * SOFT);
  return steep * (t - SOFT / 2);
}

/**
 * A ramp along the edge of a terrace, from its foot to its ledge. Each end is a normal: a line straight
 * from the edge. How long it is, is how wide the ramp is there, and the side it is on says whether that
 * end lies outside the terrace (above 0) or is cut into it (below 0). Both sides glide from one normal to
 * the other.
 */
function lay(ramp, terrace, ground) {
  const walk = new Walk(terrace.line, terrace.way);
  const from = walk.nearest(ramp.foot.x, ramp.foot.z);
  const to = walk.nearest(ramp.ledge.x, ramp.ledge.z);
  const ahead = (to - from + walk.length) % walk.length;
  const way = ahead <= walk.length / 2 ? 1 : -1;
  const far = way > 0 ? ahead : walk.length - ahead;
  // Every point of the outline on the way, and no more than a piece between two of them.
  const stops = [0, far];
  for (const p of walk.places.slice(0, -1)) {
    const off = (((p - from) * way) % walk.length + walk.length) % walk.length;
    if (off > 0.01 && off < far - 0.01) stops.push(off);
  }
  stops.sort((a, b) => a - b);
  const all = [];
  stops.forEach((off, i) => {
    if (i) {
      const many = Math.ceil((off - stops[i - 1]) / PIECE - 1e-6);
      for (let k = 1; k < many; k++) all.push(stops[i - 1] + ((off - stops[i - 1]) * k) / many);
    }
    all.push(off);
  });
  const soft = Math.max(Math.abs(ramp.foot.out), Math.abs(ramp.ledge.out), 1);
  const low = [Math.min(ramp.foot.out, 0), Math.max(ramp.foot.out, 0)];
  const high = [Math.min(ramp.ledge.out, 0), Math.max(ramp.ledge.out, 0)];
  const cuts = all.map((off) => {
    const t = far > 0 ? off / far : 0;
    const on = walk.at(from + way * off);
    // At the ends it is the normal that is drawn there, further in it turns gently round corners.
    const out = walk.out(from + way * off, Math.min(1 + Math.min(off, far - off), soft));
    const inner = low[0] + (high[0] - low[0]) * smooth(t);
    const outer = low[1] + (high[1] - low[1]) * smooth(t);
    return { inner: [on[0] + out[0] * inner, on[1] + out[1] * inner], outer: [on[0] + out[0] * outer, on[1] + out[1] * outer], on: [Math.abs(inner) < 1e-6, Math.abs(outer) < 1e-6] };
  });
  // As steep all the way, measured along its middle.
  let long = 0;
  const along = cuts.map((c, i) => {
    if (i) {
      const b = cuts[i - 1];
      long += Math.hypot(c.inner[0] + c.outer[0] - b.inner[0] - b.outer[0], c.inner[1] + c.outer[1] - b.inner[1] - b.outer[1]) / 2;
    }
    return long;
  });
  const top = terrace.height(...walk.at(to));
  const base = Math.min(ground(...walk.at(from), walk.out(from, 1)), top);
  // Where the land is uneven, each side of the ramp starts and ends level with it.
  const [first, last] = [cuts[0], cuts[cuts.length - 1]];
  const tilt = [first, last].map((c, k) => ['inner', 'outer'].map((side) => (k ? terrace.height(...c[side]) - top : ground(...c[side]) - base)));
  const tilted = tilt.flat().some((v) => Math.abs(v) > 1e-6) && (terrace.sloped || ground.sloped);
  cuts.forEach((c, i) => {
    const up = rise(long ? along[i] / long : 0);
    c.y = base + (top - base) * up;
    // And where it is cut into the terrace, it never rises over it.
    c.ys = tilted ? [c.inner, c.outer].map((p, n) => Math.min(c.y + tilt[0][n] * (1 - up) + tilt[1][n] * up, terrace.height(...p))) : [c.y, c.y];
  });
  // Round it once: up along the outer side, and back along the inner. `edge` marks what is the terrace's own edge.
  const line = [...cuts.map((c) => c.outer), ...cuts.map((c) => c.inner).reverse()];
  const edge = [...cuts.map((c) => c.on[1]), ...cuts.map((c) => c.on[0]).reverse()];
  const steep = long > 0.01 ? (Math.atan(((top - base) / long) / (1 - SOFT)) * 180) / Math.PI : 90;
  const height = (x, z) => {
    for (let i = 1; i < cuts.length; i++) {
      const a = cuts[i - 1];
      const b = cuts[i];
      if (!inside([a.outer, b.outer, b.inner, a.inner], x, z)) continue;
      const da = apart(a, x, z);
      const db = apart(b, x, z);
      if (tilted) {
        const [ya, yb] = [a, b].map((c) => c.ys[0] + (c.ys[1] - c.ys[0]) * onto(c.inner, c.outer, x, z).t);
        return ya + ((yb - ya) * da) / (da + db || 1);
      }
      return a.y + ((b.y - a.y) * da) / (da + db || 1);
    }
    // In a hair between two of them.
    let near = cuts[0];
    let best = Infinity;
    for (const c of cuts) {
      const { off } = onto(c.inner, c.outer, x, z);
      if (off < best) [best, near] = [off, c];
    }
    return tilted ? near.ys[0] + (near.ys[1] - near.ys[0]) * onto(near.inner, near.outer, x, z).t : near.y;
  };
  return { id: ramp.id, ramp, tilted, owner: terrace, cuts, line, edge, box: boxOf(line), way: Math.sign(area(line)) || 1, crossed: far < 1 || crossesItself(line), base, top, long, steep, height, pieces: [], flat: top - base < FLAT };
}

/** How far a place is from the line that a cut lies on. */
function apart(cut, x, z) {
  const dx = cut.outer[0] - cut.inner[0];
  const dz = cut.outer[1] - cut.inner[1];
  return Math.abs((x - cut.inner[0]) * dz - (z - cut.inner[1]) * dx) / (Math.hypot(dx, dz) || 1);
}

/** Everything that is drawn, worked out from the map. */
export function shape(map) {
  // What a terrace stands on is worked out before it. `top` is its highest level, `height` the level at a place,
  // and `under` that of what it stands on. A place outside of it counts as the nearest one on its edge.
  const ready = new Map();
  const raise = (t) => {
    if (ready.has(t.id)) return ready.get(t.id);
    ready.set(t.id, null); // Never round in a ring.
    const on = map.terraces.find((o) => o.id === t.standsOn);
    const parent = on ? raise(on) : null;
    const made = slopingTop(t, parent) ?? flatTop(t, parent);
    Object.assign(made, { id: t.id, terrace: t, parent, closed: true, box: boxOf(made.line), way: Math.sign(area(made.line)) || 1, pieces: [], slopes: [] });
    // Drawn from above in this order: always after what it stands on.
    made.order = parent ? Math.max(made.top, parent.order + 1e-3) : made.top;
    ready.set(t.id, made);
    return made;
  };
  const all = map.terraces.map(raise);
  const slopes = []; // Ramps too: what falls from a terrace to the level below.
  const within = (s, x, z) => x >= s.box[0] && x <= s.box[2] && z >= s.box[1] && z <= s.box[3] && inside(s.line, x, z);
  /** The highest thing at a place: its height, and what it is. A slope takes the place of its terrace. */
  const find = (x, z, lands = all, ramps = slopes) => {
    let level = 0;
    let one = null;
    let cut = null;
    for (const r of ramps) {
      if (!within(r, x, z)) continue;
      (cut ??= new Set()).add(r.owner);
      const h = r.height(x, z);
      if (h > level || !one) [level, one] = [h, r];
    }
    for (const s of lands) {
      if (s.top <= level || cut?.has(s) || !within(s, x, z)) continue;
      const h = s.height(x, z);
      if (h > level) [level, one] = [h, s];
    }
    return { level, one };
  };
  const surface = (x, z, lands, ramps) => find(x, z, lands, ramps).level;
  const below = (owner, at, out) => {
    let base = 0;
    const x = at[0] + out[0] * NEAR;
    const z = at[1] + out[1] * NEAR;
    for (const s of all) if (s !== owner && s.top > base && within(s, x, z)) base = Math.max(base, s.height(x, z));
    return Math.min(base, owner.height(x, z));
  };
  const standsOn = (s, owner) => {
    for (let o = s; o; o = o.parent) if (o === owner) return true;
    return false;
  };
  for (const ramp of map.ramps ?? []) {
    const owner = all.find((s) => s.id === ramp.terrace);
    if (!owner) continue;
    // The ground at its foot, as it is without any slopes: right outside of an edge, or at a place, also in under the terrace.
    const ground = (x, z, out) => {
      if (out) return below(owner, [x, z], out);
      let base = 0;
      for (const s of all) if (s.top > base && !standsOn(s, owner) && within(s, x, z)) base = Math.max(base, s.height(x, z));
      return base;
    };
    ground.sloped = all.some((s) => s.sloped && !standsOn(s, owner));
    const made = lay(ramp, owner, ground);
    slopes.push(made);
    owner.slopes.push(made);
  }
  const land = (x, z) => find(x, z, all, []).one;
  for (const slope of map.slopes ?? []) {
    const owner = all.find((s) => s.id === slope.terrace);
    if (!owner) continue;
    const made = pour(slope, owner, all, land);
    slopes.push(made);
    owner.slopes.push(made);
  }
  const every = [...all, ...slopes];
  const touch = (o, box) => o.box[0] <= box[2] && o.box[2] >= box[0] && o.box[1] <= box[3] && o.box[3] >= box[1];
  for (const s of all) {
    s.lean = leaning(s, s.slopes);
    if (!s.lean) continue;
    // What its walls can come down on.
    const lands = all.filter((o) => !standsOn(o, s) && touch(o, s.lean.box));
    const ramps = slopes.filter((r) => (r.owner === s || !standsOn(r.owner, s)) && touch(r, s.lean.box));
    s.lean.ground = (x, z) => surface(x, z, lands, ramps);
  }
  for (const s of every) {
    if (s.terrace && !s.crossed && meetsLeaning(s, all)) {
      // A slope close by may be cut from another terrace, and is part of what decides.
      const beside = slopes.filter((r) => r.box[0] < s.box[2] + 9 && r.box[2] > s.box[0] - 9 && r.box[1] < s.box[3] + 9 && r.box[3] > s.box[1] - 9);
      s.pieces = followed(s, [...all, ...beside.map((r) => r.owner)], () => {
        edges(s, every, surface, all);
        return s.pieces;
      });
    } else edges(s, every, surface, all);
  }
  for (const s of all) {
    const ring = [...s.line, s.line[0]];
    s.tops = [[ring]];
    s.mesh = s; // Of a sloping top.
    if (!s.slopes.length || s.crossed) continue;
    try {
      s.tops = clip.difference([ring], ...s.slopes.filter((r) => !r.crossed).map((r) => [[...r.line, r.line[0]]]));
      if (s.sloped) s.mesh = cutTop(s, s.tops);
    } catch {
      // Then the terrace is whole, and covers the slope.
    }
  }
  // Outside of a top the land may still be a wall that leans out.
  const leaners = all.filter((s) => s.lean);
  const look = (x, z) => {
    const found = find(x, z);
    for (const s of leaners) {
      const h = slant(s, x, z);
      if (h > found.level) [found.level, found.one] = [h, s];
    }
    return found;
  };
  const land3 = (x, z) => look(x, z).level;
  const rivers = (map.rivers ?? []).map((r) => {
    const { line, from } = sample(r.points, false);
    return { id: r.id, river: r, line, from, closed: false, box: boxOf(line), uphill: uphill(line, land3) };
  });
  /** The wall of a terrace, rolled out flat, as seen from outside with the given place in the middle. */
  const wall = (id, x, z) => {
    const owner = all.find((s) => s.id === id);
    if (!owner) return null;
    const { at, out } = normalAt(owner, x, z);
    return unroll(owner, at, below(owner, at, out));
  };
  const climbs = (map.climbs ?? []).map((c) => climbOn(c, wall(c.terrace, c.at.x, c.at.z))).filter(Boolean);
  const cross = (bridge) => span(bridge, all, land3);
  const bridges = (map.bridges ?? []).map(cross).filter(Boolean);
  return { all, slopes, rivers, climbs, bridges, surface: land3, find, look, wall, cross, below };
}

/** `u` is metres to the right along the wall, and heights are over `base`, the foot in the middle. */
export function unroll(owner, at, base) {
  const walk = new Walk(owner.line, owner.way);
  const middle = walk.nearest(at[0], at[1]);
  const right = -owner.way;
  const strips = owner.pieces.map((p) => {
    const off = ((((p.from - middle) % walk.length) + walk.length * 1.5) % walk.length) - walk.length / 2;
    const u = [off * right, (off + p.to - p.from) * right];
    return { u, foot: p.foot.map((h) => h - base), top: p.top.map((h) => h - base), ledge: p.ledge, kind: p.kind, a: p.a, b: p.b, on: p.on && ((t, h) => p.on(t, h + base)), rows: p.on ? owner.lean.rows : 1 };
  });
  // Where a ramp is cut into the terrace, the wall stands along the ramp's inner side instead.
  const place = (p) => ((((walk.nearest(p[0], p[1]) - middle) % walk.length) + walk.length * 1.5) % walk.length) - walk.length / 2;
  const own = [...strips];
  for (const p of owner.slopes.filter((r) => r.ramp).flatMap((r) => r.pieces)) {
    if (!p.over) continue;
    let ends = [[place(p.a), p.a, p.foot[0], p.top[0]], [place(p.b), p.b, p.foot[1], p.top[1]]];
    if (ends[0][0] > ends[1][0]) ends = ends.reverse();
    const wide = ends[1][0] - ends[0][0];
    if (wide < 1e-3 || wide > walk.length / 2) continue;
    // Close to the slope's ends the two run together, and the terrace's own wall counts there.
    let left = [[ends[0][0], ends[1][0]]];
    for (const o of own) {
      const [from, to] = [Math.min(...o.u.map((u) => u * right)), Math.max(...o.u.map((u) => u * right))];
      if (from >= ends[1][0] || to <= ends[0][0] || Math.min(...o.top) - (Math.max(p.foot[0], p.foot[1]) - base) < FLAT) continue;
      left = left.flatMap(([f, t]) => [[f, Math.min(t, from)], [Math.max(f, to), t]].filter(([m, n]) => n - m > 1e-3));
    }
    const mix = (m, n, t) => m + (n - m) * t;
    for (const part of left) {
      const at = part.map((v) => (v - ends[0][0]) / wide);
      const [a, b] = at.map((t) => [mix(ends[0][1][0], ends[1][1][0], t), mix(ends[0][1][1], ends[1][1][1], t)]);
      strips.push({ u: part.map((v) => v * right), foot: at.map((t) => mix(ends[0][2], ends[1][2], t) - base), top: at.map((t) => mix(ends[0][3], ends[1][3], t) - base), ledge: p.ledge, kind: p.kind, a, b, rows: 1 });
    }
  }
  return { owner, at, base, strips, half: walk.length / 2 };
}

/** The part of a drawn area that lies on the wall, and where it meets the ledge and the foot. */
export function climbOn(climb, wall) {
  if (!wall) return null;
  const { line, from } = sample(climb.points);
  const box = boxOf(line);
  const made = { id: climb.id, climb, owner: wall.owner, wall, line, from, closed: true, box, crossed: crossesItself(line), faces: [], ledges: [], bases: [], tall: 0 };
  for (const s of wall.strips) {
    const [u0, u1] = s.u;
    if (Math.max(u0, u1) < box[0] || Math.min(u0, u1) > box[2]) continue;
    const at = (u, h) => {
      const t = (u - u0) / (u1 - u0);
      return s.on ? s.on(t, h) : [s.a[0] + (s.b[0] - s.a[0]) * t, s.a[1] + (s.b[1] - s.a[1]) * t];
    };
    const ring = [[u0, s.foot[0]], [u1, s.foot[1]], [u1, s.top[1]], [u0, s.top[0]], [u0, s.foot[0]]];
    for (let row = 0; row < s.rows; row++) {
      const cut = (n, k) => s.top[n] + ((s.foot[n] - s.top[n]) * k) / s.rows;
      const [k, j] = [row, row + 1];
      const part = s.rows === 1 ? ring : [[u0, cut(0, j)], [u1, cut(1, j)], [u1, cut(1, k)], [u0, cut(0, k)], [u0, cut(0, j)]];
      let parts = [];
      try {
        parts = clip.intersection([[...line, line[0]]], [part]);
      } catch {
        // A strip too thin to cut: left out.
      }
      // On a wall that leans a little out from it, or the two would flicker.
      const long = Math.hypot(s.b[0] - s.a[0], s.b[1] - s.a[1]) || 1;
      const out = s.on ? [((s.b[1] - s.a[1]) / long) * wall.owner.way * PROUD, (-(s.b[0] - s.a[0]) / long) * wall.owner.way * PROUD] : [0, 0];
      const face = s.on ? (u, h) => at(u, h).map((v, n) => v + out[n]) : at;
      for (const rings of parts) made.faces.push({ rings, at: face });
    }
    const meets = (h, into, list) => {
      const a = [u0, h[0] + into];
      const b = [u1, h[1] + into];
      const cuts = [0, 1];
      for (let i = 0; i < line.length; i++) {
        const t = crossing(a, b, line[i], line[(i + 1) % line.length]);
        if (t > 0 && t < 1) cuts.push(t);
      }
      cuts.sort((p, q) => p - q);
      for (let k = 0; k + 1 < cuts.length; k++) {
        const m = (cuts[k] + cuts[k + 1]) / 2;
        if (cuts[k + 1] - cuts[k] < 1e-4 || !inside(line, a[0] + (b[0] - a[0]) * m, a[1] + (b[1] - a[1]) * m)) continue;
        const end = (t) => ({ u: u0 + (u1 - u0) * t, h: h[0] + (h[1] - h[0]) * t, at: at(u0 + (u1 - u0) * t, h[0] + (h[1] - h[0]) * t) });
        list.push([end(cuts[k]), end(cuts[k + 1])]);
        if (list === made.ledges) made.tall = Math.max(made.tall, s.top[0] + (s.top[1] - s.top[0]) * m - s.foot[0] - (s.foot[1] - s.foot[0]) * m);
      }
    };
    if (s.ledge) meets(s.top, -TOUCH, made.ledges);
    meets(s.foot, TOUCH, made.bases);
  }
  const wide = (list) => list.reduce((sum, [p, q]) => sum + Math.abs(q.u - p.u), 0);
  made.ledgeWide = wide(made.ledges);
  made.baseWide = wide(made.bases);
  return made;
}

/** The first place where a river would have to run uphill, or null. */
function uphill(line, surface) {
  let level = Infinity;
  for (let i = 0; i + 1 < line.length; i++) {
    const [a, b] = [line[i], line[i + 1]];
    const many = Math.max(Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / PIECE), 1);
    for (let k = 0; k < many; k++) {
      const x = a[0] + ((b[0] - a[0]) * (k + 0.5)) / many;
      const z = a[1] + ((b[1] - a[1]) * (k + 0.5)) / many;
      const h = surface(x, z);
      if (h > level + 0.05) return [x, z];
      level = h;
    }
  }
  return null;
}

/** Finds the walls along an outline: where one side of it is higher than the other. */
function edges(s, every, surface, all) {
  const grown = !s.terrace;
  const near = every.filter((o) => o !== s && o.box[0] <= s.box[2] + 1 && o.box[2] >= s.box[0] - 1 && o.box[1] <= s.box[3] + 1 && o.box[3] >= s.box[1] - 1);
  const lands = [s, ...near].filter((o) => o.terrace);
  const ramps = [s, ...near].filter((o) => o.owner);
  const uneven = lands.some((o) => o.sloped);
  const least = uneven ? UNEVEN : FLAT;
  // Among leaning walls the bodies themselves are followed, but beside a slope walls are upright, and found from above.
  const bodies = !grown && !s.crossed && meetsLeaning(s, all) ? all.filter((o) => o !== s && !o.crossed) : null;
  const slopes = bodies ? every.filter((o) => o.owner && !o.crossed) : [];
  const beside = (x, z) => slopes.some((r) => x > r.box[0] - 1 && x < r.box[2] + 1 && z > r.box[1] - 1 && z < r.box[3] + 1 && (inside(r.line, x, z) || r.line.some((p, i) => onto(p, r.line[(i + 1) % r.line.length], x, z).off < 0.6)));
  let along = 0; // Metres round the outline.
  let next = 0;
  for (let i = 0; i < s.line.length; i++) {
    const j = (i + 1) % s.line.length;
    along = next;
    next += Math.hypot(s.line[j][0] - s.line[i][0], s.line[j][1] - s.line[i][1]);
    // There the terrace's own outline finds the wall.
    if (grown && s.edge[i] && s.edge[j]) continue;
    const a = s.line[i];
    const b = s.line[j];
    const long = Math.hypot(b[0] - a[0], b[1] - a[1]);
    if (long < 1e-6) continue;
    if (bodies && ![0, 0.25, 0.5, 0.75, 1].some((t) => beside(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))) {
      s.pieces.push(...follow(s, i, bodies, along));
      continue;
    }
    // Divided exactly where another outline crosses it, so that the drop is even along a piece.
    const cuts = [0, 1];
    const box = boxOf([a, b]);
    for (const o of near) {
      if (o.box[0] > box[2] + NEAR || o.box[2] < box[0] - NEAR || o.box[1] > box[3] + NEAR || o.box[3] < box[1] - NEAR) continue;
      for (let k = 0; k < o.line.length; k++) {
        const c = o.line[k];
        const d = o.line[(k + 1) % o.line.length];
        if (Math.max(c[0], d[0]) < box[0] - NEAR || Math.min(c[0], d[0]) > box[2] + NEAR || Math.max(c[1], d[1]) < box[1] - NEAR || Math.min(c[1], d[1]) > box[3] + NEAR) continue;
        const t = crossing(a, b, c, d);
        if (t > 0) cuts.push(t);
        // Where two outlines run along each other, a corner of the other one is a cut too.
        const on = ((c[0] - a[0]) * (b[0] - a[0]) + (c[1] - a[1]) * (b[1] - a[1])) / (long * long);
        if (on > 0 && on < 1 && Math.hypot(a[0] + (b[0] - a[0]) * on - c[0], a[1] + (b[1] - a[1]) * on - c[1]) < NEAR) cuts.push(on);
      }
    }
    // On uneven land also into short pieces.
    if (uneven && long > PIECE * 1.5 && near.some((o) => o.sloped && o.box[0] <= box[2] && o.box[2] >= box[0] && o.box[1] <= box[3] && o.box[3] >= box[1])) {
      const many = Math.ceil(long / PIECE);
      for (let k = 1; k < many; k++) cuts.push(k / many);
    }
    cuts.sort((p, q) => p - q);
    const nx = ((b[1] - a[1]) / long) * s.way * NEAR;
    const nz = (-(b[0] - a[0]) / long) * s.way * NEAR;
    const at = (t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
    for (let k = 0; k + 1 < cuts.length; k++) {
      const wide = cuts[k + 1] - cuts[k];
      if (wide * long < 1e-3) continue;
      // The slope lies on both sides: here the terrace's edge is gone.
      const mid = at(cuts[k] + wide / 2);
      if (!grown && s.slopes.some((r) => (!r.ramp || r.tilted) && !r.crossed && inside(r.line, mid[0] + nx, mid[1] + nz) && inside(r.line, mid[0] - nx, mid[1] - nz))) continue;
      // Looked up a little in from both ends, and drawn out to them: heights are straight along a piece.
      const side = (way) => {
        if (!ramps.length && !uneven) {
          const m = at(cuts[k] + wide / 2);
          const h = surface(m[0] + nx * way, m[1] + nz * way, lands, ramps);
          return [h, h];
        }
        const p = at(cuts[k] + wide * 0.1);
        const q = at(cuts[k] + wide * 0.9);
        const h = surface(p[0] + nx * way, p[1] + nz * way, lands, ramps);
        const g = surface(q[0] + nx * way, q[1] + nz * way, lands, ramps);
        return [h - (g - h) / 8, g + (g - h) / 8];
      };
      let foot = side(1);
      let top = side(-1);
      // A jump in the middle of a piece, close by where two outlines meet: divided further, down to a hair.
      const jump = Math.max(Math.abs(foot[0] - foot[1]), Math.abs(top[0] - top[1]));
      if (jump > wide * long * (uneven ? 3 : 1) + 0.02) {
        if (wide * long > 0.05) {
          cuts.splice(k + 1, 0, cuts[k] + wide / 2);
          k--;
          continue;
        }
        foot = [Math.min(...foot), Math.min(...foot)];
        top = [Math.max(...top), Math.max(...top)];
      }
      let ledge = true;
      let over = false;
      if (!grown) {
        const own = s.sloped ? [cuts[k], cuts[k + 1]].map((t) => s.ys[i] + (s.ys[j] - s.ys[i]) * t) : [s.top, s.top];
        const more = top.map((h, n) => h - own[n]);
        ledge = Math.max(...more) < least; // Or a wall goes on straight above it.
        top = s.sloped && more.every((v) => Math.abs(v) < 0.1) ? own : top.map((h, n) => Math.min(h, own[n]));
      } else if (foot[0] + foot[1] > top[0] + top[1]) {
        over = true;
        [foot, top] = [top, foot]; // The terrace stands over its own slope.
      }
      const ends = [cuts[k], cuts[k + 1]];
      const feet = s.lean ? ends.map((t) => s.lean.foot(i, t, s.lean.ground)) : [];
      if (s.lean) foot = foot.map((h, n) => feet[n]?.[1] ?? h);
      const drop = (top[0] + top[1] - foot[0] - foot[1]) / 2;
      if (drop < least) continue; // Level, or higher ground covers it.
      foot = foot.map((h, n) => Math.min(h, top[n]));
      const on = feet[0] || feet[1] ? (t, y) => s.lean.spot(i, ends[0] + (ends[1] - ends[0]) * t, y) : null; // The place on a wall that leans.
      s.pieces.push({ on, feet: ends.map((t, n) => (feet[n] ? [feet[n][0], feet[n][2]] : at(t))), a: at(cuts[k]), b: at(cuts[k + 1]), foot, top, ledge, over, kind: category(drop), from: along + cuts[k] * long, to: along + cuts[k + 1] * long });
    }
  }
}

/** The level of a terrace in words, or both of them if its top slopes. */
export function levelText(one) {
  const [low, high] = [one.low, one.top].map((v) => Math.round(v * 10) / 10);
  return low === high ? `${high} m` : `${low}–${high} m`;
}

/** The place on a curve nearest to x, z: how far off, after which point, and where. */
export function nearest(s, x, z) {
  let best = { off: Infinity, after: 0, at: [0, 0] };
  const many = s.closed ? s.line.length : s.line.length - 1;
  for (let i = 0; i < many; i++) {
    const { off, at } = onto(s.line[i], s.line[(i + 1) % s.line.length], x, z);
    if (off < best.off) best = { off, after: s.from[i], at };
  }
  return best;
}
