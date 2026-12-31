// A slope drawn as a closed spline across the edge between two levels. Along the section A it is level with
// the terrace, along B with what lies below, and the two sides between them are free. The surface is
// stretched between A and B over even triangles.
import Delaunator from 'delaunator';
import Constrainautor from '@kninnug/constrainautor';
import { PIECE, STEEPEST, boxOf, area, crossesItself, inside, onto, rise, sample } from './geometry.js';

const EVEN = 1.5; // Metres between the corners inside, as everywhere in the game.
const MOST = 1200; // Triangle corners inside a slope: a larger one gets larger triangles.
const SPREAD = 4; // 2 is a soap film. More evens out the steepness, so that no spot is much steeper than the rest.
const ROUNDS = 8;
const GAP = 1; // Metres that two marks are kept apart.
const EASY = 4; // Metres a side is long for each metre down, when the marks are first placed: about 14 degrees.

/** The spline as short lines, no longer than a piece, with a corner at each mark. `place` is point number and share of the way to the next. */
export function trace(points, marks = []) {
  const { line, from, at } = sample(points);
  const out = { line: [], from: [], place: [] };
  const put = (p, i, place) => {
    out.line.push(p);
    out.from.push(i);
    out.place.push(place);
  };
  line.forEach((a, i) => {
    const b = line[(i + 1) % line.length];
    const end = i + 1 < line.length ? at[i + 1] : points.length;
    put(a, from[i], at[i]);
    const many = Math.max(Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / PIECE - 1e-6), 1);
    const shares = [];
    for (let k = 1; k < many; k++) shares.push(k / many);
    for (const m of marks) {
      const t = (m - at[i]) / (end - at[i]);
      if (t <= 0.02 || t >= 0.98) continue;
      const near = shares.findIndex((s) => Math.abs(s - t) < 0.3 / many);
      if (near >= 0) shares[near] = t;
      else shares.push(t);
    }
    for (const t of shares.sort((p, q) => p - q)) put([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t], from[i], at[i] + (end - at[i]) * t);
  });
  out.along = [0];
  out.line.forEach((a, i) => {
    const b = out.line[(i + 1) % out.line.length];
    out.along.push(out.along[i] + Math.hypot(b[0] - a[0], b[1] - a[1]));
  });
  out.length = out.along.pop();
  return out;
}

/** The corner of the line that is nearest to a place on the spline. */
function cornerAt(way, place) {
  let best = 0;
  let off = Infinity;
  way.place.forEach((p, i) => {
    const n = way.from[way.from.length - 1] + 1;
    const d = Math.abs(p - place);
    const by = Math.min(d, n - d);
    if (by < off) [off, best] = [by, i];
  });
  return best;
}

function turns(line, terrace) {
  const flags = line.map(([x, z]) => inside(terrace.line, x, z));
  return { flags, many: flags.reduce((n, f, i) => n + (f !== flags[(i + 1) % flags.length] ? 1 : 0), 0) };
}

/** The terrace that a slope is cut from: the one whose edge it crosses twice, and the highest of those. */
export function ownerOf(points, all, now = null) {
  const { line } = trace(points);
  const rate = (t) => Math.abs(turns(line, t).many - 2);
  const mine = all.find((t) => t.id === now);
  if (mine && !rate(mine)) return mine.id;
  const best = all.map((t) => [rate(t), t]).sort((a, b) => a[0] - b[0] || b[1].top - a[1].top)[0];
  return mine && best[0] ? mine.id : best?.[1].id ?? null;
}

/** Where the marks are to begin with: A inside the terrace, B outside, and between them sides that are long enough. */
export function firstMarks(points, terrace, drop) {
  const way = trace(points);
  const n = way.line.length;
  const { flags } = turns(way.line, terrace);
  // The longest stretch inside.
  let best = [0, 0];
  for (let i = 0; i < n; i++) {
    if (!flags[i] || flags[(i + n - 1) % n]) continue;
    let long = 0;
    while (flags[(i + long) % n] && long < n) long++;
    if (long > best[1]) best = [i, long];
  }
  const start = best[1] ? way.along[best[0]] : 0;
  const upper = best[1] ? (way.along[(best[0] + best[1]) % n] - start + way.length) % way.length : way.length / 2;
  const lower = way.length - upper;
  const up = Math.min((drop * EASY) / 2, upper * 0.35);
  const down = Math.min(drop * EASY - up, lower * 0.35);
  return [up, upper - up, upper + down, way.length - down].map((s) => placeAt(way, start + s));
}

function placeAt(way, along) {
  const s = ((along % way.length) + way.length) % way.length;
  let i = way.along.length - 1;
  while (i > 0 && way.along[i] > s) i--;
  const last = i + 1 === way.along.length;
  const [a, b] = [way.along[i], last ? way.length : way.along[i + 1]];
  const end = last ? way.from[i] + 1 : way.place[i + 1];
  const place = way.place[i] + ((s - a) / (b - a || 1)) * (end - way.place[i]);
  return Math.round(place * 1e4) / 1e4;
}

/** Slides one of the marks to the place on the spline nearest x, z, but not past its neighbours. */
export function slide(points, marks, i, x, z) {
  const way = trace(points, marks);
  const spot = (m) => way.along[cornerAt(way, m)];
  let best = Infinity;
  let s = 0;
  way.line.forEach((a, k) => {
    const b = way.line[(k + 1) % way.line.length];
    const on = onto(a, b, x, z);
    if (on.off < best) [best, s] = [on.off, way.along[k] + on.t * Math.hypot(b[0] - a[0], b[1] - a[1])];
  });
  const mod = (v) => ((v % way.length) + way.length) % way.length;
  const before = spot(marks[(i + 3) % 4]);
  const room = mod(spot(marks[(i + 1) % 4]) - before);
  const gap = Math.min(GAP, room / 3);
  let off = mod(s - before);
  if (off > room) off = off - room < way.length - off ? room : 0;
  marks[i] = placeAt(way, before + Math.min(Math.max(off, gap), room - gap));
}

/** Keeps the marks where they are when a point is put in, `t` of the way from point `after` to the next. */
export function addedPoint(marks, after, t) {
  return marks.map((m) => {
    const i = Math.floor(m);
    const s = m - i;
    if (i < after) return m;
    if (i > after) return m + 1;
    return s < t ? i + s / t : i + 1 + (s - t) / (1 - t || 1);
  });
}

/** And when point `gone` of `n` is taken away. */
export function removedPoint(marks, gone, n) {
  const before = (gone + n - 1) % n;
  return marks.map((m) => {
    const i = Math.floor(m) % n;
    const s = m - Math.floor(m);
    const now = i > gone ? i - 1 : i;
    if (i === before) return (before > gone ? before - 1 : before) + s / 2;
    if (i === gone) return (before > gone ? before - 1 : before) + 0.5 + s / 2;
    return now + s;
  });
}

/** Remembers what a call made, for the latest `most` keys. */
export function remember(kept, most, key, make) {
  let made = kept.get(key);
  if (made) return made;
  made = make();
  kept.set(key, made);
  if (kept.size > most) kept.delete(kept.keys().next().value);
  return made;
}

const kept = new Map(); // The stretched surfaces, from 0 at B to 1 at A. Only the drawing decides them.

function stretched(points, marks) {
  return remember(kept, 60, JSON.stringify([points, marks]), () => stretch(points, marks));
}

function stretch(points, marks) {
  const way = trace(points, marks);
  const { line } = way;
  const n = line.length;
  const ends = marks.map((m) => cornerAt(way, m));
  const crossed = crossesItself(line) || new Set(ends).size < 4;
  const made = { way, ends, crossed, corners: line, tris: [], share: null };
  if (crossed) return made;
  const net = triangles([line]);
  if (!net) return { ...made, crossed: true };
  const { corners, tris } = net;
  made.corners = corners;
  made.tris = tris;
  const between = (i, a, b) => (a <= b ? i >= a && i <= b : i >= a || i <= b);
  const held = corners.map((_, i) => (i >= n ? -1 : between(i, ends[0], ends[1]) ? 1 : between(i, ends[2], ends[3]) ? 0 : -1));
  made.share = solve(corners, tris, held);
  return made;
}

/** Even triangles inside closed lines: one round them, and others inside it round holes. The lines' own corners come first. */
export function triangles(rings) {
  const line = rings.flat();
  const n = line.length;
  const next = []; // The corner after each, on the same line.
  for (const ring of rings) {
    const from = next.length;
    ring.forEach((_, i) => next.push(from + ((i + 1) % ring.length)));
  }
  const box = boxOf(line);
  const tris = [];
  const step = Math.max(EVEN, Math.sqrt(Math.abs(area(rings[0])) / MOST));
  const corners = [...line];
  // Only the lines close by are measured to.
  const reach = step * 0.55;
  const cell = Math.max(step, 2);
  const close = new Map();
  const spot = (x, z) => Math.floor(x / cell) * 1e5 + Math.floor(z / cell);
  line.forEach((a, i) => {
    const b = boxOf([a, line[next[i]]]);
    for (let x = b[0] - reach; ; x = Math.min(x + cell, b[2] + reach)) {
      for (let z = b[1] - reach; ; z = Math.min(z + cell, b[3] + reach)) {
        const key = spot(x, z);
        if (!close.has(key)) close.set(key, new Set());
        close.get(key).add(i);
        if (z >= b[3] + reach) break;
      }
      if (x >= b[2] + reach) break;
    }
  });
  for (let row = 0, z = box[1] + step / 2; z < box[3]; row++, z += step * 0.866) {
    // Where the outline crosses this row: inside is between each pair.
    const cuts = [];
    line.forEach(([ax, az], i) => {
      const [bx, bz] = line[next[i]];
      if (az > z !== bz > z) cuts.push(ax + ((bx - ax) * (z - az)) / (bz - az));
    });
    cuts.sort((p, q) => p - q);
    let k = 0;
    for (let x = box[0] + (row % 2 ? step / 2 : 0); x < box[2]; x += step) {
      while (k < cuts.length && cuts[k] <= x) k++;
      if (!(k % 2)) continue;
      let clear = true;
      for (const i of close.get(spot(x, z)) ?? []) if (onto(line[i], line[next[i]], x, z).off <= reach) clear = false;
      // A hair uneven: a perfect grid can be divided in more than one way.
      if (clear) corners.push([x + Math.sin(row * 7.1 + x * 3.3) * 0.01, z + Math.cos(x * 5.7 + row) * 0.01]);
    }
  }
  try {
    const net = Delaunator.from(corners);
    const fixed = new Constrainautor(net);
    for (let i = 0; i < n; i++) fixed.constrainOne(i, next[i]);
    for (let i = 0; i < net.triangles.length; i += 3) {
      const [a, b, c] = net.triangles.subarray(i, i + 3);
      const [p, q, r] = [corners[a], corners[b], corners[c]];
      if (Math.abs((q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])) < 1e-6) continue;
      // With a corner inside, all of it is inside: no triangle crosses the outline.
      if (Math.max(a, b, c) >= n || rings.reduce((yes, ring) => yes !== inside(ring, (p[0] + q[0] + r[0]) / 3, (p[1] + q[1] + r[1]) / 3), false)) tris.push([a, b, c]);
    }
  } catch {
    return null;
  }
  return { corners, tris };
}

/** Evens out the height over the triangles, from 0 to 1, with some corners held: `held` is their height, or -1. What isn't held at the outline is free, so level lines meet the sides squarely. */
export function solve(corners, tris, held, rounds = ROUNDS) {
  const n = corners.length;
  const u = Float64Array.from(held, (h) => (h < 0 ? 0.5 : h));
  const many = tris.length;
  const on = Int32Array.from(tris.flat());
  const gx = new Float64Array(many * 3); // How the slope of each triangle follows from the height of each corner.
  const gz = new Float64Array(many * 3);
  const size = new Float64Array(many);
  const by = new Float64Array(many).fill(1);
  let whole = 0;
  tris.forEach(([a, b, c], i) => {
    const [p, q, r] = [corners[a], corners[b], corners[c]];
    const twice = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]);
    gx.set([(q[1] - r[1]) / twice, (r[1] - p[1]) / twice, (p[1] - q[1]) / twice], i * 3);
    gz.set([(r[0] - q[0]) / twice, (p[0] - r[0]) / twice, (q[0] - p[0]) / twice], i * 3);
    size[i] = Math.abs(twice) / 2;
    whole += size[i];
  });
  const times = (v, out) => {
    out.fill(0);
    for (let i = 0, k = 0; i < many; i++, k += 3) {
      const a = on[k];
      const b = on[k + 1];
      const c = on[k + 2];
      const w = size[i] * by[i];
      const x = w * (gx[k] * v[a] + gx[k + 1] * v[b] + gx[k + 2] * v[c]);
      const z = w * (gz[k] * v[a] + gz[k + 1] * v[b] + gz[k + 2] * v[c]);
      out[a] += gx[k] * x + gz[k] * z;
      out[b] += gx[k + 1] * x + gz[k + 1] * z;
      out[c] += gx[k + 2] * x + gz[k + 2] * z;
    }
    for (let i = 0; i < n; i++) if (held[i] >= 0) out[i] = 0;
  };
  const [r, d, q, scale] = [0, 1, 2, 3].map(() => new Float64Array(n));
  let enough = 0;
  for (let round = 0; round < rounds; round++) {
    if (round) {
      const steep = new Float64Array(many);
      let usual = 0;
      for (let i = 0, k = 0; i < many; i++, k += 3) {
        const x = gx[k] * u[on[k]] + gx[k + 1] * u[on[k + 1]] + gx[k + 2] * u[on[k + 2]];
        const z = gz[k] * u[on[k]] + gz[k + 1] * u[on[k + 1]] + gz[k + 2] * u[on[k + 2]];
        steep[i] = Math.hypot(x, z);
        usual += (steep[i] * size[i]) / whole;
      }
      for (let i = 0; i < many; i++) by[i] = Math.sqrt(by[i] * Math.min(Math.max((steep[i] / (usual || 1)) ** (SPREAD - 2), 0.02), 50));
    }
    scale.fill(1e-12);
    for (let k = 0; k < many * 3; k++) {
      const i = Math.floor(k / 3);
      scale[on[k]] += size[i] * by[i] * (gx[k] ** 2 + gz[k] ** 2);
    }
    times(u, q);
    let rho = 0;
    for (let i = 0; i < n; i++) {
      r[i] = -q[i];
      d[i] = r[i] / scale[i];
      rho += r[i] * d[i];
    }
    if (!round) enough = rho * 1e-7;
    for (let k = 0; k < 300 && rho > enough; k++) {
      times(d, q);
      let dq = 0;
      for (let i = 0; i < n; i++) dq += d[i] * q[i];
      if (dq <= 0) break;
      const a = rho / dq;
      let next = 0;
      for (let i = 0; i < n; i++) {
        u[i] += a * d[i];
        r[i] -= a * q[i];
        next += (r[i] * r[i]) / scale[i];
      }
      for (let i = 0; i < n; i++) d[i] = r[i] / scale[i] + (next / rho) * d[i];
      rho = next;
    }
  }
  return u.map((v) => Math.min(Math.max(v, 0), 1));
}

/** How steep each triangle is in degrees, the steepest of them, and how large a share is too steep. */
export function steepness(corners, tris, ys) {
  const steeps = tris.map(([a, b, c]) => {
    const [p, q, r] = [corners[a], corners[b], corners[c]];
    const twice = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]);
    const gx = ((q[1] - r[1]) * ys[a] + (r[1] - p[1]) * ys[b] + (p[1] - q[1]) * ys[c]) / twice;
    const gz = ((r[0] - q[0]) * ys[a] + (p[0] - r[0]) * ys[b] + (q[0] - p[0]) * ys[c]) / twice;
    return { size: Math.abs(twice) / 2, steep: (Math.atan(Math.hypot(gx, gz)) * 180) / Math.PI };
  });
  const whole = steeps.reduce((sum, t) => sum + t.size, 0) || 1;
  // The steepest, but for the odd triangle: a hundredth of the surface may be steeper.
  let steep = 0;
  let seen = 0;
  for (const t of [...steeps].sort((a, b) => b.steep - a.steep)) {
    steep = t.steep;
    seen += t.size;
    if (seen > whole / 100) break;
  }
  const over = steeps.filter((t) => t.steep > STEEPEST).reduce((sum, t) => sum + t.size, 0) / whole;
  return { steeps: steeps.map((t) => t.steep), steep, over };
}

/** Looks up the height at a place among triangles. Gives also how far inside of one it is: below 0 is outside. */
export function finder(corners, tris, ys) {
  // Which triangles lie in each square, so that a height is quick to find.
  const CELL = 3;
  const cells = new Map();
  tris.forEach((t, i) => {
    const b = boxOf(t.map((c) => corners[c]));
    for (let x = Math.floor(b[0] / CELL); x <= Math.floor(b[2] / CELL); x++) {
      for (let z = Math.floor(b[1] / CELL); z <= Math.floor(b[3] / CELL); z++) {
        const key = `${x},${z}`;
        if (!cells.has(key)) cells.set(key, []);
        cells.get(key).push(i);
      }
    }
  });
  return (x, z) => {
    let best = -Infinity;
    let y = 0;
    for (const i of cells.get(`${Math.floor(x / CELL)},${Math.floor(z / CELL)}`) ?? []) {
      const [a, b, c] = tris[i];
      const [p, q, r] = [corners[a], corners[b], corners[c]];
      const twice = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]);
      const wb = ((x - p[0]) * (r[1] - p[1]) - (z - p[1]) * (r[0] - p[0])) / twice;
      const wc = ((q[0] - p[0]) * (z - p[1]) - (q[1] - p[1]) * (x - p[0])) / twice;
      const least = Math.min(1 - wb - wc, wb, wc);
      if (least > best) [best, y] = [least, ys[a] * (1 - wb - wc) + ys[b] * wb + ys[c] * wc];
      if (least >= 0) break;
    }
    return [y, best];
  };
}

/** `all` is every terrace, and `land` the highest of them at a place, as it is without any slopes. */
export function pour(slope, owner, all, land) {
  const { way, ends, crossed, corners, tris, share } = stretched(slope.points, slope.marks);
  const { line, from } = way;
  const n = line.length;
  const run = (a, b) => {
    const list = [a];
    for (let i = a; i !== b; ) list.push((i = (i + 1) % n));
    return list;
  };
  const [upper, lower] = [run(ends[0], ends[1]), run(ends[2], ends[3])];
  const level = (x, z) => land(x, z)?.height(x, z) ?? 0;
  const top = owner.sloped ? owner.height(...line[upper[upper.length >> 1]]) : owner.top;
  // The level that most of B lies on.
  const votes = new Map();
  for (const i of lower) {
    if (inside(owner.line, ...line[i])) continue;
    const one = land(...line[i]);
    const h = one?.sloped ? one.id : one?.top ?? 0;
    const had = votes.get(h);
    if (had) had.many++;
    else votes.set(h, { many: 1, one });
  }
  const under = [...votes.values()].sort((a, b) => b.many - a.many)[0]?.one;
  const sloped = owner.sloped || under?.sloped;
  const base = Math.min(under ? (under.sloped ? under.height(...line[lower[lower.length >> 1]]) : under.top) : 0, top);
  // Where the levels themselves are uneven, the slope follows both of them.
  const high = (x, z) => (owner.sloped ? owner.height(x, z) : top);
  const low = (x, z) => (under?.sloped ? Math.min(under.height(x, z), high(x, z)) : base);
  const ys = !share
    ? line.map(() => base)
    : sloped
      ? Array.from(share, (s, i) => {
          const [l, h] = [low(...corners[i]), high(...corners[i])];
          return l + (h - l) * rise(s);
        })
      : Array.from(share, (s) => base + (top - base) * rise(s));
  let wrong = null;
  if (crossed) wrong = 'crossed';
  else if (turns(line, owner).many !== 2) wrong = 'edge';
  else if (!upper.every((i) => inside(owner.line, ...line[i]))) wrong = 'A';
  else if (lower.some((i) => inside(owner.line, ...line[i]))) wrong = 'B';
  else {
    // Only a terrace with an edge in here can make another level inside of the outline.
    const box = boxOf(line);
    const more = all.some((t) => t !== owner && t.line.some(([x, z]) => x >= box[0] && x <= box[2] && z >= box[1] && z <= box[3]));
    if ((more ? corners : line).some(([x, z]) => sloped ? Math.min(Math.abs(level(x, z) - low(x, z)), Math.abs(level(x, z) - high(x, z))) > 0.05 : ![base, top].includes(level(x, z)))) wrong = 'third';
  }

  const { steeps, steep, over } = steepness(corners, tris, ys);
  const find = finder(corners, tris, ys);
  const [least, most] = sloped ? [Math.min(...ys), Math.max(...ys)] : [base, top];
  const height = (x, z) => {
    const [y, off] = find(x, z);
    return off === -Infinity ? base : Math.min(Math.max(y, least), most);
  };
  return { id: slope.id, slope, owner, line, from, closed: true, edge: line.map(() => false), box: boxOf(line), way: Math.sign(area(line)) || 1, crossed, wrong, base, top, steep, over, height, corners, tris, ys, steeps, marks: ends.map((i) => line[i]), upper, lower, pieces: [], flat: most - least < 0.01 };
}

/** Level lines over the surface, one for each `step` up: X, Z and height of both ends. */
export function levels(made, step) {
  const lines = [];
  for (const tri of made.tris) {
    const hs = tri.map((c) => made.ys[c]);
    const [low, high] = [Math.min(...hs), Math.max(...hs)];
    for (let h = Math.ceil((low + 1e-6) / step) * step; h < high; h += step) {
      const cut = [];
      for (let k = 0; k < 3; k++) {
        const [a, b] = [k, (k + 1) % 3];
        if (hs[a] < h === hs[b] < h) continue;
        const t = (h - hs[a]) / (hs[b] - hs[a]);
        const [p, q] = [made.corners[tri[a]], made.corners[tri[b]]];
        cut.push([p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, h]);
      }
      if (cut.length === 2) lines.push(cut);
    }
  }
  return lines;
}

/** The place on the spline nearest to x, z. */
export function placeNear(points, x, z) {
  const way = trace(points);
  let best = Infinity;
  let s = 0;
  way.line.forEach((a, k) => {
    const b = way.line[(k + 1) % way.line.length];
    const on = onto(a, b, x, z);
    if (on.off < best) [best, s] = [on.off, way.along[k] + on.t * Math.hypot(b[0] - a[0], b[1] - a[1])];
  });
  return placeAt(way, s);
}
