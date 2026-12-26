# Stud World Builder

A skill that teaches Claude to build Roblox worlds in the low-poly studs look: chunky places made of many small blocks, shaded in colour families, and lit like a film.

![Sunny gorge made of small blocks, with a mill, a walking flowerpot and coral trees](assets/preview-day.jpg)

![Night diorama with neon signs, a food stall, a canal and a tram](assets/preview-night.jpg)

## The idea

Most blocky builds look flat because a wall is one big part. Here a wall is a stack of small blocks, squares and 16:9 bricks, with a dark core behind them. The blocks catch the light. The core is what players bump into, so the detail costs physics nothing.

![Four steps: one big part, small blocks, shades with trim and a door, and the simple shape players collide with](assets/preview-walls.jpg)

In a whole scene that looks like this. Left is what players see, right is what they can bump into: of 9,041 parts, 1,055 are solid, and those are plain boxes. One setting makes every block solid instead, for walls that should break apart.

![The gorge twice: finished, and as plain collision boxes](assets/preview-collision.jpg)

Colour works in families of five shades. Shade an area inside the family, switch family for a new material, or pull a whole palette toward one hue. The build below is the same three times; only the palette and the light changed.

![The same scene in coral, amber and teal](assets/preview-moods.jpg)

Square pieces, round lines. A world with only right angles gets boring, so paths, walls, bridges and roofs can bend while the blocks stay blocks.

![A dusk garden with a winding path, an arched bridge and a round house](assets/preview-curves.jpg)

Water is built from the clues that make it read as water: a floor painted darker with depth, one thin surface, pale broken edges, and movement in small steps.

![A two-step waterfall into a pond with koi, cut open at the front](assets/preview-water.jpg)

![A broken gate under water, with light shafts, weed and an orange shoal](assets/preview-underwater.jpg)

## What it can make

- Walls, arches, houses, roofs, towers, ruins, stairs
- Water: waterfalls, ponds, streams, foam, fish, swimmable pools, and a view that changes when you dive
- Curves: winding paths, curved walls, arched bridges, domes and onion roofs
- Cliffs, terraces, floating islands, paths, water, trees, rocks, clouds
- Night streets: shops, signs with block letters, pipes, tram lines, street lamps, reflections
- Light set for one camera view: sun, haze, glow and colour grade together, plus beams, dust and drifting leaves
- Movement on each player's device: swaying trees, wheels, trams, walking machines, and builds that assemble themselves block by block
- A palette and a colour plan measured from any reference picture, and a comparison of your render with it

![A small sunny island and a snowy ramen shop at night](assets/preview-small.jpg)

## Install

**Claude Code**

```
git clone https://github.com/Neurosensen/MAPBUILDER-PRO-ROBLOX ~/.claude/skills/stud-world-builder
```

**Claude app:** on this page choose **Code**, then **Download ZIP**, and add that ZIP where you manage your skills. Current steps: [Use skills in Claude](https://support.claude.com/en/articles/12512180-use-skills-in-claude).

**To build straight into an open place**, switch on Studio's own MCP server and connect your client: [Studio MCP guide](https://create.roblox.com/docs/studio/mcp).

Then ask for something, with a picture if you have one:

> Build a harbour village at sunset in the low-poly studs style. Match the colours of this picture. Players should be able to walk into the tavern.

> My castle wall looks flat. Rebuild it from small blocks with darker corners and a broken top.

> Night alley, teal and amber, one pink sign. Make the food stall put itself together block by block.

## Use it without Claude

The kit is five plain Luau modules. Drag `assets/StudKit.rbxm` into Studio, move the modules to `ReplicatedStorage` and the LocalScript to `StarterPlayerScripts`, then paste a file from `examples/` into the command bar. Or open `assets/starter.rbxl`, which has everything in place.

```lua
local StudKit = require(game.ReplicatedStorage.StudKit)
local kit = StudKit.new({ parent = workspace, name = "Test", seed = 1, palette = { stone = "#D9A878" } })
kit:wall({
	at = CFrame.new(0, 0, 0), width = 24, height = 12, quoins = "trim", cap = "trim",
	openings = { { x = 0, y = 0, w = 6, h = 9, arch = true, frame = "trim" } },
})
print(kit:finish().text)
```

Every call is listed in [`references/kit-api.md`](references/kit-api.md).

## What is inside

```
SKILL.md            the workflow Claude follows
references/         one page each: references, blocks, curves, water, colour, light, layout, motion, collision, API, Studio
scripts/            StudKit, StudCity, StudWater, StudLight, StudMotion (Luau), reference.py, stud textures
scripts/preview/    build and look at a scene without Studio
examples/           seven finished scenes
assets/             ready-made Studio files, stud textures, pictures
```

Needs: Python with Pillow and numpy for `reference.py`. [Lune](https://lune-org.github.io/docs) only for building without Studio, and Node with Chrome only for screenshots of that. The preview page loads [three.js](https://threejs.org) from a CDN.

## Status

Version 1.2.0. The code has been run in Lune, which checks property and enum names against Roblox's published list, and the movement code has been tested against a stand-in for the engine clock. The pictures on this page come from the bundled preview, **not** from Roblox Studio. Shapes and colours carry over; expect to tune brightness the first time, above all at night. Swimming and the underwater view are the newest parts and still need a first playtest.

Bring your own designs. The skill studies references for structure, colour and light, and is told not to rebuild someone else's map, character or logo.
