# Light and air

Simple shapes with real light is the whole look, so treat light as something you build, not a setting you flip at the end.

## Direction first

Place the sun relative to the **camera**, not the map.

| `key` | Looks like |
|---|---|
| `back-left`, `back-right` | the default. Bright edges, long shadows running toward the viewer, visible shafts, glowing leaves |
| `left`, `right` | skims along walls that face you, so every step shows but the faces stay dim |
| 110 to 120 (or minus) | a little in front of the side. Best for showing brickwork |
| `front-left`, `front-right` | clear and friendly, fewer shadows. Good for gameplay areas |
| `back` | silhouettes. Dramatic, but fronts go dark |
| `front` | flat. Avoid |

Elevation 25 to 35 degrees for drama, 45 to 55 for play. In a place seen from all sides, choose the direction for the view players get first.

```lua
local sun = StudLight.sunDirection(view, "back-left", 33)     -- give this to StudKit.new{ sun = sun }
StudLight.apply("golden", { view = view, key = "back-left", elevation = 33, focus = focus })
```

`apply` turns the direction into the clock time and latitude the engine wants. Its second return value says how many degrees it missed by; under 3 is fine.

## Presets

| Preset | Picture | Good for |
|---|---|---|
| `golden` | low honey sun, violet shade, warm haze | beauty shots, villages, gorges |
| `noon` | high clear sun, saturated sky | gameplay, bright islands |
| `mist` | pale close fog, strong shafts | forests, ruins |
| `dusk` | magenta sky, teal shade, lamps on | harbours, endings |
| `night` | moonlit blue, warm windows | villages after dark |
| `neon` | almost no sky light, thick teal air | signs, alleys, dioramas |
| `reef` | light only from above, thick blue-green distance | scenes under water |
| `StudLight.mood("#E08A35", { depth = 0.4 })` | one hue owns everything | mines, deserts, factories, dream places |

Each sets the sun, sky fill, haze, bloom, sun rays, grade and clouds together, because they only look right as a set. Change single values with `set = { ... }`. The rule inside every one: **lit faces go warm, shaded faces go cool, haze takes the sun's colour.**

## Haze gives depth

`Atmosphere` is what separates near from far. Far things should drift toward one pale colour. Near things keep their contrast.

- `Density` 0.25 to 0.42 is the useful range. Below it there is no depth, above it soup.
- `StartDistance` keeps the haze off your subject. `apply` sets it from `focus`; if a distant camera makes everything grey, that is the value to raise.
- `Color` is the haze, `Decay` the haze away from the sun. Warm and cool, like everything else.

## Lamps

Neon glows but lights nothing. A lamp is always three things: **fixture, glow, spill.**

```lua
local bulb = kit:block(model, Vector3.new(0.7, 0.7, 0.7), cf, kit:family("lamp")[4],
	{ material = Enum.Material.Neon, shadow = false })
kit:light(bulb, { family = "lamp", brightness = 1.6, range = 14 })
```

- Two lamp colours per place, one warm and one cool. A third only as a single odd sign.
- Put a lamp next to something: a wall, a crate, a step. Its light needs a surface to land on.
- Ranges of 10 to 20. Overlapping big ranges wash the place flat and cost more.
- `shadows = true` on the two or three that matter, such as the one the player walks under.
- Pools with dark between them lead the eye along a street. Even lighting does not.

## Shafts, dust, drifting bits

- **Shafts**: two to four, all parallel, coming from the sun's side and ending on the ground. `kit:shaft({ to = point, width = 6, strength = 0.12 })` lines up with the kit's sun by itself. They need something darker behind them; against bright sky they vanish. Keep `strength` under 0.2.
- **Dust**: one `kit:motes` box over the lit area, rate 6 to 12. More looks like snow.
- **Drift**: 30 to 50 small blocks in the colour of the nearest tree, all on one wind. This ties the air to the block world better than any texture.
- **Steam**: from a vent or a pot, opacity near 0.12.

Every one of these should hang on something: the shaft comes through a gap, the leaves come off a tree, the steam off a grate.

## Night

Work backwards. Build everything dark, then let lights decide what the player sees.

1. Start from `neon` or `night` and check that the scene without lamps is a readable silhouette, no more.
2. Light the path and the one thing you want looked at.
3. Add windows. A quarter to a half of them, in clumps, not evenly.
4. Add one bright panel and a few letter signs. The panel is the brightest thing in frame, so there is only one.
5. Red or amber dots on masts give a skyline its height.
6. Water doubles it all: `kit:mirror` copies the glowing blocks upside down under a see-through floor.

The engine's moon is much weaker than its sun. The night presets carry a raised `Brightness` for that, which nobody can judge without Studio. If roofs disappear into black, raise it (up to about 5). If night looks like a blue day, lower it.

## Depth of field and miniatures

`miniature = true` adds the tilt-shift blur that makes a scene look like a model on a desk. Use it for shots and dioramas, not for play: players need to see far. The `neon` preset has a mild one built in; `set = { FarIntensity = 0, NearIntensity = 0 }` turns it off.

## Tuning table

Change one thing, look, then the next.

| It looks | First | Then |
|---|---|---|
| Flat | turn the sun to the side or back (`key`) | lower `OutdoorAmbient`, raise `Contrast` by 0.04 |
| Grey, far away | raise `StartDistance` | lower `Density` |
| Washed out | lower `ExposureCompensation` by 0.1 | lower `Brightness`, raise bloom `Threshold` |
| Everything glows | bloom `Threshold` to 1.2 | `Intensity` to 0.4 |
| Shadows black | raise `Ambient` and `OutdoorAmbient`, keep them cool | `EnvironmentDiffuseScale` up |
| Shadows grey | they have no hue. Push `OutdoorAmbient` toward blue-violet | |
| Too orange | `ColorShift_Top` toward grey | `TintColor` toward white |
| Lamps do nothing | are they Neon only? Add `kit:light` | raise `brightness`, not `range` |
| Lamps all merge | halve the ranges | remove every second one |
| No shafts to see | something dark behind them, sun from the back | `strength` to 0.18 |
| Shadow edges look noisy | raise `ShadowSoftness` a little | |

`apply` also asks for `LightingStyle = Realistic` and `PrioritizeLightingQuality = true`, so when a device has to drop its graphics level the engine gives up view distance before it gives up shadows. Weak phones will still see a simpler version. That is another reason to paint the area shading into the blocks.
