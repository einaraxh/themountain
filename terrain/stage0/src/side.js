// The side view: one wall rolled out flat, seen from outside, with its ledge and its foot. The area
// that can be climbed is drawn on it in the same way as a terrace is drawn from above.
// Points here are metres to the right along the wall, and metres up from the foot in the middle.
import { Plan } from './plan.js';
import { BRIDGE, CATEGORIES, CLIMB, inside } from './geometry.js';

const MARGIN = 3; // Metres above the ledge and below the foot.
const HINT = 60; // Pixels at the bottom that the hint covers,
const HEAD = 44; // and at the top, under the name and the buttons.

export class Side extends Plan {
  constructor(state, canvas) {
    super(state, canvas);
    this.down = -1;
    this.simple = true;
  }

  curve() {
    return this.state.climb() ?? (this.state.bridge() && this.state.spline());
  }

  _line() {
    return this.state.area();
  }

  closed() {
    return true;
  }

  drawing() {
    return this.state.tool === 'end' || (this.state.tool === 'climb' && Boolean(this.state.place));
  }

  /** Finer than the ground: a wall is small. */
  snap(u, h) {
    const by = Math.min(this.state.grid, 1);
    return by ? [Math.round(u / by) * by, Math.round(h / by) * by] : [Math.round(u * 100) / 100, Math.round(h * 100) / 100];
  }

  shift(u, h) {
    for (const p of this.curve().points) {
      p.x += u;
      p.z += h;
    }
    this.state.touch();
  }

  _under(u, h) {
    const one = this.state.area();
    return one && inside(one.line, u, h) ? { what: 'body', id: one.id } : { what: 'nothing' };
  }

  /** A click beside the area only lets go of a point. */
  _miss() {
    this.state.select(this.state.selected);
  }

  hint() {
    const s = this.state;
    const top = s.end === 2 ? 'top' : 'ledge';
    if (this.dragging()) return s.bridge() ? `Drag out the shape, over the ${top}. As wide as it is at the ${top}, so wide is the bridge.` : 'Drag out the area. Go over the ledge and the foot where he gets off and on.';
    if (s.bridge() && s.end === 2 && !this.drawing()) return 'A cut through the bridge at its middle. The dashed lines are its ends. What is over the top is cut off.';
    if (s.bridge() && !this.drawing()) return 'This is the shape of the bridge at this wall. What is over the ledge is cut off, and that makes its flat top.';
    if (s.bridge() && s.draft.length < 3) return 'Click out the shape. Go over the ledge as wide as its top is to be.';
    if (!this.drawing()) return `Drag ${this.simple ? 'the frame' : 'points'}, or the whole area. It counts as far as the wall goes, so it may stick out over both lines.`;
    if (s.draft.length < 3) return 'Click out the area. Go over the ledge and the foot where he gets off and on.';
    return 'Click the first point or press Enter to close it.';
  }

  /** The whole wall in height, with its middle in the middle. */
  fit() {
    const wall = this.state.wall();
    const { clientWidth: w, clientHeight: h } = this.canvas;
    if (!wall || !w || !h) return;
    const climb = this.state.area();
    if (wall.air) {
      // Only as far down as the bridge goes: the ground may be far below.
      const all = [climb, ...this.state.outline().ends].filter(Boolean).map((a) => a.box);
      const [low, high] = [Math.min(...all.map((b) => b[1])) - 1, Math.max(...all.map((b) => b[3])) + 1];
      const wide = Math.max(...all.map((b) => Math.max(b[2], -b[0]))) * 2 + 4;
      this.scale = Math.min((h - HINT - HEAD) / (high - low), w / wide);
      this.middle = [0, (low + high) / 2 - (HINT - HEAD) / 2 / this.scale];
      return;
    }
    const near = wall.strips.filter((s) => Math.min(...s.u.map(Math.abs)) < 15);
    const low = Math.min(0, climb ? climb.box[1] + MARGIN - 1 : 0, ...near.flatMap((s) => s.foot)) - MARGIN;
    const high = Math.max(...near.flatMap((s) => s.top), climb ? climb.box[3] - MARGIN + 1 : 4) + MARGIN;
    const wide = climb ? Math.max(climb.box[2] - climb.box[0] + 8, 16) : 24;
    this.scale = Math.min((h - HINT - HEAD) / (high - low), w / wide);
    this.middle = [climb ? (climb.box[0] + climb.box[2]) / 2 : 0, (low + high) / 2 - (HINT - HEAD) / 2 / this.scale];
  }

  _draw() {
    const s = this.state;
    const wall = s.wall();
    if (!wall) {
      this.key = null;
      return;
    }
    // Another wall is looked at from the start again.
    const key = s.item() ? `${s.selected} ${s.end}` : `${s.place.terrace} ${s.place.x} ${s.place.z}`;
    if (key !== this.key && this.canvas.clientWidth) {
      this.key = key;
      this.fit();
    }
    const pen = this.pen;
    const w = this.canvas.clientWidth;
    const h = this.canvas.clientHeight;
    const dpr = window.devicePixelRatio || 1;
    pen.setTransform(dpr, 0, 0, dpr, 0, 0);
    pen.fillStyle = '#191c20';
    pen.fillRect(0, 0, w, h);
    pen.lineCap = pen.lineJoin = 'round';

    const strips = wall.strips.filter((one) => {
      const [a] = this._px(one.u[0], 0);
      const [b] = this._px(one.u[1], 0);
      return Math.max(a, b) >= 0 && Math.min(a, b) <= w;
    });
    pen.fillStyle = pen.strokeStyle = '#74767b';
    pen.lineWidth = 1;
    if (!wall.air) for (const { u, foot, top } of strips) {
      this._way([[u[0], foot[0]], [u[1], foot[1]], [u[1], top[1]], [u[0], top[0]]]);
      pen.fill();
      pen.stroke();
    }
    this._lines(w, h);

    const made = s.tool === 'end' ? null : s.area();
    if (made) {
      pen.fillStyle = made.crossed ? 'rgba(235,56,46,0.5)' : '#c9c1ab';
      pen.strokeStyle = pen.fillStyle;
      for (const face of made.faces) {
        pen.beginPath();
        for (const ring of face.rings) ring.forEach((p, i) => (i ? pen.lineTo(...this._px(...p)) : pen.moveTo(...this._px(...p))));
        pen.fill('evenodd');
        pen.stroke();
      }
      this._way(made.line);
      pen.strokeStyle = 'rgba(79,163,255,0.9)';
      pen.lineWidth = 1.5;
      pen.stroke();
    }

    if (wall.air) {
      // The two ends behind it, both as the one sees them who walks from the first.
      pen.setLineDash([5, 5]);
      pen.strokeStyle = 'rgba(255,255,255,0.45)';
      pen.lineWidth = 1.2;
      s.outline().ends.forEach((end, k) => {
        this._way(end.line.map(([u, v]) => [k ? u : -u, v]));
        pen.stroke();
      });
      pen.setLineDash([]);
    }

    const run = (list, color, wide) => {
      pen.strokeStyle = color;
      pen.lineWidth = wide;
      pen.beginPath();
      for (const [u, v] of list) {
        pen.moveTo(...this._px(u[0], v[0]));
        pen.lineTo(...this._px(u[1], v[1]));
      }
      pen.stroke();
    };
    run(strips.map((one) => [one.u, one.foot]), '#0b0c0d', 4);
    CATEGORIES.forEach((c, k) => run(strips.filter((one) => one.ledge && one.kind === k).map((one) => [one.u, one.top]), c.color, 4));
    if (made) {
      for (const [list, name, up] of s.bridge() ? [[made.ledges, wall.air ? 'Bridge top' : 'Bridge ledge', -16]] : [[made.ledges, 'Climb ledge', -16], [made.bases, 'Climb base', 18]]) {
        if (!list.length) continue;
        run(list.map(([p, q]) => [[p.u, q.u], [p.h, q.h]]), CATEGORIES[s.bridge() ? BRIDGE : CLIMB].color, 8);
        const at = list.flat();
        // Beside the handle in the middle of the frame.
        const by = this.simple ? 0.25 : 0.5;
        const middle = Math.min(...at.map((p) => p.u)) * (1 - by) + Math.max(...at.map((p) => p.u)) * by;
        const [x, y] = this._px(middle, at[0].h);
        this._tag(name, x, y + up);
      }
    }
    if (!wall.air) this._ends(strips, w);
    const t = this.curve();
    if (t && s.tool === 'select') this._points(t);
    if (this.drawing()) this._drafting();
  }

  /** The two lines have their names at the right side. */
  _ends(strips, w) {
    if (!strips.length) return;
    const at = this._map({ clientX: this.canvas.getBoundingClientRect().left + w - 60, clientY: 0 })[0];
    const one = strips.find((s) => Math.min(...s.u) <= at && Math.max(...s.u) >= at) ?? strips[0];
    const x = Math.min(this._px(Math.max(...one.u), 0)[0], w - 60);
    this._tag('Foot', x, this._px(0, one.foot[0])[1] + 18);
    this._tag(`Ledge, ${Math.round((one.top[0] - one.foot[0]) * 10) / 10} m`, x - 14, this._px(0, one.top[0])[1] - 16);
  }

  _lines(w, h) {
    const pen = this.pen;
    const [left, high] = [this.middle[0] - w / 2 / this.scale, this.middle[1] + h / 2 / this.scale];
    for (const [step, color] of [[1, 'rgba(0,0,0,0.13)'], [4, 'rgba(0,0,0,0.3)']]) {
      if (step * this.scale < 6) continue;
      pen.strokeStyle = color;
      pen.lineWidth = 1;
      pen.beginPath();
      for (let u = Math.ceil(left / step) * step; u < left + w / this.scale; u += step) {
        const [x] = this._px(u, 0);
        pen.moveTo(x, 0);
        pen.lineTo(x, h);
      }
      for (let v = Math.floor(high / step) * step; v > high - h / this.scale; v -= step) {
        const [, y] = this._px(0, v);
        pen.moveTo(0, y);
        pen.lineTo(w, y);
      }
      pen.stroke();
    }
  }
}
