// The walls of a terrace. They are upright, unless its bottom is not the same as its top. The bottom is the
// top's outline moved in or out, and each point can be moved by hand too. Between the two there may be a key
// layer, an outline of the same kind at a height of its own, that decides how the wall bends on its way down.
import { LIMITS } from './limits.js';
import { Walk, area, bezier, boxOf, crossesItself, handles, inside, onto, sample } from './geometry.js';

export const FARTHEST = LIMITS.wall_farthest; // Metres that a bottom can be moved in or out.
const SHARP = 2; // A corner goes no farther than this times as far as its sides.
const ROWS = 8; // Steps down a wall that bends.
const CALM = 4; // Metres from a slope in which the wall comes upright, at least.
const HAIR = 1e-6;

const shapes = (t) => t.bottom || t.layer || t.points.some((p) => p.bottom);

/** Where the points of the bottom or the key layer are. They follow those of the top. */
export function levelPoints(t, level) {
  const out = (level === 'layer' ? t.layer?.out : t.bottom) ?? 0;
  const { points } = t;
  const { line, at } = sample(points);
  const way = Math.sign(area(line)) || 1;
  const n = line.length;
  const moved = points.map((p, i) => {
    const k = Math.max(at.indexOf(i), 0);
    const [a, b, c] = [line[(k + n - 1) % n], line[k], line[(k + 1) % n]];
    const normal = (p, q) => {
      const long = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1;
      return [((q[1] - p[1]) / long) * way, (-(q[0] - p[0]) / long) * way];
    };
    const [m, o] = [normal(a, b), normal(b, c)];
    const by = 1 / Math.max(1 + m[0] * o[0] + m[1] * o[1], 2 / SHARP ** 2);
    const [x, z] = p[level] ?? [0, 0];
    return { x: p.x + (m[0] + o[0]) * by * out + x, z: p.z + (m[1] + o[1]) * by * out + z, kind: p.kind };
  });
  // Handles drawn by hand grow and shrink with the outline.
  points.forEach((p, i) => {
    if (p.kind !== 'free') return;
    for (const [side, step] of [['in', points.length - 1], ['out', 1]]) {
      const j = (i + step) % points.length;
      const long = Math.hypot(points[j].x - p.x, points[j].z - p.z);
      const by = long ? Math.hypot(moved[j].x - moved[i].x, moved[j].z - moved[i].z) / long : 1;
      moved[i][side] = p[side].map((v) => v * by);
    }
  });
  return moved;
}

/** How a terrace's walls lean, or null if they are upright. `slopes` are what is cut into it: beside them walls are upright. */
export function leaning(s, slopes) {
  const t = s.terrace;
  if (!shapes(t) || s.crossed || !s.place) return null;
  const { line, place } = s;
  const n = line.length;
  const walk = new Walk(line, s.way);
  // Metres to the nearest slope along the edge, both ways round.
  const far = line.map(([x, z]) => (slopes.some((r) => near(r, x, z)) ? 0 : Infinity));
  const gap = (i) => walk.places[i + 1] - walk.places[i];
  for (let k = 0; k < n * 2; k++) far[(k + 1) % n] = Math.min(far[(k + 1) % n], far[k % n] + gap(k % n));
  for (let k = n * 2; k > 0; k--) far[(k - 1) % n] = Math.min(far[(k - 1) % n], far[k % n] + gap((k - 1) % n));

  const hs = handles(t.points);
  const spot = (points, hs, at) => {
    const i = Math.min(Math.floor(at), points.length - 1);
    const j = (i + 1) % points.length;
    const t = at - i;
    // Straight from corner to corner: there a curve would only change its pace.
    if (![...hs[i].out, ...hs[j].in].some(Boolean)) return [points[i].x + (points[j].x - points[i].x) * t, points[i].z + (points[j].z - points[i].z) * t];
    return bezier(points[i], hs[i].out, hs[j].in, points[j], t);
  };
  const by = (level) => {
    const points = levelPoints(t, level);
    const own = handles(points);
    return place.map((at) => {
      const [a, b] = [spot(t.points, hs, at), spot(points, own, at)];
      return [b[0] - a[0], b[1] - a[1]];
    });
  };
  const low = by('bottom');
  const mid = t.layer ? by('layer') : null;
  low.forEach((v, i) => {
    const calm = Math.max(CALM, Math.hypot(...v) * 1.5, mid ? Math.hypot(...mid[i]) * 1.5 : 0);
    const share = Math.min(far[i] / calm, 1);
    const hold = share * share * (3 - 2 * share);
    for (const list of mid ? [low, mid] : [low]) list[i] = list[i].map((d) => d * hold);
  });
  if (![...low, ...(mid ?? [])].some((v) => Math.hypot(...v) > 1e-3)) return null;

  const m = t.layer ? 1 - t.layer.at : 0;
  /** How far from the edge the wall is at a share of the way down: one number of the two. */
  const bend = (v, low, mid) => {
    if (!t.layer) return low * v;
    if (v < m) {
      const first = (2 * mid) / m - low;
      return first * v + ((low - first) * v * v) / (2 * m);
    }
    const [w, rest] = [v - m, 1 - m];
    const last = (2 * (low - mid)) / rest - low;
    return mid + low * w + ((last - low) * w * w) / (2 * rest);
  };
  const mix = (a, b, t) => a + (b - a) * t;
  /** The edge between two corners of the outline, and the wall under it. */
  const under = (i, share) => {
    const j = (i + 1) % n;
    const at = [0, 1].map((c) => mix(line[i][c], line[j][c], share));
    const top = s.sloped ? mix(s.ys[i], s.ys[j], share) : s.top;
    const base = Math.min(s.under(...at), top);
    const lows = [0, 1].map((c) => mix(low[i][c], low[j][c], share));
    const mids = mid && [0, 1].map((c) => mix(mid[i][c], mid[j][c], share));
    const upright = Math.hypot(...lows) < HAIR && (!mids || Math.hypot(...mids) < HAIR);
    const spot = (y) => {
      const v = top - base < 0.01 ? 0 : Math.min(Math.max((top - y) / (top - base), 0), 1);
      return at.map((p, c) => p + bend(v, lows[c], mids?.[c]));
    };
    return { top, base, upright, spot };
  };
  const drawn = (list) => line.map(([x, z], i) => [x + list[i][0], z + list[i][1]]);
  const lines = { bottom: drawn(low), ...(mid ? { layer: drawn(mid) } : {}) };
  const made = { lines, rows: mid ? ROWS : 1, box: boxOf([...line, ...lines.bottom, ...(lines.layer ?? [])]), crossed: Object.values(lines).some((l) => Math.sign(area(l)) !== s.way || crossesItself(l)) };
  /** The place on the wall at a height, under a place on the edge. */
  made.wall = under;
  made.spot = (i, share, y) => under(i, share).spot(y);
  made.deep = Math.max(...[...low, ...(mid ?? [])].map((v) => Math.hypot(...v)));
  // Every corner's edge, once: X, Z, top, base, and how far the bottom and the key layer are from it.
  const corners = line.map(([x, z], i) => {
    const top = s.sloped ? s.ys[i] : s.top;
    return [x, z, top, Math.min(s.under(x, z), top), ...low[i], ...(mid ? mid[i] : [0, 0])];
  });
  const even = corners.every((c) => c[2] === corners[0][2] && c[3] === corners[0][3]);
  const cuts = new Map();
  /** All of it cut straight through at a height, to the centimetre: X and Z in turn. */
  made.section = (height) => {
    const key = Math.round(height * 100);
    let cut = cuts.get(key);
    if (cut) return cut;
    const y = key / 100;
    cut = new Float64Array(n * 2);
    let [l, m] = [0, 0];
    corners.forEach(([x, z, top, base, lx, lz, mx, mz], i) => {
      if (!i || !even) {
        const v = top - base < 0.01 ? 0 : Math.min(Math.max((top - y) / (top - base), 0), 1);
        [l, m] = [bend(v, 1, 0), bend(v, 0, 1)]; // What each of the two counts for there.
      }
      cut[i * 2] = x + lx * l + mx * m;
      cut[i * 2 + 1] = z + lz * l + mz * m;
    });
    cuts.set(key, cut);
    return cut;
  };
  made.along = (place, y) => made.spot(...walk.find(place), y);
  /** Where the wall comes down on `ground`: X, height, Z. Null where it is upright. */
  made.foot = (i, share, ground) => {
    const { top, base, upright, spot } = under(i, share);
    if (upright) return null;
    const over = (y) => y - ground(...spot(y));
    const steps = made.rows * 2 + 4;
    let above = top;
    for (let k = 1; k <= steps; k++) {
      const y = mix(top, base, k / steps);
      if (over(y) > 1e-4) {
        above = y;
        continue;
      }
      let below = y;
      for (let n = 0; n < 12; n++) {
        const half = (above + below) / 2;
        if (over(half) > 0) above = half;
        else below = half;
      }
      const at = spot(below);
      return [at[0], below, at[1]];
    }
    const at = spot(base); // Out over an edge: straight down from there.
    return [at[0], Math.min(ground(...at), base), at[1]];
  };
  return made;
}

function near(slope, x, z) {
  const [a, b, c, d] = slope.box;
  if (slope.crossed || x < a - 1 || x > c + 1 || z < b - 1 || z > d + 1) return false;
  return inside(slope.line, x, z) || slope.line.some((p, i) => onto(p, slope.line[(i + 1) % slope.line.length], x, z).off < 0.6);
}
