// A bridge of rock between the edges of two terraces. Its path is a curve that leaves both edges straight out.
// On each wall lies an area drawn from the side. What is over the ledge is cut off, which makes the flat top,
// and the rest is the shape of the bridge there. Between the two walls the one glides over into the other.
import clip from 'polygon-clipping';
import { STEEPEST, Walk, area, bezier, boxOf, category, climbOn, inside, nearest, normalAt, onto, rise, rounded, unroll } from './geometry.js';

import { LIMITS } from './limits.js';
import { reach, solid } from './solid.js';

const STEP = 1.5; // Metres between two sections, and between points across the top.
const UNDER = 24; // Points round the sides and the underside.
const SOFT = 6; // Metres in which it lets go of how the wall bends.
const HEAD = LIMITS.headroom; // Metres that must be free over it.
const REACH = 3; // Metres of the ground inside a ledge that decide which way the bridge sets off.
const CLEAR = 0.05; // Land this close under the top is in the way.
const LOOKS = [-CLEAR, ...Array.from({ length: Math.ceil(HEAD) - 1 }, (_, i) => i + 1), HEAD]; // Where it is looked for land over it.

/** The area that a new bridge has on a wall: 8 m wide and 3 m thick, or as thick as the wall is tall. */
export function firstArea(drop) {
  const deep = Math.max(Math.min(3, drop), 0.5);
  return rounded(-4, -deep, 4, deep); // Widest at the ledge, and upright there.
}

/** The middle that a bridge is given: narrower than its ends, and half as thick. */
export function firstMiddle(made) {
  const cuts = made.ends.map((e) => profile(e.line));
  const wide = cuts.reduce((sum, c) => sum + (c ? c.right - c.left : 8), 0) / 2;
  const deep = cuts.reduce((sum, c) => sum - (c ? Math.min(...c.under.map((p) => p[1])) : -3), 0) / 2;
  const [w, d] = [Math.max(Math.round(wide * 0.6), 1) / 2, Math.max(Math.round(deep) / 2, 0.5)];
  return { place: 0.5, taper: 2.5, points: rounded(-w, -d, w, d) };
}

/** The place along the path nearest to x, z, as a share of it. The middle can't come all the way to an end. */
export function shareAt(made, x, z) {
  let best = Infinity;
  let s = 0;
  for (let i = 1; i < made.path.length; i++) {
    const [p, q] = [made.path[i - 1], made.path[i]];
    const on = onto(p.at, q.at, x, z);
    if (on.off < best) [best, s] = [on.off, mix(p.s, q.s, on.t)];
  }
  return Math.min(Math.max(Math.round((s / made.long) * 100) / 100, 0.15), 0.85);
}

/** The drawn area below the ledge: where its top begins and ends, and the way round under it between them. */
function profile(line) {
  const box = boxOf(line);
  const low = [[box[0] - 1, box[1] - 1], [box[2] + 1, box[1] - 1], [box[2] + 1, 0], [box[0] - 1, 0], [box[0] - 1, box[1] - 1]];
  let parts = [];
  try {
    parts = clip.intersection([[...line, line[0]]], [low]);
  } catch {
    return null;
  }
  const rings = parts.map((p) => p[0].slice(0, -1)).filter((r) => r.filter((p) => p[1] > -1e-6).length > 1);
  if (!rings.length) return null;
  const ring = rings.sort((a, b) => Math.abs(area(b)) - Math.abs(area(a)))[0];
  const n = ring.length;
  let left = -1;
  let right = -1;
  ring.forEach(([u, h], i) => {
    if (h < -1e-6) return;
    if (left < 0 || u < ring[left][0]) left = i;
    if (right < 0 || u > ring[right][0]) right = i;
  });
  const go = (way) => {
    const run = [ring[right]];
    for (let i = right; i !== left; ) run.push(ring[(i = (i + way + n) % n)]);
    return run;
  };
  const deep = (run) => Math.min(...run.map((p) => p[1]));
  const [a, b] = [go(1), go(-1)];
  return { left: ring[left][0], right: ring[right][0], under: deep(a) < deep(b) ? a : b };
}

/** As many points along a line as asked for, evenly spread. */
function even(run, many) {
  const at = [0];
  for (let i = 1; i < run.length; i++) at.push(at[i - 1] + Math.hypot(run[i][0] - run[i - 1][0], run[i][1] - run[i - 1][1]));
  const out = [];
  let i = 0;
  for (let k = 0; k <= many; k++) {
    const s = (at[at.length - 1] * k) / many;
    while (i < run.length - 2 && at[i + 1] < s) i++;
    const t = Math.min(Math.max((s - at[i]) / (at[i + 1] - at[i] || 1), 0), 1);
    out.push([run[i][0] + (run[i + 1][0] - run[i][0]) * t, run[i][1] + (run[i + 1][1] - run[i][1]) * t]);
  }
  return out;
}

/** How the ground at a ledge goes on out over it: metres up for each metre out. */
function pitch(owner, { at, out }) {
  if (!owner.sloped) return 0;
  const by = (owner.height(...at) - owner.height(at[0] - out[0] * REACH, at[1] - out[1] * REACH)) / REACH;
  const most = Math.tan((STEEPEST * Math.PI) / 180);
  return Math.min(Math.max(by, -most), most);
}

const mix = (a, b, t) => a + (b - a) * t;
const smooth = (t) => t * t * (3 - 2 * t);

/** `all` is every terrace, and `surface` the height of the land at a place. */
export function span(bridge, all, surface) {
  const owners = bridge.ends.map((e) => all.find((t) => t.id === e.terrace));
  if (owners.includes(undefined)) return null;
  const roots = bridge.ends.map((e, k) => normalAt(owners[k], e.x, e.z, 4));
  const made = { id: bridge.id, bridge, owners, roots, wrong: null, where: null, sections: [], sides: [], path: [], top: 0, steep: 0 };
  const tops = owners.map((o, k) => o.height(...roots[k].at));
  made.tops = tops;
  made.top = Math.max(...tops);
  made.ends = bridge.ends.map((e, k) => climbOn({ id: bridge.id, points: e.points }, unroll(owners[k], roots[k].at, tops[k])));

  // The path from above: out from the one wall, and in to the other.
  const [a, b] = roots;
  const far = Math.hypot(b.at[0] - a.at[0], b.at[1] - a.at[1]);
  const point = (r) => ({ x: r.at[0], z: r.at[1] });
  const arm = (r) => r.out.map((v) => v * far * 0.4);
  const curve = Array.from({ length: 65 }, (_, i) => bezier(point(a), arm(a), arm(b), point(b), i / 64));
  const along = [0];
  for (let i = 1; i < curve.length; i++) along.push(along[i - 1] + Math.hypot(curve[i][0] - curve[i - 1][0], curve[i][1] - curve[i - 1][1]));
  const long = along[64];
  made.long = long;
  made.box = boxOf(curve);
  const many = Math.max(Math.ceil(long / STEP), 4);
  // It goes on as the ground at both ledges does, and an arc lifts the middle without changing that. A flat one is straight.
  const pitches = bridge.flat ? [0, 0] : owners.map((o, k) => pitch(o, roots[k]));
  const arc = bridge.flat ? 0 : bridge.arc ?? 0;
  made.level = (s) => {
    if (bridge.flat) return mix(tops[0], tops[1], s);
    const back = 1 - s;
    return mix(tops[0], tops[1], rise(s)) + long * s * back * (pitches[0] * back + pitches[1] * s) + arc * 16 * s * s * back * back;
  };
  let i = 0;
  for (let k = 0; k <= many; k++) {
    const s = (long * k) / many;
    while (i < 63 && along[i + 1] < s) i++;
    const t = (s - along[i]) / (along[i + 1] - along[i] || 1);
    const at = [mix(curve[i][0], curve[i + 1][0], t), mix(curve[i][1], curve[i + 1][1], t)];
    let way = [curve[i + 1][0] - curve[i][0], curve[i + 1][1] - curve[i][1]];
    if (k === 0) way = a.out;
    if (k === many) way = b.out.map((v) => -v);
    const by = Math.hypot(...way) || 1;
    made.path.push({ at, s, way: way.map((v) => v / by), y: made.level(k / many) });
  }
  const { middle } = bridge;
  if (middle) {
    // A cut straight through it, seen by the one who walks from the first end. Only air round it.
    const s = middle.place * long;
    const i = Math.min(made.path.findIndex((p) => p.s >= s), many);
    const [p, q] = [made.path[i - 1], made.path[i]];
    const t = (s - p.s) / (q.s - p.s);
    const at = [mix(p.at[0], q.at[0], t), mix(p.at[1], q.at[1], t)];
    const y = mix(p.y, q.y, t);
    const turn = [mix(p.way[0], q.way[0], t), mix(p.way[1], q.way[1], t)];
    const beside = (u) => [at[0] - turn[1] * u, at[1] + turn[0] * u];
    const foot = surface(...at) - y;
    const strip = { u: [-60, 60], foot: [foot, foot], top: [0, 0], ledge: true, kind: category(-foot), a: beside(-60), b: beside(60) };
    made.middle = climbOn({ id: bridge.id, points: middle.points }, { owner: owners[0], at, base: y, strips: [strip], half: 60, air: true });
  }
  const up = Math.abs(tops[0] - tops[1]);
  made.steep = up ? (Math.atan(up / (long * 0.8 || 1)) * 180) / Math.PI : 0; // The same easing as a ramp has.
  if (bridge.flat || arc || pitches[0] || pitches[1]) {
    made.steep = Math.max(...made.path.slice(1).map((p, i) => (Math.atan(Math.abs(p.y - made.path[i].y) / (p.s - made.path[i].s || 1)) * 180) / Math.PI));
  }
  if (far < 1) return { ...made, wrong: 'short' };

  const parts = made.middle ? [...made.ends, made.middle] : made.ends;
  const cuts = parts.map((e) => (e.crossed ? null : profile(e.line)));
  const no = cuts.findIndex((c) => !c);
  if (no >= 0) {
    made.wrong = parts[no].crossed ? 'crossed' : 'ledge';
    made.where = no;
  } else {
    // Seen from outside the first wall, right is left for the one who walks out from it.
    const wide = cuts.map((c) => c.right - c.left);
    made.wide = wide;
    const across = Math.max(Math.ceil(Math.max(...wide) / STEP), 1);
    made.across = across + 1;
    const round = cuts.map((c, k) => {
      const turn = k ? 1 : -1;
      const under = even(turn > 0 ? c.under : [...c.under].reverse(), UNDER).slice(1, -1);
      const [l, r] = turn > 0 ? [c.left, c.right] : [c.right, c.left];
      const top = Array.from({ length: across + 1 }, (_, n) => [mix(l, r, n / across), 0]);
      return [...top, ...under].map(([u, h]) => ({ r: u * turn, h, u }));
    });
    // How far each point on a wall is from where it would be if the wall were straight.
    const off = round.slice(0, 2).map((ring, k) => {
      const walk = new Walk(owners[k].line, owners[k].way);
      const middle = walk.nearest(...roots[k].at);
      const { at, way } = made.path[k ? many : 0];
      return ring.map((p) => {
        const place = middle - p.u * owners[k].way;
        const edge = walk.at(place);
        const up = owners[k].height(...edge);
        const { lean } = owners[k];
        const real = lean && p.h < 0 ? lean.along(place, up + p.h) : edge;
        return [real[0] - at[0] + way[1] * p.r, real[1] - at[1] - way[0] * p.r, up - tops[k]]; // And so for a ledge that slopes.
      });
    });
    const soft = Math.min(SOFT, long / 2);
    made.sections = made.path.map(({ at, s, way, y }) => {
      // Towards the middle fast at first and then slower, so that a base flares out at its wall.
      const share = s / long;
      const first = middle && share <= middle.place;
      const [from, to] = !middle ? [round[0], round[1]] : first ? [round[0], round[2]] : [round[1], round[2]];
      const t = !middle ? smooth(share) : 1 - (1 - (first ? share / middle.place : (1 - share) / (1 - middle.place))) ** middle.taper;
      const roll = bridge.flat ? null : [1 - smooth(share), smooth(share)]; // It turns from the one ledge's slant to the other's.
      const hold = [1 - smooth(Math.min(s / soft, 1)), 1 - smooth(Math.min((long - s) / soft, 1))];
      return from.map((p, n) => {
        const q = to[n];
        const r = mix(p.r, q.r, t);
        return [at[0] - way[1] * r + off[0][n][0] * hold[0] + off[1][n][0] * hold[1], y + mix(p.h, q.h, t) + off[0][n][2] * (roll ?? hold)[0] + off[1][n][2] * (roll ?? hold)[1], at[1] + way[0] * r + off[0][n][1] * hold[0] + off[1][n][1] * hold[1]];
      });
    });
    made.outline = [...made.sections.map((c) => [c[0][0], c[0][2]]), ...made.sections.map((c) => [c[across][0], c[across][2]]).reverse()];
    made.box = boxOf(made.outline);
    for (let k = 1; k <= many; k++) {
      for (const n of [0, across]) {
        const [p, q] = [made.sections[k - 1][n], made.sections[k][n]];
        const drop = (p[1] + q[1]) / 2 - surface((p[0] + q[0]) / 2, (p[2] + q[2]) / 2);
        made.sides.push({ a: [p[0], p[2]], b: [q[0], q[2]], top: [p[1], q[1]], kind: category(drop), drop });
        const on = made.path[k - 1].way;
        if ((q[0] - p[0]) * on[0] + (q[2] - p[2]) * on[1] <= 0) made.wrong ??= 'fold';
      }
    }
    const short = made.ends.findIndex((e, k) => e.ledgeWide < wide[k] * 0.95 - 0.1);
    if (short >= 0 && !made.wrong) {
      made.wrong = 'covered';
      made.where = short;
    }
  }
  // Is there anything in its way? Its middle and both sides are followed from wall to wall.
  const near = all.filter((t) => {
    const box = reach(t);
    return box[0] <= made.box[2] && box[2] >= made.box[0] && box[1] <= made.box[3] && box[3] >= made.box[1];
  });
  // A leaning wall can be in the way beside its top, and leave room to walk under it.
  const blocks = (t, x, y, z) => (t.lean ? LOOKS.some((up) => solid(t, x, y + up, z)) : inside(t.line, x, z) && t.height(x, z) > y - CLEAR);
  made.path.forEach(({ at, y }, k) => {
    if (made.blocked || k === 0 || k === many) return;
    const row = made.sections[k];
    for (const [x, z] of [at, ...(row ? [[row[0][0], row[0][2]], [row[made.across - 1][0], row[made.across - 1][2]]] : [])]) {
      for (const t of near) {
        if (t.top <= y - CLEAR || !blocks(t, x, y, z)) continue;
        if (owners.includes(t) && nearest(t, x, z).off < 1) continue; // It grows out of this edge.
        made.blocked = [x, z];
        made.wrong = 'blocked';
        made.by = t.terrace.name;
        return;
      }
    }
  });
  return made;
}
