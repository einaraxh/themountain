// The map being drawn, what is selected, and undo. Everything that changes the map goes through here.
import { HIGHEST, KEY_STEP, centroid, shape, snapHeight, handles, nearest, normalAt } from './geometry.js';
import { LIMITS } from './limits.js';
import { keysOf } from './top.js';
import { FARTHEST, levelPoints } from './wall.js';
import { firstArea, firstMiddle, shareAt } from './bridge.js';
import { addedPoint, firstMarks, ownerOf, placeNear, removedPoint, slide } from './slope.js';

const KEPT = 'stage0-map';
const MOST_UNDO = 200;

export const blank = () => ({ format: 'stage-0', version: 1, name: 'Untitled', ground: { width: 200, depth: 200 }, terraces: [], rivers: [], ramps: [], slopes: [], climbs: [], bridges: [] });

/** What a ramp is when it is drawn: 6 m wide, from outside the terrace and in. */
const WIDE = 6;
export const NARROWEST = LIMITS.ramp_narrowest;
export const WIDEST = LIMITS.ramp_widest;

export class State {
  constructor() {
    this.map = blank();
    this.selected = null; // Id of a terrace, river, ramp, slope, climb or bridge.
    this.point = -1; // Which of its points.
    this.end = 0; // Which part of a bridge is seen from the side: an end, or 2 for its middle.
    this.level = 'top'; // Which outline of a terrace has its points shown: 'top', 'layer' or 'bottom'.
    this.tool = 'select';
    this.grid = 4;
    this.draft = []; // Points of what is being drawn.
    this.trial = null; // The ramp being drawn.
    this.place = null; // The place on an edge where a climb is being drawn.
    this.span = null; // The bridge being drawn: its first end, and what it would become.
    this.dirty = false;
    this._past = [];
    this._future = [];
    this._listeners = [];
    try {
      const kept = localStorage.getItem(KEPT);
      if (kept) this.map = check(JSON.parse(kept));
    } catch {
      // Nothing kept, or it can't be read: begin with a blank map.
    }
    this._last = JSON.stringify(this.map);
    this.shape = shape(this.map);
  }

  onChange(call) {
    this._listeners.push(call);
  }

  tell() {
    for (const call of this._listeners) call();
  }

  /** The map was changed, perhaps in the middle of a drag. */
  touch() {
    this.shape = shape(this.trial?.foot ? { ...this.map, ramps: [...this.map.ramps, this.trial] } : this.map);
    this.tell();
  }

  /** The change is finished: one step to undo. */
  commit() {
    this._settle();
    const now = JSON.stringify(this.map);
    if (now !== this._last) {
      this._past.push(this._last);
      if (this._past.length > MOST_UNDO) this._past.shift();
      this._future = [];
      this._last = now;
      this.dirty = true;
      this._keep();
    }
    this.touch();
  }

  /** Ramps and climbs stay on the edge of their terrace, also when it has been moved. */
  _settle() {
    // One key alone slopes nothing.
    for (const t of this.map.terraces) if (keysOf(t).length === 1) this._flatten(t);
    const now = shape({ ...this.map, ramps: [], slopes: [], rivers: [], climbs: [], bridges: [] });
    // A slope belongs to the terrace whose edge it crosses.
    for (const s of this.map.slopes) s.terrace = ownerOf(s.points, now.all, s.terrace) ?? s.terrace;
    for (const s of [...this.map.ramps, ...this.map.climbs, ...this.map.bridges.flatMap((b) => b.ends)]) {
      const owner = now.all.find((o) => o.id === s.terrace);
      if (!owner) continue;
      for (const end of s.at ? [s.at] : s.foot ? [s.foot, s.ledge] : [s]) {
        const { at } = normalAt(owner, end.x, end.z);
        if (Math.hypot(at[0] - end.x, at[1] - end.z) > 0.01) [end.x, end.z] = at.map(round);
      }
    }
  }

  undo() {
    this._go(this._past, this._future);
  }

  redo() {
    this._go(this._future, this._past);
  }

  get canUndo() {
    return this._past.length > 0;
  }

  get canRedo() {
    return this._future.length > 0;
  }

  _go(from, to) {
    if (!from.length) return;
    to.push(this._last);
    this._last = from.pop();
    this.map = JSON.parse(this._last);
    this.dirty = true;
    this._keep();
    if (!this.item()) this.selected = null;
    this._levels();
    if (this.end === 2 && !this.bridge()?.middle) this.end = 0;
    const t = this.spline();
    if (!t || this.point >= t.points.length) this.point = -1;
    this.touch();
  }

  _keep() {
    try {
      localStorage.setItem(KEPT, this._last);
    } catch {
      // A full or closed store only means that a reload forgets.
    }
  }

  open(map) {
    this.map = check(map);
    this._last = JSON.stringify(this.map);
    this._past = [];
    this._future = [];
    this.select(null);
    this.draft = [];
    this.dirty = false;
    this._keep();
    this.touch();
  }

  terrace(id = this.selected) {
    return this.map.terraces.find((t) => t.id === id) ?? null;
  }

  river(id = this.selected) {
    return this.map.rivers.find((r) => r.id === id) ?? null;
  }

  ramp(id = this.selected) {
    return this.map.ramps.find((s) => s.id === id) ?? null;
  }

  slope(id = this.selected) {
    return this.map.slopes.find((s) => s.id === id) ?? null;
  }

  climb(id = this.selected) {
    return this.map.climbs.find((c) => c.id === id) ?? null;
  }

  bridge(id = this.selected) {
    return this.map.bridges.find((b) => b.id === id) ?? null;
  }

  item(id = this.selected) {
    return this.terrace(id) ?? this.river(id) ?? this.ramp(id) ?? this.slope(id) ?? this.climb(id) ?? this.bridge(id);
  }

  /** What is selected, if it is drawn with points. A bridge has an area at each end. */
  spline() {
    return this.terrace() ?? this.river() ?? this.slope() ?? this.climb() ?? this.part();
  }

  /** The end or the middle of the selected bridge. */
  part() {
    const b = this.bridge();
    return (b && (this.end === 2 ? b.middle : b.ends[this.end])) ?? null;
  }

  outline(id = this.selected) {
    const { all, rivers, slopes, climbs, bridges } = this.shape;
    return bridges.find((b) => b.id === id) ?? climbs.find((c) => c.id === id) ?? all.find((s) => s.id === id) ?? rivers.find((r) => r.id === id) ?? slopes.find((s) => s.id === id) ?? null;
  }

  _name(letter, list) {
    return `${letter}${list.reduce((most, t) => Math.max(most, Number(t.id.slice(1)) || 0), 0) + 1}`;
  }

  addRiver(places) {
    const id = this._name('r', this.map.rivers);
    this.map.rivers.push({ id, name: `River ${id.slice(1)}`, width: 6, points: places.map(([x, z]) => ({ x, z, kind: 'smooth' })) });
    this.selected = id;
    this.point = -1;
    this.commit();
  }

  /** The nearest edge that a ramp can be put on: within `reach` metres, and of one terrace if given, or not of one. */
  edge(x, z, reach, only = null, but = null) {
    let best = null;
    for (const s of this.shape.all) {
      if ((only && s.id !== only) || s.id === but) continue;
      const on = nearest(s, x, z);
      if (on.off > reach) continue;
      if (!best || on.off < best.off - 0.05 || (on.off < best.off + 0.05 && s.height(...on.at) > best.top)) best = { id: s.id, top: s.height(...on.at), off: on.off, at: on.at };
    }
    return best;
  }

  /** The first click of a ramp is its ledge, and the second one its foot. */
  tryLedge(edge) {
    this.trial = { id: this._name('s', [...this.map.ramps, ...this.map.slopes]), terrace: edge.id, ledge: { x: edge.at[0], z: edge.at[1], out: -WIDE }, foot: null };
    this.tell();
  }

  tryFoot(edge) {
    this.trial.foot = { x: edge.at[0], z: edge.at[1], out: WIDE };
    this.touch();
  }

  addRamp() {
    const { id, terrace, ledge, foot } = this.trial;
    const made = { id, name: `Ramp ${id.slice(1)}`, terrace, ledge, foot };
    this.trial = null;
    this.map.ramps.push(made);
    this.selected = made.id;
    this.point = -1;
    this.commit();
  }

  addSlope(places) {
    const points = places.map(drawn);
    const { all } = this.shape;
    const owner = all.find((t) => t.id === ownerOf(points, all));
    if (!owner) return;
    const id = this._name('s', [...this.map.ramps, ...this.map.slopes]);
    const made = { id, name: `Slope ${id.slice(1)}`, terrace: owner.id, points, marks: firstMarks(points, owner, this._drop(owner, points)) };
    this.map.slopes.push(made);
    this.selected = id;
    this.point = -1;
    this.commit();
  }

  /** How far down a slope will go, more or less. */
  _drop(owner, points) {
    if (!owner.sloped) return owner.terrace.height;
    const at = centroid(points.map((p) => [p.x, p.z]));
    return Math.max(owner.height(...at) - owner.under(...at), 1);
  }

  // Height keys: points of a terrace with a height of their own, over what it stands on.

  /** Gives a point a height. The first key of a terrace gets company: the point farthest from it stays at the height it had. */
  setKey(i, h) {
    const { points, height } = this.terrace();
    const p = points[i];
    if (!keysOf(this.terrace()).length) {
      const off = (q) => Math.hypot(q.x - p.x, q.z - p.z);
      points.reduce((a, b) => (off(b) > off(a) ? b : a)).key = height;
    }
    p.key = Math.min(Math.max(Math.round(h * 10) / 10, 0), HIGHEST);
    this.touch();
  }

  /** Makes a point a key at the height it has already, or no key again. */
  toggleKey(i = this.point) {
    const p = this.terrace()?.points[i];
    if (!p) return;
    if (p.key === undefined) this.setKey(i, Math.round(this.keyHeight(i) / KEY_STEP) * KEY_STEP);
    else delete p.key;
    this.commit();
  }

  /** The height of the ledge at a point, over what the terrace stands on. */
  keyHeight(i = this.point) {
    const p = this.terrace().points[i];
    const one = this.outline();
    return p.key ?? one.height(p.x, p.z) - one.under(p.x, p.z);
  }

  /** Raises or lowers a terrace with keys. */
  lift(by) {
    const t = this.terrace();
    const hs = keysOf(t).map((p) => p.key);
    if (Math.min(...hs) + by < 0 || Math.max(...hs) + by > HIGHEST) return false;
    for (const p of keysOf(t)) p.key = Math.round((p.key + by) * 10) / 10;
    this.touch();
    return true;
  }

  flatten() {
    this._flatten(this.terrace());
    this.commit();
  }

  _flatten(t) {
    // Back to the height it had, or as near to it as the keys have come since.
    const hs = keysOf(t).map((p) => p.key);
    if (hs.length > 1) t.height = snapHeight(Math.min(Math.max(t.height, Math.min(...hs)), Math.max(...hs)));
    for (const p of keysOf(t)) delete p.key;
  }

  // The walls: a bottom of its own, and a key layer between it and the top.

  _levels() {
    if (!this.terrace() || (this.level === 'layer' && !this.terrace().layer)) this.level = 'top';
  }

  /** Shows another outline of the terrace. */
  setLevel(level) {
    this.level = level;
    this._levels();
    this.select(this.selected, this.point);
  }

  /** The points that are seen: those of the top, or of what lies under it. */
  spots() {
    const t = this.terrace();
    return t && this.level !== 'top' ? levelPoints(t, this.level) : this.spline()?.points;
  }

  /** How far out from the top the bottom or the key layer is, all round. */
  setOut(level, out) {
    const t = this.terrace();
    const by = Math.min(Math.max(Math.round(out * 100) / 100, -FARTHEST), FARTHEST);
    if (level === 'layer') t.layer.out = by;
    else if (by) t.bottom = by;
    else delete t.bottom;
    this.touch();
  }

  /** Puts points of the bottom or the key layer in other places. Only how far they are from where they would be is kept. */
  setSpots(spots) {
    const t = this.terrace();
    const { level } = this;
    const own = levelPoints({ ...t, points: t.points.map(({ [level]: _, ...p }) => p) }, level);
    t.points.forEach((p, i) => {
      const off = [round(spots[i].x - own[i].x), round(spots[i].z - own[i].z)];
      if (off[0] || off[1]) p[level] = off;
      else delete p[level];
    });
    this.touch();
  }

  /** A key layer begins halfway down, on the wall as it is. */
  addLayer() {
    const t = this.terrace();
    t.layer = { at: 0.5, out: (t.bottom ?? 0) / 2 };
    for (const p of t.points) if (p.bottom) p.layer = p.bottom.map((v) => round(v / 2));
    this.level = 'layer';
    this.commit();
  }

  removeLayer() {
    const t = this.terrace();
    delete t.layer;
    for (const p of t.points) delete p.layer;
    this._levels();
    this.commit();
  }

  /** The bottom is the same as the top again. */
  straighten() {
    const t = this.terrace();
    delete t.bottom;
    for (const p of t.points) delete p.bottom;
    this.removeLayer();
  }

  setArc(arc) {
    const b = this.bridge();
    b.arc = Math.min(Math.max(Math.round(arc * 10) / 10, -FARTHEST), FARTHEST);
    if (!b.arc) delete b.arc;
    this.touch();
  }

  /** Where heights can be dragged in 3D: at the keys and at the point that is selected, and in the middle of a bridge. */
  lifts() {
    const bridge = this.bridge();
    if (bridge && !bridge.flat) {
      const made = this.outline();
      if (!made?.sections.length) return [];
      const middle = made.path[Math.round((made.path.length - 1) / 2)];
      const arc = bridge.arc ?? 0;
      return [{ i: 0, x: middle.at[0], z: middle.at[1], y: middle.y, under: middle.y - arc, key: arc !== 0, set: (h) => this.setArc(h) }];
    }
    const t = this.terrace();
    if (!t || this.level !== 'top') return [];
    const one = this.outline();
    return t.points.flatMap((p, i) => (p.key === undefined && i !== this.point ? [] : [{ i, x: p.x, z: p.z, y: one.height(p.x, p.z), under: one.under(p.x, p.z), key: p.key !== undefined }]));
  }

  /** Puts a point into the selected line, after another one. */
  insert(after, x, z, at) {
    const t = this.spline();
    if (t.marks) t.marks = addedPoint(t.marks, after, Math.min(Math.max(placeNear(t.points, ...at) - after, 0), 1));
    const alike = t.points[after].kind === 'corner' && t.points[(after + 1) % t.points.length].kind === 'corner';
    t.points.splice(after + 1, 0, { x, z, kind: alike ? 'corner' : 'smooth' });
    this.point = after + 1;
    this.touch();
  }

  addClimb(places) {
    const { terrace, x, z } = this.place;
    this.place = null;
    const id = this._name('c', this.map.climbs);
    this.map.climbs.push({ id, name: `Climb ${id.slice(1)}`, terrace, at: { x, z }, points: places.map(drawn) });
    this.selected = id;
    this.point = -1;
    this.commit();
  }

  /** Tries a bridge from its first end to another edge, or to nowhere. */
  trySpan(edge) {
    const end = (e) => ({ terrace: e.id, x: round(e.at[0]), z: round(e.at[1]), points: firstArea(e.top - this.below(e)) });
    this.span.bridge = edge && { id: 'new', ends: [end(this.span.from), end(edge)] };
    this.span.made = edge && this.shape.cross(this.span.bridge);
    if (!edge) return;
    this.span.bridge.middle = firstMiddle(this.span.made);
    this.span.made = this.shape.cross(this.span.bridge);
  }

  below(edge) {
    const owner = this.shape.all.find((t) => t.id === edge.id);
    const { at, out } = normalAt(owner, ...edge.at);
    return this.shape.below(owner, at, out);
  }

  addBridge() {
    const { ends, middle } = this.span.bridge;
    this.span = null;
    const id = this._name('b', this.map.bridges);
    this.map.bridges.push({ id, name: `Bridge ${id.slice(1)}`, ends, middle });
    this.selected = id;
    this.point = -1;
    this.end = 0;
    this.commit();
  }

  addMiddle() {
    this.bridge().middle = firstMiddle(this.outline());
    this.end = 2;
    this.point = -1;
    this.commit();
  }

  removeMiddle() {
    delete this.bridge().middle;
    this.end = 0;
    this.point = -1;
    this.commit();
  }

  /** The area that is seen, drawn from the beginning. */
  setPart(places) {
    this.part().points = places.map(drawn);
    this.point = -1;
    this.commit();
  }

  /** What is drawn on the wall in the side view, worked out. */
  area() {
    const made = this.outline();
    return this.climb() ? made : this.bridge() ? (this.end === 2 ? made?.middle : made?.ends[this.end]) ?? null : null;
  }

  /** The wall in the side view: that of what is selected, or of the climb being drawn. */
  wall() {
    const made = this.area();
    if (made) return made.wall;
    return this.tool === 'climb' && this.place ? this.shape.wall(this.place.terrace, this.place.x, this.place.z) : null;
  }

  /** Everything that can be grabbed and dragged on what is selected, in both views. */
  grips() {
    if (this.bridge()) {
      const made = this.outline();
      if (!made) return [];
      const dots = made.roots.map(({ at }, end) => ({ what: 'base', end, x: at[0], z: at[1], y: made.tops[end], chosen: end === this.end }));
      const { wall } = made.middle ?? {};
      return wall ? [...dots, { what: 'base', end: 2, x: wall.at[0], z: wall.at[1], y: wall.base, chosen: this.end === 2 }] : dots;
    }
    const climb = this.climb();
    if (climb) {
      const made = this.outline();
      return made ? [{ what: 'base', end: 'at', x: made.wall.at[0], z: made.wall.at[1], y: made.owner.height(...made.wall.at), chosen: true }] : [];
    }
    const spline = this.spline();
    if (spline) {
      const one = this.outline();
      if (this.terrace() && this.level !== 'top') {
        const share = this.level === 'layer' ? spline.layer.at : 0;
        return this.spots().map((q, i) => {
          const p = spline.points[i];
          const low = one.under(p.x, p.z);
          return { what: 'point', i, x: q.x, z: q.z, y: low + (one.height(p.x, p.z) - low) * share, chosen: i === this.point };
        });
      }
      const y = (x, z) => (this.terrace() || this.slope() ? one.height(x, z) : this.shape.surface(x, z));
      const marks = this.slope() ? one.marks.map(([x, z], i) => ({ what: 'mark', i, x, z, y: y(x, z) })) : [];
      return [...marks, ...spline.points.map((p, i) => ({ what: 'point', i, x: p.x, z: p.z, y: y(p.x, p.z), key: p.key !== undefined, chosen: i === this.point, corner: p.kind === 'corner' }))];
    }
    const ramp = this.ramp();
    const made = this.outline();
    if (!ramp || !made) return [];
    return ['ledge', 'foot'].flatMap((end) => {
      const { x, z, out } = ramp[end];
      const n = normalAt(made.owner, x, z);
      const y = end === 'ledge' ? made.top : made.base;
      return [
        { what: 'base', end, x: n.at[0], z: n.at[1], y, chosen: true },
        { what: 'tip', end, x: n.at[0] + n.out[0] * out, z: n.at[1] + n.out[1] * out, y, from: n.at },
      ];
    });
  }

  dragGrip(grip, x, z, free) {
    if (grip.what === 'point' && this.terrace() && this.level !== 'top') {
      const spots = this.spots();
      [spots[grip.i].x, spots[grip.i].z] = free ? [x, z] : this.snap(x, z);
      this.setSpots(spots);
      return;
    }
    if (grip.what === 'point') {
      const p = this.spline().points[grip.i];
      [p.x, p.z] = free ? [x, z] : this.snap(x, z);
    } else if (grip.what === 'mark') {
      const s = this.slope();
      slide(s.points, s.marks, grip.i, x, z);
    } else if (grip.end === 2) {
      this.bridge().middle.place = shareAt(this.outline(), x, z);
    } else {
      const bridge = this.bridge();
      const owner = bridge ? this.outline().owners[grip.end] : this.outline().owner;
      const end = bridge ? bridge.ends[grip.end] : this.item()[grip.end];
      if (grip.what === 'base') {
        [end.x, end.z] = normalAt(owner, x, z).at;
      } else {
        const n = normalAt(owner, end.x, end.z);
        const out = (x - n.at[0]) * n.out[0] + (z - n.at[1]) * n.out[1];
        const wide = Math.min(Math.max(free ? Math.abs(out) : Math.round(Math.abs(out)), NARROWEST), WIDEST);
        end.out = out < 0 ? -wide : wide;
      }
    }
    this.touch();
  }

  /** What is at a place: a river that is painted there, or else what it is painted on. */
  under(x, z, reach = 0) {
    for (const r of [...this.shape.rivers].reverse()) if (nearest(r, x, z).off <= Math.max(r.river.width / 2, reach)) return r;
    return this.shape.look(x, z).one;
  }

  select(id, point = -1) {
    if (id !== this.selected) [this.end, this.level] = [0, 'top'];
    this.selected = id;
    this.point = point;
    this.tell();
  }

  snap(x, z) {
    if (!this.grid) return [round(x), round(z)];
    return [Math.round(x / this.grid) * this.grid, Math.round(z / this.grid) * this.grid];
  }

  add(places) {
    // It stands on whatever is under most of its points.
    const votes = new Map();
    const points = places.map(drawn);
    for (const { x, z } of points) {
      const under = this.at(x, z);
      const id = under ? under.id : null;
      votes.set(id, (votes.get(id) ?? 0) + 1);
    }
    const standsOn = [...votes].sort((a, b) => b[1] - a[1])[0][0];
    const id = `t${this.map.terraces.reduce((most, t) => Math.max(most, Number(t.id.slice(1)) || 0), 0) + 1}`;
    this.map.terraces.push({ id, name: `Terrace ${id.slice(1)}`, standsOn, height: 4, points });
    this.selected = id;
    this.point = -1;
    this.commit();
  }

  copy() {
    const t = this.terrace();
    if (!t) return this.copyRiver();
    const by = this.grid || 4;
    const id = `t${this.map.terraces.reduce((most, o) => Math.max(most, Number(o.id.slice(1)) || 0), 0) + 1}`;
    const made = JSON.parse(JSON.stringify(t));
    made.id = id;
    made.name = `${t.name} copy`;
    for (const p of made.points) {
      p.x += by;
      p.z += by;
    }
    this.map.terraces.push(made);
    this.selected = id;
    this.point = -1;
    this.commit();
  }

  copyRiver() {
    const r = this.river();
    if (!r) return;
    const by = this.grid || 4;
    const made = JSON.parse(JSON.stringify(r));
    made.id = this._name('r', this.map.rivers);
    made.name = `${r.name} copy`;
    for (const p of made.points) {
      p.x += by;
      p.z += by;
    }
    this.map.rivers.push(made);
    this.selected = made.id;
    this.point = -1;
    this.commit();
  }

  /** The highest terrace at a place. */
  at(x, z) {
    const { one } = this.shape.find(x, z);
    return one?.owner ?? one;
  }

  remove() {
    const t = this.point >= 0 ? this.spline() : this.item();
    if (!t) return;
    if (this.point >= 0) {
      if (t.points.length <= this.least()) return;
      if (t.marks) t.marks = removedPoint(t.marks, this.point, t.points.length);
      t.points.splice(this.point, 1);
      this.point = -1;
    } else {
      // What stood on it comes to stand on what it stood on.
      for (const o of this.map.terraces) if (o.standsOn === t.id) o.standsOn = t.standsOn;
      for (const list of ['terraces', 'rivers', 'ramps', 'slopes', 'climbs', 'bridges']) this.map[list] = this.map[list].filter((o) => o !== t);
      for (const list of ['ramps', 'slopes', 'climbs']) this.map[list] = this.map[list].filter((s) => s.terrace !== t.id);
      this.map.bridges = this.map.bridges.filter((b) => !b.ends.some((e) => e.terrace === t.id));
      this.selected = null;
    }
    this.commit();
  }

  /** Fewer points than this is no shape. */
  least() {
    return this.river() ? 2 : 3;
  }

  /** Moves what is selected. What stands on a terrace goes with it, and so do slopes. */
  shift(dx, dz) {
    const river = this.river();
    const line = river ?? this.slope();
    const all = line ? null : this.above(this.selected);
    const ends = line ? line.points : [...this.map.terraces.filter((t) => all.has(t.id)).flatMap((t) => t.points), ...this.map.ramps.filter((s) => all.has(s.terrace)).flatMap((s) => [s.foot, s.ledge]), ...this.map.slopes.filter((s) => all.has(s.terrace)).flatMap((s) => s.points), ...this.map.climbs.filter((c) => all.has(c.terrace)).map((c) => c.at), ...this.map.bridges.flatMap((b) => b.ends).filter((e) => all.has(e.terrace))];
    for (const p of ends) {
      p.x += dx;
      p.z += dz;
    }
    this.touch();
  }

  /** Everything that stands on a terrace, and on that, and so on. */
  above(id) {
    const found = new Set([id]);
    for (let more = true; more; ) {
      more = false;
      for (const t of this.map.terraces) {
        if (found.has(t.standsOn) && !found.has(t.id)) {
          found.add(t.id);
          more = true;
        }
      }
    }
    return found;
  }

  setKind(kind) {
    const t = this.spline();
    if (!t) return;
    const hs = handles(t.points, !this.river());
    t.points.forEach((p, i) => {
      if (this.point >= 0 && this.point !== i) return;
      p.kind = kind;
      delete p.in;
      delete p.out;
      if (kind === 'free') Object.assign(p, hs[i]);
    });
    this.commit();
  }

  /** What is written to a file. `top` and `outline` are worked out, so that Godot needn't. */
  file() {
    const out = JSON.parse(JSON.stringify(this.map));
    for (const t of out.terraces) {
      const made = this.outline(t.id);
      t.top = round(made.top);
      t.outline = made.line.map(([x, z]) => [round(x), round(z)]);
      for (const [name, line] of Object.entries(made.lean?.lines ?? {})) t[`${name}_outline`] = line.map((p) => p.map(round));
      if (made.sloped) Object.assign(t, { lowest: round(made.low), corners: made.corners.map(([x, z], i) => [round(x), round(made.ys[i]), round(z)]), triangles: made.tris.flat() });
    }
    for (const r of out.rivers) r.line = this.outline(r.id).line.map(([x, z]) => [round(x), round(z)]);
    for (const s of out.ramps) {
      const made = this.outline(s.id);
      if (made) s.cuts = made.cuts.map((c) => ({ inner: c.inner.map(round), outer: c.outer.map(round), y: round(c.y), ...(c.ys[0] === c.ys[1] ? {} : { sides: c.ys.map(round) }) }));
    }
    for (const s of out.slopes) {
      const made = this.outline(s.id);
      if (!made || made.crossed) continue;
      const spot = (i) => [round(made.corners[i][0]), round(made.ys[i]), round(made.corners[i][1])];
      Object.assign(s, { a: made.upper.map(spot), b: made.lower.map(spot), edge: made.line.length, corners: made.corners.map((_, i) => spot(i)), triangles: made.tris.flat() });
    }
    for (const c of out.climbs) {
      const made = this.outline(c.id);
      if (!made) continue;
      const mark = (list) => list.map((ends) => ends.map((e) => [round(e.at[0]), round(e.h + made.wall.base), round(e.at[1])]));
      Object.assign(c, { base: made.wall.base, outline: made.line.map((p) => p.map(round)), climb_ledge: mark(made.ledges), climb_base: mark(made.bases) });
    }
    for (const b of out.bridges) {
      const made = this.outline(b.id);
      if (!made?.sections.length) continue;
      const spot = (p) => p.map(round);
      Object.assign(b, { path: made.path.map((p) => spot([p.at[0], p.y, p.at[1]])), across: made.across, sections: made.sections.map((c) => c.map(spot)) });
    }
    // A run of numbers stays on one line.
    return JSON.stringify(out, null, '\t').replace(/\[\s+(-?[\d.e-]+(?:,\s+-?[\d.e-]+)*)\s+\]/g, (_, list) => `[${list.replace(/\s+/g, ' ')}]`);
  }
}

/** A place that was clicked becomes a smooth point. A simple shape has its points already. */
const drawn = (p) => (Array.isArray(p) ? { x: p[0], z: p[1], kind: 'smooth' } : p);

const round = (v) => Math.round(v * 100) / 100;

/** A file may come from anywhere: takes what is understood, and throws if it isn't a map. */
export function check(raw) {
  if (!raw || raw.format !== 'stage-0' || !Array.isArray(raw.terraces)) throw new Error('This is not a stage 0 map.');
  const num = (v, or = 0) => (Number.isFinite(v) ? v : or);
  const pair = (v) => (Array.isArray(v) ? [num(v[0]), num(v[1])] : [0, 0]);
  const point = (p) => {
    const kind = ['smooth', 'corner', 'free'].includes(p.kind) ? p.kind : 'smooth';
    return { x: num(p.x), z: num(p.z), kind, ...(kind === 'free' ? { in: pair(p.in), out: pair(p.out) } : {}) };
  };
  const out = (v) => Math.min(Math.max(num(v), -FARTHEST), FARTHEST);
  const map = blank();
  map.name = String(raw.name ?? 'Untitled').slice(0, 80);
  const size = (v) => Math.min(Math.max(num(v, 200), LIMITS.ground_smallest), LIMITS.ground_largest);
  map.ground = { width: size(raw.ground?.width), depth: size(raw.ground?.depth) };
  const ids = new Set();
  for (const t of raw.terraces) {
    if (!Array.isArray(t.points) || t.points.length < 3 || ids.has(String(t.id))) continue;
    ids.add(String(t.id));
    map.terraces.push({
      id: String(t.id),
      name: String(t.name ?? t.id).slice(0, 80),
      standsOn: t.standsOn == null ? null : String(t.standsOn),
      height: snapHeight(num(t.height, 4)),
      ...(t.flat === true ? { flat: true } : {}),
      ...(num(t.bottom) ? { bottom: out(t.bottom) } : {}),
      ...(t.layer ? { layer: { at: Math.min(Math.max(num(t.layer.at, 0.5), 0.15), 0.85), out: out(t.layer.out) } } : {}),
      points: t.points.map((p) => ({ ...point(p), ...(Number.isFinite(p.key) ? { key: Math.min(Math.max(p.key, 0), HIGHEST) } : {}), ...(Array.isArray(p.bottom) ? { bottom: pair(p.bottom) } : {}), ...(t.layer && Array.isArray(p.layer) ? { layer: pair(p.layer) } : {}) })),
    });
    const made = map.terraces.at(-1);
    if (keysOf(made).length === 1) for (const p of keysOf(made)) delete p.key;
  }
  for (const r of Array.isArray(raw.rivers) ? raw.rivers : []) {
    if (!Array.isArray(r.points) || r.points.length < 2 || ids.has(String(r.id))) continue;
    ids.add(String(r.id));
    map.rivers.push({ id: String(r.id), name: String(r.name ?? r.id).slice(0, 80), width: Math.min(Math.max(num(r.width, 6), LIMITS.river_narrowest), LIMITS.river_widest), points: r.points.map(point) });
  }
  const end = (e) => {
    const out = num(e?.out, WIDE);
    return { x: num(e?.x), z: num(e?.z), out: Math.min(Math.max(Math.abs(out), NARROWEST), WIDEST) * (out < 0 ? -1 : 1) };
  };
  // Ramps were called slopes in the first files.
  const early = (Array.isArray(raw.slopes) ? raw.slopes : []).filter((s) => s.ledge).map((s) => ({ ...s, name: String(s.name ?? s.id).replace(/^Slope (\d+)$/, 'Ramp $1') }));
  for (const s of [...(Array.isArray(raw.ramps) ? raw.ramps : []), ...early]) {
    if (ids.has(String(s.id)) || !map.terraces.some((t) => t.id === String(s.terrace))) continue;
    ids.add(String(s.id));
    map.ramps.push({ id: String(s.id), name: String(s.name ?? s.id).slice(0, 80), terrace: String(s.terrace), ledge: end(s.ledge), foot: end(s.foot) });
  }
  for (const s of Array.isArray(raw.slopes) ? raw.slopes : []) {
    if (s.ledge || !Array.isArray(s.points) || s.points.length < 3 || ids.has(String(s.id)) || !map.terraces.some((t) => t.id === String(s.terrace))) continue;
    ids.add(String(s.id));
    const n = s.points.length;
    const marks = [0, 1, 2, 3].map((i) => Math.min(Math.max(num(s.marks?.[i], (i * n) / 4), 0), n));
    map.slopes.push({ id: String(s.id), name: String(s.name ?? s.id).slice(0, 80), terrace: String(s.terrace), points: s.points.map(point), marks });
  }
  for (const c of Array.isArray(raw.climbs) ? raw.climbs : []) {
    if (!Array.isArray(c.points) || c.points.length < 3 || ids.has(String(c.id)) || !map.terraces.some((t) => t.id === String(c.terrace))) continue;
    ids.add(String(c.id));
    map.climbs.push({ id: String(c.id), name: String(c.name ?? c.id).slice(0, 80), terrace: String(c.terrace), at: { x: num(c.at?.x), z: num(c.at?.z) }, points: c.points.map(point) });
  }
  for (const b of Array.isArray(raw.bridges) ? raw.bridges : []) {
    if (!Array.isArray(b.ends) || b.ends.length !== 2 || ids.has(String(b.id))) continue;
    if (b.ends.some((e) => !Array.isArray(e?.points) || e.points.length < 3 || !map.terraces.some((t) => t.id === String(e.terrace)))) continue;
    ids.add(String(b.id));
    map.bridges.push({ id: String(b.id), name: String(b.name ?? b.id).slice(0, 80), ends: b.ends.map((e) => ({ terrace: String(e.terrace), x: num(e.x), z: num(e.z), points: e.points.map(point) })) });
    if (b.flat === true) map.bridges.at(-1).flat = true;
    if (num(b.arc)) map.bridges.at(-1).arc = out(b.arc);
    const m = b.middle;
    if (Array.isArray(m?.points) && m.points.length > 2) map.bridges.at(-1).middle = { place: Math.min(Math.max(num(m.place, 0.5), 0.15), 0.85), taper: Math.min(Math.max(num(m.taper, 2.5), 1.5), 8), points: m.points.map(point) };
  }
  // Nothing may stand on what isn't there, or on itself.
  for (const t of map.terraces) {
    if (!map.terraces.some((o) => o.id === t.standsOn)) t.standsOn = null;
    const seen = new Set([t.id]);
    for (let o = t; o && o.standsOn; o = map.terraces.find((q) => q.id === o.standsOn)) {
      if (seen.has(o.standsOn)) {
        o.standsOn = null;
        break;
      }
      seen.add(o.standsOn);
    }
  }
  return map;
}
