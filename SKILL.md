---
name: stud-world-builder
description: "Builds Roblox worlds in the low-poly studs look: walls, houses, cliffs, forests, waterfalls, ponds, underwater scenes, night streets and props made of many small 1:1 and 16:9 blocks, shaded inside colour families, with switchable collision, cinematic lighting, light beams, dust and block animation. Use this whenever someone wants a Roblox map, environment, building, diorama or prop that is low-poly, studded, blocky, voxel, toy-brick or 'pixelated 3D', or says their build looks flat, plain, too pixelated or like one big part, or needs curves. Also use it when they share a picture or video and want a blocky world with that mood or palette, when they ask about palettes, sun direction, light shafts, neon, water or atmosphere for a blocky build, or want blocks that assemble, sway or walk, even if they never say 'studs'. Works live in Roblox Studio through its MCP server, or writes .rbxm and .rbxl files without Studio. Not for realistic PBR scenes, 2D pixel art, or Roblox scripting with no visual side."
---

# Stud World Builder

Blocky worlds, film lighting. The shapes stay simple on purpose. Colour, light and air do the realism.

## What makes the look

Keep these six in mind; every step below serves one of them.

1. **Nothing big is one part.** A wall is a stack of small blocks, squares and 16:9 bricks, each sitting a hair in or out. Light needs edges to catch. One 40 x 12 part has four, so it reads as a placeholder under any lighting.
2. **A colour is a family.** Each material has five shades. Neighbouring blocks wander inside the family, and whole areas lean darker or lighter to shade them. A different material is a different family, never a random colour.
3. **Light is half the build.** Low sun from behind and to one side of the camera, warm on lit faces, cool in shade, haze in the sun's colour. At night, a few small lamps decide what the player sees.
4. **Good builds come from references.** Measure the picture instead of remembering its vibe.
5. **Square pieces, round lines.** Nothing but right angles gets boring. Keep the blocks square and bend some of the big lines they make: the path, a bridge, one roof. A few truly smooth things, such as lamp globes, are the accent.
6. **Looks and collision are separate.** Blocks are decoration in front of a dark core. The core is the mortar you see in the seams and the only thing players touch, unless you ask for more.

The code that does this is `scripts/StudKit.luau` (blocks, buildings, ground, plants, props, walkers), `StudCity.luau` (streets, signs, machinery), `StudWater.luau` (falls, ponds, streams, life under the surface), `StudLight.luau` (light presets) and `StudMotion.luau` (client animation). They are long. Learn the calls from `references/kit-api.md` instead of reading the sources, and open a source only to change it. Paths on this page start at this skill's folder.

## Workflow

### 1. Read the reference and write the plan

Look at every image the person gave you. Then measure them, because eyes are bad at proportions of colour:

```
python3 scripts/reference.py sheet picture.jpg --out ref.png
```

It prints the dark/middle/light split, which hues own the picture, and a starter palette. For a video, pull one frame per location and do each. `references/reference-study.md` says how to read the results.

Write the plan in five lines and show it to the person with your first render:

```
Owner hue    mint ground, about half the picture
Answer       coral trees, opposite on the wheel; everything else quiet; lamps are the accent
Values       30 dark / 45 middle / 25 light; the darkest thing is the tree nearest the camera
Silhouette   low house left, tall cliffs right, broken gate where the path ends
Light        golden, sun back-left at 33 degrees, shafts across the path
```

No reference? Ask for one or two pictures, since that is worth more than any description. If they would rather not, write the plan from their words and say what you assumed.

Take structure, palette and light from a reference. Do not rebuild someone's exact map, character, logo or lettering: design your own hero object that does the same job in the frame.

### 2. Pick the route

| You have | Do this |
|---|---|
| Roblox Studio tools (`execute_luau`, `screen_capture`, `open_place`) | Build live. See `references/studio.md` for getting the modules in without pasting them. |
| A shell but no Studio | Build with Lune, look at renders, hand over `.rbxl` and `.rbxm`. Same file, "Without Studio". |
| Neither | Write the build script, and tell the person to drag `assets/StudKit.rbxm` into Studio and run your script in the command bar. |

The build script is the same file in all three, so nothing is wasted if the route changes.

### 3. Block in the big shapes

Start from `examples/first_island.luau`. Fix the camera first and compose for that view, because light direction, silhouette and where detail goes all depend on it. Then ground, main masses and light, with no props yet. Give at least one large line a curve now, usually the path (`references/curves.md`), because it is hard to add later. Take a picture. If the silhouette is dull now, detail will not save it: move and scale the masses until the shape reads at thumbnail size.

### 4. Break it up

Go from large to small: trims (plinth, quoins, cap, frames), then ledges and patches in the ground, then props in groups of two or three with a reason to be there. Put the finest blocks where the player walks and let them get bigger with distance. Leave calm areas; a scene that is busy everywhere has no subject. `references/blocks.md` covers proportions and how to build shapes the kit does not have, `references/layout.md` covers composition.

### 5. Light it as one set

```lua
StudLight.apply("golden", { view = view, key = "back-left", elevation = 33, focus = focus })
```

Presets: `golden`, `noon`, `mist`, `dusk`, `night`, `neon`, `reef`. For a place owned by a single hue, use `StudLight.mood(colour, { depth = 0.4 })` with `StudKit.harmonise`. Everything that glows needs three things: a fixture you can point at, a Neon block, and a real light that colours the blocks beside it, since Neon lights nothing by itself. Then add two or three shafts and one box of dust. `references/light.md` has the fixes for flat, grey, washed out and too dark.

### 6. Give it a little movement

One big slow thing, a few small ones, and still ground. `kit:sway(tree, 0.6, 6)`, `kit:spin(wheel, axis, 9)`, `kit:drift{...}`. All motion runs on the client from one clock, so it costs the server nothing. `references/motion.md` has walkers, trams, stepped stop-motion timing and the block-by-block build-in.

### 7. Look, compare, fix

Do this at least twice. The first render is never the good one.

- **Look** at the hero view, one close-up at player height, and one view from behind.
- **Compare** with the reference: `python3 scripts/reference.py compare picture.jpg render.png --out cmp.png`. It names what is off: too bright, too saturated, wrong hue in charge.
- **Read the report** that `kit:finish()` returns. It lists any big flat part you left behind.
- **Check what is solid.** A `{ "name": "solid", "solid": true }` shot shows only the collision boxes. Every doorway should be open and the path clear.
- **Walk it**, if Studio is connected: play, cross the main path, try every doorway, read the console.
- **Count** parts, lights and colliders against `references/collision-and-performance.md`.

## Starter script

```lua
local RS = game:GetService("ReplicatedStorage")
local StudKit, StudLight = require(RS.StudKit), require(RS.StudLight)
-- require(RS.StudCity)(StudKit)      -- streets, signs, buildings, pipes
-- require(RS.StudWater)(StudKit)     -- waterfalls, ponds, streams, fish

local focus = Vector3.new(0, 9, -2)
local view = CFrame.lookAt(Vector3.new(-30, 31, 66), focus)
local sun = StudLight.sunDirection(view, "back-left", 34)

local kit = StudKit.new({
	parent = workspace, name = "MyPlace", seed = 3, sun = sun,
	palette = { grass = "#5FB893", stone = "#E8DCC0", trim = "#43406B", blossom = "#EE8468" },
})

local ground = kit:terrain({
	cells = { 18, 18 }, cell = 4, step = 2, stones = "rock",
	level = function(x, z) return if z < -14 then 5 else 1 end,
	top = function() return "grass" end,
	side = function(_, _, hi, lo) return if hi - lo > 1 then "cliff" else "dirt" end,
})
kit:wall({
	at = ground.place(-10, -4, 180), width = 24, height = 12, family = "stone",
	quoins = "trim", cap = "trim", plinth = "rock",
	openings = { { x = 0, y = 0, w = 6, h = 9, arch = true, frame = "trim" } },
	shade = function(u, v) return v * 0.25 - 0.15 end,      -- darker toward the ground
})
kit:sway(kit:tree({ at = ground.place(16, 4, 0), height = 17, family = "blossom" }), 0.6, 6)

StudLight.apply("golden", { view = view, key = "back-left", elevation = 34, focus = focus })
StudLight.frame(view, focus, 46)
kit:spawn({ at = ground.place(-2, 24, 0) })
print(kit:finish().text)
```

Conventions: units are studs, a player is about 5 tall, `at` is the bottom centre of the thing, and its front faces -Z of that CFrame. Running a script again replaces the build with the same `name`, so iterate by editing and re-running. Changing `seed` gives a new roll of the dice; moving one object never reshuffles the others.

## Which page to open

| Need | Page |
|---|---|
| Options of any `kit:` call | `references/kit-api.md` |
| Reading a picture or video, writing the plan | `references/reference-study.md` |
| Block sizes, trims, custom shapes | `references/blocks.md` |
| Curved paths, walls, bridges, domes; when a build feels too pixelated | `references/curves.md` |
| Any water: ponds, falls, streams, swimming, under the surface | `references/water.md` |
| Palettes, shading an area, one-hue places | `references/colour.md` |
| Sun, haze, lamps, shafts, night, tuning table | `references/light.md` |
| Composition, paths, dioramas | `references/layout.md` |
| Sway, spin, trams, walkers, assembling builds | `references/motion.md` |
| What players bump into, breakable walls, budgets | `references/collision-and-performance.md` |
| Studio connection, Lune, stud textures, errors | `references/studio.md` |

Finished scenes to learn from. The comment at the top of each says what to notice:

- `examples/first_island.luau`: small and sunny, start here
- `examples/snow_ramen.luau`: one small building at night, with custom pieces
- `examples/moon_garden.luau`: curves, with a winding path, a bridge and a round house
- `examples/koi_falls.luau`: a two-step waterfall into a pond cut open at the front
- `examples/sunken_gate.luau`: a scene entirely under water
- `examples/coral_gorge.luau`: a walk-through place with a mill and a walking machine
- `examples/lantern_quay.luau`: a night diorama with signs, a tram and reflections

## Handing it over

Give the person the build itself (in their open place, or as files), a picture of the hero view, and two or three lines: what the plan was, how many parts, and the one or two values they are most likely to want to change, such as the sun height or the palette hex codes. For someone on a phone or away from Studio, the interactive preview page says more than any picture (`references/studio.md`, "Pictures"). Say plainly what you could not check. The offline preview is close, but it is not Roblox: if nobody has opened the build in Studio yet, tell them so.
