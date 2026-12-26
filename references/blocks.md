# Building with blocks

## Why small blocks

A big flat part gives the light four edges and one tone. The same wall as 80 blocks gives it 80 faces a hair apart, a dark seam round each, and room to shade the bottom, a corner or a damp patch without a single texture. It also lets you cut a door anywhere, end the wall in a ruin, or have it fly together block by block.

## The recipe for a wall

1. **Courses.** Pick a course height and keep it for the whole building. 1.5 studs near the player, 2.5 to 4.5 on cliffs.
2. **Two shapes only.** Squares (1:1) and wides (16:9) of that height, about 60% wides. Two shapes read as a system; five read as rubble.
3. **No slivers.** Stretch every block in the row by the same few percent so it ends flush. Never finish a row with a thin leftover.
4. **Broken seams.** A vertical seam should not sit above another one.
5. **Relief.** Most blocks flush, a third a touch proud, a few more so (0 to 0.18 studs, up to 0.3 for rough stone). This is what low sun catches.
6. **Dark core.** One plain part behind, in the family's deepest shade, slightly recessed. It is the mortar in the seams, and the collision.

`kit:wall` does all six. For a shape it does not cover, use the same parts:

```lua
local rng = kit:rngFor("counter", at)
local model = kit:model("Counter", at)
local below
for row = 1, 3 do
	local seams = {}
	for _, p in StudKit.layCourse(rng, -6, 6, 1.2, 0.6, below) do
		kit:block(model, Vector3.new(p[2] - p[1] - 0.06, 1.14, 2 + rng:pick({ 0, 0, 0.2 })),
			at * CFrame.new((p[1] + p[2]) / 2, (row - 0.5) * 1.2, 0),
			kit:shade("wood", 0.35 + 0.12 * row, rng))
		table.insert(seams, p[2])
	end
	below = seams
end
kit:block(model, Vector3.new(11.8, 3.5, 1.7), at * CFrame.new(0, 1.75, 0), kit:family("wood")[1],
	{ collide = true, plain = true, name = "Core" })
```

Curves are the same blocks, each turned a little (`kit:ribbon`, `kit:curvedWall`, `kit:tower`, `kit:dome`); `references/curves.md` says where to use them. Slopes are overlapping rows of flat blocks (`kit:roof`). Round leafy things are blocks over a ball (`kit:foliage`). If you reach for a mesh, ask first whether 30 blocks would do.

## Sizes that work

| Thing | Studs |
|---|---|
| Player | about 5 tall |
| Door | 4 x 7; a generous arch 6 x 9 |
| Storey | 9 to 12 on the ground floor, 6.5 to 8 above |
| Window | 3 x 3.5, sill 3 above the floor |
| Path | 8 wide or more, so a camera can follow |
| Step | 1 up, 1.6 deep |
| Wall course | 1.5 near, 2.5 to 4.5 far or on cliffs |
| Trim that still shows at 60 studs | 0.4 or thicker |
| Rivets, glyphs, bolts | 0.3 |

Exaggerate. Lanterns a third too big, roofs too steep, trunks too thick. Small parts at true scale disappear.

## From big to small

Build in passes and take a picture after each:

1. **Masses.** Three to five boxes and the ground. The silhouette is decided here.
2. **Trims.** Plinth, corner blocks (`quoins`), cap, door and window frames, in one contrasting dark family. This is the pass that makes it look designed.
3. **Bites.** Ledges, a broken top, a buttress, a step in the ground. Take something away.
4. **Props.** Groups of two or three: a crate with a barrel, a lantern where someone would need light.
5. **Specks.** Rivets, tufts, pebbles, glyphs on signs. Only near the path, and in rows or clumps, never sprinkled evenly.

Then stop. One third of the picture should stay calm.

## Studs

Studs are seasoning. Put them on tops: ground, lips, caps, sills, steps. Studded walls everywhere turn into noise, and the blocks already give the wall its texture. The kit uses the engine's own Studs surface, which only shows on Plastic. If an update ever drops it, `studs = "none"` still looks right, and `references/studio.md` shows how to make a stud material from the textures in `assets/`.

## Signs and symbols

Little dark blocks on a board read as writing without saying anything, and they need no translation. For real words, `kit:pixelText` and `kit:sign` build 3 x 5 pixel letters from blocks. Keep them under eight letters.

## What gives a build away

- Every block a random colour. Shade by area, then add a little wander.
- Seams that line up from top to bottom.
- One block size for everything, near and far.
- Details floating a hair off the surface, or two faces in exactly the same plane, which flicker. Overlap by 0.05 or more.
- Nothing but right angles. Bend one large line: the path, the bridge, one roof.
- Perfect symmetry. Move the door, drop one tree, turn a crate by 20 degrees.
