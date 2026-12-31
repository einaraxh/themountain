// The 3D view: a camera that flies freely over the map. No light, only flat colours.
// A wall is two triangles for each piece of an outline, and only where it can be seen.
import * as THREE from 'three';
import { LineSegments2 } from 'three/examples/jsm/lines/LineSegments2.js';
import { LineSegmentsGeometry } from 'three/examples/jsm/lines/LineSegmentsGeometry.js';
import { LineMaterial } from 'three/examples/jsm/lines/LineMaterial.js';
import { BRIDGE, CATEGORIES, CLIMB, KEY_STEP, STEEPEST, centroid, snapHeight } from './geometry.js';
import { STEEP } from './plan.js';
import { levels, steepness } from './slope.js';
import { keysOf } from './top.js';

const PAPER = 2048; // Pixels across the picture that rivers are painted in.

const HIT = 11;
const FAR = 4;
const color = (c) => new THREE.Color(c);
const WALL_TOP = color('#a2a3a6');
const WALL_FOOT = color('#6b6c70');
const MARK = color('#4fa3ff');
const KEY = color('#ffb84d');
const SMALL = 0.62; // An arrow at a point, beside the one for all of a terrace.

/** One upright side of a leaning piece from its top and down: X, Y, Z and how far down the whole wall that is, 0 to 1.
 *  The steps are those of the whole wall and straight between, so pieces that end at other heights leave no cracks. */
function column(p, n, low, rows) {
  const [top, base] = p.walls?.[n] ?? [p.top[n], low];
  const tall = Math.max(top - base, 1e-6);
  const step = (k) => p.on(n, top - (tall * k) / rows);
  const spot = (y) => {
    const v = Math.max((top - y) / tall, 0);
    const k = Math.min(Math.floor(v * rows), rows - 1);
    const [a, b] = [step(k), step(k + 1)];
    const t = Math.min(v * rows - k, 1);
    return [a[0] + (b[0] - a[0]) * t, y, a[1] + (b[1] - a[1]) * t, v];
  };
  const list = [spot(p.top[n])];
  for (let k = 1; k <= rows; k++) {
    const y = top - (tall * k) / rows;
    if (y < p.top[n] - 1e-4 && y > low + 1e-4) list.push([...spot(y).slice(0, 3), k / rows]);
  }
  list.push(spot(low));
  return list;
}

export class World {
  constructor(state, canvas) {
    this.state = state;
    this.canvas = canvas;
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    this.scene = new THREE.Scene();
    this.scene.background = color('#aebfcc');
    this.camera = new THREE.PerspectiveCamera(55, 1, 0.2, 4000);
    this.camera.rotation.order = 'YXZ';
    this.keys = new Set();
    this.speed = 30;
    this.hold = null;
    this.needed = true;
    this._ledges = [];
    this._ray = new THREE.Raycaster();

    this.land = new THREE.Mesh(new THREE.BufferGeometry(), landPaint());
    this.scene.add(this.land);
    this.climbs = new THREE.Mesh(new THREE.BufferGeometry(), landPaint(this.land.material.uniforms));
    this.climbs.material.polygonOffset = false;
    this.scene.add(this.climbs);
    this.bridges = new THREE.Mesh(new THREE.BufferGeometry(), landPaint()); // Rivers run under them.
    this.scene.add(this.bridges);
    this.grid = new THREE.LineSegments(new THREE.BufferGeometry(), new THREE.LineBasicMaterial({ color: '#000000', transparent: true, opacity: 0.13 }));
    this.scene.add(this.grid);
    this.corners = new THREE.LineSegments(new THREE.BufferGeometry(), new THREE.LineBasicMaterial({ color: '#3c3d40' }));
    this.scene.add(this.corners);
    this.lines = [...CATEGORIES.map((c) => this._rope(c.color, ['climb', 'bridge'].includes(c.key) ? 6 : 4)), this._rope('#0b0c0d', 3)];
    this.points = new THREE.Points(new THREE.BufferGeometry(), new THREE.PointsMaterial({ size: 12, sizeAttenuation: false, vertexColors: true, depthTest: false, map: disc(), transparent: true, alphaTest: 0.3 }));
    this.points.renderOrder = 5;
    this.points.frustumCulled = false;
    this.scene.add(this.points);
    this.arrow = this._makeArrow();
    this.scene.add(this.arrow);

    this.lifts = []; // Arrows at the points that have a height of their own.
    this.normals = this._rope('#4fa3ff', 4);
    this.normals.material.depthTest = false;
    this.normals.renderOrder = 4;
    this.lines.push(this.normals);
    this.paper = document.createElement('canvas');
    this.paint = new THREE.CanvasTexture(this.paper);
    this.paint.generateMipmaps = false;
    this.paint.minFilter = THREE.LinearFilter;

    this.home();
    this._rebuild();
    state.onChange(() => {
      this.stale = true;
      this.needed = true;
    });
    new ResizeObserver(() => this._size()).observe(canvas);
    canvas.addEventListener('pointerdown', (e) => this._down(e));
    canvas.addEventListener('pointermove', (e) => this._move(e));
    canvas.addEventListener('pointerup', (e) => this._up(e));
    canvas.addEventListener('pointercancel', (e) => this._up(e));
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    canvas.addEventListener(
      'wheel',
      (e) => {
        e.preventDefault();
        if (this.hold?.what === 'look') {
          this.speed = Math.min(Math.max(this.speed * Math.exp(-e.deltaY * 0.001), 3), 300);
          return;
        }
        const to = this._under(e) ?? this.camera.position.clone().add(this._aim(e).direction.clone().multiplyScalar(60));
        const share = 1 - Math.exp(e.deltaY * 0.0012);
        const step = to.sub(this.camera.position);
        if (share > 0 && step.length() < 2) return;
        this.camera.position.addScaledVector(step, share);
        this.needed = true;
      },
      { passive: false },
    );
    this._before = performance.now();
    const tick = (now) => {
      requestAnimationFrame(tick);
      this._fly(Math.min((now - this._before) / 1000, 0.1));
      this._before = now;
      if (!this.needed) return;
      this.needed = false;
      if (this.stale) this._rebuild();
      this._scaleArrow();
      this.renderer.render(this.scene, this.camera);
    };
    requestAnimationFrame(tick);
  }

  /** Looks at the whole ground from the side. */
  home() {
    const { width, depth } = this.state.map.ground;
    const far = Math.max(width, depth);
    this.camera.position.set(0, far * 0.42, far * 0.62);
    this.camera.rotation.set(-0.62, 0, 0);
    this.needed = true;
  }

  /** Flies to the selected terrace, seen from the side it is seen from now. */
  focus() {
    const one = this.state.outline();
    if (!one) return this.home();
    const [x, z] = one.wall ? one.wall.at : one.closed ? centroid(one.line) : [(one.box[0] + one.box[2]) / 2, (one.box[1] + one.box[3]) / 2];
    const level = one.top ?? one.owner?.top ?? this.state.shape.surface(x, z);
    const size = one.wall ? Math.max(one.tall * 2, 16) : Math.max(one.box[2] - one.box[0], one.box[3] - one.box[1], level, 8);
    const back = new THREE.Vector3(0, 0, 1).applyEuler(this.camera.rotation);
    if (back.y < 0.3) {
      this.camera.rotation.x = -0.5;
      back.set(0, 0, 1).applyEuler(this.camera.rotation);
    }
    this.camera.position.set(x, level / 2, z).addScaledVector(back, size * 1.6);
    this.needed = true;
  }

  _size() {
    const { clientWidth: w, clientHeight: h } = this.canvas;
    if (!w || !h) return;
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
    for (const rope of this.lines) rope.material.resolution.set(w, h);
    this.needed = true;
  }

  _rope(c, wide) {
    const rope = new LineSegments2(new LineSegmentsGeometry(), new LineMaterial({ color: c, linewidth: wide }));
    rope.frustumCulled = false;
    this.scene.add(rope);
    return rope;
  }

  _makeArrow(dye = MARK) {
    const arrow = new THREE.Group();
    const paint = new THREE.MeshBasicMaterial({ color: dye, depthTest: false, transparent: true });
    const stem = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 1, 8), paint);
    stem.position.y = 0.5;
    const tip = new THREE.Mesh(new THREE.ConeGeometry(0.16, 0.4, 16), paint);
    tip.position.y = 1.2;
    stem.renderOrder = tip.renderOrder = 6;
    arrow.add(stem, tip);
    return arrow;
  }

  _rebuild() {
    this.stale = false;
    const s = this.state;
    const at = [];
    const paint = [];
    const red = color(STEEP);
    const put = (x, y, z, c) => {
      at.push(x, y, z);
      paint.push(c.r, c.g, c.b);
    };
    const { width, depth } = s.map.ground;
    const ground = color('#65744a');
    const [w, d] = [width / 2, depth / 2];
    for (const [x, z] of [[-w, -d], [-w, d], [w, d], [-w, -d], [w, d], [w, -d]]) put(x, 0, z, ground);
    const ropes = CATEGORIES.map(() => []);
    const feet = [];
    const upright = [];
    this._wallOf = new Map(); // The terrace of each triangle, but for slopes.
    const mine = (one, from) => {
      for (let i = from / 9; i < at.length / 9; i++) this._wallOf.set(i, one.id);
    };
    for (const one of s.shape.all) {
      const chosen = one.id === s.selected;
      const shade = (y) => {
        const c = color(one.crossed ? '#b5443c' : '#7b8a5d').lerp(color('#c3c8b4'), Math.min(y / 48, 0.7));
        return chosen ? c.lerp(MARK, 0.25) : c;
      };
      const top = shade(one.top);
      const first = at.length;
      if (one.sloped) {
        // Lighter further up, and red where it is too steep. A hair up, where it runs out level with the land.
        const { corners, ys, tris } = one.mesh;
        const steeps = (one.mesh.steeps ??= steepness(corners, tris, ys).steeps);
        const dyes = ys.map((y) => shade(y));
        const hot = chosen ? red.clone().lerp(MARK, 0.2) : red;
        tris.forEach((tri, i) => {
          for (const c of tri) put(corners[c][0], ys[c] + 0.02, corners[c][1], steeps[i] > STEEPEST ? hot : dyes[c]);
        });
      } else for (const rings of one.tops) {
        // The first is round it, and any more are holes. They must not end where they begin.
        const [round, ...holes] = rings.map((ring) => ring.slice(0, -1).map(([x, z]) => new THREE.Vector2(x, z)));
        const flat = [round, ...holes].flat();
        for (const tri of THREE.ShapeUtils.triangulateShape(round, holes)) for (const i of tri) put(flat[i].x, one.top, flat[i].y, top);
      }
      mine(one, first);
      for (const slope of one.slopes) {
        const dirt = color(slope.crossed ? '#b5443c' : '#9a7f5d');
        if (slope.id === s.selected) dirt.lerp(MARK, 0.35);
        if (!slope.ramp) {
          const hot = slope.id === s.selected ? red.clone().lerp(MARK, 0.2) : red;
          // A hair up, or it would flicker where it is level with the land.
          slope.tris.forEach((tri, i) => {
            for (const c of tri) put(slope.corners[c][0], slope.ys[c] + 0.03, slope.corners[c][1], slope.steeps[i] > STEEPEST ? hot : dirt);
          });
          continue;
        }
        for (let i = 1; i < slope.cuts.length; i++) {
          const a = slope.cuts[i - 1];
          const b = slope.cuts[i];
          for (const [p, y] of [[a.inner, a.ys[0]], [a.outer, a.ys[1]], [b.outer, b.ys[1]], [a.inner, a.ys[0]], [b.outer, b.ys[1]], [b.inner, b.ys[0]]]) put(p[0], y, p[1], dirt);
        }
      }
      const walls = at.length;
      for (const p of [one, ...one.slopes].flatMap((o) => o.pieces)) {
        const [ax, az] = p.a;
        const [bx, bz] = p.b;
        if (p.on) {
          // In steps down, each a little darker.
          const { rows } = one.lean;
          const low = Math.abs(p.foot[0] - p.foot[1]) > 0.3 ? [Math.min(...p.foot), Math.min(...p.foot)] : p.foot;
          const [e, f] = [0, 1].map((n) => column(p, n, low[n], rows));
          const dye = (q) => WALL_TOP.clone().lerp(WALL_FOOT, Math.min(q[3], 1));
          const tri = (...list) => list.forEach((q) => put(q[0], q[1], q[2], dye(q)));
          for (let [m, n] = [0, 0]; m < e.length - 1 || n < f.length - 1; ) {
            const left = n === f.length - 1 || (m < e.length - 1 && e[m + 1][3] <= f[n + 1][3] + 1e-6);
            if (left) tri(e[m + 1], f[n], e[m++]);
            else tri(e[m], f[n + 1], f[n++]);
          }
          if (p.ledge) ropes[p.kind].push(ax, p.top[0], az, bx, p.top[1], bz);
          feet.push(p.feet[0][0], p.foot[0], p.feet[0][1], p.feet[1][0], p.foot[1], p.feet[1][1]);
          continue;
        }
        put(ax, p.foot[0], az, WALL_FOOT);
        put(bx, p.foot[1], bz, WALL_FOOT);
        put(bx, p.top[1], bz, WALL_TOP);
        put(ax, p.foot[0], az, WALL_FOOT);
        put(bx, p.top[1], bz, WALL_TOP);
        put(ax, p.top[0], az, WALL_TOP);
        if (p.ledge) ropes[p.kind].push(ax, p.top[0], az, bx, p.top[1], bz);
        feet.push(ax, p.foot[0], az, bx, p.foot[1], bz);
      }
      mine(one, walls);
      // A thin upright line at each real corner, or walls without light run together.
      const n = one.pieces.length;
      for (let i = 0; i < n; i++) {
        const p = one.pieces[i];
        const q = one.pieces[(i + 1) % n];
        if (Math.hypot(p.b[0] - q.a[0], p.b[1] - q.a[1]) > 0.01) continue;
        const turn = Math.abs(Math.atan2((p.b[0] - p.a[0]) * (q.b[1] - q.a[1]) - (p.b[1] - p.a[1]) * (q.b[0] - q.a[0]), (p.b[0] - p.a[0]) * (q.b[0] - q.a[0]) + (p.b[1] - p.a[1]) * (q.b[1] - q.a[1])));
        if (turn > 0.35 && p.on) {
          const { rows } = one.lean;
          const spots = column(p, 1, p.foot[1], rows);
          for (let k = 1; k < spots.length; k++) for (const [x, y, z] of [spots[k - 1], spots[k]]) upright.push(x, y, z);
        } else if (turn > 0.35) upright.push(p.b[0], Math.max(p.foot[1], q.foot[0]), p.b[1], p.b[0], p.top[1], p.b[1]);
      }
    }
    replace(this.land, at, paint);
    at.length = paint.length = 0;
    this._climbOf = []; // The climb that each triangle belongs to.
    for (const one of s.shape.climbs) {
      const pale = color(one.crossed ? '#b5443c' : '#c9c1ab');
      if (one.id === s.selected) pale.lerp(MARK, 0.35);
      for (const face of one.faces) {
        const [round, ...holes] = face.rings.map((ring) => ring.slice(0, -1).map(([u, h]) => new THREE.Vector2(u, h)));
        const flat = [round, ...holes].flat();
        for (const tri of THREE.ShapeUtils.triangulateShape(round, holes)) {
          for (const i of tri) {
            const [x, z] = face.at(flat[i].x, flat[i].y);
            put(x, flat[i].y + one.wall.base, z, pale);
          }
          this._climbOf.push(one.id);
        }
      }
      // A little out from the rock and up, or they would flicker with the ledge and the foot.
      for (const [p, q] of [...one.ledges, ...one.bases]) {
        const long = Math.hypot(q.at[0] - p.at[0], q.at[1] - p.at[1]) || 1;
        const nx = ((q.at[1] - p.at[1]) / long) * one.owner.way * 0.05;
        const nz = (-(q.at[0] - p.at[0]) / long) * one.owner.way * 0.05;
        ropes[CLIMB].push(p.at[0] + nx, p.h + one.wall.base + 0.05, p.at[1] + nz, q.at[0] + nx, q.h + one.wall.base + 0.05, q.at[1] + nz);
      }
    }
    replace(this.climbs, at, paint);
    at.length = paint.length = 0;
    this._bridgeOf = [];
    for (const one of [...s.shape.bridges, ...(s.span?.made ? [s.span.made] : [])]) {
      const top = color(one.wrong ? '#b5443c' : '#7b8a5d').lerp(color('#c3c8b4'), Math.min(one.top / 48, 0.7));
      if (one.id === s.selected) top.lerp(MARK, 0.25);
      const { sections, across } = one;
      const deep = Math.min(...sections.flatMap((c, k) => c.map((p) => p[1] - one.path[k].y)), -0.01);
      for (let k = 1; k < sections.length; k++) {
        const [a, b] = [sections[k - 1], sections[k]];
        const n = a.length;
        for (let i = 0; i < n; i++) {
          const j = (i + 1) % n;
          const flat = j > 0 && j < across;
          // Darker further down, as on the walls.
          const dye = (p, y) => (flat ? top : WALL_TOP.clone().lerp(WALL_FOOT, Math.min(Math.max((p[1] - y) / deep, 0), 1)));
          for (const [p, row] of [[a[i], k - 1], [b[i], k], [b[j], k], [a[i], k - 1], [b[j], k], [a[j], k - 1]]) put(...p, dye(p, one.path[row].y));
          this._bridgeOf.push(one.id, one.id);
        }
      }
      for (const p of one.sides) ropes[p.kind].push(p.a[0], p.top[0], p.a[1], p.b[0], p.top[1], p.b[1]);
      one.ends.forEach((end, k) => {
        for (const [p, q] of end.ledges) {
          const y = one.tops[k] + p.h + 0.05;
          ropes[BRIDGE].push(p.at[0], y, p.at[1], q.at[0], y + q.h - p.h, q.at[1]);
        }
      });
    }
    replace(this.bridges, at, paint);
    this._paintRivers();
    const marks = [];
    const grips = s.grips();
    for (const g of grips) if (g.from) marks.push(g.from[0], g.y, g.from[1], g.x, g.y, g.z);
    replace(this.corners, upright);
    [...ropes, feet, marks].forEach((list, i) => {
      const rope = this.lines[i];
      rope.visible = list.length > 0;
      if (!list.length) return;
      rope.geometry.dispose();
      rope.geometry = new LineSegmentsGeometry().setPositions(list);
    });
    const lines = [];
    for (let x = Math.ceil(-w / 4) * 4; x <= w; x += 4) lines.push(x, 0.02, -d, x, 0.02, d);
    for (let z = Math.ceil(-d / 4) * 4; z <= d; z += 4) lines.push(-w, 0.02, z, w, 0.02, z);
    for (const slope of s.shape.slopes) if (!slope.ramp) for (const [a, b] of (slope.lines ??= levels(slope, 0.5))) lines.push(a[0], a[2] + 0.05, a[1], b[0], b[2] + 0.05, b[1]);
    for (const one of s.shape.all) if (one.sloped) for (const [a, b] of (one.mesh.lines ??= levels(one.mesh, 1))) lines.push(a[0], a[2] + 0.05, a[1], b[0], b[2] + 0.05, b[1]);
    replace(this.grid, lines);

    this.points.visible = grips.length > 0;
    this.arrow.visible = Boolean(s.terrace());
    const dots = [];
    const dyes = [];
    for (const g of grips) {
      dots.push(g.x, g.y, g.z);
      const c = g.what === 'mark' || (g.key && !g.chosen) ? KEY : g.what === 'tip' || (g.what === 'point' && g.chosen) ? MARK : color('#ffffff');
      dyes.push(c.r, c.g, c.b);
    }
    replace(this.points, dots, dyes);
    const lifts = s.lifts();
    while (this.lifts.length < lifts.length) {
      this.lifts.push(this._makeArrow());
      this.scene.add(this.lifts.at(-1));
    }
    this.lifts.forEach((arrow, i) => {
      const lift = lifts[i];
      arrow.visible = Boolean(lift);
      if (!lift) return;
      arrow.position.set(lift.x, lift.y, lift.z);
      arrow.children[0].material.color.copy(lift.key ? KEY : MARK);
      arrow.lift = lift;
    });
    if (!s.terrace()) return;
    const one = s.outline();
    const [x, z] = centroid(one.line);
    this.arrow.position.set(x, one.height(x, z), z);
  }

  /** Rivers are a picture seen from above. The land looks up its place in it, walls too, so they fall by themselves. */
  _paintRivers() {
    const { rivers } = this.state.shape;
    const u = this.land.material.uniforms;
    u.wet.value = rivers.length > 0;
    if (!rivers.length) return;
    const box = [Infinity, Infinity, -Infinity, -Infinity];
    for (const r of rivers) {
      const by = r.river.width / 2 + 2;
      box[0] = Math.min(box[0], r.box[0] - by);
      box[1] = Math.min(box[1], r.box[1] - by);
      box[2] = Math.max(box[2], r.box[2] + by);
      box[3] = Math.max(box[3], r.box[3] + by);
    }
    const [w, h] = [box[2] - box[0], box[3] - box[1]];
    const scale = Math.min(PAPER / Math.max(w, h), 16);
    const [pw, ph] = [Math.ceil(w * scale), Math.ceil(h * scale)];
    if (this.paper.width !== pw || this.paper.height !== ph) {
      this.paper.width = pw;
      this.paper.height = ph;
      this.paint.dispose();
    }
    const pen = this.paper.getContext('2d');
    pen.fillStyle = '#000';
    pen.fillRect(0, 0, pw, ph);
    pen.lineCap = pen.lineJoin = 'round';
    for (const r of rivers) {
      // Red is where there is water, and green the one that is selected.
      pen.strokeStyle = r.id === this.state.selected ? '#ff0' : '#f00';
      pen.lineWidth = r.river.width * scale;
      pen.beginPath();
      r.line.forEach(([x, z], i) => (i ? pen.lineTo((x - box[0]) * scale, (z - box[1]) * scale) : pen.moveTo((x - box[0]) * scale, (z - box[1]) * scale)));
      pen.stroke();
    }
    this.paint.needsUpdate = true;
    u.paper.value = this.paint;
    u.area.value.set(box[0], box[1], pw / scale, ph / scale);
  }

  /** As large on the screen from any distance. */
  _scaleArrow() {
    for (const arrow of [this.arrow, ...this.lifts]) {
      const far = this.camera.position.distanceTo(arrow.position);
      arrow.scale.setScalar(Math.max(far * 0.075, 0.5) * (arrow === this.arrow ? 1 : SMALL));
    }
  }

  _fly(seconds) {
    if (!this.keys.size) return;
    const go = new THREE.Vector3(Number(this.keys.has('KeyD')) - Number(this.keys.has('KeyA')), 0, Number(this.keys.has('KeyS')) - Number(this.keys.has('KeyW')));
    go.applyEuler(this.camera.rotation);
    go.y += Number(this.keys.has('KeyE')) - Number(this.keys.has('KeyQ'));
    if (!go.lengthSq()) return;
    this.camera.position.addScaledVector(go.normalize(), this.speed * seconds * (this.keys.has('Shift') ? 3 : 1));
    this.needed = true;
  }

  _place(e) {
    const box = this.canvas.getBoundingClientRect();
    return [e.clientX - box.left, e.clientY - box.top];
  }

  _aim(e) {
    const [x, y] = this._place(e);
    this.camera.updateMatrixWorld();
    this._ray.setFromCamera(new THREE.Vector2((x / this.canvas.clientWidth) * 2 - 1, 1 - (y / this.canvas.clientHeight) * 2), this.camera);
    return this._ray.ray;
  }

  _under(e) {
    this._aim(e);
    return this._ray.intersectObject(this.land)[0]?.point ?? null;
  }

  _screen(v) {
    const p = v.clone().project(this.camera);
    if (p.z > 1) return [-1e6, -1e6];
    return [((p.x + 1) / 2) * this.canvas.clientWidth, ((1 - p.y) / 2) * this.canvas.clientHeight];
  }

  _find(e) {
    const s = this.state;
    const [mx, my] = this._place(e);
    this.camera.updateMatrixWorld();
    if (s.terrace() || s.bridge()) {
      const over = ({ position: base, scale }) => {
        const a = this._screen(base.clone().setY(base.y + 0.35 * scale.y));
        const b = this._screen(base.clone().setY(base.y + 1.4 * scale.y));
        const long = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 || 1;
        const on = Math.min(Math.max(((mx - a[0]) * (b[0] - a[0]) + (my - a[1]) * (b[1] - a[1])) / long, 0), 1);
        return Math.hypot(a[0] + (b[0] - a[0]) * on - mx, a[1] + (b[1] - a[1]) * on - my);
      };
      // Not on the dot below: that is dragged along the ground.
      const [arrow, off] = this.lifts.filter((a) => a.visible).map((a) => [a, over(a)]).sort((a, b) => a[1] - b[1])[0] ?? [];
      const dot = arrow && this._screen(arrow.position);
      if (off < HIT && Math.hypot(dot[0] - mx, dot[1] - my) > HIT) return { what: 'lift', lift: arrow.lift };
      if (s.terrace() && over(this.arrow) < HIT) return { what: 'height' };
    }
    let best = null;
    for (const grip of s.grips()) {
      const [x, y] = this._screen(new THREE.Vector3(grip.x, grip.y, grip.z));
      const off = Math.hypot(x - mx, y - my);
      if (off < HIT && (!best || off < best.off)) best = { what: 'grip', grip, off };
    }
    if (best) return best;
    const hit = this._under(e);
    const over = this.bridges.visible && this._ray.intersectObject(this.bridges)[0];
    if (over && (!hit || over.distance < hit.distanceTo(this.camera.position))) return { what: 'body', id: this._bridgeOf[over.faceIndex] };
    if (!hit) return { what: 'nothing' };
    const owner = this._wallOf.get(this._ray.intersectObject(this.land)[0].faceIndex);
    const climb = this.climbs.visible && this._ray.intersectObject(this.climbs)[0];
    if (climb && climb.distance < hit.distanceTo(this.camera.position) + 0.05) return { what: 'body', id: this._climbOf[climb.faceIndex] };
    const aim = this._ray.ray.direction;
    const in_x = hit.x + aim.x * 0.05;
    const in_z = hit.z + aim.z * 0.05;
    const under = s.under(in_x, in_z);
    if (under && !under.terrace) return { what: 'body', id: under.id };
    return owner ? { what: 'body', id: owner } : { what: 'nothing' };
  }

  _down(e) {
    this.canvas.setPointerCapture(e.pointerId);
    const s = this.state;
    const from = this._place(e);
    if (e.button === 2) {
      this.hold = { what: 'look', last: from };
      return;
    }
    if (e.button === 1) {
      e.preventDefault();
      this.hold = { what: 'pan', last: from };
      return;
    }
    const found = this._find(e);
    if (found.what === 'grip' && found.grip.what === 'point') s.select(s.selected, found.grip.i);
    if (found.what === 'grip' && s.bridge()) {
      s.end = found.grip.end;
      s.select(s.selected);
    }
    if (found.what === 'height') {
      const t = s.terrace();
      const { y } = this.arrow.position;
      this.hold = { what: 'height', offset: this._level(e) - y, under: y - t.height, from: y, done: 0 };
      return;
    }
    if (found.what === 'lift') {
      const { lift } = found;
      if (!lift.set) s.select(s.selected, lift.i);
      this.hold = { what: 'lift', lift, offset: this._level(e, lift) - lift.y };
      return;
    }
    if (found.what === 'grip') {
      this.hold = found;
      return;
    }
    const turn = this._under(e) ?? new THREE.Vector3();
    this.hold = { what: 'orbit', found, from, last: from, turn, moving: false };
  }

  /** How high on the arrow's upright line the mouse is. */
  _level(e, at = this.arrow.position) {
    const ray = this._aim(e);
    const { x, y, z } = at;
    const { origin: o, direction: d } = ray;
    const flat = d.x * d.x + d.z * d.z;
    if (flat < 1e-6) return y;
    const t = ((x - o.x) * d.x + (z - o.z) * d.z) / flat;
    return t > 0 ? o.y + d.y * t : y;
  }

  _move(e) {
    const hold = this.hold;
    if (!hold) {
      const what = this._find(e).what;
      this.canvas.style.cursor = { height: 'ns-resize', lift: 'ns-resize', grip: 'pointer', body: 'pointer', nothing: 'default' }[what];
      return;
    }
    const s = this.state;
    const now = this._place(e);
    const dx = now[0] - (hold.last?.[0] ?? now[0]);
    const dy = now[1] - (hold.last?.[1] ?? now[1]);
    hold.last = now;
    this.needed = true;
    if (hold.what === 'look') {
      this._turn(-dx * 0.0035, -dy * 0.0035);
    } else if (hold.what === 'pan') {
      const by = Math.max(this.camera.position.y, 10) * 0.0022;
      this.camera.position.add(new THREE.Vector3(-dx * by, dy * by, 0).applyEuler(this.camera.rotation));
    } else if (hold.what === 'orbit') {
      if (!hold.moving && Math.hypot(now[0] - hold.from[0], now[1] - hold.from[1]) < FAR) return;
      hold.moving = true;
      // Turns the camera round the place that was pressed, with its view along.
      const before = this.camera.quaternion.clone();
      this._turn(-dx * 0.006, -dy * 0.006);
      const change = this.camera.quaternion.clone().multiply(before.invert());
      this.camera.position.sub(hold.turn).applyQuaternion(change).add(hold.turn);
    } else if (hold.what === 'height') {
      const t = s.terrace();
      if (keysOf(t).length) {
        // By whole metres from where they were.
        const by = Math.round(this._level(e) - hold.offset - hold.from) - hold.done;
        hold.moving = true;
        if (by && s.lift(by)) hold.done += by;
        return;
      }
      const height = snapHeight(Math.max(this._level(e) - hold.offset - hold.under, 0.1));
      hold.moving = true;
      if (height === t.height) return;
      t.height = height;
      s.touch();
    } else if (hold.what === 'lift') {
      const { i, under, y } = hold.lift;
      const h = this._level(e, hold.lift) - hold.offset - under;
      if (!hold.moving && Math.abs(h + under - y) < 0.05) return;
      hold.moving = true;
      const to = e.altKey ? h : Math.round(h / KEY_STEP) * KEY_STEP;
      if (hold.lift.set) hold.lift.set(to);
      else s.setKey(i, to);
    } else if (hold.what === 'grip') {
      const top = hold.grip.y;
      const hit = this._aim(e).intersectPlane(new THREE.Plane(new THREE.Vector3(0, 1, 0), -top), new THREE.Vector3());
      if (!hit || hit.distanceTo(this.camera.position) > 2000) return;
      hold.moving = true;
      s.dragGrip(hold.grip, hit.x, hit.z, e.altKey);
    }
  }

  _turn(round, up) {
    this.camera.rotation.y += round;
    this.camera.rotation.x = Math.min(Math.max(this.camera.rotation.x + up, -1.55), 1.55);
  }

  _up(e) {
    const hold = this.hold;
    this.hold = null;
    if (this.canvas.hasPointerCapture(e.pointerId)) this.canvas.releasePointerCapture(e.pointerId);
    if (!hold) return;
    if (hold.what === 'orbit' && !hold.moving) this.state.select(hold.found.what === 'body' ? hold.found.id : null);
    if (['height', 'lift', 'grip'].includes(hold.what) && hold.moving) this.state.commit();
  }
}

function replace(thing, at, paint) {
  thing.geometry.dispose();
  thing.geometry = new THREE.BufferGeometry();
  thing.geometry.setAttribute('position', new THREE.Float32BufferAttribute(at, 3));
  if (paint) thing.geometry.setAttribute('color', new THREE.Float32BufferAttribute(paint, 3));
  thing.visible = at.length > 0;
}

/** Flat colours, with rivers painted over them. */
function landPaint(shared) {
  return new THREE.ShaderMaterial({
    vertexColors: true,
    side: THREE.DoubleSide,
    polygonOffset: true,
    polygonOffsetFactor: 1,
    polygonOffsetUnits: 1,
    uniforms: shared ?? { wet: { value: false }, paper: { value: null }, area: { value: new THREE.Vector4(0, 0, 1, 1) } },
    vertexShader: `
      varying vec3 tone;
      varying vec3 place;
      void main() {
        tone = color;
        place = position;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }`,
    fragmentShader: `
      uniform bool wet;
      uniform sampler2D paper;
      uniform vec4 area;
      varying vec3 tone;
      varying vec3 place;
      void main() {
        vec3 c = tone;
        if (wet) {
          vec2 at = (place.xz - area.xy) / area.zw;
          vec2 water = texture2D(paper, vec2(at.x, 1.0 - at.y)).rg;
          if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) water = vec2(0.0);
          float soft = max(fwidth(water.r), 0.02);
          float there = smoothstep(0.5 - soft, 0.5 + soft, water.r);
          vec3 up = normalize(cross(dFdx(place), dFdy(place)));
          // Lighter where it falls.
          vec3 blue = mix(vec3(0.24, 0.52, 0.72), vec3(0.045, 0.19, 0.38), smoothstep(0.3, 0.7, abs(up.y)));
          blue = mix(blue, vec3(0.08, 0.37, 1.0), 0.35 * step(0.5, water.g));
          c = mix(c, blue, there);
        }
        gl_FragColor = vec4(c, 1.0);
        #include <colorspace_fragment>
      }`,
  });
}

function disc() {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const pen = c.getContext('2d');
  pen.beginPath();
  pen.arc(32, 32, 30, 0, Math.PI * 2);
  pen.fillStyle = '#0b0c0d';
  pen.fill();
  pen.beginPath();
  pen.arc(32, 32, 21, 0, Math.PI * 2);
  pen.fillStyle = '#fff';
  pen.fill();
  return new THREE.CanvasTexture(c);
}
