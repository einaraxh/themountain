// The rules that can be checked while drawing. What each one means is in ../TERRAIN.md, under the same ID,
// and the numbers are in ../limits.js. A build stops if the IDs here and there are not the same.
import { LEAST_CLIMB, STEEPEST, STEPS } from './geometry.js';
import { LIMITS } from './limits.js';

const CROSSED = "The outline crosses itself. Move a point so that it doesn't.";
const NO_DROP = 'There is no drop here to slope down.';
const rule = (id, text) => ({ id, text });

function terrace(one) {
  if (one.crossed) return [rule('SHAPE-1', CROSSED)];
  const found = [];
  if (one.lean?.crossed) found.push(rule('SHAPE-2', 'The bottom or the key layer folds over itself. Move it less far, or move its points.'));
  if (one.sloped && one.steep > STEEPEST) found.push(rule('SLOPE-1', `The top is steeper than ${STEEPEST}° where it is red. Move the keys apart, or closer in height.`));
  return found;
}

function ramp(one) {
  if (one.crossed) return [rule('SHAPE-2', 'The ramp folds over itself. Move the ends apart, or make it narrower.')];
  if (one.flat) return [rule('SLOPE-5', NO_DROP)];
  return one.steep > STEEPEST ? [rule('SLOPE-1', `Steeper than ${STEEPEST}°. Move the ends further apart.`)] : [];
}

function slope(one) {
  const wrong = {
    crossed: rule('SHAPE-1', CROSSED),
    edge: rule('SLOPE-2', 'It must cross the edge of one terrace exactly twice: in, and out again.'),
    A: rule('SLOPE-3', 'Part of A is outside the terrace. Slide its bars inwards.'),
    B: rule('SLOPE-3', 'Part of B is inside the terrace. Slide its bars outwards.'),
    third: rule('SLOPE-4', 'It touches a third level. A slope can only join two.'),
  }[one.wrong];
  if (wrong) return [wrong];
  if (one.flat) return [rule('SLOPE-5', NO_DROP)];
  return one.steep > STEEPEST ? [rule('SLOPE-1', `Steeper than ${STEEPEST}° where it is red. Make the sides between A and B longer there.`)] : [];
}

function climb(one) {
  if (one.crossed) return [rule('SHAPE-1', CROSSED)];
  if (!one.ledges.length && !one.bases.length) return [rule('CLIMB-1', 'It reaches neither the ledge nor the foot.')];
  const found = [];
  if (!one.ledges.length) found.push(rule('CLIMB-1', 'It does not reach the ledge, so there is no way off.'));
  if (!one.bases.length) found.push(rule('CLIMB-1', 'It does not reach the foot, so there is no way on.'));
  if (one.tall < LEAST_CLIMB) found.push(rule('CLIMB-2', `Climbs are at least two layers, ${2 * LIMITS.layer} m.`));
  return found;
}

function bridge(one) {
  const end = one.where === null ? '' : one.where === 2 ? 'in the middle' : `on ${one.owners[one.where].terrace.name}`;
  const wrong = {
    short: rule('BRIDGE-4', 'The two ends are in the same place.'),
    crossed: rule('SHAPE-1', `The area ${end} crosses itself. Move a point so that it doesn't.`),
    ledge: rule('BRIDGE-2', `The area ${end} does not reach the ${one.where === 2 ? 'flat top' : 'ledge'}.`),
    covered: rule('BRIDGE-3', `The bridge is wider than the free ledge ${end}.`),
    fold: rule('SHAPE-2', 'It turns too sharply for its width. Make it narrower, or move an end.'),
    blocked: rule('BRIDGE-1', `${one.by} is in the way at the red mark.`),
  }[one.wrong];
  if (wrong) return [wrong];
  return one.steep > STEEPEST ? [rule('SLOPE-1', `It climbs ${one.steep.toFixed(0)}°, more than ${STEEPEST}°. Make it longer.`)] : [];
}

const river = (one) => (one.uphill ? [rule('RIVER-1', 'It would run uphill at the red mark.')] : []);

/** The rules that something on the map breaks, worst first. `one` is it worked out by geometry.js. */
export function broken(one) {
  if (!one) return [];
  if (one.bridge) return bridge(one);
  if (one.climb) return climb(one);
  if (one.slope) return slope(one);
  if (one.ramp) return ramp(one);
  if (one.river) return river(one);
  return terrace(one);
}

export const said = ({ id, text }) => `${id}: ${text}`;

/** Metres of ledge that a sloping top has taken away from the heights that he can step, jump or grab. */
function drifting(one) {
  const strict = STEPS.filter((h) => h <= LIMITS.grab_to);
  return one.pieces.reduce((sum, p) => {
    const drop = (p.top[0] + p.top[1] - p.foot[0] - p.foot[1]) / 2;
    const off = p.ledge && drop > LIMITS.strict_slack && drop < LIMITS.looks_low && strict.every((h) => Math.abs(h - drop) > LIMITS.strict_slack);
    return off ? sum + p.to - p.from : sum;
  }, 0);
}

/** What is only mentioned, in quiet text. */
export function noted(one) {
  const drift = one.sloped ? Math.round(drifting(one)) : 0;
  return drift ? [rule('HEIGHT-1', `${drift} m of its ledge is too low for a wall, but not a height he can step, jump or grab.`)] : [];
}
