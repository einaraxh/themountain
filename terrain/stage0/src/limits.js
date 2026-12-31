// The numbers of the terrain rules. They are not built in: the page loads ../limits.js before this.
const NAMES = ['layer', 'highest', 'key_step', 'step_to', 'jump_to', 'grab_to', 'layer_to', 'strict_slack', 'looks_low', 'steepest', 'least_climb', 'headroom', 'ramp_narrowest', 'ramp_widest', 'river_narrowest', 'river_widest', 'wall_farthest', 'ground_smallest', 'ground_largest'];

export const LIMITS = globalThis.TERRAIN_LIMITS;

const number = (v) => typeof v === 'number' && Number.isFinite(v);
const list = LIMITS?.heights;
const wrong = !LIMITS ? ['all of it'] : [...NAMES.filter((n) => !number(LIMITS[n])), ...(Array.isArray(list) && list.length && list.every((v, i) => number(v) && (!i || v > list[i - 1])) ? [] : ['heights'])];
if (wrong.length) {
  const said = LIMITS ? `limits.js has no usable number for: ${wrong.join(', ')}.` : 'limits.js is missing or has a mistake in it. It must be in the folder above stage0.';
  if (globalThis.document) document.body.textContent = said;
  throw new Error(said);
}
