// The page round the two views: buttons, the panel for the selected terrace, files and keys.
import { State, blank, NARROWEST, WIDEST } from './state.js';
import { Plan } from './plan.js';
import { Side } from './side.js';
import { LIMITS } from './limits.js';
import { broken, noted, said } from './rules.js';
import { World } from './world.js';
import { keysOf } from './top.js';
import { CATEGORIES, STEPS, stepHeight, LAYER, STEEPEST, levelText } from './geometry.js';

const $ = (id) => document.getElementById(id);
const state = new State();
const world = new World(state, $('world'));
const plan = new Plan(state, $('plan'));
const side = new Side(state, $('side'));
let file = null; // The file that Save writes to again, where the browser allows it.

function say(text, bad = false) {
  $('say').textContent = text;
  $('say').classList.toggle('bad', bad);
  $('say').classList.add('on');
  clearTimeout(say.timer);
  say.timer = setTimeout(() => $('say').classList.remove('on'), 3500);
}

function setTool(tool) {
  state.tool = tool;
  state.draft = [];
  const tried = state.trial;
  state.trial = null;
  state.place = null;
  state.span = null;
  if (tool !== 'select') state.select(null);
  if (tried) state.touch();
  else state.tell();
}

for (const h of STEPS) {
  const b = document.createElement('button');
  b.textContent = `${h}`;
  b.dataset.height = h;
  b.addEventListener('click', () => setHeight(h));
  $('heights').append(b);
}

// The boxes and sliders keep to the limits.
for (const [id, least, most] of [
  ['width', LIMITS.ground_smallest, LIMITS.ground_largest],
  ['depth', LIMITS.ground_smallest, LIMITS.ground_largest],
  ['river-width', LIMITS.river_narrowest, LIMITS.river_widest],
  ['ledge-width', NARROWEST, WIDEST],
  ['foot-width', NARROWEST, WIDEST],
  ['key-height', 0, LIMITS.highest],
]) [$(id).min, $(id).max] = [least, most];
$('key-height').step = LIMITS.key_step;

function setHeight(h) {
  const t = state.terrace();
  if (!t || !h) return;
  t.height = h;
  state.commit();
}

for (const c of CATEGORIES) {
  const row = document.createElement('li');
  const dot = document.createElement('i');
  dot.style.background = c.color;
  row.append(dot, c.title);
  $('key').append(row);
}

function hint() {
  const drawn = state.draft.length;
  if (plan.dragging()) {
    if (state.tool === 'slope') return state.map.terraces.length ? "Drag out a shape across a terrace's edge." : 'A slope needs a terrace. Draw one first.';
    return 'Drag out a shape. Esc cancels.';
  }
  if (state.tool === 'draw') return drawn < 3 ? 'Click to place points. Esc cancels.' : 'Click the first point or press Enter to close the shape.';
  if (state.tool === 'river') return drawn < 2 ? 'Click to place points, from where the water comes to where it goes.' : 'Press Enter or double-click to finish.';
  if (state.tool === 'slope') {
    if (!state.map.terraces.length) return 'A slope needs a terrace. Draw one first.';
    return drawn < 3 ? 'Click out a shape across a terrace\'s edge, partly inside it and partly outside.' : 'Click the first point or press Enter to close the shape.';
  }
  if (state.tool === 'ramp') {
    if (!state.map.terraces.length) return 'A ramp needs a terrace. Draw one first.';
    if (!state.trial) return 'Click on an edge, where the ramp reaches the ledge.';
    const made = state.shape.slopes.find((s) => s.id === state.trial.id);
    return made && !made.crossed ? `Click where its foot is. ${made.steep.toFixed(0)}° steep.` : 'Click further along the edge, where its foot is.';
  }
  if (state.tool === 'climb') {
    if (!state.map.terraces.length) return 'A climb needs a wall. Draw a terrace first.';
    return state.place ? 'Draw the area on the wall below. Click another edge to move there.' : 'Click on an edge, where the climb is to be.';
  }
  if (state.tool === 'bridge') {
    if (state.map.terraces.length < 2) return 'A bridge needs two terraces.';
    if (!state.span) return 'Click on an edge, where the bridge begins.';
    const made = state.span.made;
    if (!made) return 'Click on the edge of another terrace, where it ends.';
    return (made.wrong && said(broken(made)[0])) || `Click to build it, ${made.long.toFixed(0)} m long.`;
  }
  if (state.tool === 'end') return 'Draw the shape on the wall below. Esc cancels.';
  if (state.bridge()) return `Drag the dots to move the ends along their edges. Click one to see its wall below.${state.bridge().flat ? '' : ' Drag the arrow in 3D for an arc.'}`;
  if (state.level !== 'top') return `Drag ${plan.simple ? 'the frame' : 'points'} of the ${state.level === 'layer' ? 'key layer' : 'bottom'}. The top stays as it is, and the walls follow.`;
  if (state.climb()) return 'Drag the white dot to move the climb along the edge. Change its shape in the view below.';
  if (state.slope() && !plan.simple) return 'Slide the orange bars along the line. Along A it is level with the terrace, along B with the land below. Drag points as usual.';
  if (state.ramp()) return 'Drag a blue tip to change the width, or across the edge to go inside or outside. Drag a white dot along the edge.';
  if (state.terrace() && state.point >= 0) return state.terrace().points[state.point].key === undefined ? 'K gives this point a height of its own. Or drag its arrow in 3D, up or down.' : 'A height key. Drag its orange arrow in 3D, up or down. K takes it away.';
  if (plan.simple && state.spline() && !state.river()) return 'Drag the frame to stretch it, or the shape to move it. Turn off Simple for its points.';
  if (state.spline()) return 'Drag points. Click the line to add one. Double-click a point for a corner.';
  if (state.map.terraces.length) return 'Click something to edit it. T draws a terrace, R a river, G a ramp, H a slope, C a climb, B a bridge.';
  return 'Press T, or Terrace, and click out a shape here.';
}

function refresh() {
  const t = state.terrace();
  const river = state.river();
  const slope = state.slope();
  const ramp = state.ramp();
  const climb = state.climb();
  const bridge = state.bridge();
  const item = state.item();
  const wall = state.wall();
  $('right').classList.toggle('walled', Boolean(wall));
  if (wall) $('side-hint').textContent = side.hint();
  $('plan-simple').setAttribute('aria-pressed', plan.simple);
  $('side-simple').setAttribute('aria-pressed', side.simple);
  for (const tool of ['select', 'draw', 'river', 'ramp', 'slope', 'climb', 'bridge']) $(tool).setAttribute('aria-pressed', state.tool === tool);
  $('undo').disabled = !state.canUndo;
  $('redo').disabled = !state.canRedo;
  if (document.activeElement !== $('map-name')) $('map-name').value = state.map.name;
  if (document.activeElement !== $('width')) $('width').value = state.map.ground.width;
  if (document.activeElement !== $('depth')) $('depth').value = state.map.ground.depth;
  $('none').hidden = Boolean(item);
  $('one').hidden = !item;
  $('for-terrace').hidden = !t;
  $('for-river').hidden = !river;
  $('for-ramp').hidden = !ramp;
  $('for-slope').hidden = !slope;
  $('for-climb').hidden = !climb;
  $('for-bridge').hidden = $('ends').hidden = !bridge;
  $('for-points').hidden = Boolean(ramp);
  $('copy').hidden = Boolean(ramp || slope || climb || bridge);
  $('hint').textContent = hint();

  const list = $('list');
  list.replaceChildren(
    ...[
      ...[...state.shape.all].sort((a, b) => a.top - b.top).map((one) => [one.terrace, levelText(one)]),
      ...[...state.map.ramps, ...state.map.slopes].map((s) => [s, `${state.outline(s.id)?.steep.toFixed(0) ?? '?'}°`]),
      ...state.map.climbs.map((c) => [c, `${Math.round((state.outline(c.id)?.tall ?? 0) * 10) / 10} m`]),
      ...state.map.bridges.map((b) => [b, `${state.outline(b.id)?.long.toFixed(0) ?? '?'} m`]),
      ...state.map.rivers.map((r) => [r, `${r.width} m wide`]),
    ].map(([one, note]) => {
        const b = document.createElement('button');
        b.setAttribute('aria-pressed', one.id === state.selected);
        const name = document.createElement('span');
        name.textContent = one.name;
        const top = document.createElement('span');
        top.textContent = note;
        const ids = [...new Set(broken(state.outline(one.id)).map((r) => r.id))];
        const mark = document.createElement('span');
        mark.className = 'broken';
        mark.textContent = ids.join(' ');
        b.append(name, mark, top);
        b.addEventListener('click', () => state.select(one.id));
        return b;
      }),
  );
  $('empty').hidden = list.children.length > 0;
  if (!item) return;

  const one = state.outline();
  $('title').textContent = t ? 'Terrace' : river ? 'River' : ramp ? 'Ramp' : slope ? 'Slope' : bridge ? 'Bridge' : 'Climb';
  if (document.activeElement !== $('name')) $('name').value = item.name;
  const warn = broken(one).map(said).join('\n');
  $('warn').hidden = !warn;
  $('warn').textContent = warn;
  const points = state.spline()?.points;
  $('remove').textContent = state.point >= 0 ? 'Delete point' : 'Delete';
  $('remove').disabled = state.point >= 0 && points.length <= state.least();
  $('for-points').hidden ||= (state.wall() ? side : plan).simple && !river;
  if (points) {
    const kinds = new Set(state.point >= 0 ? [points[state.point].kind] : points.map((p) => p.kind));
    $('which').textContent = state.point >= 0 ? `Point ${state.point + 1} of ${points.length}` : `All ${points.length} points`;
    for (const kind of ['smooth', 'corner', 'free']) $(kind).setAttribute('aria-pressed', kinds.size === 1 && kinds.has(kind));
  }
  if (river) {
    $('river-width').value = river.width;
    $('river-wide').textContent = `${river.width} m`;
  }
  if (bridge) {
    const m = (v) => `${Math.round(v * 10) / 10} m`;
    $('bridges').textContent = one.wide ? `${m(one.long)} long. ${m(one.wide[0])} wide at ${one.owners[0].terrace.name}, ${m(one.wide[1])} at ${one.owners[1].terrace.name}.${one.steep ? ` ${one.steep.toFixed(0)}° at its steepest.` : ''}` : '';
    [0, 1].forEach((k) => {
      $(`end-${k}`).textContent = one.owners[k].terrace.name;
      $(`end-${k}`).setAttribute('aria-pressed', state.end === k);
    });
    $('end-2').textContent = bridge.middle ? 'Middle' : 'Add a middle';
    $('end-2').setAttribute('aria-pressed', state.end === 2);
    $('for-middle').hidden = !bridge.middle;
    if (document.activeElement !== $('arc')) $('arc').value = bridge.arc ?? 0;
    $('arc').disabled = Boolean(bridge.flat);
    $('straight-bridge').checked = Boolean(bridge.flat);
    if (bridge.middle) $('taper').value = bridge.middle.taper;
  }
  if (climb) {
    const m = (v) => `${Math.round(v * 10) / 10} m`;
    $('climbs').textContent = `${m(one.tall)} tall. Climb ledge ${m(one.ledgeWide)} wide, climb base ${m(one.baseWide)}.`;
  }
  if (slope) {
    const m = Math.round((one.top - one.base) * 10) / 10;
    $('slopes').textContent = one.crossed ? '' : `Up ${m} m, ${one.steep.toFixed(0)}° at its steepest.${one.over > 0.005 ? ` ${Math.max(Math.round(one.over * 100), 1)}% of it is over ${STEEPEST}°, in red.` : ''}`;
  }
  if (ramp) {
    for (const end of ['ledge', 'foot']) {
      $(`${end}-in`).setAttribute('aria-pressed', ramp[end].out < 0);
      $(`${end}-out`).setAttribute('aria-pressed', ramp[end].out > 0);
      if (document.activeElement !== $(`${end}-width`)) $(`${end}-width`).value = Math.round(Math.abs(ramp[end].out) * 10) / 10;
    }
    $('steep').textContent = `${one.long.toFixed(0)} m long, up ${Math.round((one.top - one.base) * 10) / 10} m, ${one.steep.toFixed(0)}° at its steepest.`;
  }
  if (!t) return;
  for (const b of $('heights').children) b.setAttribute('aria-pressed', Number(b.dataset.height) === t.height);
  const keys = keysOf(t);
  const hs = keys.map((p) => p.key);
  $('heights').hidden = keys.length > 0;
  $('height').textContent = keys.length ? levelText({ low: Math.min(...hs), top: Math.max(...hs) }) : `${t.height} m`;
  $('top').textContent = levelText(one);
  $('key-one').hidden = state.point < 0 || state.level !== 'top';
  $('keys').hidden = !one.sloped;
  $('flatten').hidden = !keys.length;
  $('keys-how').hidden = keys.length > 0 || state.point >= 0;
  $('level-row').hidden = !one.parent?.sloped;
  $('level').checked = Boolean(t.flat);
  if (state.point >= 0) {
    const key = t.points[state.point].key !== undefined;
    if (document.activeElement !== $('key-height')) $('key-height').value = Math.round(state.keyHeight() * 10) / 10;
    $('key-toggle').textContent = key ? 'Remove key' : 'Make a key';
    $('key-note').textContent = key ? 'The ledge passes through it.' : keys.length ? 'It follows the keys on each side.' : 'Change it, and the point becomes a height key.';
  }
  const { level } = state;
  $('level-layer').textContent = t.layer ? 'Key layer' : '+ Key layer';
  for (const l of ['top', 'layer', 'bottom']) $(`level-${l}`).setAttribute('aria-pressed', level === l);
  const out = (level === 'layer' ? t.layer?.out : t.bottom) ?? 0;
  $('out-row').hidden = level === 'top';
  $('at-row').hidden = level !== 'layer';
  $('out-name').textContent = level === 'layer' ? 'Key layer' : 'Bottom';
  $('out-text').textContent = out ? `${Math.abs(out)} m ${out < 0 ? 'in' : 'out'}` : 'as the top';
  $('out').value = out;
  if (t.layer) {
    $('at').value = Math.round(t.layer.at * 100);
    $('at-text').textContent = `${Math.round(t.layer.at * 100)}%`;
  }
  $('no-layer').hidden = !t.layer;
  $('upright').hidden = !t.layer && !t.bottom && !t.points.some((p) => p.bottom);
  $('wall-row').hidden = $('no-layer').hidden && $('upright').hidden;
  if (one.sloped) {
    $('keys-note').textContent = `${keys.length ? `${keys.length} height keys. ` : 'It follows the slope it stands on. '}${one.steep.toFixed(0)}° at its steepest.${noted(one).map((n) => ` ${said(n)}`).join('')}`;
  }
  const above = state.above(t.id);
  const stands = $('stands');
  stands.replaceChildren(new Option('Ground', ''), ...state.map.terraces.filter((o) => !above.has(o.id)).map((o) => new Option(o.name, o.id)));
  stands.value = t.standsOn ?? '';
}
state.onChange(refresh);

$('select').addEventListener('click', () => setTool('select'));
for (const tool of ['draw', 'river', 'ramp', 'slope', 'climb', 'bridge']) $(tool).addEventListener('click', () => setTool(tool));
$('undo').addEventListener('click', () => state.undo());
$('redo').addEventListener('click', () => state.redo());
$('grid').addEventListener('change', () => (state.grid = Number($('grid').value)));
$('fit').addEventListener('click', () => plan.fit());
$('home').addEventListener('click', () => world.home());
for (const [id, way] of [['lower', -1], ['raise', 1]]) {
  $(id).addEventListener('click', () => {
    if (!keysOf(state.terrace()).length) setHeight(stepHeight(state.terrace().height, way));
    else if (state.lift(way)) state.commit();
  });
}
$('key-toggle').addEventListener('click', () => state.toggleKey());
$('key-height').addEventListener('change', () => {
  const v = $('key-height').value;
  if (state.terrace() && state.point >= 0 && v !== '') state.setKey(state.point, Number(v));
  state.commit();
});
for (const level of ['top', 'layer', 'bottom']) {
  $(`level-${level}`).addEventListener('click', () => (level === 'layer' && !state.terrace().layer ? state.addLayer() : state.setLevel(level)));
}
$('out').addEventListener('input', () => state.setOut(state.level, Number($('out').value)));
$('at').addEventListener('input', () => {
  state.terrace().layer.at = Number($('at').value) / 100;
  state.touch();
});
for (const id of ['out', 'at']) $(id).addEventListener('change', () => state.commit());
$('no-layer').addEventListener('click', () => state.removeLayer());
$('upright').addEventListener('click', () => state.straighten());
$('arc').addEventListener('change', () => {
  state.setArc(Number($('arc').value));
  state.commit();
});
$('straight-bridge').addEventListener('change', () => {
  const b = state.bridge();
  if ($('straight-bridge').checked) b.flat = true;
  else delete b.flat;
  state.commit();
});
$('flatten').addEventListener('click', () => state.flatten());
$('level').addEventListener('change', () => {
  const t = state.terrace();
  if ($('level').checked) t.flat = true;
  else delete t.flat;
  state.commit();
});
$('remove').addEventListener('click', () => state.remove());
$('copy').addEventListener('click', () => state.copy());
for (const kind of ['smooth', 'corner', 'free']) $(kind).addEventListener('click', () => state.setKind(kind));
$('river-width').addEventListener('input', () => {
  state.river().width = Number($('river-width').value);
  state.touch();
});
$('river-width').addEventListener('change', () => state.commit());
$('reverse').addEventListener('click', () => {
  const r = state.river();
  r.points.reverse();
  for (const p of r.points) if (p.kind === 'free') [p.in, p.out] = [p.out, p.in];
  if (state.point >= 0) state.point = r.points.length - 1 - state.point;
  state.commit();
});
for (const end of ['ledge', 'foot']) {
  for (const [side, way] of [['in', -1], ['out', 1]]) {
    $(`${end}-${side}`).addEventListener('click', () => {
      const mark = state.ramp()[end];
      mark.out = Math.abs(mark.out) * way;
      state.commit();
    });
  }
  $(`${end}-width`).addEventListener('change', () => {
    const mark = state.ramp()?.[end];
    const v = Number($(`${end}-width`).value);
    if (mark && v) mark.out = Math.min(Math.max(v, NARROWEST), WIDEST) * Math.sign(mark.out);
    state.commit();
  });
}
for (const [id, view] of [['plan-simple', plan], ['side-simple', side]]) $(id).addEventListener('click', () => view.setSimple(!view.simple));
$('no-middle').addEventListener('click', () => state.removeMiddle());
$('taper').addEventListener('input', () => {
  state.bridge().middle.taper = Number($('taper').value);
  state.touch();
});
$('taper').addEventListener('change', () => state.commit());
for (const k of [0, 1, 2]) {
  $(`end-${k}`).addEventListener('click', () => {
    if (state.tool === 'end') setTool('select');
    if (k === 2 && !state.bridge().middle) {
      state.addMiddle();
      return;
    }
    state.end = k;
    state.select(state.selected);
  });
}
$('again').addEventListener('click', () => {
  state.tool = 'end';
  state.draft = [];
  state.select(state.selected);
});
$('stands').addEventListener('change', () => {
  state.terrace().standsOn = $('stands').value || null;
  state.commit();
});
$('name').addEventListener('change', () => {
  const t = state.item();
  if (!t) return;
  t.name = $('name').value.trim() || t.name;
  state.commit();
});
$('map-name').addEventListener('change', () => {
  state.map.name = $('map-name').value.trim() || 'Untitled';
  state.commit();
});
for (const side of ['width', 'depth']) {
  $(side).addEventListener('change', () => {
    const v = Number($(side).value);
    if (v >= LIMITS.ground_smallest && v <= LIMITS.ground_largest) state.map.ground[side] = Math.round(v / LAYER) * LAYER;
    state.commit();
    $(side).value = state.map.ground[side];
    plan.fit();
  });
}

// Files. Chrome and its relatives can write to the same file again; others download a new one.
const TYPES = [{ description: 'Stage 0 map', accept: { 'application/json': ['.json'] } }];

async function save(anew = false) {
  const text = state.file();
  const name = `${state.map.name.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, '_').replace(/^_|_$/g, '') || 'map'}.json`;
  if (window.showSaveFilePicker) {
    try {
      if (!file || anew) file = await window.showSaveFilePicker({ suggestedName: name, types: TYPES });
      const to = await file.createWritable();
      await to.write(text);
      await to.close();
      state.dirty = false;
      say(`Saved ${file.name}`);
    } catch (error) {
      if (error.name !== 'AbortError') say(`Could not save: ${error.message}`, true);
    }
    return;
  }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
  state.dirty = false;
  say(`Saved ${name} in your downloads folder`);
}

function sure() {
  return !state.dirty || !(state.map.terraces.length + state.map.rivers.length) || window.confirm('This map has changes that are not saved to a file. Leave it?');
}

function take(text) {
  try {
    state.open(JSON.parse(text));
    plan.fit();
    world.home();
    say(`Opened ${state.map.name}`);
    return true;
  } catch (error) {
    say(error instanceof SyntaxError ? 'That file is not a stage 0 map.' : error.message, true);
    return false;
  }
}

async function open() {
  if (!sure()) return;
  if (window.showOpenFilePicker) {
    try {
      const [picked] = await window.showOpenFilePicker({ types: TYPES });
      if (take(await (await picked.getFile()).text())) file = picked;
    } catch (error) {
      if (error.name !== 'AbortError') say(`Could not open: ${error.message}`, true);
    }
    return;
  }
  $('pick').click();
}
$('pick').addEventListener('change', async () => {
  const picked = $('pick').files[0];
  $('pick').value = '';
  if (picked) take(await picked.text());
});
$('save').addEventListener('click', () => save());
$('open').addEventListener('click', open);
$('new').addEventListener('click', () => {
  if (!sure()) return;
  file = null;
  state.open(blank());
  plan.fit();
  world.home();
});

// Keys.
const FLY = ['KeyW', 'KeyA', 'KeyS', 'KeyD', 'KeyQ', 'KeyE'];
window.addEventListener('keydown', (e) => {
  if (e.key === 'Shift') world.keys.add('Shift');
  const typing = (e.target instanceof HTMLInputElement && !['checkbox', 'range'].includes(e.target.type)) || e.target instanceof HTMLSelectElement;
  if (e.ctrlKey || e.metaKey) {
    const key = e.key.toLowerCase();
    if (key === 's') save(e.shiftKey);
    else if (key === 'o') open();
    else if (typing) return;
    else if (key === 'z') e.shiftKey ? state.redo() : state.undo();
    else if (key === 'y') state.redo();
    else if (key === 'd') state.copy();
    else return;
    e.preventDefault();
    return;
  }
  if (typing) {
    if (e.key === 'Enter' || e.key === 'Escape') e.target.blur();
    return;
  }
  if (FLY.includes(e.code)) world.keys.add(e.code);
  else if (e.code === 'KeyT') setTool('draw');
  else if (e.code === 'KeyR') setTool('river');
  else if (e.code === 'KeyG') setTool('ramp');
  else if (e.code === 'KeyH') setTool('slope');
  else if (e.code === 'KeyC') setTool('climb');
  else if (e.code === 'KeyB') setTool('bridge');
  else if (e.code === 'KeyV') setTool('select');
  else if (e.code === 'KeyK') {
    if (state.terrace() && state.point >= 0) state.toggleKey();
    else say('Select a point of a terrace first.', true);
  } else if (e.code === 'KeyF') world.focus();
  else if (e.key === 'Enter' && (plan.drawing() || side.drawing())) {
    e.preventDefault();
    (side.drawing() ? side : plan).finish();
  } else if (e.key === 'Escape') {
    if (state.tool !== 'select') setTool('select');
    else if (state.point >= 0) state.select(state.selected);
    else state.select(null);
  } else if (e.key === 'Delete' || e.key === 'Backspace') {
    e.preventDefault();
    if (state.tool !== 'select') {
      state.draft.pop();
      state.tell();
    } else state.remove();
  }
});
window.addEventListener('keyup', (e) => {
  world.keys.delete(e.code);
  if (e.key === 'Shift') world.keys.delete('Shift');
});
window.addEventListener('blur', () => world.keys.clear());

// The bar between the two views.
$('bar').addEventListener('pointerdown', (e) => {
  $('bar').setPointerCapture(e.pointerId);
  const move = (m) => {
    const box = $('views').getBoundingClientRect();
    const share = Math.min(Math.max((m.clientX - box.left) / box.width, 0.15), 0.85);
    $('views').style.setProperty('--left', `${share * 100}%`);
  };
  $('bar').addEventListener('pointermove', move);
  $('bar').addEventListener('pointerup', () => $('bar').removeEventListener('pointermove', move), { once: true });
});

window.stage0 = { state, world, plan, side };
refresh();
