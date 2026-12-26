# Collision and performance

## What players bump into

Looks and physics are separate on purpose. In front: many small blocks with collision off. Behind them: the dark core, a handful of plain boxes with collision on. A wall of 90 blocks costs physics the same as one part, and the player never catches a foot on a brick that sticks out.

Openings are cut out of the core as well, arch included, so a doorway you can see is a doorway you can walk through.

| `collision` | Core | Blocks | Use for |
|---|---|---|---|
| `"core"` (default) | solid | pass-through | nearly everything |
| `"blocks"` | pass-through | solid | walls that will be broken apart, or climbed block by block |
| `"none"` | pass-through | pass-through | far scenery, things on a roof, anything nobody can reach |

Set it once for the whole kit (`StudKit.new{ collision = ... }`) or per wall, tower or house.

**Solid without asking:** ground, stairs, floor boards, paving, doors and window panes, trunks, crates, barrels, rocks, fence lines, stall counters, posts.
**Never solid:** water and everything floating on it, leaves, trims, tufts, signs, rivets, clouds, pipes.

Custom builds need their own core: one box with `{ collide = true, plain = true }`, in the deepest shade if the seams should show it, or `transparency = 1` if not. Steps of 1 stud need nothing; characters walk up them.

**See it before you trust it.** The preview has a Collision button, and `shoot.mjs` takes `{ "name": "solid", "solid": true }`: decoration vanishes and the solid boxes stay, outlined. Look for doorways that are blocked, gaps at the edge of the path, and things you expected to be solid. In Studio, this hides the decoration for a moment (run it again with `0` in place of `1` to bring it back):

```lua
for _, p in workspace.MyPlace:GetDescendants() do
	if p:IsA("BasePart") and not p.CanCollide then p.LocalTransparencyModifier = 1 end
end
```

Collision off also switches off raycasts (`CanQuery`). If a tool or weapon must hit the visible block itself, use `"blocks"`.

### Walls that break

```lua
kit:wall({ at = at, width = 20, height = 10, collision = "blocks", core = false, name = "Breakable" })
kit:finish({ leave = { workspace.MyPlace.Breakable } })       -- keep it out of the automatic level of detail

-- server script
local function smash(wall, point, radius, push)
	for _, block in wall:GetDescendants() do
		if block:IsA("BasePart") and (block.Position - point).Magnitude < radius then
			block.Anchored = false
			block:ApplyImpulse((block.Position - point).Unit * push * block.AssemblyMass)
			game:GetService("Debris"):AddItem(block, 6)
		end
	end
end
```

Blocks above the hole stay in the air because they are anchored. That suits this look. If they should fall, unanchor the columns above the hole too.

### Things that move

Movers run on each player's device, so on the server they never leave their first position. A player bumps into what they see, but is not carried along. If a tram has to carry people, move that one with a server script or physics instead.

## Budgets

Triangles are rarely the problem: a block is 12, so ten thousand blocks are 120,000. What costs is draw calls, shadows, lights and memory, and those can only be measured on a device. Roblox's own guide gives an example of a phone that needs to stay under 1,000 draw calls and 1,000,000 triangles. Look at yours with Shift+F2 in a playtest, on the weakest phone you care about.

Starting points, not limits:

| | Parts in view | Solid | Lights |
|---|---|---|---|
| One building with trims | 400 to 1,200 | 10 to 40 | 1 to 4 |
| Diorama (`lantern_quay`: 4,457 / 495 / 47) | 3,000 to 6,000 | under 600 | 30 to 50, short range, no shadows |
| Walk-through place (`coral_gorge`: 9,041 / 1,055 / 7) | 6,000 to 10,000 | about 1 in 9 | 5 to 20 |

`kit:finish()` prints these numbers for your build.

## Making it cheaper, in this order

1. **Bigger blocks far away.** `brick = 3` on walls nobody reaches, `sideBrick = 4` on cliffs. Doubling the course height quarters the block count.
2. **Simpler trees.** `detail = 0.5` in the middle distance, `0.3` at the back.
3. **Leave out what nobody sees.** Backs of buildings (`sides = false`), roofs seen only from below.
4. **Streaming** on (`Workspace.StreamingEnabled`), and `kit:finish()` for the automatic level of detail. It switches on SLIM, which merges still models into light stand-ins at a distance. That only happens in a place saved to Roblox with Team Create on, for models that are there while editing. Models you change while the game runs do not qualify; name them in `leave`.
5. **Shadows** off on bits under half a stud (`shadow = false`), and on lamps except two or three.
6. **See-through parts** few and never stacked in front of each other. One water surface, not five.

Reusing one shape and one material is already cheap, since the engine draws identical shapes together. Mixing materials and mesh parts into the block world is what breaks that, and it breaks the look too.
