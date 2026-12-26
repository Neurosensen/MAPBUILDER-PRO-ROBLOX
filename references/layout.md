# Layout

## Compose for one view first

Put the camera where the player will stand when they first see the place, and arrange for that. Then walk the path and fix the second and third views. A place built from above, for no view in particular, looks like a map.

A frame that works almost every time:

- **Near**: something dark and large at one edge, cut off by the frame. A trunk, a wall end, a hanging sign.
- **Middle**: the subject, in the best light, with calm space around it.
- **Far**: one shape at the end of the path, half lost in haze. A gate, a tower, a peak.

Darkest near, palest far. If you squint and the three layers separate, the place has depth.

## Give the eye a road

A path, stream, tram line or row of lamps that enters at a bottom corner and winds toward the far shape. Winding, because every bend hides something. Put the subject beside the road, not on it. `StudKit.curve` and `kit:ribbon` lay it, and `references/curves.md` covers curves in general.

Lamps, stepping stones and signs along the road get closer together near the subject.

## Hero, support, quiet

- One **hero**: the mill, the walking machine, the big sign. It gets the finest blocks, the strongest contrast of colour, and the only large movement.
- Two or three **supports** that point at it or repeat its colour in a small way.
- The rest is **quiet**: larger blocks, less wander in the shades, no accents.

Test it by asking what the place is called. "The one with the ___." If there is no answer, there is no hero yet.

## Walls of the world

Players should want to go where they can go. Close a place with things that belong: cliffs that step up in big levels, a river, thick trees, a building's back. Let cliffs start steep where the path is and rise in terraces, with ledges and a few trees on top to break the edge against the sky.

Beyond that, a few very large, very simple shapes in the haze: stacked slab pines (`detail = 0.3`), flat clouds. A dozen parts each.

## Props tell small stories

Never one crate alone in a field. Ask who left it: crates and a barrel where the cart stops, a lantern where the path bends, stools at the counter, a ladder under the vent. Two or three things, touching or nearly, one turned 20 degrees, one bigger than the others.

`kit:scatter` is for grass and flowers. Keep it off the path with `where`, and give it a `gap` so it clumps less than chance would.

## Two kinds of place

**Walk-through** (a map players run around in): path at least 8 wide, doors 4 x 7 and up, camera room under arches and ceilings (12 or more), nothing that collides poking into the path at shin height. Detail near the path, and check it from the player's height, not from the air.

**Diorama** (a model on a slab, for shots, lobbies, menus): everything stops at the edge of a base (`kit:slab`), so the cut itself looks designed. Tall at the back corner, low at the front, nothing hides anything. Camera high and far with a narrow field of view (30 to 35), plain dark or pale backdrop, `miniature = true`. Fill the slab: a diorama can be denser than a map, since nobody has to walk in it.

## Interiors

Leave out a wall or the roof while you build, then put it back. Light comes in through openings, so place those for the light they throw. Floor boards along the long side, a darker foot on the walls, one warm lamp low rather than one on the ceiling. Ceilings 12 to 14, or the camera fights the player.

## Before you add more

Turn the picture grey (`compare` does it for you) and look at it at thumbnail size. If you can still find the subject, add detail. If not, fix size, value and light first.
