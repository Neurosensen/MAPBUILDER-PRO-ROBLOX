--[[
	Runs a build script without Roblox Studio.

	lune run scripts/preview/build.luau <build.luau> <out folder>

	Writes  scene.json   what viewer.html draws
	        build.rbxm   the finished models, ready to drag into Studio
	        place.rbxl   a whole place: models, lighting, modules, motion script

	The parts are real Roblox instances checked against the engine's property
	list, so a misspelt property or enum fails here, before Studio sees it.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local args = {}
for _, a in process.args do
	if a ~= "--" then
		table.insert(args, a)
	end
end
local buildPath, outDir = args[1], args[2] or "out"
if not buildPath then
	print("usage: lune run build.luau <build.luau> <out folder>")
	process.exit(1)
end
local here = string.match(debug.info(1, "s"), "^@?(.*)[/\\][^/\\]*$") or "."
here = (string.gsub(here, '^%[string "', ""))
local kitDir = process.env.STUDKIT_DIR or (here .. "/..")

---------------------------------------------------------------------------
-- A small stand-in for the engine
---------------------------------------------------------------------------
local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3
local game = Instance.new("DataModel")
local workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
Instance.new("Terrain").Parent = workspace

local function boundsCentre(model)
	local lo, hi
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d.CFrame.Position
			lo = if lo then Vector3.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y), math.min(lo.Z, p.Z)) else p
			hi = if hi then Vector3.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y), math.max(hi.Z, p.Z)) else p
		end
	end
	return if lo then CFrame.new((lo + hi) / 2) else CFrame.new()
end
roblox.implementMethod("Model", "GetPivot", function(m)
	return if m.PrimaryPart then m.PrimaryPart.CFrame else m.WorldPivotData or boundsCentre(m)
end)
roblox.implementMethod("BasePart", "GetPivot", function(p) return p.CFrame end)
-- files store a model's pivot under another name than scripts use
roblox.implementMethod("Model", "PivotTo", function(m, target)
	local delta = target * m:GetPivot():Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
		elseif d:IsA("Model") and d.WorldPivotData then
			d.WorldPivotData = delta * d.WorldPivotData
		end
	end
	if not m.PrimaryPart then
		m.WorldPivotData = target
	end
end)
-- close to how the engine places the sun, so the saved place opens lit from the right side
local function sky(sign)
	return function(l)
		local lon, lat = (l.ClockTime + 6) / 24 * 2 * math.pi, math.rad(l.GeographicLatitude - 23.5)
		return Vector3.new(sign * math.cos(lon) * math.cos(lat), sign * math.sin(lon) * math.cos(lat), math.sin(lat))
	end
end
roblox.implementMethod("Lighting", "GetSunDirection", sky(-1))
roblox.implementMethod("Lighting", "GetMoonDirection", sky(1))
-- too new for the offline property list; keep the value for the viewer
local startDistance = 0
roblox.implementProperty("Atmosphere", "StartDistance", function() return startDistance end, function(_, v) startDistance = v end)

local cache = {}
local env
local function load(source, name, scriptInstance)
	local e = table.clone(env)
	e.script = scriptInstance
	return luau.load(source, { debugName = name, environment = e, injectGlobals = true })
end
env = {
	game = game, workspace = workspace, Instance = Instance, Enum = roblox.Enum, warn = warn or print,
	typeof = typeof, print = print,
	require = function(target)
		if typeof(target) ~= "Instance" then
			error("preview: require() a ModuleScript, for example game.ReplicatedStorage.StudKit", 2)
		end
		local key = target:GetFullName()
		if cache[key] == nil then
			cache[key] = load(target.Source, target.Name, target)()
		end
		return cache[key]
	end,
}
for _, name in {
	"CFrame", "Vector3", "Vector2", "Color3", "UDim2", "UDim", "NumberSequence", "NumberSequenceKeypoint",
	"ColorSequence", "ColorSequenceKeypoint", "NumberRange", "PhysicalProperties", "Rect", "Region3", "BrickColor", "Ray",
} do
	env[name] = roblox[name]
end

for _, name in { "StudKit", "StudCity", "StudWater", "StudLight", "StudMotion" } do
	local mod = Instance.new("ModuleScript")
	mod.Name = name
	mod.Source = fs.readFile(kitDir .. "/" .. name .. ".luau")
	mod.Parent = ReplicatedStorage
end

---------------------------------------------------------------------------
-- Run the build
---------------------------------------------------------------------------
local started = os.clock()
load(fs.readFile(buildPath), "build", nil)()
print(("built in %.1fs"):format(os.clock() - started))

---------------------------------------------------------------------------
-- scene.json
---------------------------------------------------------------------------
local TAG = "StudMotion"
local FACE_BITS = { RightSurface = 1, LeftSurface = 2, TopSurface = 4, BottomSurface = 8, BackSurface = 16, FrontSurface = 32 }
local SHAPES = { Block = 0, Wedge = 1, Cylinder = 2, Ball = 3, CornerWedge = 4 }
local function r2(n) return math.floor(n * 1000 + 0.5) / 1000 end
local function r4(n) return math.floor(n * 1e5 + 0.5) / 1e5 end

local function quat(cf)
	local _, _, _, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	local tr = a + e + i
	local x, y, z, w
	if tr > 0 then
		local s = math.sqrt(tr + 1) * 2
		w, x, y, z = s / 4, (h - f) / s, (c - g) / s, (d - b) / s
	elseif a > e and a > i then
		local s = math.sqrt(1 + a - e - i) * 2
		w, x, y, z = (h - f) / s, s / 4, (b + d) / s, (c + g) / s
	elseif e > i then
		local s = math.sqrt(1 + e - a - i) * 2
		w, x, y, z = (c - g) / s, (b + d) / s, s / 4, (f + h) / s
	else
		local s = math.sqrt(1 + i - a - e) * 2
		w, x, y, z = (d - b) / s, (c + g) / s, (f + h) / s, s / 4
	end
	return x, y, z, w
end
local function pose7(cf)
	local x, y, z, w = quat(cf)
	return { r2(cf.X), r2(cf.Y), r2(cf.Z), r4(x), r4(y), r4(z), r4(w) }
end
local function vec(v) return { r2(v.X), r2(v.Y), r2(v.Z) } end
local function rgb(c) return { r2(c.R), r2(c.G), r2(c.B) } end

local colors, colorIndex = {}, {}
local function colorId(c)
	local key = c:ToHex()
	if not colorIndex[key] then
		table.insert(colors, key)
		colorIndex[key] = #colors - 1
	end
	return colorIndex[key]
end

local scene = { parts = {}, movers = {}, lights = {}, beams = {}, motes = {}, drift = {}, steam = {} }
local StudMotion = env.require(ReplicatedStorage.StudMotion)

local function readPart(p, mover, list)
	if p.Transparency < 1 or p.CanCollide then
		local mask = 0
		if p.Material == roblox.Enum.Material.Plastic then
			for face, bit in FACE_BITS do
				if p[face] == roblox.Enum.SurfaceType.Studs then
					mask += bit
				end
			end
			if p.MaterialVariant ~= "" then
				mask = 63
			end
		end
		local s, cf = p.Size, p.CFrame
		local x, y, z, w = quat(cf)
		local flags = (if p.Material == roblox.Enum.Material.Neon then 1 else 0) + (if p.CastShadow then 2 else 0)
			+ (if p.Material == roblox.Enum.Material.Glass then 4 else 0) + (if p.CanCollide then 8 else 0)
		-- shape, colour, studs mask, flags, transparency, size, position, quaternion
		for _, v in { SHAPES[p.Shape.Name], colorId(p.Color), mask, flags, r2(p.Transparency), r2(s.X), r2(s.Y), r2(s.Z),
			r2(cf.X), r2(cf.Y), r2(cf.Z), r4(x), r4(y), r4(z), r4(w) } do
			table.insert(list, v)
		end
	end
	local cf0 = p.CFrame
	for _, c in p:GetChildren() do
		if c:IsA("Light") then
			local kind = if c:IsA("PointLight") then "point" elseif c:IsA("SpotLight") then "spot" else "surface"
			local aim
			if kind ~= "point" then
				local n = roblox.Vector3.fromNormalId(c.Face)
				aim = vec(cf0:VectorToWorldSpace(n))
			end
			table.insert(scene.lights, { kind = kind, at = vec(cf0.Position), color = rgb(c.Color), brightness = c.Brightness, range = c.Range,
				aim = aim, angle = if aim then c.Angle else nil, mover = mover })
		elseif c:IsA("Beam") then
			local keys = {}
			for _, k in c.Transparency.Keypoints do
				table.insert(keys, { r2(k.Time), r2(k.Value) })
			end
			table.insert(scene.beams, {
				a = vec((p.CFrame * c.Attachment0.CFrame).Position), b = vec((p.CFrame * c.Attachment1.CFrame).Position),
				w0 = c.Width0, w1 = c.Width1, color = rgb(c.Color.Keypoints[1].Value), alpha = keys, add = c.LightEmission,
			})
		elseif c:IsA("Smoke") then
			table.insert(scene.steam, { at = vec(cf0.Position), color = rgb(c.Color), opacity = c.Opacity, rise = c.RiseVelocity, size = c.Size })
		elseif c:IsA("ParticleEmitter") then
			table.insert(scene.motes, { at = pose7(p.CFrame), size = vec(p.Size), rate = c.Rate, color = rgb(c.Color.Keypoints[1].Value) })
		end
	end
end

local walk
local function addMover(model, parent)
	local a = model:GetAttributes()
	local kind = a.Motion
	local pivot = model:GetPivot()
	if kind == "drift" then
		table.insert(scene.drift, {
			at = pose7(model.CFrame), size = vec(model.Size), count = a.Count, block = a.Block, wind = vec(a.Wind),
			colors = { a.Color1:ToHex(), a.Color2:ToHex(), a.Color3:ToHex() },
		})
		return
	end
	if kind == "flicker" then -- drawn steady here
		walk(model, parent)
		return
	end
	if kind == "walker" then
		local solve, loop = StudMotion.walker(model)
		local length = loop or 12 * a.Cycle
		local fps = 20
		local count = math.floor(length * fps + 0.5)
		local tracks = {}
		for f = 0, count - 1 do
			for name, cf in solve(f / count * length) do
				tracks[name] = tracks[name] or {}
				for _, v in pose7(cf) do
					table.insert(tracks[name], v)
				end
			end
		end
		for _, child in model:GetChildren() do
			if child:IsA("Model") then
				local id = #scene.movers
				table.insert(scene.movers, { kind = "track", rest = pose7(child:GetPivot()), parent = parent, frames = tracks[child.Name], length = length, steps = a.Steps, parts = {}, name = child.Name })
				walk(child, id)
			end
		end
		return
	end
	if StudMotion.SWARMS[kind] then
		local parts = StudMotion.swarm(model)
		local out = { kind = kind, rest = pose7(pivot), parts = {}, each = {}, name = model.Name, period = a.Period, steps = a.Steps,
			move = a.Move and vec(a.Move), gravity = a.Gravity, from = a.From, reach = a.Reach }
		if kind == "flow" then
			out.frames = {}
			for _, cf in StudMotion.pathFrames(a) do
				for _, v in pose7(cf) do table.insert(out.frames, v) end
			end
		end
		for _, p in parts do
			readPart(p, nil, out.parts)
			local v = p:GetAttribute("V") or Vector3.zero
			for _, n in { p:GetAttribute("U") or 0, p:GetAttribute("X") or 0, p:GetAttribute("Y") or 0, v.X, v.Y, v.Z } do table.insert(out.each, r2(n)) end
		end
		table.insert(scene.movers, out)
		return
	end
	if kind == "follow" then
		local at, length = StudMotion.follower(a)
		local frames, count = {}, math.clamp(math.floor(length * 10), 24, 600)
		for f = 0, count - 1 do
			for _, v in pose7(at(f / count * length)) do table.insert(frames, v) end
		end
		local id = #scene.movers
		table.insert(scene.movers, { kind = "track", rest = pose7(pivot), frames = frames, length = length, steps = a.Steps, parts = {}, name = model.Name })
		walk(model, id)
		return
	end
	local id = #scene.movers
	table.insert(scene.movers, {
		kind = kind, rest = pose7(pivot), parent = parent, parts = {}, name = model.Name,
		axis = a.Axis and vec(a.Axis), period = a.Period, degrees = a.Degrees, studs = a.Studs, distance = a.Distance, pause = a.Pause, steps = a.Steps,
		phase = a.Phase or (pivot.X * 0.37 + pivot.Z * 0.23) % (2 * math.pi),
	})
	walk(model, id)
end
function walk(node, mover)
	for _, child in node:GetChildren() do
		if child:HasTag(TAG) then
			addMover(child, mover)
		else
			if child:IsA("BasePart") and not child:IsA("Terrain") then
				readPart(child, mover, if mover then scene.movers[mover + 1].parts else scene.parts)
			end
			walk(child, mover)
		end
	end
end
walk(workspace, nil)

scene.colors = colors
local top = workspace:FindFirstChildOfClass("Folder")
scene.name = if top then top.Name else "Scene"
local cam = workspace:FindFirstChildOfClass("Camera")
if cam then
	local eye, ray = cam.CFrame.Position, cam.CFrame.LookVector
	local focus = cam.Focus.Position
	local reach = math.max((focus - eye).Magnitude, 20)
	if (focus - eye).Magnitude < 1 or (focus - eye).Unit:Dot(ray) < 0.999 then
		focus = eye + ray * reach -- Focus was never set, so trust where the camera points
	end
	scene.camera = { at = vec(eye), look = vec(ray), fov = cam.FieldOfView, focus = vec(focus) }
end
local dir = Lighting:GetAttribute("SunDirection")
local function props(inst, names)
	local out = {}
	if inst then
		for _, n in names do
			local v = inst[n]
			out[n] = if typeof(v) == "Color3" then rgb(v) else v
		end
	end
	return out
end
scene.light = props(Lighting, { "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ExposureCompensation", "ShadowSoftness", "EnvironmentDiffuseScale" })
if Lighting:GetAttribute("Moonlit") then
	scene.light.Brightness *= 0.5 -- the engine's moon is weaker than its sun
end
scene.light.sun = if dir then vec(dir) else { 0.4, 0.75, 0.5 }
scene.light.preset = Lighting:GetAttribute("Preset")
scene.air = props(Lighting:FindFirstChildOfClass("Atmosphere"), { "Density", "Offset", "Haze", "Glare", "Color", "Decay", "StartDistance" })
scene.light.backdrop = Lighting:GetAttribute("Backdrop")
scene.focus = props(Lighting:FindFirstChildOfClass("DepthOfFieldEffect"), { "FocusDistance", "InFocusRadius", "NearIntensity", "FarIntensity" })
scene.bloom = props(Lighting:FindFirstChildOfClass("BloomEffect"), { "Intensity", "Size", "Threshold" })
scene.grade = props(Lighting:FindFirstChildOfClass("ColorCorrectionEffect"), { "Brightness", "Contrast", "Saturation", "TintColor" })

if not fs.isDir(outDir) then
	fs.writeDir(outDir)
end
fs.writeFile(outDir .. "/scene.json", serde.encode("json", scene))

---------------------------------------------------------------------------
-- Studio files
---------------------------------------------------------------------------
local builds = {}
for _, child in workspace:GetChildren() do
	if not child:IsA("Terrain") and not child:IsA("Camera") then
		table.insert(builds, child)
	end
end
fs.writeFile(outDir .. "/build.rbxm", roblox.serializeModel(builds))
local runner = Instance.new("LocalScript")
runner.Name = "RunStudMotion"
runner.Source = 'require(game:GetService("ReplicatedStorage"):WaitForChild("StudMotion")).start()\n'
local late = ("Atmosphere.StartDistance = %d"):format(startDistance)
if startDistance > 0 then
	-- this file format tool cannot store it yet, so set it when the game starts
	runner.Source ..= 'game:GetService("Lighting"):WaitForChild("' .. string.gsub(late, "%.", '").', 1) .. "\n"
end
local starter = Instance.new("StarterPlayerScripts")
starter.Parent = game:GetService("StarterPlayer")
runner.Parent = starter
workspace.StreamingEnabled = true
if cam then
	workspace.CurrentCamera = cam -- so Studio opens on the shot
end
fs.writeFile(outDir .. "/place.rbxl", roblox.serializePlace(game))

for _, d in workspace:GetDescendants() do
	if d:HasTag("StudSwim") then
		print("to make the pools swimmable, run this once in Studio too: require(game.ReplicatedStorage.StudWater)(require(game.ReplicatedStorage.StudKit)).fillWater(workspace)")
		break
	end
end
local n = 0
for _, m in scene.movers do n += #m.parts / 15 end
if startDistance > 0 then
	print("after opening place.rbxl, run this once in Studio's command bar: game.Lighting." .. late)
end
print(("%d still parts, %d moving parts in %d movers, %d colours -> %s"):format(#scene.parts / 15, n, #scene.movers, #colors, outDir))
