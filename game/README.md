# Dwarf & Son: prototype

Open `project.godot` in Godot 4.8 (standard version) and press F5. The title screen begins or continues act 1; the other maps are under **Other maps**. Esc opens the menu while you play. To add a map, add an entry to `PLACES` at the top of `scripts/menu.gd`. Its `group` decides where it is shown: `GAME` (what the title screen begins and continues), `WORKSHOP` (being worked on), `ACT_1_DEVELOPMENT` (under **Other maps → Now → Act 1 development**) or `LEGACY` (older prototypes and replaced versions). To retire a map, change its group.

The menu also has **Settings** (graphics style, sound, mouse speed, all remembered) and **How to play**, which H opens while you play.

## Changing how menus look
- `scripts/ui.gd` holds the colours, letters and frames that every menu and the screen in play use. Change them there and they change everywhere.
- The frames are small pictures in `images/ui/`. Behind the title stands the mountain gate (`scripts/mountain_gate.gd`): the numbers at its top are how long the camera takes, where it begins and ends, and the colours of the sky. `WORDS_AT` in `scripts/menu.gd` is when the menu begins to fade in. The title is `scripts/title_words.gd`, and its colours are at the top of `shaders/title.gdshader`. The camera comes down only the first time after the game is started, and any key hurries it. The music is `sounds/menu_theme.ogg`.
- Sound, mouse and screen settings are in `scripts/options.gd`. The tool bar fades when nothing happens (`scripts/toolbar.gd`); that can be turned off in Settings.
- `hud.title("Act 2", "The ravine", 5.0)` shows a big title over the game.
- The letters are Almendra and Alegreya Sans, free to use and share; the licences are in `fonts/`.

## Changing the guide
- `scripts/guide_page.gd` holds the cards (`CARDS`) and the list of keys (`KEYS`). Copy an entry to add one. Card pictures are in `images/guide/`.
- Keys are written as input actions, such as `&"fire"`, and shown as whatever key they have in Project Settings > Input Map.

## Changing the level
- The mountain is `scenes/mountain.tscn`, the mine `scenes/mine.tscn`, the combat arena `scenes/arena.tscn` the quarry `scenes/quarry.tscn` and the ravine `scenes/ravine.tscn`. The player, camera, HUD and spider are scenes of their own, shared by both.
- Open `scenes/mountain.tscn`. Select a shelf under **Ledges** and drag its path points: the rock follows.
- To add a shelf, duplicate one (Ctrl+D) and move its points. The path is the outer lip, with the mountain on its left.
- Select **Cliff** to change the size of the facets, the chasm, and how the base tapers.
- Only rock in the group `climbable` can be climbed or hold pitons, on every map. Put a Ledge, the Cliff or any other body in it. What stands on such rock and shouldn't be climbed goes in `no_climb`. In the showroom, `climbs` in `cliff()` marks its own areas.

## Heights to build with
- **1 m**: he jumps onto it. **2 m** (up to 2.25): he jumps towards it, catches the edge and pulls himself up. **3 m or more**: out of reach without a climbable wall. Avoid 2.25 to 2.9 m, which looks possible but isn't.
- An edge he can grab has a level top with room to stand, and belongs to something that stays still. Never while he is tied to a rope: there the way up is an exit.
- The numbers are `Jump Speed`, `Ledge Highest` and `Ledge Time` on **Player** in `scenes/player.tscn`.

- In `mine.tscn`, select **Hall** for the size of the cavern and the spacing of the columns. Move, copy or delete the markers under **SpiderSpawns** to change the spiders in a wave.

## Changing the arena
- In `scenes/arena.tscn`, select **Hall** for the size of the cavern, the ring, the hole in the roof and the height of each level. Where the terraces, platforms, bridges and pillars stand is set in `scripts/arena_hall.gd` (`_build_terraces`, `_build_platforms`, `_build_bridges`, `_build_pillars`).
- Select **Arena** for the waves: `First Wave`, `Wave Growth`, `Largest Wave`, `Spider Interval` and `Pause Between Waves`. They start when the dwarf walks into the ring.
- `Mixes` on **Arena** says how common each size of spider is, wave by wave, smallest first. In the mine, `Sizes` on **Mine** has one size for each marker.
- Move or copy the markers under **SpiderSpawns** to change where spiders come from.
- Lanterns are copies of `scenes/lantern.tscn`. **Sunbeam** is only for show; the light on the floor comes from **Sun** through the hole.
- Spiders find their way over stairs and bridges when `Finds Paths` is on. The walkable area is worked out each time the arena loads.
- Stairs and bridges have an invisible smooth slope on physics layer 4, which only the dwarf and the spiders touch.

## Changing the rope climbing
- The dwarf puts up his own anchors with the hammer. `Rope Length` (how far rope reaches from the nearest anchor) and `Longest Span` are set in `scenes/rope_base.tscn` for all lines. To have one there from the start, put a copy of that scene in a map, about 0.17 m from the rock and 1 m above the ground, with its blue arrow pointing away from the rock. Tick `Ledge` for the clamp, and put it 0.34 m under the edge. Both shapes are in `scripts/anchor_post.gd`.
- The markers under **ClimbTips** in `mountain.tscn` are where "place anchor to climb" floats until the first anchor stands. Move or copy them; what counts is the group `climb_tips`.
- In `scenes/player.tscn`, select **Player** for `Tether` (how far you can climb from the piton the harness is locked to; E switches between the rope and a piton), `Climb Speed` and `Rope Speed`.
- Also on **Player**: `Base Reach` sets how close to an anchor or piton he must be to latch on, `Rope Reach` how close to the rope to get back onto it from the wall, `Looking At` how close to the middle of the screen it has to be, and `Ground Slack` how much further the line reaches on the ground.
- The hints over anchors and pitons are written in `hint()` in `player.gd` and `hammer.gd`, and drawn by `hint.gd`.
- Select **Visual > Hammer** for `Marker Reach` and `Pointer Speed` (how far from the dwarf a piton can go, and how fast the mouse moves it over the screen; `Tether` plus `Marker Reach` should be a little less than `Longest Span` on the bases).
- What you do while hammering is in `scripts/hammer_game.gd`: one class for each kind (pendulum, hold and release, on the beat, and the old drifting hammer), with its speed and how exact you have to be at the top. K in the game or **Settings** picks one. To add an idea, copy a class and add it to `KINDS` and `TITLES`. On **Hammer**, `Faster In A Row` and `Top Tempo` are how much each perfect blow in a row speeds it up, `Loose Tempo` and `Loose Sinks` how much faster and tougher loose rock is.
- With the harness on he cannot climb over an edge (`_is_under_edge` in `player.gd`). The way up is an anchor on it. A clamp on an edge can be as close as `LOW_EXIT` (`hammer.gd`) to where the line began, so low walls work too.
- On the ground E goes to the anchor or piton in the middle of the screen first, then to what he can use, then to letting go of the line (`_use_e` in `player.gd`).
- A piton from the middle of a line splits it. The new line is a `Branch` (`scripts/branch.gd`).
- **LooseRock** in `mountain.tscn` is a stretch that can come down. Duplicate it, turn its blue arrow out of the wall and set `Size`: when the game starts it cuts its patch out of the rock behind the box and fills it with stones in the original shape. Parts with ground to stand on stay solid. `Patience` is how many seconds it holds, `Blow Shakes` what a glancing, a good and a perfect blow add, `First Falls`, `Last Falls` and `Moving Falls` how often dust and debris fall, `First Shifts`, `Last Shifts`, `Shift Distance` and `Shift Tilt` how often and how far stones snap out of place, `Kick` how hard the avalanche bursts out from the mountain, `Wrap Slope` how steeply it runs out over ledges (it slides on an invisible smooth surface laid over the rock), `Stream` the width of the part that scrapes along the wall.
- Select **HarnessLine** for the thickness, weight and `Trail` of the harness line.
- On a wall, a piton lower than `ANCHOR_BELOW` above the ground becomes a wall anchor, and one up to `BELOW_EDGE` under a ledge a clamp on its edge (`hammer.gd`). `ANCHOR_REACH` is how far off they can go. The last one has to be at least `Finish Distance` from the first.
- The rope lies on the rock from ring to ring (`plan` in `rope_base.gd`); `Sag` in `scenes/rope_base.tscn` is how much slack hangs down along it. Climbable rock should bend gently: rounded with a radius of half a metre or more, in steps of at most 30 degrees.
- To add a tool, put a node with a script that extends `Tool` under **Visual**. It gets the first free slot on the bar, and its picture is made from its own model.

## The pack and the bar
- `scripts/pack.gd` holds what he carries: `BAR` slots at the bottom of the screen and `SLOTS` in all. Where you put things is remembered until you quit.
- Ammo is one stack per kind. The guns' `Max Ammo` sets how big it gets.
- `scripts/item_icon.gd` makes the pictures: `LINE` is the width of the black line, and `TURN`, `TIP` and `LEAN` how the things are turned. A tool can show something else than itself with `icon_model()`.
- `scripts/item_slot.gd` draws one square, `scripts/toolbar.gd` the bar and `scripts/pack_page.gd` the open pack (I).

- Pointing within `JOIN_NEAR` of a piton or anchor that is already there joins the line to it (`hammer.gd`). The joint is kept in `rope_base.gd`: the last entry in `nails` then has a `joint`, and the other line lists it in `joined`.
- The dwarf is bald. B puts his helmet on and takes it off, and so does Settings; the game remembers it. `helmet` on **Dwarf** in `scenes/dwarf.tscn` is for figures outside the game, such as the statues at the basin's gate.
- His body is built in `scripts/dwarf_figure.gd`: the root is his chest, with head and arms, and **Hips** has the legs with shins and feet. `step_to()` puts a foot somewhere and bends the knee to fit.
- On **Walk**, `Hip Turn` and `Shoulder Turn` are how far hips and chest twist against each other, `Stand Sink`, `Walk Sink` and `Run Sink` how deep his knees bend, and `Walk Reach`, `Run Reach` and `Foot Lift` the size of his steps.
- Select **Walk** in `scenes/dwarf.tscn` for the walk, with `Torso Turn` and `Torso Lean` for how his upper body, gun and boy go from side to side, and, under *Jumping*, how far he tucks his feet and how deep he sinks when he lands.
- Select **Climb** in `scenes/dwarf.tscn` for how he climbs: `Stride` and `Lift` for each reach, `Body Lean`, `Weight Shift` and `Breath` for hanging still, `Lean Back` on the rope, and `Raise` for how far he lifts the hammer.
- After a knock: `Spin`, `Catch Reach`, `Catch Window` (degrees of each turn in which E catches the rope) and `Catch Pause` (after a miss) are on **Player**, under *Knocked into the air*. `Flail Speed` is on **Walk** in `scenes/dwarf.tscn`.

## Changing the boulders and the goat

- The boulders are under **Boulders** in `scenes/mountain.tscn`. Drag them along the wall, or duplicate one. The node is where the flat top meets the wall, with its blue arrow pointing out. `Width`, `Depth`, `Height` and `Shape Seed` change the rock.
- Goats leap between any two boulders within `Leap Reach` with nothing in between, so a wider gap is a border they never cross.
- Select **WildGoat** for how it leaps (`Leap Reach`, `Leap Speed`, `Leap Height`), how touchy it is (`In The Way`, `Stare`, `Rest`, `Wander From`, `Wander To`) and how it hits (`Hit Reach`, `Push Along`, `Push Out`). It starts on the boulder closest to where it is placed.
- `Eating Time` on **WildGoat** is how long bait keeps it busy. In `scenes/player.tscn`, **Visual > Bait** has `Throw Range`, `Snap Angle` (how far from the middle of the screen a boulder can be) and `Pause` between throws. There is no limit on bait yet.
- Pitons don't go into boulders, and the rope can't pass through them (`blocked` in `rope_base.gd`).

## Changing the zipline
- In `scenes/player.tscn`, select **Visual > Hammer > ZipTool** for `Max Length`, `Least Drop`, `Steepest` and `Sag`.
- Select **Player** for `Zip Speed` and `Zip Acceleration`.
- Select **Visual > Son** for how fast and high the boy is thrown and how long he builds. `Lift Time` is how quickly he goes up on the hand when you press C.
- He stays where he sits until he is picked up. Only if he falls more than `FALL_LIMIT` (40 m, in `scripts/son.gd`) does he climb back up by himself.

## Changing the combat
- Open `scenes/player.tscn` and select **Visual > Blunderbuss** or **Visual > Shotgun**: `Shot Range`, `Reload Time` and `Recoil`. In the air `Air Recoil` and `Air Lift` throw him back and up instead. The blunderbuss also has `Cone Angle`; the shotgun has `Lock Angle`, the width of the arc round the middle of the screen where it picks an enemy, and `Pellets` and `Pellet Cone` for the look of the shot.
- Guns fire the moment you click, without aiming first. A shot turns a run into a walk for as long as the gun is up. `Ready Time` is how long that is, and `Raise Time` how long he takes to lower it. Only the bait is still aimed, with the right mouse button: `Aim Walk Speed` on **Player** and `scripts/camera_rig.gd` have the numbers for that.
- Each gun also has `Capacity`, `Shot Interval`, `Start Ammo`, `Max Ammo` and `View Kick`.
- Both shotguns have *Holding it*: `Carry At` and `Carry Turn` for how he carries it across his stomach, `Aim At` and `Aim Turn` for aiming, `Chest At` and `Chest Turn` for loading and pumping it at his chest, and `Snap Time` for how fast it gets there.
- The stock, receiver and trigger guard of **PumpShotgun** are side views drawn as points in `Profile`, with a `Thickness` (`scripts/profile_mesh.gd`).
- **Visual > PumpShotgun** hits like the shotgun, but has `Pump Delay` and `Pump Time` between shots instead of reloading, and never runs out. `Shot Sound` and `Pump Sound` are the files in `sounds/`.
- **Rusty shortsword** starts in slot 1 in both Act 1 maps. Hold left click for two cuts and a thrust. It hits enemies only. The reach, damage and thrust poses are in `scripts/rusty_shortsword.gd`, and the blade and hilt are in `scripts/rusty_shortsword_model.gd`.
- **Visual > Axe** has the reach, speed, damage and knockback of the strikes and of the slash, `Charge Range` and `Lock Angle` for how far away and how wide he marks an enemy, `Charge Speed` for how fast he gets to one that is out of `Reach`, `Body` for how much his body goes along, and `Bite Time` for how long everything stops when a hit lands. The swings themselves are the poses in `scripts/axe_swing.gd` (`POSES`): forehand, backhand, a chop from above, and the spin that is the slash. The axe itself is built in `scripts/axe_model.gd`. How he carries it between swings is on **Dwarf > Walk**, under The axe.
- **AmmoSpawns** in `arena.tscn` and `mine.tscn` sets how much ammo lies around and how soon more appears. Move or copy the markers under it to change where.
- A new gun is a script that extends `Gun` with its own `_shoot()`.
- Open `scenes/spider.tscn` and select **Spider** for speed, how early it notices you, how long it rears up before biting, and `Toughness`, from 1 to 4: its health, and its size. What each size is like stands in `SIZES` in `scripts/spider.gd`. Under **Courage** you set how far away it starts to dither, how long it hesitates, and how many may attack at once (`Most Attackers`).
- Any enemy works with the guns if it is in the group `enemies` and has a `take_blast(from, kind, swing)` function, where `kind` says how it comes apart (`scripts/splatter.gd` has the cone, the speed and the blood for each kind). With a `take_hit(from, damage, knockback, swing, kind)` function as well, it can survive a hit. `Damage` on each gun, and `Strike Damage` and `Slash Damage` on the axe, say how much health it takes. The properties `health` and `toughness` give it a health bar (`scripts/health_bars.gd`).

## Changing the quarry
- In `scenes/quarry.tscn`, drag the points of **Track** to move the rails. They follow the ground, but must run straight over the drawbridges. **Land** has where each shelf starts and ends, and how high the ore lies.
- **WeightBridge** and **WinchBridge** have `Length` and `Open Angle` (above 0 it stands up, below 0 it hangs down). **Basket** has `Needed`, the number of heavy blocks that lift the bridge. **Winch** has `Turn Time`.
- **Cart** has `Capacity`, `Friction`, `Push Speed` and `Load Drag`, the speed lost with a full load.
- Move, copy or delete the nodes under **Veins**. Each has `Kind`, `Blocks`, `Blows` per block and `Refill`.
- **Quarry** has `Iron Needed`.
- In `scenes/player.tscn`, **Hands** has `Carry Speed`, `Throw Speed` and `Reach`, and **Visual > Pickaxe** has `Swing Time`.
- Anything in the group `usable` works with E if it has the functions `offer(hands)`, `use(hands)` and `spot()`. `scripts/winch.gd` is a short example.

## Changing the ravine
- In `scenes/ravine.tscn`, select **Lift** for `Capacity`, `Speed`, `Load Drag` (the speed lost going up with a full load), `Downhill` and `Dip`, how far the cable gives.
- The platform leans towards the heavy side. `Lean`, `Slip Angle` and `Slip Time` decide how soon barrels slide off, and `Dwarf Weight` how much the dwarf can hold against it. F1 switches leaning on and off in the game.
- `Home Dock` and `Far Dock` are where the middle of the deck hangs at each end. **HomeAnchor** and **FarAnchor** hold the cable.
- **Ravine** has the number of `Barrels` and how soon a lost one is replaced. They start at the markers under **BarrelSpots**.
- **Land** has the width and height difference of the ravine. The cliffs, stone dwarf, hall, bridge and chain are each a function in `scripts/ravine_land.gd`.
- `scripts/waterfall.gd` makes a waterfall along any line of points.

## Changing the shore (starting zone model)
- The lines and heights are at the top of `scripts/shore_land.gd`, in metres as X (right) and Z (towards the lake). `BLUFF` is the cliff around the basin and `LEVELS` the terraces that open out of it, each with the place where its edge becomes a slope. `RAVINE` is the course of the ravine, `BLOCKS` the mountain, and `LEDGES`, `BRIDGES` and `CLIMBS` the ways up.
- In `scenes/shore.tscn`, select **Land** for the bends and width of the river, the groups of trees, how dense the tall forest is and how rough the rock is. The land follows while you change them.
- The model and the full-size zone are the same blocks (`scripts/shore_land.gd`). `scripts/shore.gd` only switches the camera with Tab. This place always starts in the Clean style.
- The menu in the corner of the model changes the map (keys 1 and 2 do too). The maps are listed in `MAPS` at the top of `scripts/shore.gd`. To add one: a script that extends `ModelLand` (`scripts/model_land.gd`), a scene like `scenes/shore.tscn` with that script on **Land**, and a line in `MAPS`.
- **The high basin** is `scenes/high_basin.tscn` and `scripts/high_basin_land.gd`. `ROCKS` is every plateau with its height and outline, `NESTS` and `NEST_REACH` the spider nests, `WAY` the white dots, and `_sawmill()` the walled yard.

## Making maps from platforms (map_tools)

Open **Other maps → Now → Act 1 development → Coast showroom** to compare the flat layout on the left with its Stage 2 bake on the right. Edit `maps/coast.tscn` once. The two instances in `scenes/coast_showroom.tscn` generate their geometry on load. Follow the river from the 12 m and 4 m falls through the downhill stream to the sea. With **Follow Stage** enabled, the purple 2 m half layer becomes the stream slope in Stage 2. J switches between layers and slopes, K toggles the markers and H toggles mesh lines.

The coast faces +Z. **Coast Start** on Shape fades the swell before the beach. The sand replaces the grass inside the Beach outline and the Shore seam sets sea level. **Crown** rounds the tops of the bluffs. The independent ramp generator adjusts free heights and marks grades over 33° when the fixed seams leave too little room. Compare the standard winding ramp, which starts outside and ends inside the cliff, with the fully carved ramp uphill.

**RuleMarks** flags variable-height playable tops over 20° in both stages. Stage 2 checks the authored heights and the displaced surface. Widen the transition or add a cliff where necessary. **Out Of Bounds Top** exempts a platform top from this grade check while preserving wall clearance checks and collision. The showroom uses this on UpperBluff. Act 1 uses it on Bluff and BluffBack.

Run `godot --headless --path . -s res://test-tools/coast_showroom.gd` to check the grades, baselines, ramps, steps, brittle climb, bridge crossings, riverbed, waterfalls and beach.

- The tools are in `map_tools/` and know nothing about the dwarf or the acts. A map is a scene of its own in `maps/`, with only platforms in it. `scripts/layer_land.gd` is what puts such a map into the game.
- Open `maps/act_1.tscn` and select a platform. Drag its orange points to reshape it, click a line to add a point, right-click a point to remove it. **Top** is its height in metres, **Foot** where its walls begin, **Kind** its colour. Duplicate one (Ctrl+D) for a new layer.
- Walls belong to the platform. Where an edge drops more than he can walk up it is a ledge and gets a rope by itself. Hide the node **LedgeRopes**, or press K in the game, to be rid of the ropes.
- Every height has one category, in `map_heights.gd`, with its range, the height to build and the colour of its rope: walk up to 0.5 m (build 0.5, no rope), jump to 1.25 (1, green), jump and grab to 2.25 (2, yellow), one layer to 6.5 (about 4, orange), cliff above that (8, 12, 16, red, and blue where there is a climb). The first three are exact: an edge below 3 m with any other height gets a yellow warning sign in the scene tree.
- **Ramp**: copy the node **Ramp** from under **RampBluff** and put it under another platform. Its two markers are the loose ends of marks drawn straight from the edge, and the distance to the edge is the ramp's width. **Upper** goes inside the outline. **Lower** outside gives a ramp that starts beside the bluff (as on RampBluff). This is the standard. Inside gives one carved into it (as on CarvedBluff). It warns above 20 degrees, and when it folds over itself in a tight bend.
- **Ramp of its own** (`map_ramp_land.gd`): for ramps that go straight in, along, or round a bend. Duplicate **RampMeadow** in `maps/act_1.tscn`, make its **Line** unique (right-click the curve, Make Unique), and drag the line's points: first the foot, at the height of the ground, last the head, at the height of the cliff and a little inside its edge. **Foot Width**, **Head Width**, **Side Steepness** and **Cascade** are on the node. It is sewn to the ground and to the upper ledge, point for point. Where the line lies inside the cliff, the cliff stands along both sides. Where it comes out, its sides run down to the ground and flow out along the walls; Cascade says how far. All of its foot has to stand on ground of one height. See both stages in the Coast showroom.
- **Natural bridge** (`map_bridge.gd`): rock between two ledges. Duplicate **NaturalBridge** in `maps/act_1.tscn` and put its two markers, **From** and **To**, near the ledges that are to hold it (within 8 m, the highest there is meant). It finds the edges and sews itself to both, also at different heights. **From Width** and **To Width** are how much of each ledge it takes, **Width** is its narrowest place, **Arch** how much its middle rises, **Thickness** the rock in the middle and **Brace** how much more there is at the walls. Move a ledge, and the bridge follows. With **Height** above 0 it hangs between the walls at that height instead, as an arch over a gate. **Margin** is how far its rock goes on inside the cliffs. See both stages in the Coast showroom.
- **Long curves in high cliffs**: **Sway** on a platform bends its outline in and out over long stretches, **Sway Length** is how long. In a Land node (`map_land.gd`) under a platform, **Roll** makes its height go softly up and down in the same way. Both keep away from the river, ramps, climbs and bridges by themselves (`map_calm.gd`).
- **From Stage** on a filled area (`map_area.gd`): with 2 the layers stay flat in stage 1, and the area is only made when the map becomes land. **Beach** in `maps/act_1.tscn` waits like that: from stage 2 on the sand slopes out into the sea.
- **Parts of a layer at another height** (`map_land.gd`, `map_height_target.gd`): copy **Land** from under **Bluff** in `maps/act_1.tscn`. **Rest** is the ordinary height of the platform. Each marker under Land (**SeaEnd**) is a height target: the land is as high as the marker stands, all of it within **Full** metres, and fades back over **Fade** metres. Use several if you like. With **Follows** set to another platform (as **BluffBack** does), a layer lies on that one's slopes, always **Rest** metres higher. Ordinary **Ramp** nodes don't fit on such a platform. See both stages in the Coast showroom.
- **Tops that aren't level** (`map_rise.gd`): put a **Path3D** with this script under a platform (copy **Line** from under **Bluff** in `maps/spider_cave.tscn`), and the top follows the heights of its points. Ordinary **Ramp** nodes don't fit on such a platform; use a ramp of its own. So far only for stage 1.
- **Climb**: copy **Climb** from under **TwoLayers** in the same way, and move it to where the wall should be climbable. **Width** is in metres.
- **Bases**: a thin dark rope shows where every wall meets the ground. In a map with **Spacing** it is the line where the finished walls and ground really cut each other (`map_crossing.gd`), otherwise it is worked out from the platforms (`map_base.gd`). Where ground ends at the brink of a lower wall, the line goes straight down that wall to the next one. It follows a few seconds after something is moved.
- **Rules for room** are in `map_rules.gd`, with all their numbers at the top: level ground in front of and behind ramps, below ledges and climbs, between walls, and from a ramp to a slope. A broken rule gets a red patch with the reason, in the editor and in the game, and is listed behind the yellow sign on the node **RuleMarks**. It stops nothing. The patches appear a moment after what was moved lies still.
- A new map needs the nodes **LedgeRopes**, **BaseRopes** and **RuleMarks**. K hides all three in the game.
- **Slopes**: tick **To Be Smoothed** on a half layer, 2 m, that lies between two ordinary layers. The node **Slopes** (`map_slopes.gd`, `map_slope.gd`) puts a slope in its place, from the ledge line above out to **Foot Width** on the layer below, and exactly along the walls at its sides. The ground is cut out under it, and the two share every point along the seam. Beside walls it goes on 1.5 m into the rock. It never changes a platform. J in the game, or **Smoothed** on the node, switches back to the layers.
- Slopes come out best 20 m long or more, between walls or rocks. Steeper than 33 degrees, and the half layer stays as it is. The yellow sign on **Slopes** says which and why.
- **Areas** (`map_area.gd`, `map_seam.gd`, `map_fill.gd`) are ground between seams, without any half layer. Add a **MapArea** under the map and drag its orange points: that is the area, and all of it gets covered. Under it are the seams, lines (**Path3D**) with a height at every point, along the outline or inside. A seam drawn within 2 m of a platform's edge, at about its height, locks on to that edge. Where there is no seam the ground meets what goes on outside, or runs in under a wall, so draw the area well in under walls. Platforms higher than **Highest** stay as walls, lower ones are cut away. The yellow sign tells why nothing came, or where it is steep. Keep areas off ramps. Slopes are made by the same filling.
- **Stages** (`map_shape.gd`, `rock_wall.gd`): a **Shape** node beside the platforms makes land of the flat layers. The platforms are not changed, and **Stage** on the map's root shows them flat again (1), as land (2), or with the finished look (3). See `maps/bluff.tscn` (menu: Terrain showroom, where the same map stands once for each stage). **Swell** lifts and lowers the whole map together, so steps, jumps and grabs keep their height. **Uneven** lets tops with cliffs round them rise and fall by themselves. **Rock** is how far walls go in under their edge: 0 is straight, 1 is mild, 2 is strong. **Chance** gives other rocks. Walls under 3 m stay straight, and top edges never move sideways. A wall only goes in where there is ground under it, so let lower platforms go on at least 3 m in under higher ones.
- **Rivers** (`map_stream.gd`, `river_bed.gd`, `river_water.gd`): the **Stream** node paints a river along its line. With a **Depth** above 0 it also gets a bed and flat water in stage 2; see `maps/bluff.tscn` (menu: Terrain showroom). Draw the line from where it comes to where it goes, and let it cross edges about straight on. The bed sinks by the same amount above and below an edge, so steps and grabs keep their height, and the swell never rises along the river. A yellow sign on Stream tells where the layers make it run uphill. The water stops nobody.
- **The finished look** (`map_finish.gd`), stage 3: the painted textures of the tileset (`tile_paint.gd`), turf over the edges, moving water, and rubble under the walls. It changes nothing that he stands on or climbs. **Turf** and **Rubble** on the **Shape** node say how much there is, and 0 is none. Grass platforms get turf, rock platforms get bare stone. Half-buried rocks lie in groups under walls of 4 m and up, away from climbs, ramps, water and edges, and at most 1 m above the ground. Only they stop him, not the small stones or the tufts of grass.
- **The spider cave** (`scenes/spider_cave.tscn`) has a map of its own, `maps/spider_cave.tscn`: act 1 as it was before the cave was taken out of it. The cave lies in the bluff, without a cut: `Bluff` has the cave cut out of its outline, `CaveRoof` is the roof, and its **Line** has to follow the one under `Bluff`. Platforms with `Loose` on fall when he lingers and come back (`scripts/layer_loose_slab.gd`).
- **Top view** (`map_picture.gd`, `map_notes.gd`): pictures of a map from straight above, without perspective. Select the root of a map and press **Save top view**. Two pictures land in `map_pictures/`: a plain one to draw on, and one (`_notes`) with a grid in metres, names, heights and the kinds of ledges. It shows the map as it is set: **Stage** on the root, and **Smoothed** on **Slopes** for slopes or flat layers. From a terminal: `godot --path . -s map_tools/save_top_view.gd -- maps/act_1.tscn stage=1 layers`.
- **Jagged edges** (`outline_jag.gd`), stage 2 and 3: the outlines stay smooth and simple to draw, and get notches by themselves. High walls get up to a metre, edges he jumps or grabs less than half of that. They stay as drawn at ramps, climbs, rivers, slopes and the end of the map. **Jagged** on the **Shape** node says how much.
- **Greenery** (`map_green.gd`), stage 3: trees, bushes, ferns, flowers and tufts grow by themselves on grass, away from edges, climbs, ramps, paths and water. **Greenery** on the **Shape** node says how much. Leaves right in front of the camera are left out. A river's banks go in and out by themselves too, with gravel, tufts and stones in the water.
- **Paths** (`map_path.gd`), stage 3: a ramp gets a path along its middle by itself. For others, copy **Path** in `maps/bluff.tscn` and drag its points; **Width** is in metres. It is only paint, narrows to nothing at both ends, and never crosses an edge: what lies half a metre higher or lower than the ground under its line gets none.
- **Climbs** (`map_climb.gd`): in a map with a **Shape** node, stage 2 sets the climbable stretch 0.8 m into the wall, with steep, jagged sides, and keeps it calmer than the rock beside it. It is widest at the top, so nothing hangs over it (`JAG` in `rock_wall.gd`). **Loose** makes it the weak, cracked kind (`scripts/layer_loose_rock.gd`): it gives way if he stays too long or strikes badly, and grows back.
- **Half ledge**: copy **HalfLedge** from under **MeadowSlope** in `maps/spider_cave.tscn` and put it under another half layer. There 2 m of ledge is left for **Length** metres, and melts into the slope over **Fade** metres on each side.
- **Fine and round**: **Spacing** on the map's own node (1.5 in `maps/act_1.tscn`) gives every platform a finished surface of its own (`map_skin.gd`), divided evenly on tops, walls and ramps. It is both what is seen and what he stands on. Walls have rows at even heights and go down through the ground, so the ground never shapes them. 0 shows the platforms as drawn, with corners.
- The points in **Polygon** steer a curve (`outline_curve.gd`) that never goes outside the lines between them. **Roundness** on the map is for all platforms, and on a platform for that one: 0 keeps its corners, -1 follows the map. Points at the end of the map stay corners. While something is dragged that platform is shown plain, and its surface comes back a moment later. The others are left alone.
- **The pieces**: every triangle of these surfaces is flat and has thin, darker lines round it. H in the game hides them. How dark they are is `line_darkness` in `platform.gdshader`. Maps in layers have no sun, only even light, and **RoundShadow** under **Player** shows where he will land.
- Let hidden ends of a platform go well in under the one above it. A corner that is rounded just at the wall opens a hole beside it.
- **River**: the node **River** is a line with points to drag. It is only paint on the ground, **Width** metres wide, and falls down walls by itself.
- `maps/act_1.tscn` holds the stage 1 terrain for act 1. In the game it is "Act 1 stage 1" (`scenes/act_1_stage_1.tscn`).
- **The quarry in act 1** has the land of `maps/quarry_cut.tscn`, 16 m higher (floor 16, ledges 28 and 36, rim 52) and turned: `PitFloor`, `Bowl`, `Rim`, the `LowLedge…` and `HighLedge…` platforms. The way in is `RampQuarryYard`, `QuarryYard`, `RampGate`, `GateRoad` and the `Bench…` steps. The puzzle and its machines are only in `scenes/quarry_cut.tscn`.
- Walking up 0.5 m is `Step Height` on **Player** in the map's own scene. It is 0, so off, on all older maps.
- To walk in it, open **Other maps → Now → Act 1 development** and pick **Act 1 stage 1** or **Act 1 stage 2**.
- Edit the Stage 2 terrain in `maps/act_1_stage_2.tscn`. It inherits the Stage 1 layout and places `maps/spider_hall.tscn` in the bluff left of the waterfall. The bake cuts the terrain mesh and collision around the cave so you can walk between the bluff and the cave in the same scene.
- From the game folder, run `godot --headless -s map_tools/bake_act_1_stage_2.gd` to rebuild `maps/act_1_stage_2_baked.scn` after terrain edits. The bake captures the current slope setting and retains the K and H overlays.
- For a new map, use `scenes/act_1_stage_1.tscn` as a template with the new map as **Map**, and add it to `MAPS` in `scripts/shore.gd`.

## Changing act 1, the basin
- The map is `scenes/basin.tscn`, and is built by script when it starts. `scripts/basin.gd` runs the story and holds most of what is worth turning: where the camps and the scrap iron are (`CAMPS`, `SCRAP`), what is said where (`REMARKS`), what things cost (`_recipes()`), how far the scrap climbing gear reaches (`GEAR`, `TETHER`, `MARKER_REACH`), the damage of the axe and what a defeat costs (`LOSS`).
- The lines and heights of the land are in `scripts/basin_plan.gd`: bluff, terraces, ramps, river, and the pale walls that can be climbed. Everything else in the rock is dark, jagged and holds no pitons. `scripts/basin_paint.gd` has the colours, `scripts/basin_plants.gd` where the trees stand, `scripts/basin_mountain.gd` the mountain behind, which is only for show.
- The spider nests and how fast they send out new ones are in `_put_nests()` in `scripts/basin.gd` and at the top of `scripts/spider_nest.gd`.
- The loose wall is `scripts/unstable_wall.gd`. `blow_shakes` is what a glancing, a good and a perfect blow take out of it. It never settles, so gear that needs fewer blows is what gets up there.
- Progress is saved by `scripts/basin_save.gd` in one file, `act_1.save` in the game's user folder. What is kept is listed in `save()` in `scripts/basin.gd`, and `_restore()` puts it back. Add new things to both, and raise `VERSION` if old files no longer fit.
- `scripts/basin_sounds.gd` has the music and the surroundings: `LAYERS` says how far he must have come for each layer of the music and how loud it is. The files are in `sounds/basin/` and the layers must be equally long.
- `scripts/basin_scenes.gd` is the flight at the start and the end. `scripts/basin_guide.gd` decides what the boy points at, and after how long (`PATIENCE`).
- M skips ahead to the next part of the act.

## Changing the new act 1, the high basin
- The map is `scenes/high_act.tscn` and `scripts/high_act.gd`, beside the old act 1 with a save of its own. At the top of the script are the camps, the iron (`SCRAP`: X, Z and how many), what is said where (`REMARKS`) and the steps. Later down are the recipes and the order of things for the M key.
- The land is `scripts/high_act_land.gd`: the high basin with the goblins' yard. `HOLES` is where they crawl out, `HUTS` the huts, `DOOR` the great door and `HEAP` the iron they guard.
- The sawmill and the wall are the same parts as in their own test maps (`mill_cluster.gd`, `sawmill_land.gd`, `wall_climb.gd`, `wall_land.gd`). Change them there and the act follows.
- The goblins: `scripts/goblin_yard.gd` says how near sets them off, how many (`MOST`) and how fast they come. `scripts/goblin.gd` is one of them. `SHOVE` is how hard a blow pushes him out.
- The lift with its two axles is `scripts/act_lift.gd`, and the saw that cuts cogs `scripts/saw_bench.gd` (`IRON` is what a cog costs).

## Changing act one (made from the showroom's pieces)
- `scenes/act_one.tscn`, with `scripts/act_one.gd` for the order of things: `CAMPS`, `SCRAP` (X, Z and how many), `REMARKS`, `CROSSBOW_IRON`. M skips ahead, R starts over.
- The land is `scripts/act_one_land.gd`: rocks and slopes in `_plan()`, trails, trees, and what is built on it in `_works()`. It takes a while to work out, so it is saved in `scenes/act_one_land.scn`. After a change, run `test-tools/bake_act_one.gd` as a script (`godot --headless --path . -s ...`), or delete the file: then it is worked out on every start.
- The sawmill (`mill_part.gd`) and the gorge (`gorge_climb.gd`) are the same as in their own maps. Change them there.
- The old lift: `scripts/ski_lift.gd` has its speed, how softly it starts and stops, how often it slips (`_slip_in`), and `view_distance` for how far out the camera goes. The stations are in `scripts/act_one_lift.gd`.

## Changing the wall
- The map is `scenes/wall.tscn`, built by script when it starts on top of the land of the high basin. In `scripts/wall_land.gd`, `STEPS` is the ledges and `LANES` the pale lanes that hold pitons, as the place along the wall and the height.
- `_put_hoists()` in `scripts/wall_climb.gd` says where each basket stops, where its crank stands and its colour. `scripts/wall_scales.gd` is the counterweight: `COG`, `DWARF` and `BOY` are what they weigh. `SPEED` in `scripts/wall_hoist.gd` is how fast a crank winds.
- The gear is that of act 1 (`GEAR`, `TETHER` and `MARKER_REACH` in `scripts/basin.gd`), and `PITONS` in `scripts/wall_climb.gd` how many he can carry. A box on every ledge fills them up.
- `FALL` in `scripts/wall_player.gd` is how far he falls without rope before he is put back on the ledge he fell from.
- M puts all three on the next ledge.

## Changing the pulley test
- The map is `scenes/pulley.tscn`, built by script when it starts. In `scripts/pulley_land.gd`, `FLOORS` and `GAPS` are the landings and what lies between them, and `LEDGES` the ledges in the last wall.
- `scripts/pulley_rig.gd` is the winch: `ROPE` is how high it can lift, `CATCH` how far to the side it takes the cog, and `DROP`, `HAUL`, `LOWER` and `SWING` how fast it works.
- `scripts/pulley.gd` has the three obstacles, the goals and the signs.
- M goes to the next obstacle.

## Changing the gorge
- The map is `scenes/gorge.tscn`, built by script when it starts. `scripts/gorge_land.gd` is the rock: the heights are the numbers at the top, and `CLIMBS` the pale places that can be climbed.
- `scripts/gorge_climb.gd` is everything on the rock: the bridge, the two baskets, the boxes with pitons and what is said. Act 1 uses the same part. `scripts/gorge.gd` is only the test map.
- M jumps to the next landing with the boy and the cog.

## Changing the quarry

`scenes/quarry_cut.tscn` (menu: The quarry) is the gorge as a puzzle, with the finished look (stage 3). The land is `maps/quarry_cut.tscn`: ledges at 12 and 20 m, the boulder in the wall at 28, beside the climb, the base at 36 and the cliff behind it at 50.

The way through: up the two climbs in the west to the base on the bluff. Pull the wedge out of the water wheel, knock the beam loose, throw Gnorp up into the crane's cabin, and take the zipline down. Over to the elevator, shoot red on it, and take the dynamite. White, up the climb at the north end of the upper west ledge, F beside the boulder, and climb away. Blue, down into the pit, hook on behind the wall, drop the boulder on the snake, let the wheel down on the red lift, up the old rope, shoot red. Up again, carry the wheel to its axle.

- `scripts/quarry_base.gd` (on the root node, builds on quarry_cut.gd): the base, the wheel's roll (`_let_loose`), boards, chains and beam (`unlock`), the zipline, the line lift. Places are constants at the top.
- `scripts/quarry_works.gd`: all shapes and materials of the machines: timber, iron, rope, flumes, falls, drains, and `coat` for the red and blue paint.
- `scripts/stone_snake.gd`: how the snake looks and bends. `COIL`, `ROUND`, `APART` for the body, `_lay_line` for the line it lies on. fire_snake.gd only moves its head.
- `scripts/pit_vault.gd`: the hatch in the pit floor and the chamber under it, with the balm that halves fire damage. The chamber stands inside the bluff at **Place**. `scripts/pit_lid.gd` is the lid.
- `scripts/quarry_cut.gd`: the water, the decks, the red lift, the loads, what starts over when he is killed. **Fill Time**, **Lift Speed** and **Fuse** are on the root node, places are constants at the top. `BOUNCE` is where the wheel jumps to from the snake.
- `scripts/fire_snake.gd`: `knocked_out` (seconds), `pause`, `ball_speed`, `arc` (how high they rise; they always come down on their mark), `follows` (on a wall), `damage` (his health is 60), `blast`, `tall`. It must stay out long enough to climb out at once (about 9 s with a bot), but not to move the wheel first (over 21 s).
- `scripts/pit_crane.gd`: W and S run the hook along the boom, A and D swing it, the mouse held lowers it and it rises by itself, E picks up and drops. The speeds, `RUN` (how far in and out), `HIGHEST`, the camera. `scripts/pit_hands.gd` lets him hang from it, `scripts/pit_load.gd` is the wheel and the boulder.
- It builds on `scripts/quarry_round.gd` (T and the line lift). The crossbow is `scripts/hook_bow.gd`.

## Changing the round quarry

`scenes/quarry_round.tscn` (menu: The round quarry) is a concept of the gorge's shape, with nothing working. The land is `maps/quarry_round.tscn`: ledges at 12 and 20 m, the rim at 36 and the boulder's cliff at 48. Its bowl is the MapArea **Bowl**, with a ring for each height.

`scripts/quarry_round.gd` puts the plain shapes in place, by angle and metres from the middle. `neck` is how tall the plant is, `stops` where T goes. G shows the plant's line of sight.

## Changing the quarry hook

`scenes/quarry_hook.tscn` (menu: The quarry hook) is the new gorge in stage 1: flat layers and plain shapes. Its land is `maps/quarry_hook.tscn`, made with map_tools like the other maps, and can be edited there. The pit floor is at sea level, the walkway at 24 m and the bluff at 64 m.

The way through: walkway, ramp, two rope climbs to the bluff, Gnorp in the seat by the crane, back down to the boarding ledge. Blue, hang from the crane, knock out the yellow wedge, boulder onto the plant, mend the cog on the floor, cog onto the red freight lift, back to the ledge. Middle, over the buoy to the elevator, red, ride up, bolt through the red axle. Middle again, up the ropes, Gnorp on your back if you like, cog into the line lift.

- `scripts/hook_quarry.gd`: the water, the decks, the freight lift and the order of things. **Fill Time**, **Freight Speed**, **Pin Angle**, **Worst Fall** on the root node. Places of the machinery are constants at the top.
- `scripts/hook_crane.gd`: **Swing Speed**, **Hoist Speed**, **Pull**. REACH is the boom, HIGHEST how far up the harness goes, FAR and NEAR the camera.
- `scripts/hook_plant.gd`: **Pause** between darts, **Dart Speed**, **Damage** (his health is 60), **Sight**.
- `scripts/hook_bow.gd`: **Finds Within**, degrees from the middle of the screen. Anything it can hit is a HookTarget.
- `scripts/hook_load.gd`: the cog and the boulder. A new crane load goes in `loads` in hook_quarry.gd.

## Changing the cloud harbour
- The map is `scenes/harbour.tscn`, but almost everything in it is built by script when it starts. `scripts/harbour.gd` runs the story: the horns, the clouds, the gate, and what is said.
- Select **Harbour** for how fast the clouds sink and rise. How high they stand for each horn is `TIDES` in `scripts/harbour_land.gd`, where the quay, the tower, the bridge, the town and the places where the barge moors (`BERTHS`) are too.
- Select **Barge** for its speed, how it turns, how easily it moors, and the view from the helm.
- The colours of the night and the morning are in `scripts/harbour_air.gd`, one set for each hour.
- The music is four layers that play together, in `sounds/harbour/`: wind instruments from the start, strings with the first horn, harp with the second, brass when the gate opens. Replace the files with others of the same length to change it.
- He has no tools here. Remove `leave_tools()` in `scripts/harbour.gd` to give them back.

## Changing the saw machine

- `scenes/saw_yard.tscn` ("The saw machine" in the menu) is only a yard to try it in; the land is `maps/saw_yard.tscn`.
- The machine is one part, `scenes/saw_machine.tscn`. Put it in any map with flat ground at its own Y = 0, a ledge 4 m high along Z = -4.4, and a stream towards +Z between X = -14 and -8.6, and call `setup(player, rig, hud)`. `finished` tells when a thing is done, and `water` off stops everything.
- How the mouse feels is on the SawMachine node: `Crane Speed`, `Saw Speed` and `Lathe Speed`, and the same for a stick on a pad. `Cutting` and `Saw Lead` are how fast the saw gets through and how hard it may be pushed.
- `scripts/saw_strain.gd` is the one rule for the saw and the lathe: how pushing slows the machine down, and when it stalls (`BRAKE`, `STALLS_AT`, `STUCK`).
- `scripts/saw_machine.gd`: `_run()` is the whole process, step by step in order, and each step is a function under it with its times and its camera (`_shot`). Places are at the top, the building is at the end.
- `scripts/saw_lathe.gd` is the wood that is shaved (`RATE` is how fast), `scripts/saw_booth.gd` Gnorp and his sticks.
- `scripts/saw_shapes.gd` has the shapes, `LOGS`, the kinds of timber, and `GOODS`, what it can make. To add something round, copy an entry. `scripts/saw_panel.gd` is the menu, `scripts/saw_goods.gd` the thing he carries away.
- Tests: `test-tools/saw_machine.gd` with `PLAY=good` or `rough`, `saw_lathe.gd` for the lathe alone.

## Changing the giant tree

- `scenes/giant_tree.tscn` ("The giant tree" in the menu) is the saw machine's yard (`scenes/saw_yard.tscn`), begun up on the bluff. The land is `maps/saw_yard.tscn`.
- The tree is one part, `scripts/giant_tree.gd`, for any map: put it on level ground and call `setup(player, rig, hud, surface)`. `Waters` are the levels of the stream's bed and water, `Courses` the ways logs drift, `Berths` where they gather. `TAPER`, `BUTT`, `LOG` and `LOGS` are the size of trunk and logs, `PULL` how fast it falls.
- `scripts/tree_cutting.gd` is what the mouse does, with its camera and words. How it feels is at the top: `swing_speed`, `aim_speed`, `weakest` and `hardest` (how fast a blow has to be), `good` and `poor` (how near the mark), `bite_front` and `bite_back` (how much each blow takes).
- `scripts/tree_wood.gd` is the wood that is cut: how deep the notch has to be (`NOTCH`) and how much is left when it goes (`HINGE`).
- The logs only gather above the mill so far. The saw machine still takes its own three.
- Tests: `test-tools/giant_tree.gd` (`WAY` is the direction in degrees, `PLAY=good` or `rough`), `giant_tree_leave.gd`, and `giant_tree_pictures.gd`.

## Changing the sawmill

- `scenes/mill.tscn`, `scripts/mill_map.gd`: the test map round it: the weapons, the bolts, the time, and what happens at a defeat.
- `scripts/mill_part.gd`: the whole sawmill as one node that any map on the high basin can add at its origin. `setup()` gives it the dwarf; `progress()` and `restore()` are for saving.
- `scripts/mill_yard.gd`: the place: the bluff, the crane, the logs, the terrace and the saw.
- `scripts/egg_hunt.gd`: the fight. At the top are where the eggs, holes and racks are, and how many spiders there can be at a time.
- `scripts/mill_egg.gd`, `scripts/mill_acid.gd`: how long a green egg waits (`FUSE`), how far it reaches (`SPLASH`) and what it costs (`BURN`).
- `scripts/mill_burrow.gd`: the holes, and the logs that cover them.

## Changing the sawmill fight (the older version)

- `scripts/mill_cluster.gd`: the fight itself, which can be put into any map: how hard it gets with one, two and three nests awake (`ATTACKERS`, `JUMPS`) and how dead nests are rebuilt (`MEND_…`).
- `scenes/sawmill_fight.tscn`, `scripts/sawmill_fight.gd`: the test map round it: the weapons, the time, and what happens when he falls.
- `scripts/mill_nest.gd`: how far a nest reaches, how fast it wakes and how often it hatches (`REACH`, `WAKING`, `PAUSES`, `MOST`), and how fast the big one heals (`FEEDING`).
- `scripts/mill_spider.gd`: the spiders on the walls: how near they come before they jump, and the warning.
- `scripts/sawmill_land.gd`: the place. `HEART` and `EGGS` are where the nests lie, `_sawmill()` the buildings, `BLUFF_RAMPS` and `_ways_in()` the ways in.

## Changing the duel
- The map is `scenes/duel.tscn`. `WAVES` in `scripts/duel.gd` says what comes in each wave and how many small eggs lie about; the last two repeat. N skips to the next wave. The yard is `maps/duel_yard.tscn`, made of the same platforms as the layered maps, so the wall and the ledges can be reshaped in the editor. The markers under `Perches` are where the silk spiders sit.
- The crossbow of the duel is `scripts/rebar_bow.gd` (how long it takes to load), and its bolts `scripts/rebar.gd`. What a bolt does to each spider is `take_bolt()` in `duel_spider.gd`, `brood_spider.gd` and `spiderling.gd`, with `Pinned Time`, `Pin Reach` and `Pin Slant` (how many degrees from straight on it may meet the wall or the ground) under Bolts. The other maps keep the lighter crossbow.
- The four spiders: `scripts/brood_body.gd` is what they look like (size, colours and legs of each at the top), `scripts/spiderling.gd` the small one (`Coil` is how long it draws back before a bite, `Leaps` how often it jumps from afar, `Climbs` how often it goes for a wall, `Clings` how often it holds on to his head), `scripts/brood_spider.gd` the medium one and the soldier, with their sizes in `_own_size()`, the numbers of each in `_ready()`, and how many may attack at once in `ATTACKERS`, and `scripts/silk_spider.gd` the one that shoots web. `Lay Every` and `Lay Time` are for the eggs of the medium ones. What an axe leaves of them is `scripts/carcass.gd`; only the execution blows them apart. The eggs are `scripts/small_egg.gd` (`TOUCH` is how near he gets before they hatch), and where the clusters lie is `_egg_places()` in `duel.gd`.
- Small eggs are `scripts/small_egg.gd` (`TOUCH` is how near he may come), and `scripts/egg_nest.gd` keeps track of where they are.
- The Grudge is `scripts/grudge.gd`: what each kind of blow gives, and how fast it drains. `EXECUTE_REACH` in `duel.gd` is how far he can leap.
- The charged swing on the right button has its settings on **Visual > Axe** under Charged swing: how long he winds up, how far he steps forward, and the reach and angle of the swing. Its timing is `SWEEP_TIMES` in `scripts/axe_swing.gd`, and `scripts/swoosh.gd` draws what it covers. Other maps turn it on with `Sweeps`.
- There are two kinds of attacks. Small spiders bite at once (`take_bite(from, damage, Player.Hit.LIGHT)`): he flashes and jerks but goes on with what he is doing. The large ones wind up first (`heavy` in `scripts/duel_spider.gd`, `Player.Hit.HEAVY`): that throws him back and stops his swing. The settings are on **Player** under Being hit: `Light Gap` between small bites, `Knock Distance`, `Knock Time` and `Steady Time`. How he bends is `_jerk` in `scripts/dwarf_walk.gd`.
- How the medium ones roam is under Roaming in `brood_spider.gd`: `Courage Time` is how long they hesitate, `Behind His Back` how much faster that goes when he looks away. The movements are the first spiders' (`_dither` and `_circle` in `spider.gd`). Their wall crawling is `scripts/wall_walk.gd`; `WALLS` in `duel.gd` turns it off.
- The sawmill and act 1 still use the older spiders, and they work like this:
- The spiders are `scripts/duel_spider.gd`, on top of `scripts/spider.gd`. They have two attacks, with settings under Bite and Charge: the seconds of warning (`Bite Wind Up`, `Charge Wind Up`), how near he must be (`Snap Range`, `Charge Range`), and how long they are stuck afterwards (`Bite Rest`, `Charge Rest`). `Past Him` is how far behind him a charge ends, and `Charges` how often they charge rather than bite. `Throw Speed`, `Tumble Time` and `Dazed Time` are for a blow from behind, `Stagger Time` for when one becomes weak. `AT_ONCE` is how many attack at the same time, `weak_with` how few legs it has when it can be executed.
- The same spiders can live on other maps: `waits` keeps one asleep until he is near, `home` and `leash` hold it to a place, `finds_paths` takes it round walls, and `leg_worth` is the damage that takes a leg.
- Rolling is `scripts/dodge_roll.gd` (`Refill Time`, `Distance`, `Safe Time`, `MOST`) and the execution `scripts/execution.gd` (`Reach`, `Chance` for how long after a hit, `Pause`). A map that wants them adds both to the dwarf, as `scripts/duel.gd` does. Every spider can be executed at half its health there. What they show on the screen is `scripts/duel_hud.gd`.
- The gray one is `scripts/spitter.gd`, its web `scripts/web_shot.gd`, and what web does to the dwarf `scripts/webbing.gd` (`PACE` by layers, `Pinned Time` for the third one).


## Making caves (map_tools/cave_*)
- `maps/cave_test.tscn` is the example (menu: Cave engine test). The root is a **CaveMap**. Everything under it melts together into one hollow with a single skin round it, a moment after something is moved. **Blend** says how softly.
- Every mesh in a cave has the same size of triangle, 1.5 m, as the land maps have. It is `SIZE` in `map_tools/cave_map.gd`. Only small things such as rubble and stalactites are finer. Leave **Spacing** alone unless you want to try something.
- **Wall Tile** and **Floor Tile** on the CaveMap put stone over the paint (stage 2, `map_tools/cave_rock.gdshader`). Without them it is plain, with lines on H.
- The floor of a tunnel is a plain strip of squares that runs into the rock at its sides. It ends at the throat, where the tunnel begins to widen. From there on lies a landing that belongs to what comes after: the drop, the ledge, the room's floor or the mouth. It goes into the walls and shares every point with the strip. `map_tools/cave_floor.gd` does this by itself.
- **CaveTunnel**: drag the points of its curve. **Sizes** is the full width and height at each point, in order, so it can widen into a chamber. **Floor Share** is how low the floor lies. Let it run right through every room it visits.
- A tunnel's **Irregular** settings (stage 2) are 0 from the start, which leaves it as smooth as in stage 1. **Wander** is how many metres it strays from the curve, with stretches and bends of uneven length. **Squeeze** makes it wider, narrower, higher and lower. **Roughness** is how far the rock bulges, with slabs and cracks. **Niches** are hollows in the walls for every 100 metres, **Rubble** the rocks along them (`map_tools/cave_rubble.gd`). **Chance** gives another tunnel along the same curve. It keeps to the curve at its ends, at drops and at ledges, and the rock beside those is calm. `maps/torch_cave.tscn` uses all of them.
- A CaveRoom has **Irregular** settings too: **Uneven** is how many metres its outline strays from an oval, **Roughness**, **Niches** (all the way round), **Rubble** and **Chance** work as in a tunnel, with larger slabs in larger rooms. Walls beside drops, climbs, ledges and brinks stay where they were, and smooth.
- **CaveRoom** has three sections. **Middle** is the height of the upright walls, where he walks, jumps and climbs, and the node is its centre. **Roof** closes over it. The bottom goes by **Kind**: *Floor* is covered with a flat floor at the low end of the middle, *Pit* is cut open and goes straight down **Abyss** metres into the dark, and *Bulge* only makes the room it overlaps larger. **Size** is width and depth from above.
- **CaveDrop**, under a tunnel: a straight wall where it plunges. The node is the middle of the top edge, and its blue arrow points out over the drop. The floors above and below meet its two edges. In a room with a floor it goes down to that floor by itself.
- **CaveLedge**: a cliff that sticks out of a wall, flat on top. The node is the middle of its front edge, and the back and sides go into the rock by themselves. Under a tunnel it reaches back to where the tunnel's floor ends. Turn it the way the tunnel comes out, whatever lies below. **Height** is how far down the rock goes: let it go well into the ground or cliff below. **Foot** is how much of it still sticks out down there (0 runs back into the wall, 1 straight down, above 1 wider). **Roughness** and **Chance** make it uneven. Two that face each other in a tunnel should leave a pit between them (untested).
- Turn **Floor Below** off on a CaveDrop where only a pit or a ledge lies below, and a tunnel begins at the top of it, high up in a wall. A tunnel may also end on a CaveLedge high up in a room with a floor.
- **CaveBrink**, under a CaveRoom with a floor: the edge where that floor breaks off into a pit. Draw it with straight lines, the pit on the far side from the room's middle. It may go all the way round a rock. Let its last lines point into the wall. The rope gets the colour of how far down it is to a CaveRock below.
- **CaveRock**: a rock of its own, such as a pillar out of a pit, a bridge or a rock that hangs from the roof (**Hangs**). The curve is its outline from above and the node is its level. **Sides** says how large it is, as a share of the outline, so many metres further down (or up). **Roughness** and **Chance** make it uneven, and **Top Color** gives the top the colour of a floor, for a lower layer.
- A window between two caves: a CaveTunnel through the rock with **Floored** off. Small CaveRocks in it make stone teeth.
- Let a tunnel stay level through a sharp bend, and rise after it. Otherwise the floor gets a crease on the inside.
- `maps/spider_hall.tscn` (menu: Spider cave, stage 2) uses all of them, with rooms and tunnels in stage 2.
- **CaveFace** is the flat wall and ground outside, with an empty shell of a bluff behind it that has to reach past the whole cave (**Depth**, **Width**), and **CaveOpening** under it is the outline of the mouth. **Funnel** is how many metres it takes to become the tunnel. The hole in the wall is cut to fit the skin, point for point.
- A yellow sign on a tunnel says where its floor is too steep or leaves the hollow. Nothing warns yet when two tunnels come too close and melt together.
- `scripts/cave_land.gd` and `scripts/cave_viewer.gd` put a cave into the game. **Pit Level** on **Land** is how deep he falls before he is put back.

## Torches (test map)
- `scenes/torch_cave.tscn`, in the menu as Torches. The corridor is `maps/torch_cave.tscn`: one CaveTunnel, closed at both ends. Drag its points to change it.
- `scripts/torch_tool.gd` is the torch in his hand: how many he has (**most**), how far he reaches (**arm**), how close two may be (**apart**). `light_range` is how far the one in his hand shines.
- `scripts/torch.gd` is one that has been set out: `reach` is how far it shines, `reach_now()` its flicker. When it is lit it looks around once with rays, so that its light stops at corners. `scripts/torch_shape.gd` is the model.
- `shaders/torch_rock.gdshader` lights the rock: `steps`, `strength`, `dark` (without any light), `near_light` and `far_light`, `in_hand`. Room for 24 torches (`MOST`, there and in `scripts/torch_cave.gd`).
- `scripts/torch_look.gd` and `torch_baker.gd` let the torches light the dwarf. Nothing else in the game uses any of this yet.

## Tools for testing
- F9 on every map opens a box with text to copy: the map, the location (his feet) and what the middle of the view hits, with the name of the object. The numbers are x, y, z in metres as in the editor, y is up. Ctrl+C or **Copy**, then F9 or Esc. The script is `scripts/dev_info.gd`; add lines in `words()`.
- **Quick note** in the same box saves a note with the place it is about. Each map has its own list, kept in `map_notes/` (one `.json` for each map), and **Copy list** copies all of it.
- F10 on every map opens a list of enemies, and the chosen one appears where the middle of the view hits. To add a creature, add a line to `KINDS` at the top of `scripts/dev_spawn.gd`. Both boxes are built on `scripts/dev_page.gd`.

## Changing the feel
- V switches god mode on every map: the dwarf flies and nothing hurts him. `Fly Speed` and `Fly Boost` are on **Player**.
- Open `scenes/player.tscn` for speeds, jump, climbing rhythm, grip and health, and `scenes/camera_rig.tscn` for the camera.
- Values can also be changed while the game runs: Scene dock > Remote.

## The graphics standard
For every new map, model and test map. Newer words from Einar win.
- **No directional light, ever.** No DirectionalLight3D in any map, not even to see the shapes. Even light in maps without textures: ambient light at 1.25 in the environment, as in `scenes/act_1_stage_1.tscn`. `layer_land.gd` puts out a sun that comes along with a copied scene, and says so. `test-tools/no_sun.gd` fails if a map in layers has one, and lists the older maps that still do.
- Light is painted: soft from the whole sky, nooks darker. No bloom, and no strong light on figures.
- Hard pixels of the same size everywhere, 7 cm. Low contrast on rock and water.
- Large walls never get a strong shade or dent on every triangle, or they look like foil. Low walls may (`FACET` and `FACET_TONE` in `map_tools/rock_wall.gd`).
- No faces in the same place, which flicker. Seen from above, every spot shows one surface.
- Shape first, polish last. Paint respects ledges and ramps. Nothing sticks out over climbs.

## Changing the graphics style
- Pick a style under Settings in the menu, or press F4 in the game for the next one. The list `LOOKS` at the top of `scripts/look.gd` holds the numbers of each: height of the picture in pixels, fog, colours, shadows.
- `shaders/retro.gdshader` lights the two console styles, `baked.gdshader` and `scripts/light_baker.gd` make the one with painted light, `storybook.gdshader` and `ink.gdshader` draw the comic one, and `screen.gdshader` is the last step over the whole picture.
- The small rock, snow and wood textures are painted by `scripts/texture_paint.gd`. `Texture Metres` in `scripts/light_baker.gd` sets how large their pixels are.
- Styles marked `hidden` in `LOOKS` are left out of the settings and skipped by F4. `picture` is the name of a picture in `images/looks/`.
- Fog has a start and an end (WorldEnvironment > Fog > Depth Begin and Depth End, in `mountain.tscn` and `mine.tscn`). `fog` in `LOOKS` brings it nearer for one style. Materials with Disable Fog on, such as lantern glass, shine through it.
- Snow and mine dust are the nodes `Snow` and `Dust` (`scripts/motes.gd`): amount, size, drift and the area around the camera they fill.
- The first style in `LOOKS` is the default. A style picked in the game is saved in `user://settings.cfg` and wins over it.

## How the base is hidden
1. **Height fog** (WorldEnvironment > Fog): rock below a set height fades into the fog colour.
2. **Cloud sheets** (Clouds): four flat, drifting planes, solid near the mountain and broken further out.
3. **Taper** (Cliff > Base Taper): the rock pulls inward below the path, so the ledge hides what is under it.

The valley ignores the fog and has its own haze that melts into the sky (`haze` in `LOOKS`), which is why it stays visible while the mountain fades.
Press F1, F2 and F3 in the game to switch each trick off.

## Changing the act 1 concept (small model with every piece once)
- Third map in the model viewer: `scenes/act1_concept.tscn`. It is where the shapes of the ground and the structures are settled before the real map gets them. The art style is decided later.
- `scripts/concept_land.gd` is the ground: `PLATEAUS`, `SLOPES`, `PATHS` and `STREAM` at the top, and at the end of the file where each structure stands (`_structures`).
- `scripts/concept_works.gd` is the structures, one function for each, with its foot at the origin. Change or swap one without touching the others.
- `scripts/concept_builder.gd` has the shapes they are made of: cut stone, squared timber, logs, planks, wheels.

## The showroom (tileset of act 1)
- `scenes/showroom.tscn`, in the menu under Other maps, Now. Every piece in full size, final shape and paint. L shows the names. What is approved here is what maps are built from.
- `images/tiles/*.png` are the textures, 128 pixels for 9 metres, so a pixel is 7 cm on every material. Paint over any of them by hand. `test-tools/paint_tiles.py` made them and writes them anew if it is run.
- `scripts/tile_kit.gd` is the set. `ground()` is the low land and `cliff()` a block of rock with ground on top, both on a grid of 4 x 4 metres. A cliff wall is one uneven mesh. The list `climbs` you give `cliff()` says where areas are cut out of it and pushed in: `at` (X and Z), `wide`, `from` if it does not begin at the foot, and `loose` if it is weak: then `scripts/tile_loose_rock.gd` splits it into stones that come down as on the ledge (`Patience` in `loose_rock.gd`; `SMALL`, `LARGE` and `CRACK` for the stones). `SUNK`, `STEP_IN` and `BARE` at the top are how deep they lie, how wide the step is and how much of the edge above is bare. Trees (`oak`, `birch`, `spruce`), boulders, shelves and water are single pieces; `tuft`, `fern`, `bush` and `flowers` are in `tile_builder.gd`. `scripts/showroom.gd` shows how to use them.
- Everything that someone has built is in `scripts/concept_works.gd`: `kit.works.at(place, turn)` and then the piece, such as `kit.works.great_gate()`. What moves is made as a node of its own with `TileKit.piece()`; the old cable lift (`ski_*`) comes in such parts, with the origin where each turns or hangs. `kit.rock_arch(from, to, high)` is the natural arch.
- The large cliff behind the start (`scripts/big_cliff.gd`) is made in steps, from the largest to the smallest; G switches between versions. The bold base: `crag()` places the shapes by hand. `mass()` is one buttress, slab, shoulder or low rock at the foot (where along the wall, how far out, how much it leans back or out, where its sides end, how high), `cut()` takes a slanting piece off the latest one, `BRINK` is the height of the edge. `_land()` is the rolling ground and `BANK` how high it comes up against the rock. `OUTCROPS` stand by themselves. For carving there is `bite()`, not used now. `scripts/crag.gd` finds every edge between the faces, `scripts/crag_kit.gd` makes the mesh and the light and dark, `scripts/triangles.gd` the triangles. The third version is the same cliff built from boulders: `scripts/boulders.gd` has six of them in `_design()`, each one to three bodies of flat faces in a box of 1 x 1 x 1 metres, and `_stack()` in `big_cliff.gd` puts them in place with `put()` (which one, where its middle is, size, turn, lean forward and to the side). Edges darken by themselves where they meet. The climbable shoulder is made as in the bold base. `calm_far` in `shaders/tile.gdshader` fades the texture of such walls with distance; it is 0 for everything else.
- Tests in `test-tools`: `showroom_walk.gd`, `showroom_climb.gd` (from the foot over the top) and `showroom_overlaps.gd` (faces that lie in the same place and flicker), `big_cliff.gd` (the stages, and a walk along the foot). `STAGE=0`, `1` or `2` picks the version of the large cliff in all of them but the first.
- `scripts/tile_builder.gd` turns any structure of `ConceptWorks` into the painted look: its colours stand for materials. Call `commit()`, wait two physics frames, then `shade()`.
- There is no sun: light comes softly from the whole sky, and nooks are darker (`from_above`, `from_below`, `brightness` in `shaders/tile.gdshader`).

## Food

- `scripts/food.gd`: every food with its four numbers (health, seconds, saturation, share at once), stack sizes and models. A new food is a line there and a model.
- `scripts/nourishment.gd`: the rules. Regeneration never stacks: the highest counts, a lower one waits behind it with the time they share cut away. Saturation drains while somebody plays (not after 15 s without input) and limits eating. An empty stomach does no harm.
- Q selects the last weapon, then cycles weapons in pack order. Z releases a rope or cargo.
- C held lifts the boy, letting go puts him down or throws him to the mark. A new place to throw him: `scripts/boy_target.gd`, `make(...)`.
- F7: every item in the game, beside the pack.
