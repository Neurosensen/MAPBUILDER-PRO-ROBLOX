# Colour

## Families, not colours

Give the kit one hex per material. It makes five shades:

| Shade | Used for | What changes |
|---|---|---|
| 1 deep | cores, seams, undersides | much darker, leans blue-violet, a bit more saturated |
| 2 shade | rows under a lip, shaded sides | darker, same lean |
| 3 base | most blocks | your hex |
| 4 light | upper rows, caps | lighter, leans yellow, a bit less saturated |
| 5 glint | edges that catch the sun | lightest |

The hue shift is the point. Shadow that is only "the same colour but darker" looks like dirt; shadow that leans cool looks like daylight. Warm hues shift half as far, because browns turn red very easily.

If one ramp is not right, hand the kit five colours of your own: `stone = { c1, c2, c3, c4, c5 }`.

## Shading an area

A block's shade is *area* plus *wander*:

- **Area** comes from `shade = function(u, v, x, y)`. Return -0.5 to 0.5. `u` runs across, `v` runs up.
- **Wander** comes from `spread`. 0.34 is lively, 0.2 calm, 0 is one flat colour.

```lua
shade = function(u, v) return v * 0.25 - 0.15 end                   -- grounded: darker at the foot
shade = function(u, v) return if v > 0.85 then -0.2 else 0 end      -- shadow under a roof line
shade = function(u) return (u - 0.5) * 0.3 end                      -- light falling along the wall
shade = function(_, _, x, y)                                        -- a damp patch by the pipe
	local d = math.sqrt((x - 4) ^ 2 + (y - 3) ^ 2)
	return if d < 3 then -0.3 * (1 - d / 3) else 0
end
```

Shade where the real light would be weak: the foot of a wall, under ledges, inside corners. The painted shade and the engine's light then agree, and the build keeps its form even at noon or on low graphics settings.

## A palette for a place

Pick it in this order:

1. **Owner.** One hue takes the biggest surfaces: ground, or walls plus air.
2. **Answer.** The opposite hue on one kind of thing: trees over ground, lamps over walls.
3. **Quiet ones.** Stone, wood, path: low saturation, leaning toward the owner.
4. **Trim.** One dark, slightly cool family for frames, corners and roofs' edges. It draws the outline of every building.
5. **Accent.** One strong colour in under 5% of the picture, on something the player should notice.

Three plans that work, with starting hexes:

```lua
-- Mint and coral, sunny. Two opposites, neutrals between them
{ grass = "#58B98C", blossom = "#F4836C", stone = "#E9DBBB", cliff = "#C98C66", wood = "#A5673F", trim = "#46406F", roof = "#2FA3A8", path = "#E7C596", rock = "#8189A8" }

-- One hue owns the place. Start from any palette, then pull it together
StudKit.harmonise(palette, "#D9822B", 0.6, { "cloth" })          -- everything amber, red cloth is the accent

-- Night: grey walls, coloured light. The colour lives in the lamps, not the blocks
{ wall = "#66696C", trim = "#3C3E4A", metal = "#575C64", road = "#4B4C56", wood = "#7C5442", lamp = "#FFB255", cyan = "#54E6E4", water = "#1F4C5C" }
```

For the one-hue plan, give `StudLight.mood` the same hex. The blocks and the air have to agree, or the place looks tinted instead of lit.

Different place, different owner. When the player walks from the village into the mine, change the owner hue and the light together. That is what tells them they arrived.

## Numbers to aim for

- One hue at 85% or more with a small accent, or two opposites near 60/40.
- When two hues share, bring saturation down to about .30 to .45. With one owner it can go higher.
- Base colours for walls: brightness 0.55 to 0.9, saturation under 0.45. Leave room for the light to add its own colour; a wall that is already full orange turns to mud at sunset.
- At night, make blocks greyer than feels right. Lamps will colour them.

Check with `scripts/reference.py compare`.

## When it looks wrong

| Looks | Do |
|---|---|
| Noisy, like static | lower `spread` to 0.2, shade by area instead |
| Plastic, flat | raise `spread` or `relief`, add a dark plinth and caps |
| Like a toy box | too many owners. `harmonise(palette, owner, 0.3)`, or grey two families |
| Muddy at sunset | wall base colours too saturated or too dark |
| Building melts into the ground | give it a darker plinth and trim, or a lighter ground |
| Accent does not pop | something else is as saturated. Grey that, do not push the accent |
