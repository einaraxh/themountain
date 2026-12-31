// The top of a terrace. It is flat, unless some of its points are height keys: points with a height of their own.
// The ledge passes through every key and glides between them, and the top is evened out between the ledges.
// What stands on a sloping top follows it, so that its height over it is the same everywhere.
import { area, boxOf, centroid, crossesItself, onto, sample } from './geometry.js';
import { finder, remember, solve, steepness, trace, triangles } from './slope.js';

export const keysOf = (terrace) => terrace.points.filter((p) => p.key !== undefined);

/** The level of what a terrace stands on: at a place, or the same all over. */
function ground(t, parent, line) {
  if (!parent) return () => 0;
  if (!parent.sloped) return () => parent.top;
  if (!t.flat) return parent.height;
  const level = parent.height(...(Math.abs(area(line)) < 1e-6 ? line[0] : centroid(line)));
  return () => level;
}

export function flatTop(t, parent) {
  // In short pieces where the walls may lean.
  const { line, from, place } = t.bottom || t.layer || t.points.some((p) => p.bottom) ? trace(t.points) : sample(t.points);
  const level = ground({ flat: true }, parent, line)();
  const top = level + t.height;
  return { line, from, place, crossed: crossesItself(line), sloped: false, top, low: top, height: () => top, under: () => level };
}

const nets = new Map(); // Triangles, which only the outline decides,
const reliefs = new Map(); // and heights over what it stands on, which the keys decide too.

/** Null if the top is flat, or can't be made because its outline crosses itself. */
export function slopingTop(t, parent) {
  const keys = keysOf(t).length > 1;
  const follows = parent?.sloped && !t.flat;
  if (!keys && !follows) return null;
  const drawing = JSON.stringify(t.points.map(({ key, bottom, layer, ...p }) => p));
  const net = remember(nets, 60, drawing, () => {
    const way = trace(t.points);
    const made = crossesItself(way.line) ? null : triangles([way.line]);
    return { way, ...made };
  });
  if (!net.tris?.length) return null;
  const { way, corners, tris } = net;
  const { line, from, place } = way;
  const over = keys ? remember(reliefs, 60, drawing + t.points.map((p) => p.key), () => relief(t.points, net)) : corners.map(() => t.height);
  const under = ground(t, parent, line);
  const ys = over.map((h, i) => under(...corners[i]) + h);
  const find = finder(corners, tris, ys);
  const box = boxOf(line);
  const height = (x, z) => {
    if (x >= box[0] && x <= box[2] && z >= box[1] && z <= box[3]) {
      const [y, off] = find(x, z);
      if (off > -0.01) return y;
    }
    // Outside of it: as on the nearest edge.
    let best = Infinity;
    let y = ys[0];
    line.forEach((a, i) => {
      const j = (i + 1) % line.length;
      const on = onto(a, line[j], x, z);
      if (on.off < best) [best, y] = [on.off, ys[i] + (ys[j] - ys[i]) * on.t];
    });
    return y;
  };
  const [low, top] = ys.reduce(([l, h], y) => [Math.min(l, y), Math.max(h, y)], [Infinity, -Infinity]);
  return { line, from, place, crossed: false, sloped: true, low, top, height, under, corners, tris, ys, ...steepness(corners, tris, ys) };
}

const cuts = new Map();

/** The triangles of a sloping top where slopes and ramps have cut pieces out of it, as `corners`, `ys` and `tris`. `parts` is what is left. */
export function cutTop(s, parts) {
  const out = { corners: [], ys: [], tris: [] };
  for (const rings of parts) {
    const open = rings.map((r) => r.slice(0, -1));
    const net = remember(cuts, 30, JSON.stringify(open), () => triangles(open) ?? { corners: [], tris: [] });
    const from = out.corners.length;
    for (const c of net.corners) {
      out.corners.push(c);
      out.ys.push(s.height(...c));
    }
    for (const t of net.tris) out.tris.push(t.map((i) => i + from));
  }
  return out;
}

/** The height of each corner over what the terrace stands on. */
function relief(points, { way, corners, tris }) {
  const keys = points.flatMap((p, i) => (p.key === undefined ? [] : [{ s: way.along[way.place.indexOf(i)] ?? 0, h: p.key }]));
  const ledge = glide(keys, way.length);
  const [low, high] = [Math.min(...keys.map((k) => k.h)), Math.max(...keys.map((k) => k.h))];
  if (high - low < 1e-6) return corners.map(() => low);
  const held = corners.map((_, i) => (i < way.line.length ? (ledge(way.along[i]) - low) / (high - low) : -1));
  return Array.from(solve(corners, tris, held, 1), (u) => low + (high - low) * u);
}

/** A curve through all keys round the outline that never swings past them: level at the highest and the lowest. */
export function glide(keys, length) {
  const n = keys.length;
  const gap = keys.map((k, i) => (keys[(i + 1) % n].s - k.s + length) % length || length);
  const steep = keys.map((k, i) => (keys[(i + 1) % n].h - k.h) / gap[i]);
  const lean = keys.map((_, i) => {
    const [a, b] = [steep[(i + n - 1) % n], steep[i]];
    if (a * b <= 0) return 0;
    const [ga, gb] = [gap[(i + n - 1) % n], gap[i]];
    return (3 * (ga + gb)) / ((2 * gb + ga) / a + (gb + 2 * ga) / b);
  });
  return (s) => {
    let i = n - 1;
    for (let k = 0; k < n; k++) if (keys[k].s <= s) i = k;
    const t = ((s - keys[i].s + length) % length) / gap[i];
    const j = (i + 1) % n;
    const [t2, t3] = [t * t, t * t * t];
    return keys[i].h * (2 * t3 - 3 * t2 + 1) + lean[i] * gap[i] * (t3 - 2 * t2 + t) + keys[j].h * (3 * t2 - 2 * t3) + lean[j] * gap[i] * (t3 - t2);
  };
}
