// The window from straight above: where splines are drawn and dragged.
import { boxOf, BRIDGE, CATEGORIES, CLIMB, STEEPEST, handles, inside, levelText, nearest, rounded, sample } from './geometry.js';
import { levels } from './slope.js';
import { keysOf } from './top.js';

const HIT = 9; // Pixels.
const LEAST = 1; // Metres: a simple shape is no smaller.
const FAR = 4; // Pixels before a press becomes a drag.
// The handles of the frame round a simple shape, as shares of its box.
const FRAME = [[0, 0], [0.5, 0], [1, 0], [1, 0.5], [1, 1], [0.5, 1], [0, 1], [0, 0.5]];
const ACCENT = '#4fa3ff';
const MARKS = '#ffb84d';
export const STEEP = '#c2562f'; // The parts of a slope that are too steep.
const REACH = 26; // Pixels from an edge where a ramp or a climb can be put on it.

export class Plan {
  constructor(state, canvas) {
    this.state = state;
    this.canvas = canvas;
    this.pen = canvas.getContext('2d');
    this.scale = 4; // Pixels a metre.
    this.down = 1; // Which way the second number goes on the screen.
    this.simple = false; // Shapes are dragged out and stretched, not made of points.
    this.middle = [0, 0];
    this.mouse = null;
    this.hold = null;
    this.fitted = false;
    this._waiting = false;
    state.onChange(() => this.draw());
    new ResizeObserver(() => this._size()).observe(canvas);
    canvas.addEventListener('pointerdown', (e) => this._down(e));
    canvas.addEventListener('pointermove', (e) => this._move(e));
    canvas.addEventListener('pointerup', (e) => this._up(e));
    canvas.addEventListener('pointercancel', (e) => this._up(e));
    canvas.addEventListener('pointerleave', () => {
      this.mouse = null;
      this.draw();
    });
    canvas.addEventListener('dblclick', (e) => this._double(e));
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    canvas.addEventListener(
      'wheel',
      (e) => {
        e.preventDefault();
        const before = this._map(e);
        this.scale = Math.min(Math.max(this.scale * Math.exp(-e.deltaY * 0.0015), 0.4), 80);
        const after = this._map(e);
        this.middle[0] += before[0] - after[0];
        this.middle[1] += before[1] - after[1];
        this.draw();
      },
      { passive: false },
    );
  }

  _size() {
    const { clientWidth: w, clientHeight: h } = this.canvas;
    if (!w || !h) return;
    const dpr = window.devicePixelRatio || 1;
    this.canvas.width = Math.round(w * dpr);
    this.canvas.height = Math.round(h * dpr);
    if (!this.fitted) this.fit();
    this.draw();
  }

  /** Shows the whole ground. */
  fit() {
    const { width, depth } = this.state.map.ground;
    const { clientWidth: w, clientHeight: h } = this.canvas;
    this.scale = Math.min((w - 24) / width, (h - 24) / depth);
    this.middle = [0, 0];
    this.fitted = true;
    this.draw();
  }

  // What the side view does in its own way.

  curve() {
    return this.state.terrace() ?? this.state.river() ?? this.state.slope();
  }

  closed() {
    return !this.state.river();
  }

  /** Points are being placed here, one click at a time. */
  drawing() {
    return ['draw', 'river', 'slope'].includes(this.state.tool);
  }

  /** A shape is dragged out here. A river is a line, and always made of points. */
  dragging() {
    return this.simple && this.drawing() && this.state.tool !== 'river';
  }

  /** The box round what is selected, in the simple mode. */
  _frame() {
    if (this.simple && this._lower()) return boxOf(sample(this.state.spots()).line);
    return this.simple && this.curve() && this.closed() ? this._line()?.box ?? null : null;
  }

  /** The points that are seen here belong to the bottom or the key layer of a terrace. */
  _lower() {
    return this.state.level !== 'top' && Boolean(this.state.terrace()) && this.curve() === this.state.terrace();
  }

  setSimple(on) {
    this.simple = on;
    this.state.draft = [];
    this.state.select(this.state.selected);
  }

  snap(x, z) {
    return this.state.snap(x, z);
  }

  shift(x, z) {
    this.state.shift(x, z);
  }

  /** The line that new points are put on. */
  _line() {
    return this.state.outline();
  }

  _under(x, z) {
    const bridge = this.state.shape.bridges.find((b) => b.outline && inside(b.outline, x, z));
    if (bridge) return { what: 'ramp', id: bridge.id };
    const under = this.state.under(x, z, 5 / this.scale);
    return under ? { what: under.ramp ? 'ramp' : 'body', id: under.id } : { what: 'nothing' };
  }

  _place(e) {
    const box = this.canvas.getBoundingClientRect();
    return [e.clientX - box.left, e.clientY - box.top];
  }

  _map(e) {
    const [px, py] = this._place(e);
    return [this.middle[0] + (px - this.canvas.clientWidth / 2) / this.scale, this.middle[1] + ((py - this.canvas.clientHeight / 2) / this.scale) * this.down];
  }

  _px(x, z) {
    return [(x - this.middle[0]) * this.scale + this.canvas.clientWidth / 2, (z - this.middle[1]) * this.scale * this.down + this.canvas.clientHeight / 2];
  }

  _near(e, x, z, reach = HIT) {
    const [a, b] = this._place(e);
    const [c, d] = this._px(x, z);
    return Math.hypot(a - c, b - d) <= reach;
  }

  /** What is under the mouse: a handle, a point, the line, or a terrace. */
  _find(e) {
    const s = this.state;
    const t = this.curve();
    const [x, z] = this._map(e);
    if (!t && s.item()) {
      // The tips first: they are what is grabbed most.
      const grips = s.grips().sort((a, b) => (a.what === 'tip' ? 0 : 1) - (b.what === 'tip' ? 0 : 1));
      for (const grip of grips) if (this._near(e, grip.x, grip.z)) return { what: 'grip', grip };
    }
    if (t) {
      for (const grip of s.grips()) if (grip.what === 'mark' && this._near(e, grip.x, grip.z)) return { what: 'grip', grip };
      const box = this._frame();
      if (box) {
        for (const [fx, fz] of FRAME) if (this._near(e, box[0] + (box[2] - box[0]) * fx, box[1] + (box[3] - box[1]) * fz)) return { what: 'frame', fx, fz, box: [...box], points: structuredClone(this._lower() ? s.spots() : t.points) };
        return this._under(x, z);
      }
      if (this._lower()) {
        const i = s.spots().findLastIndex((p) => this._near(e, p.x, p.z));
        return i >= 0 ? { what: 'point', i } : this._under(x, z);
      }
      const p = t.points[s.point];
      if (p && p.kind !== 'corner') {
        const h = handles(t.points, this.closed())[s.point];
        for (const side of ['in', 'out']) if ((h[side][0] || h[side][1]) && this._near(e, p.x + h[side][0], p.z + h[side][1])) return { what: 'handle', side };
      }
      for (let i = t.points.length - 1; i >= 0; i--) if (this._near(e, t.points[i].x, t.points[i].z)) return { what: 'point', i };
      const on = nearest(this._line(), x, z);
      if (on.off * this.scale <= HIT - 2) return { what: 'line', ...on };
    }
    return this._under(x, z);
  }

  _down(e) {
    this.canvas.setPointerCapture(e.pointerId);
    const s = this.state;
    const at = this._map(e);
    if (e.button === 1 || e.button === 2) {
      e.preventDefault();
      this.hold = { what: 'pan', from: this._place(e), middle: [...this.middle] };
      return;
    }
    if (e.button !== 0) return;
    if (this.dragging()) {
      const a = e.altKey ? at : this.snap(...at);
      this.hold = { what: 'box', from: this._place(e), a, b: a, moving: false };
      return;
    }
    if (this.drawing()) {
      this._put(e, at);
      return;
    }
    if (s.tool === 'climb') {
      this._mark(e);
      if (this.spot) {
        s.place = { terrace: this.spot.id, x: this.spot.at[0], z: this.spot.at[1] };
        s.draft = [];
        s.tell();
      }
      return;
    }
    if (s.tool === 'bridge') {
      this._mark(e);
      if (!this.spot) return;
      if (!s.span) {
        s.span = { from: this.spot };
        s.tell();
      } else if (s.span.made && !s.span.made.wrong) {
        s.tool = 'select';
        s.addBridge();
      }
      return;
    }
    if (s.tool === 'ramp') {
      this._mark(e);
      if (!s.trial) return;
      if (!s.trial.foot) return;
      s.tool = 'select';
      s.addRamp();
      return;
    }
    const found = this._find(e);
    const t = this.curve();
    if (found.what === 'point') s.select(s.selected, found.i);
    if (found.what === 'line') {
      // A new point on the line: it is there at once, and can be dragged on.
      const [x, z] = e.altKey ? found.at : this.snap(...found.at);
      s.insert(found.after, x, z, found.at);
      this.hold = { what: 'point', i: s.point, moving: true };
      return;
    }
    if (found.what === 'body' || found.what === 'ramp') s.select(found.id);
    if (found.what === 'nothing') this._miss();
    if (found.what === 'grip' && s.bridge()) {
      s.end = found.grip.end;
      s.select(s.selected);
    }
    this.hold = { ...found, from: this._place(e), start: at, moved: [0, 0], moving: false };
  }

  _miss() {
    this.state.select(null);
  }

  /** While a ramp is drawn: its ledge on a click, and its foot follows the mouse until the next. */
  _mark(e, only_look = false) {
    const s = this.state;
    const [x, z] = this._map(e);
    if (s.tool === 'bridge') {
      this.spot = s.edge(x, z, REACH / this.scale, null, s.span?.from.id);
      if (s.span) s.trySpan(this.spot);
      if (s.span) s.tell();
      return;
    }
    const edge = s.edge(x, z, s.trial ? Infinity : REACH / this.scale, s.trial?.terrace);
    this.spot = edge;
    if (!edge) return;
    if (s.tool === 'climb') return;
    if (!s.trial) {
      if (!only_look) s.tryLedge(edge);
    } else if (Math.hypot(edge.at[0] - s.trial.ledge.x, edge.at[1] - s.trial.ledge.z) > 1) s.tryFoot(edge);
  }

  _put(e, at) {
    const s = this.state;
    const [x, z] = e.altKey ? at : this.snap(...at);
    if (s.tool !== 'river' && s.draft.length > 2 && this._near(e, ...s.draft[0], HIT + 2)) {
      this.finish();
      return;
    }
    const last = s.draft[s.draft.length - 1];
    if (!last || last[0] !== x || last[1] !== z) s.draft.push([x, z]);
    s.tell();
  }

  finish(places = this.state.draft) {
    const s = this.state;
    const river = s.tool === 'river';
    const slope = s.tool === 'slope';
    if (places.length < (river ? 2 : 3)) return;
    s.draft = [];
    const again = s.tool === 'end';
    s.tool = 'select';
    if (again) s.setPart(places);
    else if (river) s.addRiver(places);
    else if (slope) s.addSlope(places);
    else if (s.place) s.addClimb(places);
    else s.add(places);
  }

  _move(e) {
    this.mouse = this._map(e);
    const s = this.state;
    const hold = this.hold;
    if (!hold) {
      if (['ramp', 'climb', 'bridge'].includes(s.tool)) this._mark(e, true);
      const found = s.tool === 'select' ? this._find(e) : null;
      this.hover = found;
      this.canvas.style.cursor = s.tool !== 'select' ? 'crosshair' : { handle: 'pointer', point: 'pointer', grip: 'pointer', line: 'copy', body: 'move', ramp: 'pointer', nothing: 'default', frame: this._arrows(found) }[found.what];
      this.draw();
      return;
    }
    const [px, py] = this._place(e);
    if (hold.what === 'pan') {
      this.middle = [hold.middle[0] - (px - hold.from[0]) / this.scale, hold.middle[1] - ((py - hold.from[1]) / this.scale) * this.down];
      this.draw();
      return;
    }
    if (!hold.moving) {
      if (Math.hypot(px - hold.from[0], py - hold.from[1]) < FAR) return;
      hold.moving = true;
    }
    if (hold.what === 'box') {
      hold.b = e.altKey ? this.mouse : this.snap(...this.mouse);
      this.draw();
      return;
    }
    const t = this.curve();
    if (hold.what === 'nothing' || !s.item()) return;
    const [x, z] = this.mouse;
    if (hold.what === 'point' && this._lower()) {
      s.dragGrip(hold, x, z, e.altKey);
      return;
    }
    if (hold.what === 'point') {
      [t.points[hold.i].x, t.points[hold.i].z] = e.altKey ? [x, z] : this.snap(x, z);
    } else if (hold.what === 'frame') {
      this._stretch(hold, ...(e.altKey ? [x, z] : this.snap(x, z)));
    } else if (hold.what === 'grip') {
      s.dragGrip(hold.grip, x, z, e.altKey);
      return;
    } else if (hold.what === 'handle') {
      const p = t.points[s.point];
      if (p.kind !== 'free') Object.assign(p, structuredClone(handles(t.points, this.closed())[s.point]), { kind: 'free' });
      const v = [x - p.x, z - p.z];
      p[hold.side] = v;
      if (!e.altKey) {
        // The other one stays in line with it, and as long as it was.
        const other = hold.side === 'in' ? 'out' : 'in';
        const long = Math.hypot(...p[other]);
        const by = Math.hypot(...v) || 1;
        p[other] = [(-v[0] / by) * long, (-v[1] / by) * long];
      }
    } else if (hold.what === 'body') {
      const by = e.altKey ? [x - hold.start[0], z - hold.start[1]] : this.snap(x - hold.start[0], z - hold.start[1]);
      const step = [by[0] - hold.moved[0], by[1] - hold.moved[1]];
      if (!step[0] && !step[1]) return;
      hold.moved = by;
      this.shift(...step);
      return;
    } else return;
    s.touch();
  }

  /** The cursor over a handle of the frame. */
  _arrows({ fx, fz }) {
    if (fx === 0.5) return 'ns-resize';
    if (fz === 0.5) return 'ew-resize';
    return (fx === fz) === this.down > 0 ? 'nwse-resize' : 'nesw-resize';
  }

  _up(e) {
    const hold = this.hold;
    this.hold = null;
    if (this.canvas.hasPointerCapture(e.pointerId)) this.canvas.releasePointerCapture(e.pointerId);
    if (hold?.what === 'box') {
      const { a, b } = hold;
      if (Math.abs(a[0] - b[0]) >= LEAST && Math.abs(a[1] - b[1]) >= LEAST) this.finish(rounded(...a, ...b));
      else this.draw();
    } else if (hold && hold.moving) this.state.commit();
    else this.draw();
  }

  /** The side or corner that is held moves, and the one across from it stays. */
  _stretch(hold, x, z) {
    const { fx, fz, box, points } = hold;
    const axis = (f, low, high, to) => {
      if (f === 0.5) return (v) => v;
      const still = f ? low : high;
      const by = Math.max((to - still) * (f ? 1 : -1), LEAST) / (high - low);
      return (v, loose) => (loose ? v * by : still + (v - still) * by);
    };
    const [ax, az] = [axis(fx, box[0], box[2], x), axis(fz, box[1], box[3], z)];
    if (this._lower()) {
      this.state.setSpots(points.map((p) => ({ x: ax(p.x), z: az(p.z) })));
      return;
    }
    this.curve().points.forEach((p, i) => {
      const was = points[i];
      [p.x, p.z] = [ax(was.x), az(was.z)];
      if (was.kind === 'free') for (const side of ['in', 'out']) p[side] = [ax(was[side][0], true), az(was[side][1], true)];
    });
  }

  _double(e) {
    const s = this.state;
    if (s.tool !== 'select') {
      if (this.drawing()) this.finish();
      return;
    }
    const found = this._find(e);
    if (found.what !== 'point') return;
    s.point = found.i;
    s.setKind(this.curve().points[found.i].kind === 'corner' ? 'smooth' : 'corner');
  }

  draw() {
    if (this._waiting) return;
    this._waiting = true;
    requestAnimationFrame(() => {
      this._waiting = false;
      this._draw();
    });
  }

  _draw() {
    const s = this.state;
    const pen = this.pen;
    const w = this.canvas.clientWidth;
    const h = this.canvas.clientHeight;
    const dpr = window.devicePixelRatio || 1;
    pen.setTransform(dpr, 0, 0, dpr, 0, 0);
    pen.fillStyle = '#191c20';
    pen.fillRect(0, 0, w, h);
    const { width, depth } = s.map.ground;
    const [gx, gz] = this._px(-width / 2, -depth / 2);
    pen.fillStyle = '#55633f';
    pen.fillRect(gx, gz, width * this.scale, depth * this.scale);
    this._grid(gx, gz, width, depth);
    pen.lineJoin = 'round';
    pen.lineCap = 'round';
    for (const one of [...s.shape.all].sort((a, b) => a.order - b.order)) {
      this._way(one.line);
      const light = Math.min(38 + ((one.top + one.low) / 2) * 1.1, 74);
      pen.fillStyle = one.crossed ? 'rgba(235,56,46,0.45)' : `hsl(86 14% ${light}%)`;
      pen.fill('evenodd');
      if (one.id === s.selected) {
        pen.fillStyle = 'rgba(79,163,255,0.22)';
        pen.fill('evenodd');
      }
      if (one.sloped) this._relief(one, (one.lines ??= levels(one, 1)));
      for (const o of one.slopes) o.ramp ? this._ramp(o) : this._slope(o);
      // Black for the foot, with the colour of the ledge on it.
      const pieces = [one, ...one.slopes].flatMap((o) => o.pieces);
      if (one.lean) this._walls(one);
      pen.strokeStyle = '#0b0c0d';
      pen.lineWidth = 6;
      this._pieces(pieces);
      CATEGORIES.forEach((c, k) => {
        pen.strokeStyle = c.color;
        pen.lineWidth = 3;
        this._pieces(pieces.filter((p) => p.ledge && p.kind === k));
      });
    }
    for (const river of s.shape.rivers) this._river(river);
    for (const climb of s.shape.climbs) this._climb(climb);
    for (const bridge of s.shape.bridges) this._bridge(bridge);
    this._labels();
    if (s.ramp() && s.tool === 'select') this._normals(s.grips());
    if (s.span?.made) this._bridge(s.span.made);
    if (['ramp', 'climb', 'bridge'].includes(s.tool)) this._trying();
    if (s.slope() && s.tool === 'select') this._marks(s.outline());
    const t = this.curve();
    if (t && s.tool === 'select') this._points(t);
    if (this.drawing()) this._drafting();
  }

  /** Walls that lean: seen from above where they stand out, and a thin line for the foot, also where it is hidden under the top. */
  _walls(one) {
    const pen = this.pen;
    const lean = one.pieces.filter((p) => p.on);
    pen.fillStyle = pen.strokeStyle = '#85868a';
    pen.lineWidth = 1;
    pen.beginPath();
    for (const p of lean) {
      [p.a, p.b, p.feet[1], p.feet[0]].forEach((q, i) => (i ? pen.lineTo(...this._px(...q)) : pen.moveTo(...this._px(...q))));
      pen.closePath();
    }
    pen.save();
    // Only outside of the top.
    const out = new Path2D();
    out.rect(0, 0, this.canvas.clientWidth, this.canvas.clientHeight);
    one.line.forEach((q, i) => (i ? out.lineTo(...this._px(...q)) : out.moveTo(...this._px(...q))));
    out.closePath();
    pen.clip(out, 'evenodd');
    pen.fill();
    pen.stroke();
    pen.restore();
    const feet = lean.map((p) => ({ a: p.feet[0], b: p.feet[1] }));
    pen.strokeStyle = '#0b0c0d';
    pen.lineWidth = 1.5;
    this._pieces(feet);
  }

  /** Its triangles where it is too steep, level lines for each half metre, and the sections A and B. */
  _slope(one) {
    const pen = this.pen;
    const chosen = one.id === this.state.selected;
    this._way(one.line);
    pen.fillStyle = one.crossed ? 'rgba(235,56,46,0.6)' : chosen ? '#7f8fa3' : '#9a7f5d';
    pen.fill('evenodd');
    this._relief(one, (one.lines ??= levels(one, 0.5)));
    // The whole outline thinly, or it would vanish where it is level with the land.
    this._way(one.line);
    pen.strokeStyle = 'rgba(0,0,0,0.35)';
    pen.stroke();
  }

  /** Red where it is too steep, and its level lines. */
  _relief(one, lines) {
    const pen = this.pen;
    pen.fillStyle = pen.strokeStyle = STEEP;
    pen.lineWidth = 0.7;
    pen.beginPath();
    one.tris.forEach((tri, i) => {
      if (one.steeps[i] <= STEEPEST) return;
      tri.forEach((c, k) => (k ? pen.lineTo(...this._px(...one.corners[c])) : pen.moveTo(...this._px(...one.corners[c]))));
      pen.closePath();
    });
    pen.fill();
    pen.stroke();
    pen.strokeStyle = 'rgba(0,0,0,0.3)';
    pen.lineWidth = 1;
    this._pieces(lines.map(([a, b]) => ({ a, b })));
  }

  _marks(one) {
    if (!one || one.crossed) return;
    const pen = this.pen;
    for (const [run, name] of [[one.upper, 'A'], [one.lower, 'B']]) {
      const px = run.map((i) => this._px(...one.line[i]));
      for (const [color, wide] of [['#0b0c0d', 7], [MARKS, 4]]) {
        pen.strokeStyle = color;
        pen.lineWidth = wide;
        pen.beginPath();
        px.forEach((p, i) => (i ? pen.lineTo(...p) : pen.moveTo(...p)));
        pen.stroke();
      }
      // The letter stands outside the slope.
      const k = Math.floor(px.length / 2);
      const [a, b] = [px[Math.max(k - 1, 0)], px[Math.min(k + 1, px.length - 1)]];
      const long = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
      this._tag(name, px[k][0] + ((b[1] - a[1]) / long) * one.way * 20, px[k][1] - ((b[0] - a[0]) / long) * one.way * 20);
    }
    // A bar across the line at each mark.
    one.marks.forEach((m) => {
      const i = one.line.indexOf(m);
      const n = one.line.length;
      const [a, b] = [this._px(...one.line[(i + n - 1) % n]), this._px(...one.line[(i + 1) % n])];
      const long = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
      const [u, v] = [((b[1] - a[1]) / long) * 11, (-(b[0] - a[0]) / long) * 11];
      const [x, y] = this._px(...m);
      for (const [color, wide] of [['#0b0c0d', 8], [MARKS, 5]]) {
        pen.strokeStyle = color;
        pen.lineWidth = wide;
        pen.beginPath();
        pen.moveTo(x - u, y - v);
        pen.lineTo(x + u, y + v);
        pen.stroke();
      }
    });
  }

  _ramp(slope) {
    const pen = this.pen;
    this._way(slope.line);
    pen.fillStyle = slope.crossed ? 'rgba(235,56,46,0.6)' : slope.id === this.state.selected ? '#7f8fa3' : '#9a7f5d';
    pen.fill('evenodd');
    // Lines across it, one for each half metre up.
    pen.strokeStyle = 'rgba(0,0,0,0.28)';
    pen.lineWidth = 1;
    pen.beginPath();
    slope.cuts.forEach((c, i) => {
      if (i && Math.floor(c.y * 2 + 1e-6) !== Math.floor(slope.cuts[i - 1].y * 2 + 1e-6)) {
        pen.moveTo(...this._px(...c.inner));
        pen.lineTo(...this._px(...c.outer));
      }
    });
    pen.stroke();
  }

  _river(one) {
    const pen = this.pen;
    pen.beginPath();
    one.line.forEach((p, i) => (i ? pen.lineTo(...this._px(...p)) : pen.moveTo(...this._px(...p))));
    pen.strokeStyle = one.id === this.state.selected ? 'rgba(92,170,232,0.85)' : 'rgba(58,124,176,0.8)';
    pen.lineWidth = Math.max(one.river.width * this.scale, 1.5);
    pen.stroke();
    // Which way it runs.
    pen.strokeStyle = 'rgba(255,255,255,0.75)';
    pen.lineWidth = 1.5;
    pen.beginPath();
    let since = 25;
    for (let i = 1; i < one.line.length; i++) {
      const a = this._px(...one.line[i - 1]);
      const b = this._px(...one.line[i]);
      const long = Math.hypot(b[0] - a[0], b[1] - a[1]);
      since += long;
      if (since < 60 || long < 0.5) continue;
      since = 0;
      const [u, v] = [((b[0] - a[0]) / long) * 5, ((b[1] - a[1]) / long) * 5];
      pen.moveTo(b[0] - u - v, b[1] - v + u);
      pen.lineTo(b[0], b[1]);
      pen.lineTo(b[0] - u + v, b[1] - v - u);
    }
    pen.stroke();
    if (one.uphill) {
      this._alarm(...this._px(...one.uphill));
    }
  }

  /** Where it meets the ledge is a wide blue line, and where it meets the foot a thin one outside it. */
  _climb(one) {
    const pen = this.pen;
    const chosen = one.id === this.state.selected;
    const run = (list, out) => {
      pen.beginPath();
      for (const [p, q] of list) {
        const [ax, ay] = this._px(...p.at);
        const [bx, by] = this._px(...q.at);
        const long = Math.hypot(bx - ax, by - ay) || 1;
        const [nx, ny] = [((by - ay) / long) * one.owner.way * out, (-(bx - ax) / long) * one.owner.way * out];
        pen.moveTo(ax + nx, ay + ny);
        pen.lineTo(bx + nx, by + ny);
      }
      pen.stroke();
    };
    const blue = CATEGORIES[CLIMB].color;
    for (const [color, more] of [['#0b0c0d', 3], [chosen ? '#9cc9ff' : blue, 0]]) {
      pen.strokeStyle = color;
      pen.lineWidth = 5 + more;
      run(one.ledges, 0);
      pen.lineWidth = 2.5 + more;
      run(one.bases, 8);
    }
    if (chosen) for (const g of this.state.grips()) this._dot(...this._px(g.x, g.z), 6, '#fff', false);
  }

  /** Its flat top, the colours of its sides, and a wide line where it meets each ledge. */
  _bridge(one) {
    const pen = this.pen;
    const chosen = one.id === this.state.selected || one.id === 'new';
    if (one.outline) {
      this._way(one.outline);
      pen.fillStyle = one.wrong ? 'rgba(235,56,46,0.6)' : chosen ? '#8f9fb3' : '#a3a08f';
      pen.fill();
      pen.strokeStyle = '#0b0c0d';
      pen.lineWidth = 6;
      this._pieces(one.sides);
      CATEGORIES.forEach((c, k) => {
        pen.strokeStyle = c.color;
        pen.lineWidth = 3;
        this._pieces(one.sides.filter((p) => p.kind === k));
      });
    }
    for (const [color, wide] of [['#0b0c0d', 8], [CATEGORIES[BRIDGE].color, 5]]) {
      pen.strokeStyle = color;
      pen.lineWidth = wide;
      for (const end of one.ends) this._pieces(end.ledges.map(([p, q]) => ({ a: p.at, b: q.at })));
    }
    if (chosen) {
      pen.strokeStyle = one.wrong ? '#ff8f87' : '#fff';
      pen.lineWidth = 1.5;
      pen.setLineDash([6, 5]);
      this._pieces(one.path.slice(1).map((p, i) => ({ a: one.path[i].at, b: p.at })));
      pen.setLineDash([]);
      if (one.id === 'new') for (const { at } of one.roots) this._dot(...this._px(...at), 6, '#fff', false);
      else for (const g of this.state.grips()) this._dot(...this._px(g.x, g.z), 6, g.chosen ? ACCENT : '#fff', false);
    }
    if (one.blocked) this._alarm(...this._px(...one.blocked));
  }

  _alarm(x, y) {
    const pen = this.pen;
    this._dot(x, y, 9, '#eb382e', false);
    pen.fillStyle = '#fff';
    pen.font = '700 12px system-ui, sans-serif';
    pen.textAlign = 'center';
    pen.textBaseline = 'middle';
    pen.fillText('!', x, y + 0.5);
  }

  _normals(grips) {
    const pen = this.pen;
    for (const grip of grips) {
      if (grip.what !== 'tip') continue;
      const [ax, ay] = this._px(...grip.from);
      const [bx, by] = this._px(grip.x, grip.z);
      pen.strokeStyle = '#0b0c0d';
      pen.lineWidth = 5;
      for (let k = 0; k < 2; k++) {
        pen.beginPath();
        pen.moveTo(ax, ay);
        pen.lineTo(bx, by);
        pen.stroke();
        pen.strokeStyle = ACCENT;
        pen.lineWidth = 2.5;
      }
      this._dot(ax, ay, 5, '#fff', false);
      this._dot(bx, by, 6, ACCENT, false);
      const long = Math.hypot(bx - ax, by - ay) || 1;
      this._tag(grip.end === 'ledge' ? 'Ledge' : 'Foot', bx + ((bx - ax) / long) * 28, by + ((by - ay) / long) * 20);
    }
  }

  _trying() {
    const { trial } = this.state;
    const { place, span } = this.state;
    if (span) this._dot(...this._px(...span.from.at), 6, ACCENT, false);
    if (place) this._dot(...this._px(place.x, place.z), 6, ACCENT, false);
    if (trial) this._dot(...this._px(trial.ledge.x, trial.ledge.z), 6, ACCENT, false);
    if (this.spot && this.mouse) this._dot(...this._px(...this.spot.at), 5, '#fff', false);
  }

  _tag(text, x, y) {
    const pen = this.pen;
    pen.font = '600 12px system-ui, sans-serif';
    pen.textAlign = 'center';
    pen.textBaseline = 'middle';
    const wide = pen.measureText(text).width + 10;
    pen.fillStyle = 'rgba(15,17,20,0.72)';
    pen.beginPath();
    pen.roundRect(x - wide / 2, y - 9, wide, 18, 4);
    pen.fill();
    pen.fillStyle = '#fff';
    pen.fillText(text, x, y + 0.5);
  }

  _way(line) {
    const pen = this.pen;
    pen.beginPath();
    line.forEach(([x, z], i) => (i ? pen.lineTo(...this._px(x, z)) : pen.moveTo(...this._px(x, z))));
    pen.closePath();
  }

  _pieces(pieces) {
    const pen = this.pen;
    pen.beginPath();
    for (const p of pieces) {
      pen.moveTo(...this._px(...p.a));
      pen.lineTo(...this._px(...p.b));
    }
    pen.stroke();
  }

  _grid(gx, gz, width, depth) {
    const pen = this.pen;
    for (const [step, color] of [
      [1, 'rgba(0,0,0,0.10)'],
      [4, 'rgba(0,0,0,0.20)'],
      [20, 'rgba(0,0,0,0.34)'],
    ]) {
      if (step * this.scale < 7) continue;
      pen.strokeStyle = color;
      pen.lineWidth = 1;
      pen.beginPath();
      for (let x = Math.ceil(-width / 2 / step) * step; x <= width / 2; x += step) {
        const [px] = this._px(x, 0);
        pen.moveTo(px, gz);
        pen.lineTo(px, gz + depth * this.scale);
      }
      for (let z = Math.ceil(-depth / 2 / step) * step; z <= depth / 2; z += step) {
        const [, py] = this._px(0, z);
        pen.moveTo(gx, py);
        pen.lineTo(gx + width * this.scale, py);
      }
      pen.stroke();
    }
  }

  _labels() {
    for (const one of this.state.shape.all) {
      if ((one.box[2] - one.box[0]) * this.scale < 34) continue;
      // Just inside its upper edge, where a terrace in the middle of it doesn't hide the number.
      const upper = one.line.reduce((a, b) => (b[1] < a[1] ? b : a));
      const [x, y] = this._px(...upper);
      if (one.id !== this.state.selected || !keysOf(one.terrace).length) this._tag(levelText(one), x, y + 17);
    }
  }

  _points(t) {
    const s = this.state;
    const pen = this.pen;
    const box = this._frame();
    if (this._lower()) {
      // The outline that is being changed, with nothing drawn away beside slopes.
      const spots = s.spots();
      this._way(sample(spots).line);
      pen.strokeStyle = ACCENT;
      pen.lineWidth = 2;
      pen.setLineDash([7, 4]);
      pen.stroke();
      pen.setLineDash([]);
      if (!box) {
        spots.forEach((q, i) => this._dot(...this._px(q.x, q.z), 5.5, i === s.point ? ACCENT : '#fff', q.kind === 'corner'));
        return;
      }
    } else this._keys(t);
    if (box) {
      const at = FRAME.map(([fx, fz]) => this._px(box[0] + (box[2] - box[0]) * fx, box[1] + (box[3] - box[1]) * fz));
      pen.strokeStyle = 'rgba(255,255,255,0.55)';
      pen.lineWidth = 1;
      pen.setLineDash([5, 4]);
      pen.beginPath();
      for (const k of [0, 2, 4, 6]) pen.lineTo(...at[k]);
      pen.closePath();
      pen.stroke();
      pen.setLineDash([]);
      for (const [x, y] of at) this._dot(x, y, 5.5, '#fff', true);
      return;
    }
    const p = t.points[s.point];
    if (p && p.kind !== 'corner') {
      const h = handles(t.points, this.closed())[s.point];
      const [px, py] = this._px(p.x, p.z);
      for (const side of ['in', 'out']) {
        if (!h[side][0] && !h[side][1]) continue;
        const [hx, hy] = this._px(p.x + h[side][0], p.z + h[side][1]);
        pen.strokeStyle = ACCENT;
        pen.lineWidth = 1.5;
        pen.beginPath();
        pen.moveTo(px, py);
        pen.lineTo(hx, hy);
        pen.stroke();
        this._dot(hx, hy, 4.5, ACCENT, false);
      }
    }
    t.points.forEach((q, i) => this._dot(...this._px(q.x, q.z), 5.5, i === s.point ? ACCENT : q.key === undefined ? '#fff' : MARKS, q.kind === 'corner'));
    if (this.hover?.what === 'line' && !this.hold && this.mouse) this._dot(...this._px(...this.hover.at), 4, 'rgba(255,255,255,0.65)', false);
  }

  /** The height of each key stands outside of it, over what the terrace stands on. */
  _keys(t) {
    const one = this._line();
    if (!one?.terrace) return;
    const [x, z] = [(one.box[0] + one.box[2]) / 2, (one.box[1] + one.box[3]) / 2];
    for (const p of keysOf(t)) {
      const [px, py] = this._px(p.x, p.z);
      const [mx, my] = this._px(x, z);
      const long = Math.hypot(px - mx, py - my) || 1;
      this._dot(px, py, 7.5, MARKS, false);
      this._tag(`${p.key} m`, px + ((px - mx) / long) * 32, py + ((py - my) / long) * 24);
    }
  }

  _dot(x, y, size, color, square) {
    const pen = this.pen;
    pen.beginPath();
    if (square) pen.rect(x - size + 0.5, y - size + 0.5, size * 2 - 1, size * 2 - 1);
    else pen.arc(x, y, size, 0, Math.PI * 2);
    pen.fillStyle = color;
    pen.strokeStyle = '#0b0c0d';
    pen.lineWidth = 1.5;
    pen.fill();
    pen.stroke();
  }

  _drafting() {
    const s = this.state;
    const pen = this.pen;
    if (this.dragging()) {
      if (this.hold?.what === 'box') {
        const { a, b } = this.hold;
        this._way(sample(rounded(...a, ...b)).line);
        pen.fillStyle = 'rgba(79,163,255,0.3)';
        pen.strokeStyle = ACCENT;
        pen.lineWidth = 2;
        pen.fill();
        pen.stroke();
        this._tag(`${Math.round(Math.abs(b[0] - a[0]) * 10) / 10} × ${Math.round(Math.abs(b[1] - a[1]) * 10) / 10} m`, ...this._px((a[0] + b[0]) / 2, (a[1] + b[1]) / 2));
      } else if (this.mouse) this._dot(...this._px(...this.snap(...this.mouse)), 3.5, 'rgba(255,255,255,0.7)', false);
      return;
    }
    const next = this.mouse ? this.snap(...this.mouse) : null;
    const all = next ? [...s.draft, next] : s.draft;
    if (all.length) {
      pen.strokeStyle = s.tool === 'river' ? 'rgba(92,170,232,0.7)' : ACCENT;
      pen.lineWidth = s.tool === 'river' ? 6 * this.scale : 2;
      pen.beginPath();
      all.forEach((p, i) => (i ? pen.lineTo(...this._px(...p)) : pen.moveTo(...this._px(...p))));
      pen.stroke();
    }
    s.draft.forEach((p, i) => this._dot(...this._px(...p), i ? 4.5 : 6.5, i ? '#fff' : ACCENT, false));
    if (next) this._dot(...this._px(...next), 3.5, 'rgba(255,255,255,0.7)', false);
  }
}
