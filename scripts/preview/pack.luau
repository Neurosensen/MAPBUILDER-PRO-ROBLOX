--[[
	Rebuilds the two ready-made Studio files from the modules. Run it after
	editing anything in scripts/.

	lune run scripts/preview/pack.luau

	Writes  assets/StudKit.rbxm    drag into an open place
	        assets/starter.rbxl    an empty place with everything installed
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local here = string.match(debug.info(1, "s"), "^@?(.*)[/\\][^/\\]*$") or "."
here = (string.gsub(here, '^%[string "', ""))
local scripts, assets = here .. "/..", here .. "/../../assets"

local function sources(parent, starter)
	for _, name in { "StudKit", "StudCity", "StudWater", "StudLight", "StudMotion" } do
		local m = roblox.Instance.new("ModuleScript")
		m.Name = name
		m.Source = fs.readFile(scripts .. "/" .. name .. ".luau")
		m.Parent = parent
	end
	local run = roblox.Instance.new("LocalScript")
	run.Name = "RunStudMotion"
	run.Source = 'require(game:GetService("ReplicatedStorage"):WaitForChild("StudMotion")).start()\n'
	run.Parent = starter
end

local folder = roblox.Instance.new("Folder")
folder.Name = "StudWorldBuilder"
sources(folder, folder)
fs.writeFile(assets .. "/StudKit.rbxm", roblox.serializeModel({ folder }))

local game = roblox.Instance.new("DataModel")
local workspace = game:GetService("Workspace")
workspace.StreamingEnabled = true
roblox.Instance.new("Terrain").Parent = workspace
local camera = roblox.Instance.new("Camera")
camera.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(0, 30, 60), roblox.Vector3.new(0, 6, 0))
camera.Parent = workspace
workspace.CurrentCamera = camera
local starter = roblox.Instance.new("StarterPlayerScripts")
starter.Parent = game:GetService("StarterPlayer")
sources(game:GetService("ReplicatedStorage"), starter)
fs.writeFile(assets .. "/starter.rbxl", roblox.serializePlace(game))
print("wrote StudKit.rbxm and starter.rbxl")
