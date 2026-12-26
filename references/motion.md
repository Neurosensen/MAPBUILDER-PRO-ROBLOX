# Motion

A still world with a few living things in it beats a world where everything wobbles. Aim for **one large slow movement, three or four small ones, and bits in the air.** Leave ground, cliffs and houses alone.

## How it works

`kit:sway`, `kit:spin` and friends only write attributes and a tag on the model. `StudMotion` reads them on each player's device and works out every pose from the clock. So:

- nothing runs on the server and nothing needs syncing: everyone sees the same pose at the same moment
- a model that streams in late is already in step
- movement shows in a playtest, not while editing

It needs one LocalScript in `StarterPlayerScripts`. The ready-made files already have it:

```lua
require(game:GetService("ReplicatedStorage"):WaitForChild("StudMotion")).start()
```

## Values that feel right

| Thing | Call |
|---|---|
| Big tree | `kit:sway(tree, 0.5, 6)`. Under one degree. More looks like rubber |
| Small tree, hanging lantern | `kit:sway(m, 3, 4)`, lanterns up to 9 |
| Water wheel, slow fan | `kit:spin(m, axis, 9)` |
| Boat, floating rock | `kit:bob(m, 0.3, 4)` |
| Tram, lift, cart | `kit:shuttle(m, distance, seconds, pause)`; hide both ends behind something |
| Bad neon | `kit:flicker(sign)`, one per street |
| Falling and running water, foam, fish | made by `kit:waterfall`, `kit:stream`, `kit:fish`; see `water.md` |
| Leaves | `kit:drift{}` with 30 to 50 |

A model turns about its pivot, so set it where the hinge is: `kit:model("Wheel", hubCFrame)`, `kit:model("Sign", hookCFrame)`. Trees and lanterns from the kit already have it in the right place.

Put movers inside movers to sell weight. A lantern with its own sway hanging from a swaying post lags behind it, and the lag is what looks real.

## Stop-motion timing

`kit:steps(model, 12)` holds each pose for a twelfth of a second. Chunky shapes often look better moving in small steps than gliding, the way a puppet film does. Try 12 on characters and machines and 8 on something heavy and mechanical. Never step the camera, water or falling leaves; those must stay smooth.

## Walkers

`kit:walker` builds a machine on 2 to 6 legs whose feet stay planted while it walks. You supply the body; the legs, joints and gait come from the kit. `examples/coral_gorge.luau` has a full one.

- Four legs move in diagonal pairs, six in tripods, two or three one after another.
- Size feels heavier with a slow `cycle` (1.7 to 2.4) and small `speed`. A quick cycle makes it an insect.
- Give the body cargo with its own sway: a tree, a lantern, sacks.
- `path` is a closed loop on level ground. For a walker that stays put in a lobby, make a tiny loop.
- Its parts move on each player's device only. Players will not be carried by it, so keep them off its back or give it no reason to be climbed.

Design your own body. It should be a thing that has no business walking: a flowerpot, a kettle, a post office.

## Assembling block by block

This is what small blocks are for. On the client:

```lua
local StudMotion = require(game.ReplicatedStorage.StudMotion)
StudMotion.assemble(workspace.MyPlace.House, { from = door.Position, speed = 40, drop = 14, each = 0.5 })
```

A wave runs out from `from`; each block drops in, overshoots a little and settles. `drop = -8` makes blocks rise out of the ground. Good uses: a house you just bought, a bridge appearing as you walk, a map loading in. It waits until the last block is home, so wrap it in `task.spawn` if other things should go on. Collision is there from the start; the blocks only look late. Name such a model when you finish the build, `kit:finish({ leave = { house } })`, or the engine may draw its merged stand-in instead of your flying blocks.

For a reveal shot, light it before the blocks land: the empty stage with its lamps on is half the effect.

## Your own motion

Pose from time, not from the last frame. `cf = rest * offset(t)` can never drift and does not care about frame rate. Collect all parts and move them together with `workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)`; a loop that sets `CFrame` on hundreds of parts is far slower.
