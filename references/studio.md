# Studio, files and tools

**Contents:** [Live in Studio](#live-in-studio) · [Without Studio](#without-studio) · [Giving files to a person](#giving-files-to-a-person) · [Stud surfaces](#stud-surfaces) · [When something breaks](#when-something-breaks)

## Live in Studio

Roblox Studio has an MCP server built in. The person turns it on once: Assistant, the … menu, **Manage MCP Servers**, **Enable Studio as MCP server**, then pick their client under **Quick connect**. Restart the client afterwards. Current steps: https://create.roblox.com/docs/studio/mcp

Every tool call needs a `studio_id`. Get it from `list_roblox_studios`, and again after a place is opened or closed.

### 1. Get the modules in

Do not paste the modules through a tool call; they are over 100 KB. Two quicker ways:

- **New place:** copy `assets/starter.rbxl` to a working folder and `open_place` with its absolute path. Everything is installed.
- **Their own place:** ask the person to save it, then drag `assets/StudKit.rbxm` into the viewport. Then run this once with `execute_luau`, `datamodel_type` Edit:

```lua
local box = workspace:FindFirstChild("StudWorldBuilder", true)
for _, m in box:GetChildren() do
	m.Parent = if m:IsA("LocalScript") then game.StarterPlayer.StarterPlayerScripts else game.ReplicatedStorage
end
box:Destroy()
```

### 2. Build, look, repeat

1. Send the whole build script through `execute_luau` (Edit). It replaces the last version with the same `name`.
2. `screen_capture` from the view you composed for: pass the position and look-at point of `view`. Then one close shot at player height.
3. Compare with the reference, change the script, send it again.
4. `get_console_output` if anything is missing.

Keep the script in a file next to the conversation as you go, so the person can re-run it later.

### 3. Playtest

Movement only runs in a playtest. `start_stop_play`, walk the main path with `character_navigation`, go through each doorway, look at the movers with a screenshot or a short recording, read the console, stop. Then `save_place`.

Working in somebody's existing place: build under your own folder name, never delete things you did not make, and remember that `StudLight.apply` changes the lighting of the **whole place**. Ask before relighting a place that already has a look.

## Without Studio

[Lune](https://lune-org.github.io/docs) runs the same build script and writes real Roblox files. It also knows the engine's property names, so a typo fails here.

Install one of: `brew install lune` (macOS, Linux) · `rokit add lune --global` · `scoop bucket add lune https://github.com/CompeyDev/lune-packaging.git` then `scoop install lune` (Windows) · the binary from its GitHub releases · `cargo install lune --locked` where only a Rust toolchain and crates.io are reachable. That last one compiles for several minutes, so run it in the background and write the build script meanwhile.

```
lune run scripts/preview/build.luau my_place.luau out
```

| It writes | For |
|---|---|
| `out/place.rbxl` | a whole place: the build, lighting, modules, motion script. Open and press Play |
| `out/build.rbxm` | only the models, to drag into another place |
| `out/scene.json` | the preview |

It also prints one line to run in Studio's command bar after opening the place. That sets a haze value which is too new for this route to store; the game sets it by itself when it starts. Builds with swimmable pools get a second line that fills them with Terrain water, which files made this way cannot hold.

### Pictures

```
npm i three@0.187.0 playwright-core          # once, in a working folder; needs Chrome or Chromium
node <skill>/scripts/preview/shoot.mjs out --size 1600x900
node <skill>/scripts/preview/shoot.mjs out --shots shots.json
```

`shots.json` is a list: `[{ "name": "hero", "t": 2 }, { "name": "close", "at": [8,6,40], "look": [0,6,0], "fov": 50 }, { "name": "solid", "solid": true }]`. `t` is seconds into the motion; `solid` shows only what players collide with.

To let someone turn the scene around themselves, put `scripts/preview/viewer.html` and `scene.json` in one folder and serve it (`python3 -m http.server`), or publish both files together. It works on a phone. Buttons rebuild the scene block by block and show the collision boxes, and day scenes have a sun slider. For several scenes on one page, list them in `window.SCENES` at the top of the file.

The preview draws the same parts, colours, lamps and haze, but it is not the Roblox renderer. Trust it for shape, palette, light direction and composition. Do not trust it for exact brightness, night levels, particle looks or performance.

## Giving files to a person

- `place.rbxl` for someone starting fresh: open it from Studio's File menu.
- `build.rbxm` plus `assets/StudKit.rbxm` for someone with a game already: drag both in and move the modules as shown above. Without `StudMotion` the build stands still but is otherwise complete.
- The build script itself, so they can change a hex code and run it again. Paste it into Studio's command bar (it takes many lines; Ctrl+Enter runs it) with the modules in `ReplicatedStorage`.

After changing a module in `scripts/`, run `lune run scripts/preview/pack.luau` to refresh the two ready-made files.

## Stud surfaces

`studs = "classic"` puts the engine's own Studs surface on the faces the kit asks for. It needs no uploads and only draws on the Plastic material, which the kit sets.

For softer studs, or if the surface ever goes away, make a material once:

1. In Material Manager click **Create Material Variant**, choose **Plastic** as the base and name it `Stud`.
2. For Color, Normal and Roughness import `stud_color.png`, `stud_normal.png` and `stud_rough.png` from `assets/`. Set **Studs Per Tile** to 4.
3. Build with `StudKit.new{ studs = "Stud" }`.

The colour map is nearly white, so `Color` still tints it. A variant covers all six faces, not only tops, so it reads busier. `studs = "none"` is the plain look.

## When something breaks

| You see | Do |
|---|---|
| `StudKit is not a valid member of ReplicatedStorage` | the modules are not in yet, step 1 |
| `kit:… is in StudCity` | add `require(game.ReplicatedStorage.StudCity)(StudKit)` |
| `no colour family called "…"` | add it to `palette`; the name must match exactly |
| You edited a module and nothing changed | Studio keeps the first version it loaded. Load a copy: `local c = RS.StudKit:Clone() c.Parent = RS local StudKit = require(c) c:Destroy()` |
| Nothing moves | are you in a playtest? Is `RunStudMotion` in `StarterPlayerScripts`? |
| Some movers stand still far away | they rest beyond 320 studs; `start({ range = 600 })` |
| Sun on the wrong side | run `StudLight.apply(...)` again in Studio, where it can ask the engine. `print(select(2, StudLight.apply(...)))` shows how far it missed |
| Night much darker or brighter than the picture | expected: set `Brightness` by eye, see `light.md` |
| Faces flicker | two faces in one plane; move one by 0.05 |
| `report` lists big flat parts | build them from blocks, or pass `plain = true` if they are meant to be flat |
