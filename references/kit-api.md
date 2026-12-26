# Kit API

Every call, with defaults. Shared rules first:

- Units are studs. `at` is a CFrame at the **bottom centre** of the thing (exceptions are marked). The front faces -Z of `at`.
- `family` is always the name of a palette family, never a colour.
- Most calls take `name`, and `seed` to re-roll just that object. Without a seed the roll comes from the position.
- Builders return the Model unless noted. Everything lands in one Folder, `kit.root`.

**Contents:** [Setup](#setup) · [Colour](#colour) · [Blocks](#blocks) · [Walls and openings](#walls-and-openings) · [Buildings](#buildings) · [Curves](#curves) · [Ground](#ground) · [Plants and rocks](#plants-and-rocks) · [Props](#props) · [Light and air](#light-and-air) · [Motion](#motion) · [Walkers](#walkers) · [Finish](#finish) · [StudCity](#studcity) · [StudWater](#studwater) · [StudLight](#studlight) · [StudMotion](#studmotion)

## Setup

```lua
local RS = game:GetService("ReplicatedStorage")
local StudKit = require(RS.StudKit)
require(RS.StudCity)(StudKit)          -- optional; adds the city calls
require(RS.StudWater)(StudKit)         -- optional; adds the water calls
local StudLight = require(RS.StudLight)
```

`StudKit.new(o)` returns a kit.

| Option | Default | Meaning |
|---|---|---|
| `parent` | required | usually `workspace` |
| `name` | `"StudBuild"` | folder name; an older build with this name is replaced |
| `seed` | `1` | any integer |
| `palette` | defaults | `{ family = "#hex" or Color3 or { five Color3 } }`, merged over the default palette |
| `studs` | `"classic"` | `"classic"` studs surfaces, `"none"`, or the name of a MaterialVariant |
| `sun` | up-left | Vector3 toward the sun; pre-shades round things. Use `StudLight.sunDirection` |
| `collision` | `"core"` | default for walls and towers: `"core"`, `"blocks"`, `"none"` |

Default families: `grass dirt rock cliff sand stone wood trunk leaf blossom roof trim metal cloth accent water lamp cloud glass road cyan pink`. Add your own names freely.

## Colour

| Call | Does |
|---|---|
| `StudKit.ramp(color3, strength = 1)` | the five shades made from one colour |
| `StudKit.harmonise(palette, owner, amount, keep)` | pulls every family toward the owner hue. `amount` 0.3 ties together, 0.6 one-hue place. `keep` lists families left alone |
| `kit:family(name)` | the five Color3s: 1 deep, 2 shade, 3 base, 4 light, 5 glint |
| `kit:shade(name, t, rng, spread = 0.34)` | one shade; `t` 0 dark to 1 light, 0.5 is base, `spread` is how far it may wander |

## Blocks

`kit:block(parent, size, cframe, color, opts)` makes one part. Here the CFrame is the **centre**.

| Option | Default | |
|---|---|---|
| `studs` | none | `"top"`, `"all"`, or a list such as `{ "top", "front" }` |
| `collide` | `false` | also turns on raycasts for the part |
| `shape` | block | `"Wedge"`, `"CornerWedge"`, `"Cylinder"` (lies along X), `"Ball"` |
| `material`, `transparency`, `shadow`, `name` | | `shadow = false` for glows and tiny bits |
| `plain` | `false` | says "this one is meant to be big and flat", so the report skips it |

| Helper | Does |
|---|---|
| `kit:model(name, pivot, parent)` | an empty Model whose pivot is set, for things that will move |
| `kit:group(name, pivot, function(model) ... end)` | everything built inside goes under one Model |
| `StudKit.layCourse(rng, a, b, height, wideChance, below)` | fills `a..b` with square and 16:9 pieces; returns `{ { x0, x1 }, ... }` |
| `kit:rngFor(kind, at, seed)` | a seeded generator: `:next()`, `:range(a, b)`, `:int(a, b)`, `:pick(list)`, `:chance(p)` |
| `StudKit.WIDE` | 16 / 9 |

## Walls and openings

```lua
kit:wall({
	at, width, height, depth = 2, family = "stone",
	brick = 1.5,        -- course height; every block is 1:1 or 16:9 of this
	wide = 0.6,         -- share of 16:9 blocks
	relief = 0.18,      -- how far blocks step in and out
	gap = 0.06,         -- seam width
	spread = 0.34,      -- colour wander inside the family
	shade = function(u, v, x, y) return 0 end,   -- -0.5 darker .. 0.5 lighter; u and v run 0..1
	quoins, plinth, cap,   -- family names for corner blocks, base row, top trim
	capHeight,          -- default 0.6 of a course
	gable = 0,          -- triangular top, for house ends
	top = function(x) return height end,         -- ragged or stepped top, for ruins
	collision = kit default, core = true,
	openings = { ... },
})
```

An opening: `{ x, y = 0, w, h, arch, frame, fill, door = "wood", glow = "lamp" }`. `x` is measured from the wall's centre; seen from the front, positive x is on your **left**. `y` and `h` snap to whole courses. `arch = true` gives a stepped arch with a ring of arch stones. `frame` is a family name for jambs, lintel or arch stones, and sill. `fill` is `"door"`, `"glow"`, `"glass"`, `"dark"`, or nothing for a hole you can walk through. Filled openings collide.

A person needs about 4 x 7. A generous archway is 6 x 9.

## Buildings

| Call | Options |
|---|---|
| `kit:house{}` | `at` (foot of the front wall), `width`, `depth`, `height`, `rise = 8`, `family = "stone"`, `trim`, `roof`, `quoins`, `plinth`, `brick`, `spread`, `collision`, `thick = 2`, `floor = "wood"` or `false`, and `front`, `back`, `left`, `right` = lists of openings. Returns the model **and** the CFrame at the middle of the wall tops, for a chimney |
| `kit:roof{}` | `at` (middle of the wall tops), `length`, `span`, `rise`, `family = "roof"`, `trim = "trim"`, `overhang = 1.2`, `shingle = 1.5`, `wide`. The ridge runs along X |
| `kit:tower{}` | `at`, `radius`, `height`, `family`, `brick`, `taper = 1` (top radius ratio), `thick = 1.2`, `bands = { { from, to, family } }`, `cap`, `core`, `collision` |
| `kit:stairs{}` | `at`, `width`, `steps`, `rise = 1`, `run = 1.6`, `family`. Climbs toward -Z |

## Curves

`local c = StudKit.curve({ Vector3, ... }, closed)` is a smooth line through the points. `c.length`, `c.radius` (tightest bend), `c.at(s)` a CFrame `s` studs along it (-Z onward, +X right), `c.every(gap)` a list of evenly spaced CFrames. `StudKit.arc(centre, radius, fromDegrees, toDegrees)` returns points on a circle; 0 is +X, 90 is +Z.

The first two calls take either `curve = c` or `points = { ... }, closed`.

| Call | Options |
|---|---|
| `kit:ribbon{}` | `width = 8`, `family = "road"`, `slab = 2`, `thick = 0.6`, `trim` (kerb family), `worn = 0`, `wide`, `spread`, `studs`, `collision`. Paths, rivers, ramps; follows the height of the points |
| `kit:curvedWall{}` | `height`, `depth = 2`, `family = "stone"`, `brick = 1.5`, `wide`, `relief`, `spread`, `shade = function(u, v, s, y)`, `top = function(s)`, `plinth`, `cap`, `collision`. Points are the foot of its middle. No openings |
| `kit:bridge{}` | `from`, `to` (Vector3), `rise` (an eighth of the length), `width = 7`, `family = "wood"`, `side = "stone"` or `false`, `rail = true`, `trim`, `collision` |
| `kit:dome{}` | `at`, `radius`, `height = radius`, `style = "dome"`, `"cone"` or `"onion"`, `family = "roof"`, `brick = 1.5`, `spread`, `tip = "trim"` or `false`, `collision` |

## Ground

```lua
local ground = kit:terrain({
	at = CFrame.new(),           -- centre of the grid, at level 0
	cells = { nx, nz }, cell = 4, step = 2,
	level = function(x, z) return 1 end,             -- whole levels; nil = no ground here
	top = function(x, z, level) return "grass" end,  -- family of the surface
	side = function(x, z, hi, lo) return "dirt" end, -- family of an exposed side
	stones = "rock", patches = 0.05, ledges = 0.14, vines = "leaf",
	border = false,              -- true finishes the outer edge: islands
	base,                        -- lowest level the cores reach down to
	sideBrick, maxRun = 8, keepClear = function(x, z) return false end,
})
```

`x, z` are measured from the grid's centre. Returns a table: `ground.place(x, z, yaw)` is a CFrame standing on the surface, `ground.height(x, z)` in studs, `ground.level(x, z)`, `ground.model`, `ground.size`. Flat areas are merged into large parts, so a big field stays cheap; the detail goes on the edges.

| Call | Options |
|---|---|
| `kit:scatter{}` | `ground`, `count`, `gap = 4`, `where = function(x, z, level)`, `place = function(cf, rng, i)`, `seed` |
| `kit:steppingStones{}` | `points = { Vector3, ... }` on the surface, `family`, `foot`, `spacing = 5`, `width = 4` |

## Plants and rocks

| Call | Options |
|---|---|
| `kit:tree{}` | `at`, `height = 14`, `crown = 5.5`, `style = "cloud"`, `"pine"` or `"palm"`, `family = "leaf"`, `trunk = "trunk"`, `lumps = 3`, `girth`, `detail = 1` (0.5 for mid distance, 0.3 for far) |
| `kit:bush{}` | `at`, `size = 2`, `family`, `block = 1.1` |
| `kit:tuft{}`, `kit:flower{}` | `at`, `size = 1.6`, `family`; tuft `blades = 4`; flower `stem = "grass"` |
| `kit:rock{}` | `at`, `size = 4`, `layers = 3`, `family = "rock"` |
| `kit:cloud{}` | `at`, `size = 40`, `slabs = 6`. High, wide and few |
| `kit:foliage(model, centre, radius, family, blockSize, rng, inside)` | a leafy lump around a CFrame, for hedges and odd crowns; `radius` is a Vector3 |

## Props

| Call | Options |
|---|---|
| `kit:crate{}` | `at`, `size = 3`, `family = "wood"` |
| `kit:barrel{}` | `at`, `height = 3.6`, `family`, `hoop = "metal"` |
| `kit:pot{}` | `at`, `size = 2.4`, `family = "cloth"`, `band` (family) |
| `kit:sacks{}` | `at`, `family = "stone"` |
| `kit:lantern{}` | `at`, `style = "stand"`, `"post"` or `"hang"` (`at` is the hook), `height = 7`, `family = "trim"`, `range = 18`, `brightness = 1.6`, `light = true` |
| `kit:signpost{}` | `at`, `height = 8`, `family = "wood"`, `tags = { families }`, one board per tag |
| `kit:fence{}` | `from`, `to` (Vector3), `height = 3`, `post = 4`, `family`. Has one hidden collider |
| `kit:stall{}` | `at`, `width = 8`, `cloth`, `alt`, `goods = { families }` |
| `kit:rivets(parent, cframe, length, spacing, family, size = 0.3)` | a row of small blocks along X; the cheapest way to add scale |
| `kit:spawn{}` | `at`. Invisible place where players appear |

## Light and air

| Call | Options |
|---|---|
| `kit:light(part, o)` | `kind = "point"`, `"spot"` or `"surface"`, `family = "lamp"` or `color`, `brightness = 1.5`, `range = 16`, `angle = 100`, `face = "front"`, `shadows = false` |
| `kit:shaft{}` | `to` (Vector3), `from` (default: up toward the kit's sun), `length = 45`, `width = 6`, `spread = 1.5`, `strength = 0.16`, `color` |
| `kit:motes{}` | `at` (centre), `size` (Vector3), `rate = 6`, `color` |
| `kit:drift{}` | `at` (centre), `size`, `count = 30`, `family = "leaf"`, `block = 0.45`, `wind = Vector3`. Real little blocks, spawned on each client |

## Motion

These only mark a model; StudMotion plays them on each client. The model turns about its pivot, so create it with `kit:model(name, pivot)`.

| Call | |
|---|---|
| `kit:spin(model, axis = Z, secondsPerTurn = 8)` | wheels, fans |
| `kit:sway(model, degrees = 4, period = 4, axis = Z)` | trees, signs, cargo |
| `kit:bob(model, studs = 0.4, period = 4)` | boats, floating things |
| `kit:shuttle(model, distance = 60, seconds = 10, pause = 0)` | runs along its pivot's -Z, then starts over: trams, lifts |
| `kit:flicker(model)` | its Neon parts and lights stutter now and then |
| `kit:steps(model, perSecond = 12)` | holds each pose for a beat, like stop-motion |

A mover inside a mover rides along: a tree with `sway` in the body of a walker sways on top of the walk. Set `model:SetAttribute("Phase", n)` to choose where it starts.

## Walkers

```lua
kit:walker({
	at,                                  -- on the ground, facing -Z
	hip = 7, spread = 1.3, girth = 1.6, knee = "out",      -- "out", "front", "back"
	legs = { { x = 3, z = -3 }, { x = -3, z = -3 }, { x = 3, z = 3 }, { x = -3, z = 3 } },
	frame = "trim", plate = "roof", joint = "stone",
	speed = 5, cycle = 1.7, lift, steps,
	path = { Vector3, ... },             -- closed loop of 3 or more points; nil walks straight on
	body = function(kit, model, cf) end, -- build the body around cf, its base
})
```

2 to 6 legs. The path runs at the height you give it and does not feel for the ground, so keep it on one level.

## Finish

`kit:finish({ leave = { model, ... }, regions = 64 })` goes last; both options can be left out. It

- turns on the engine's automatic level of detail for still models, and first gathers small props into one model per 64-stud square, named `Props x, z` (`regions = false` leaves them where they are)
- makes movers stream in whole
- returns the report: `text`, `parts`, `colliders`, `lights`, `plain` (how many big flat parts are left)

Name a model in `leave` if a script will assemble, break or change it while the game runs. `kit:report()` gives the report alone.

## StudCity

For things on walls, `at` is the point on the wall, facing out. Pieces made of one material also take `family`.

| Call | Options |
|---|---|
| `kit:building{}` | `at` (foot of the front), `width`, `depth = 14`, `floors = 3`, `ground = 9`, `floor = 7`, `family`, `trim`, `brick`, `spread`, `quoins`, `front = { "shop", "door", "window", "shutter" }` left to right as you face it, `upper = { "window", "vent", "air", "louvre", "blank" }` picked per bay, `lit = 0.25`, `glow = { families }`, `shop = "cyan"`, `shopLight = 2.6`, `shopShadows`, `door`, `pipes = 2`, `sides = true`, `roof = true` |
| `kit:sign{}` | `at` (centre), `text`, `pixel = 0.45`, `family = "cyan"`, `style = "letters"`, `"panel"` or `"blade"`, `frame`, `range = 16`, `brightness = 2`, `light`, `flicker` |
| `kit:pixelText{}` | `at` (centre), `text`, `pixel = 0.4`, `family`, `glow = true`, `depth = 0.3`, `stack`. Letters, digits and `- . ! ? : +`. Returns model, width, height |
| `kit:pipe{}` | `points = { Vector3 }` in world space, `radius = 0.35`, `family = "metal"` |
| `kit:vent{}` | `at`, `size = 4`, `round = true` |
| `kit:airUnit{}` | `at`, `size = 2.6` |
| `kit:ladder{}` | `at`, `height = 10`. Looks only; use a TrussPart if players should climb |
| `kit:antenna{}` | `at`, `height = 8`, `family` of the beacon |
| `kit:lattice{}` | `at`, `width = 6`, `depth = 6`, `height = 24`, `bay = 6`, `decks` (a deck every n bays) |
| `kit:track{}` | `from`, `to`, `height = 0`, `span = 20`. With a height it stands on girders and pillars |
| `kit:slab{}` | `at` (middle of the **top**), `width`, `depth`, `thick = 4`, `well = 0`, `core`, `family = "trim"`. The base of a diorama |
| `kit:paving{}` | `at` (middle of the **top**), `width`, `depth`, `tile = 3`, `family = "road"`, `spread`, `worn`, `studs` |
| `kit:crosswalk{}` | `at`, `length = 6`, `stripes = 6` |
| `kit:streetlight{}` | `at`, `height = 11`, `reach = 3`, `family = "lamp"`, `angle`, `brightness = 3`, `cone`, `haze`, `shadows` |
| `kit:barrier{}` | `at`, `width = 6`, `lamp` |
| `kit:cable{}` | `from`, `to`, `sag = 2`, `bulbs = 0`, `family`, `segments` |
| `kit:vending{}` | `at`, `family = "cloth"`, `glow = "cyan"` |
| `kit:steam{}` | `at`, `size = 1`, `opacity = 0.12`, `rise = 2.5`, `color` |
| `kit:mirror{}` | `y` (water level), `depth = 24`, `dim = 0.45`, `within = { x0, x1, z0, z1 }`. Upside-down copies of glowing blocks. Call it last; it needs see-through water with nothing solid under it, and a `well` on the slab |

## StudWater

Adds the families `foam deep weed pad koi coral`. For anything on water, `at` is on the surface. How to use these well: `water.md`.

| Call | Options |
|---|---|
| `kit:water{}` | `ground`, `y`, `where = function(x, z)`, or `at` (middle of the surface), `width`, `length`, `deep = 5`. Then `family = "water"`, `bed = "sand"`, `clear = 0.45`, `murk = 9`, `shore = true`, `web = 0.7`, `glints = 0.5`, `cut = false`, `lit = false`, `swim = false` |
| `kit:waterfall{}` | `at` (the edge, -Z pointing out), `width = 8`, `drop = 14`, `throw`, or `steps = { { drop, throw, ledge }, ... }`, `rocks` (family; builds the cliff behind it), `shoulder = 3`, `speed = 1`, `block = 0.65`, `lead = 2.4`, `fps = 10`, `foam`, `spray`, `mist`, `ripples`. Returns the model and the CFrame where it lands |
| `kit:stream{}` | `points` or `curve` (on the surface), `width = 5`, `speed = 5`, `banks = "rock"` or `false`, `family` |
| `kit:foam{}` | `at`, `width = 6`, `reach`, `size = 1`, `count`. Spreads toward -Z |
| `kit:spray{}` | `at`, `width = 4`, `height = 2`, `count` |
| `kit:ripples{}` | `at`, `radius = 5`, `from = 0.6`, `rings = 3`, `period = 3.2`, `half` |
| `kit:waterline{}` | `at`, `size = 1`: the pale ring round a post or rock |
| `kit:pier{}` | `points` or `curve` (top of the deck), `width = 5`, `water` (surface height), `bottom`, `gap = 7`, `family = "wood"` |
| `kit:lily{}` | `at`, `size = 2.2`, `flower` (family) |
| `kit:fish{}` | `path` (closed loop, 3 or more points), `length = 2.6`, `family = "koi"`, `patch = "foam"`, `speed = 2.6`, `start` 0 to 1 |
| `kit:weed{}` | `at` (floor), `height = 5`, `blades = 4` |
| `kit:bubbles{}` | `at` (floor), `height`, `count = 10`, `spread = 1.2`, `speed = 2.4` |
| `kit:coral{}` | `at` (floor), `size = 3` |
| `kit:dive{}` | `at` (centre), `size`, `murk`, `family`: marks a volume as under water |
| `StudKit.fillWater(build, drain)` | puts Terrain water into pools made with `swim = true`, or drains it |

## StudLight

| Call | |
|---|---|
| `StudLight.apply(preset, o)` | preset name, or a table from `mood`. Options: `view`, `key`, `elevation`, `focus`, `miniature`, `set`. Returns the sun direction and how many degrees the engine's sun missed it by |
| `StudLight.mood(colour, { depth = 0.4, elevation })` | a whole light set from one hue; depth 0 is bright haze, 1 is nearly black |
| `StudLight.sunDirection(view, key = "back-left", elevation = 28)` | the Vector3 to give `StudKit.new` |
| `StudLight.frame(view, focus, fov = 50)` | puts the camera on the shot |

`key` is `back`, `back-left`, `left`, `front-left`, `front`, and the same on the right, or degrees clockwise from where the camera looks. `set` overrides single values by property name: `set = { Density = 0.25, Contrast = 0.1 }`.

## StudMotion

Client only. `StudMotion.start({ range = 320 })` plays everything marked; movers farther away than `range` rest. `StudMotion.assemble(model, { from, speed = 40, drop = 14, each = 0.5 })` flies a finished model together block by block and yields until done.
