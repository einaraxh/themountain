// Compares the tool with ../TERRAIN.md: the IDs of the rules, and the numbers written after names of limits,
// as in `steepest` (20°). Run by every build, or alone: node check.mjs
import { readFileSync } from 'node:fs';
import '../limits.js';

const doc = readFileSync('../TERRAIN.md', 'utf8');
const limits = globalThis.TERRAIN_LIMITS;
const wrong = [];

// Rows of the rule tables: | ID | Rule | Checked | Level |
const rows = [...doc.matchAll(/^\| ([A-Z]+-\d+) \|(.*)\|\s*$/gm)].map(([, id, rest]) => ({ id, checked: rest.split('|').at(-2).trim() }));
const inTool = new Set([...readFileSync('src/rules.js', 'utf8').matchAll(/rule\('([A-Z]+-\d+)'/g)].map((m) => m[1]));
const seen = new Set();
for (const { id, checked } of rows) {
  if (seen.has(id)) wrong.push(`${id} is in TERRAIN.md twice`);
  seen.add(id);
  if (checked.startsWith('Before') !== inTool.has(id)) wrong.push(inTool.has(id) ? `${id} is checked by the tool, but TERRAIN.md says "${checked}"` : `${id} is not checked by the tool, but TERRAIN.md says it is`);
}
for (const id of inTool) if (!seen.has(id)) wrong.push(`${id} is not in TERRAIN.md`);
for (const [, id] of doc.matchAll(/\b((?:SHAPE|HEIGHT|SLOPE|CLIMB|BRIDGE|RIVER|BEACH|BAKE)-\d+)\b/g)) if (!seen.has(id)) wrong.push(`TERRAIN.md mentions ${id}, which is no rule`);

const named = new Set();
for (const [, name, value] of doc.matchAll(/`([a-z_]+)` \((\d[\d.]*)/g)) {
  if (!(name in limits)) wrong.push(`TERRAIN.md names the limit ${name}, which is not in limits.js`);
  else if (limits[name] !== Number(value)) wrong.push(`${name} is ${limits[name]} in limits.js, but ${value} in TERRAIN.md`);
  named.add(name);
}
for (const name of Object.keys(limits)) if (name !== 'heights' && !named.has(name)) wrong.push(`${name} is in limits.js, but not in TERRAIN.md`);

for (const w of new Set(wrong)) console.error(w);
if (wrong.length) process.exit(1);
console.log(`TERRAIN.md and the tool agree: ${rows.length} rules, ${inTool.size} of them checked while drawing`);
