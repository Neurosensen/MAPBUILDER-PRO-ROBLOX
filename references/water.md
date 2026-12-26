# Water

One flat blue see-through part is what makes water look fake. Real and painted water are both read from four clues, so build those instead:

| Clue | How it is built |
|---|---|
| **Depth** | the floor gets darker and greener the deeper it lies. That is paint on solid blocks, not transparency |
| **A surface** | one thin see-through layer, with a few pale dashes all lying the same way |
| **Broken edges** | pale, gappy lines where water meets a bank, a post or a rock |
| **Movement in steps** | 8 to 12 poses a second. Pixel-art waterfalls loop in three or four frames, and that slight stutter is the charm |

Keep near-white for places where water *breaks*: streaks, foam, shorelines, rings. If the whole surface sparkles, nothing does.

Load it once: `require(game.ReplicatedStorage.StudWater)(StudKit)`.

**Contents:** [Ponds and lakes](#ponds-and-lakes) · [Waterfalls](#waterfalls) · [Streams](#streams) · [Seeing inside](#seeing-inside) · [Being inside](#being-inside) · [Swimming](#swimming) · [Life](#life) · [Colour](#colour) · [Cost](#cost) · [When it looks wrong](#when-it-looks-wrong)

## Ponds and lakes

Shape the ground first, in steps going down, then fill it:

```lua
local ground = kit:terrain({
	cells = { 16, 14 }, cell = 4, step = 2, stones = "rock",
	level = function(x, z)
		local r = math.sqrt(x * x + z * z)
		return if r < 9 then -3 elseif r < 14 then -2 elseif r < 19 then -1 else 1
	end,
	top = function(_, _, level) return if level < 0 then "sand" else "grass" end,
})
kit:water({ ground = ground, y = 1.1 })
```

- Set `y` a little **below** the bank, about half a step. Water level with the grass looks like a floor.
- Give the floor three or four depths. The steps are what you see through the surface.
- `murk` is the depth where the floor nearly disappears: 6 for a swamp, 10 for a pond, 20 for a clear lagoon.
- `clear` is how see-through the surface is: 0.3 for a dull day, 0.45 normal, 0.65 for shallows over stones.
- `web` is the net of light on shallow floors. Sunny shallow places want it (0.7); shade, night and deep water do not (0).
- Two pools at different heights need two calls, each with `where`.
- Put things in it: a few boulders, a jetty, lilies near the edge. Each one that breaks the surface gets `kit:waterline`.

No terrain, only a basin or fountain: `kit:water({ at = surfaceCFrame, width = 12, length = 8, deep = 3 })`.

## Waterfalls

```lua
local fall, landing = kit:waterfall({
	at = CFrame.new(0, 15.3, -14) * CFrame.Angles(0, math.pi, 0),   -- the edge, at the upper water height, -Z pointing out
	width = 9, rocks = "rock",
	steps = { { drop = 6, throw = 1.5, ledge = 4 }, { drop = 8 } },
})
```

What makes it read as falling water:

- **It curves over the lip** and speeds up on the way down. Blocks are spaced evenly in *time*, so they bunch at the top and stretch at the bottom.
- **Columns keep their tone.** Streaks run from top to bottom. Random colours would look like static.
- **A darker still sheet** sits behind the moving blocks. Without it there is nothing to see them against.
- **The foot is the brightest part**: churning foam, drops flying in arcs, rings spreading, a little mist.
- **Two short drops beat one long one.** A ledge in the middle gives a second line of foam. Above 20 studs, always break it.

Feed it from somewhere: a channel one step lower than the cliff top, filled with its own `kit:water`. Squeeze it between boulders, slightly narrower than the pool below. And let it land in water at least two levels deep.

Bigger falls are slower. Use `speed = 0.7` past 25 studs and `block = 1` or more.

## Streams

```lua
kit:stream({ points = { Vector3.new(-20, 4, 0), Vector3.new(-8, 4, 5), Vector3.new(4, 1.5, 2), Vector3.new(18, 1.5, 8) }, width = 5, speed = 5 })
```

It follows any curve, with dashes riding downstream and stones along both banks. Let the points drop between two bends to get rapids. Hide both ends: under a bridge, behind a rock, or into a pool.

## Seeing inside

`cut = true` closes the open sides of a pool with tinted panes, so the ground is sliced and you look into the water from the side. This is the strongest picture you can make with water, and it is made for dioramas. Put the good things within two cells of the cut: weed, a fish, bubbles, the slope of the floor.

From above, contrast is lost with every stud of depth. Put bright fish in the top two studs and dark ones lower.

## Being inside

`kit:water` marks its volume. When a player's camera goes under, their own screen takes the water's colour, blurs a touch and loses its far end; when they come up it all returns. `murk` decides how far they see. `kit:dive` marks a volume by hand.

For a scene that stays under water:

```lua
kit:water({ ground = ground, y = 32, murk = 60, lit = true, shore = false })   -- lit: a surface that glows from below
StudLight.apply("reef", { view = view, key = "back-left", focus = focus })
```

- **Distance takes colour first, then shape.** Keep red, pink and orange close to the camera. Ten studs back everything is blue-green.
- **Light comes only from above**, in shafts, with the light net moving on the floor.
- **Slow everything down** and let it rise: weed sways over 4 or 5 seconds, bubbles climb, fish circle. Nothing falls.
- One warm light where none should be, such as a lamp still burning in a ruin, gives the place its story.

`examples/sunken_gate.luau` is a full scene.

## Swimming

Blocks cannot be swum in. Roblox characters only swim in **Terrain** water. With `swim = true` the kit fills the same space with real Terrain water and makes that clear and still, so players swim while they see only blocks.

- It changes the water settings of the **whole place** (`WaterTransparency`, `WaterReflectance`, `WaterWaveSize`). Leave it off if the place has Terrain water of its own that should stay visible.
- It overwrites Terrain inside the pool's volume.
- Before moving or deleting such a pool, drain it: `StudKit.fillWater(build, true)`.
- Terrain works in 4-stud steps, so the level players float at can be off by a stud or so. Check it in a playtest.
- Files made without Studio cannot hold Terrain. The builder prints one line to run in Studio after opening them.

Ankle-deep water needs none of this.

## Life

| | |
|---|---|
| `kit:fish` | two or three, different depths and speeds, each on its own loop. A shoal is the same loop with small offsets and `start` staggered by 0.03 |
| `kit:lily` | near edges and in odd numbers, one in three with a flower |
| `kit:weed` | in clumps on the slope, never touching the surface |
| `kit:bubbles` | one stream per view, from something: a rock, a chest, a diver |
| `kit:coral` | two colours, close to the camera |
| `kit:ripples` | under a drip, a fishing line, a bird |

## Colour

- Water borrows from what is around it. Take the owner hue of the place, shift it a little toward blue-green, and keep saturation near .40. Pure cyan looks like a swimming pool.
- `water` is the shallow colour, `deep` what it sinks into, `foam` the breaking edge, `sand` or another `bed` the floor.
- Tint `foam` slightly toward the light: cream at sunset, pale blue at night.

| Place | water | deep |
|---|---|---|
| Shaded garden pond | `#6DB5A6` | `#23585C` |
| Lagoon | `#58C4CC` | `#1F6E8C` |
| Swamp | `#7C9A5C` | `#33452F` |
| Night canal | `#2F5C74` | `#142838` |
| Lava, honey, acid | same calls, other palette; `foam` a hot pale tone, `speed = 0.4` | |

## Cost

Every moving block is moved on each player's device, up to 12 times a second and not at all when far away. A 9-wide double fall is about 330 moving blocks, a pond of 40 x 40 studs about 200.

- One large fall per view. Others in the distance: `foam = false, spray = false, ripples = false`, `block = 1.4`.
- See-through layers: one surface. Never stack a second one for "depth", the painted floor does that job.
- Large lakes: `cell` 6 or 8 on the terrain, `glints = 0.2`, and `web = 0` away from the shore.
- Water has no collision. Players stand on the floor below it.

## When it looks wrong

| You see | Do |
|---|---|
| A sheet of blue plastic | floor has one depth. Add steps, lower `murk`, or raise `clear` |
| Too busy, sparkling | `glints = 0.2`, `web = 0.4`, fewer rings |
| Bright steps glowing through deep water | they were built after the water. Call `kit:water` after the ground, or darken their family |
| The fall looks like curtains | more columns (smaller `block`), and check that a darker rock wall is behind it |
| The fall stops at the pool with a hard line | foam is off or too small, or it lands on ground instead of water |
| Water looks fast and nervous | `speed` down, and never more than 12 steps a second |
| Nothing moves | movement only runs in a playtest |
| The water stays behind when you move it | move the whole model (Waterfall, Stream), not single parts. Stop the playtest first |
| Everyone sinks | that is `swim`, see above |
