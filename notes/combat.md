# Combat, health and food

How to change each number: "Changing the combat" and "Changing the duel" in `game/README.md`.

## Rules (Einar)

- Combat is simple. Guns delete enemies; the contrast of modern weapons is the fun.
- Fewer but more dangerous spiders. A respectable level, not brutal. Many at once gives stress without overwhelming.
- **Two kinds of melee attacks.** Light: instant, small damage, not meant to be dodged, a flash and a jerk, no stagger. Heavy: winds up visibly, throws him back.
- The core: dodge, the spider is locked in its animation, strike it from behind.
- What is marked must never be missed. In reach he just hits. Further off he charges to it.
- Swinging doesn't hinder movement, but he can't run and swing. Hits land at once on the click. A combo only builds on hits.
- Lock-on covers an arc of about 60 degrees. The dwarf turns to the target, the camera doesn't.
- Guns fire on a click with no aiming and no zoom. Firing breaks a run. In the air they kick him back hard.
- No camera shake in combat.
- Gore: an axe chops, so a leg or so flies. Only the execution and the guns burst them. Green blood. Small ones spread nearly instantly, the largest collapses. Remains don't shrink.
- Execute is rare and deliberate, near-instant, with a red arrow. In the duel it spends the Grudge meter.
- Bashing nests is not fun. Eggs lie in the open, large and bright.
- Damage numbers don't scale much. He has 60 health, on purpose.

## Spiders

| Kind | Where | What it does |
|---|---|---|
| Act 1 medium and tiny (`act_one_medium_spider.gd`, `act_one_tiny_spider.gd`) | Act 1 | Newest, 31 December. Medium roams near home, flanks, nips, then a heavy blow, and staggers. Tiny rushes, nips and pulls back |
| Crag spider | Spawn menu (F10) | Walks on rock, walls included. Bites at once, and leaps in the direction it chose |
| Hatchling, medium, soldier, silk (`spiderling.gd`, `brood_spider.gd`, `silk_spider.gd`) | The duel | Hatchling: knee high, runs up, bites or jumps. Medium: hip high, hesitates, braver behind his back, lays eggs. Soldier: bone shield, charges. Silk: frail, webs him |
| Older ones (`duel_spider.gd`, `spitter.gd`, `mill_spider.gd`, `spider.gd`) | Sawmill and older maps | Legs are their health; two lost from behind |

- Looks: tarantula-like, thick legs, black or dark gray, matte. The silk spider may be gray and thin.
- Personality: they dither, circle, drum their legs, startle, and differ in temper.
- Eggs: white, silk fabric at the base, in uneven clusters, hatch at arm's reach with a crisp snap. The sawmill also has toxic ones whose acid takes more than half his health, which makes the crossbow matter.
- Wall crawling exists (`wall_walk.gd`) but was "never locked in".

## Weapons

- **Rusty shortsword:** starts in slot 1 in both act 1 maps. Two cuts and a thrust, 8 to 12 damage. Enemies only. There are also a rusty axe, a rusty mace and a dev weapon for tuning (Y).
- **Axe:** 0.45 s a swing. Quick and satisfying, though weak. Charged swing on the right button, only where a map turns it on: a second to wind up, stays full until released.
- **Crossbow:** in the duel heavy rebar bolts that pin spiders to walls or ground if they hit close to straight on. Bolts can be picked up. Other maps have a lighter one.
- **Blunderbuss:** pure cone. **Shotgun:** the marked enemy only, two shells. **Pump shotgun:** no reload yet, endless ammo for now.
- **Roll:** up to 3, refilling over time.
- **Unconfirmed:** nearly all numbers, the name Grudge, the soldier's shield stopping every blow from the front.

## Goblins

They come out of holes and flush him out. Still on the old kind of hits, like the boar and the older spiders.

## Food

- Food has health, recovery time, saturation and a share at once, in steps of 25 %. Regeneration never stacks: a weaker one waits behind. Saturation drains while someone plays. No starvation.
- Apples: throw the boy into the tree. Boars drop meat and lard, and lard is meant for torches later. Meat is cooked at a fire.
- **Unconfirmed** (health, seconds, saturation, at once): apple 10, 8, 15, 25 %. Raw boar 12, 16, 35, 0. Roast 40, 10, 50, 50 %.
- He doesn't heal by himself where there is food. Elsewhere he does.
