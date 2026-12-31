// Terraces as solid bodies, for where one with leaning walls meets others. Seen from above only the tops count,
// but a wall that leans can run into a neighbour halfway down, hang over a lower one, or hide a part of its ledge.
// So each wall is followed from its ledge and down, and what lies inside another body is left out.
import { category, crossing, boxOf, inside } from './geometry.js';
import { remember } from './slope.js';

const NEAR = 0.05; // How far out from a wall it is looked whether something is there.
const STEP = 0.5; // Metres between two looks on the way down, the height of the lowest terrace,
const MOST = 80; // and no more looks than this.
const WIDE = 1; // Metres of wall between two such ways down,
const THIN = 0.04; // which are divided down to this where something begins or ends.
const LEAST = 0.02; // A lower wall than this is none.

const touch = (a, b, by = 0) => a[0] <= b[2] + by && a[2] >= b[0] - by && a[1] <= b[3] + by && a[3] >= b[1] - by;
export const reach = (s) => s.lean?.box ?? s.box;
const within = (s, x, z) => x >= s.box[0] && x <= s.box[2] && z >= s.box[1] && z <= s.box[3] && inside(s.line, x, z);

/** As `inside`, for a line of X and Z in turn. */
function insideCut(cut, x, z) {
  let yes = false;
  let ax = cut[cut.length - 2];
  let az = cut[cut.length - 1];
  for (let i = 0; i < cut.length; i += 2) {
    const bx = cut[i];
    const bz = cut[i + 1];
    if (az > z !== bz > z && x < ((bx - ax) * (z - az)) / (bz - az) + ax) yes = !yes;
    ax = bx;
    az = bz;
  }
  return yes;
}

/** Whether a place is inside of a terrace's body. */
export function solid(s, x, y, z) {
  const box = reach(s);
  if (y >= s.top || x < box[0] || x > box[2] || z < box[1] || z > box[3]) return false;
  if (!(s.lean ? insideCut(s.lean.section(y), x, z) : within(s, x, z)) || y >= s.height(x, z)) return false;
  // Under what it stands on there is nothing of it. Out over the edge of that it goes on down.
  if (s.parent && y < s.under(x, z) - 1e-3 && within(s.parent, x, z)) return false;
  for (const r of s.slopes) if (!r.crossed && inside(r.line, x, z)) return y < r.height(x, z);
  return true;
}

/** The highest place on a terrace's leaning wall at x, z, outside of its top. */
export function slant(s, x, z) {
  const box = s.lean?.box;
  if (!box || x < box[0] || x > box[2] || z < box[1] || z > box[3] || within(s, x, z)) return 0;
  let high = s.height(x, z);
  let low = high;
  while (low > 0 && !solid(s, x, low, z)) [high, low] = [low, low - STEP];
  if (low <= 0) return 0;
  for (let k = 0; k < 10; k++) {
    const half = (high + low) / 2;
    if (solid(s, x, half, z)) low = half;
    else high = half;
  }
  return low;
}

/** Whether a terrace's walls must be followed in this way: it leans itself, or something close by does. */
export const meetsLeaning = (s, all) => Boolean(s.lean) || all.some((o) => o !== s && o.lean && touch(reach(o), s.box, 1));

const kept = new Map();

/** What decides a terrace's body: its drawing, and all that it stands on. */
const drawing = (s) => (s.drawing ??= JSON.stringify([s.terrace, s.slopes.map((r) => r.ramp ?? r.slope)]) + (s.parent ? drawing(s.parent) : ''));

/** Walls that are worked out already, unless this terrace or one close by has changed. */
export function followed(s, all, make) {
  const near = all.filter((o) => o !== s && touch(reach(o), reach(s), 1));
  return remember(kept, 300, [s, ...near].map(drawing).join(), make);
}

/** The walls between two corners of the outline, as pieces for the terrace. `along` is metres round it. */
export function follow(s, i, others, along) {
  const [a, b] = [s.line[i], s.line[(i + 1) % s.line.length]];
  const long = Math.hypot(b[0] - a[0], b[1] - a[1]);
  const at = (t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  const out = [((b[1] - a[1]) / long) * s.way * NEAR, (-(b[0] - a[0]) / long) * s.way * NEAR];
  const flat = boxOf([a, b]);
  const by = s.lean ? Math.max(s.box[0] - s.lean.box[0], s.lean.box[2] - s.box[2], s.box[1] - s.lean.box[1], s.lean.box[3] - s.box[3], s.lean.deep) : 0;
  const near = others.filter((o) => touch(reach(o), flat, by + 1));

  /** Whether there is a top at a place, rather than a leaning wall that only cuts something off. */
  const stands = (x, y, z) => near.some((o) => within(o, x, z) && Math.abs((o.slopes.find((r) => !r.crossed && inside(r.line, x, z)) ?? o).height(x, z) - y) < 0.05);

  /** From the ledge and down: every stretch of the wall that is out in the open. */
  const down = (t) => {
    const edge = at(t);
    const wall = s.lean?.wall(i, t);
    const top = wall?.top ?? s.height(...edge);
    const base = wall?.base ?? Math.min(s.under(...edge), top);
    const spot = wall?.spot ?? (() => edge);
    const hidden = (y) => {
      const [x, z] = spot(y);
      return near.some((o) => solid(o, x + out[0], y, z + out[1]));
    };
    const runs = [];
    const step = Math.max(STEP, top / MOST);
    let y = top - 1e-3;
    let open = !hidden(y);
    if (open) runs.push({ top, first: true });
    while (y > 0) {
      const next = Math.max(y > base + 1e-3 && y - step < base ? base - 1e-3 : y - step, 0);
      const now = next > 0 ? !hidden(next) : open;
      if (now !== open) {
        let [high, low] = [y, next];
        for (let k = 0; k < 11; k++) {
          const half = (high + low) / 2;
          if (!hidden(half) === open) high = half;
          else low = half;
        }
        if (open) runs.at(-1).foot = Math.abs(low - base) < 5e-3 ? base : low;
        else runs.push({ top: high });
        open = now;
      }
      y = next;
      if (!open && y <= base) break; // It has come down on what it stands on.
    }
    if (open) runs.at(-1).foot = 0;
    const list = runs.filter((r) => r.top - r.foot > LEAST);
    for (const r of list) {
      const above = (way) => near.some((o) => solid(o, edge[0] + out[0] * way, top + NEAR, edge[1] + out[1] * way));
      r.ledge = Boolean(r.first) && !above(1) && !above(-1); // Or a wall goes on straight above it.
      r.at = spot(r.foot);
      r.slanted = r.foot > base + 0.01 && !stands(r.at[0] + out[0], r.foot, r.at[1] + out[1]);
    }
    return { t, list, wall: [top, base] };
  };

  const pieces = [];
  const put = (p, q, m, n) => {
    const drop = (m.top + n.top - m.foot - n.foot) / 2;
    if (drop < LEAST) return;
    const on = s.lean ? (share, y) => s.lean.spot(i, p.t + (q.t - p.t) * share, y) : null;
    // Nobody can stand on a wall that leans in over the foot, so the ledge counts from what is under that.
    const deep = m.slanted || n.slanted ? (m.top + n.top - p.wall[1] - q.wall[1]) / 2 : drop;
    pieces.push({ on, walls: [p.wall, q.wall], feet: [m.at, n.at], a: at(p.t), b: at(q.t), foot: [m.foot, n.foot], top: [m.top, n.top], ledge: m.ledge && n.ledge, over: false, kind: category(deep), from: along + p.t * long, to: along + q.t * long });
  };
  const between = (p, q) => {
    const wide = (q.t - p.t) * long;
    const alike = p.list.length === q.list.length && p.list.every((m, k) => m.ledge === q.list[k].ledge && Math.max(Math.abs(m.top - q.list[k].top), Math.abs(m.foot - q.list[k].foot)) < wide * 1.5 + 0.05);
    if (alike) p.list.forEach((m, k) => put(p, q, m, q.list[k]));
    else if (wide > THIN) {
      const half = down((p.t + q.t) / 2);
      between(p, half);
      between(half, q);
    } else {
      // Something begins or ends in this hair.
      const left = [...q.list];
      for (const m of p.list) {
        const k = left.findIndex((n) => Math.min(m.top, n.top) - Math.max(m.foot, n.foot) > LEAST);
        if (k >= 0) put(p, q, m, left.splice(k, 1)[0]);
      }
    }
  };
  // Looked at in every metre, and right beside each outline that is crossed.
  const cuts = [0, 1];
  if (near.length) {
    for (let k = 1; k < Math.ceil(long / WIDE); k++) cuts.push(k / Math.ceil(long / WIDE));
    for (const o of near) {
      for (const line of [o.line, ...Object.values(o.lean?.lines ?? {})]) {
        for (let k = 0; k < line.length; k++) {
          const [c, d] = [line[k], line[(k + 1) % line.length]];
          if (Math.max(c[0], d[0]) < flat[0] || Math.min(c[0], d[0]) > flat[2] || Math.max(c[1], d[1]) < flat[1] || Math.min(c[1], d[1]) > flat[3]) continue;
          const t = crossing(a, b, c, d);
          if (t > 0.01 && t < 0.99) cuts.push(t - 0.005 / long, t + 0.005 / long);
        }
      }
    }
    cuts.sort((p, q) => p - q);
  }
  let last = down(cuts[0]);
  for (let k = 1; k < cuts.length; k++) {
    if ((cuts[k] - cuts[k - 1]) * long < 1e-3 && cuts[k] < 1) continue;
    const next = down(cuts[k]);
    between(last, next);
    last = next;
  }
  return pieces;
}
