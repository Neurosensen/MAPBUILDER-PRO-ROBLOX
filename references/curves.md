# Curves

A world made only of right angles gets boring. The eye reads the whole grid at once and stops looking. Curves lead it somewhere, and they make the blocks next to them look blocky on purpose.

## The mix

**Small shapes square, big lines round.** Keep the blocks, and let the things they add up to bend: the path, the river, the outline of a hill, a roof, a bridge. About one big shape in four being round is plenty. If everything curves, the studs look is gone.

Three kinds of round, from most used to least:

| Kind | Made of | Use it for |
|---|---|---|
| Blocks along a curve | straight blocks, each turned a little | paths, rivers, garden walls, bridges, rows of lamps |
| Blocks in rings | shrinking circles of blocks | towers, domes, onion roofs, mounds, wells |
| Truly smooth | one `Ball` or `Cylinder` part | lamp globes, a moon, wheels, pipes, roof tips |

Smooth is an accent. One to three smooth things per view, preferably the ones that glow, because the contrast is what makes them special.

## Where to put them

1. **The path first.** One long S from the camera to the hero does more than any other curve. Put lamps, stones and fences on the same line and the whole place seems to flow.
2. **The skyline.** One dome, arch or round roof among the gables. It becomes the landmark.
3. **The hero.** If everything else is square, a round hero needs no other trick to stand out.
4. **Where players slow down.** A bridge, a gate, a circular plaza.

Leave houses, crates, cliffs and most trees square.

## Building them

```lua
local path = StudKit.curve({ Vector3.new(-12, 2, 36), Vector3.new(-14, 2, 26), Vector3.new(-4, 2, 19), Vector3.new(0, 2, 10) })
kit:ribbon({ curve = path, width = 8, family = "path", trim = "stone" })
for _, f in path.every(11) do                                 -- lamps beside the path, all on the same curve
	kit:lantern({ at = f * CFrame.new(5.5, 0, 0), style = "post" })
end

kit:bridge({ from = Vector3.new(0, 2, 10), to = Vector3.new(0, 2, -13) })
kit:curvedWall({ points = StudKit.arc(Vector3.new(-17, 2, -18), 13, 100, 290), height = 7, cap = "trim" })

local tower = CFrame.new(19, 2, -22)
kit:tower({ at = tower, radius = 7, height = 13, cap = "trim" })
kit:dome({ at = tower * CFrame.new(0, 13.6, 0), radius = 7.4, height = 13, style = "onion" })
```

- **Few points.** Three to five make a calm curve. Many points make a wobble.
- **Gentle bends.** Keep `curve.radius` above the path's width, and above about 7 courses for a wall. Tighter than that, blocks pinch on the inside.
- **Smaller blocks on tighter curves.** 8 sides look like a nut, 16 to 24 look round and still blocky.
- **Slopes players walk:** a bridge that rises an eighth of its length is comfortable. Past a quarter it feels like a wall.
- **Ground stays on its grid.** Lay a ribbon over it. For softer hills, use a round `level` function with small steps (1 to 1.5) and a `kit:dome` in the grass family.
- **Curved wall with a door:** end the curve, set a straight `kit:wall` with the opening, start the next curve.

Collision follows by itself: short plain boxes along curves, stacked cylinders in domes. Check it in the collision view, mostly at bends and at the feet of bridges.

## Curves in motion

Straight-line movement looks mechanical; arcs look alive. Swaying, spinning and walking already move in arcs. For a walker's `path`, sample a closed curve: `for _, f in loop.every(6) do table.insert(path, f.Position) end`.

## When it looks wrong

| You see | Do |
|---|---|
| Still boring | the curves are too small. Bend one *large* line: the path or the skyline |
| Soft, no longer blocky | too many smooth parts. Swap balls for `kit:dome` or `kit:foliage` |
| Gaps like a fan on the outside of a bend | smaller `slab` or `brick`, or a gentler bend |
| A circle that looks like a coin with corners | smaller blocks, or give it a bigger radius |

`examples/moon_garden.luau` has all of it in one small scene.
