-- First Island: the smallest complete scene. Copy it, then change one thing at a time.
local RS = game:GetService("ReplicatedStorage")
local StudKit, StudLight = require(RS.StudKit), require(RS.StudLight)
local V3, CF = Vector3.new, CFrame.new

-- The shot. Everything below is arranged for this view.
local focus = V3(0, 9, -2)
local view = CFrame.lookAt(V3(-30, 31, 66), focus)
local sun = StudLight.sunDirection(view, "back-left", 34)

-- The palette: mint owns it, coral answers, the rest stays quiet, lamps are the accent.
local kit = StudKit.new({
	parent = workspace, name = "FirstIsland", seed = 3, sun = sun,
	palette = {
		grass = "#5FB893", path = "#E6CB9C", dirt = "#8A5646", cliff = "#B8836B", stone = "#E8DCC0",
		roof = "#3B86B0", trim = "#43406B", blossom = "#EE8468", wood = "#A5673F", rock = "#8088A6",
	},
})

-- Big shapes first. A nil level means no ground, which is all an island is.
local ground = kit:terrain({
	cells = { 18, 18 }, cell = 4, step = 2, base = -6, border = true, stones = "rock",
	level = function(x, z)
		local r = math.sqrt(x * x + z * z) + math.noise(x * 0.07, z * 0.07, 2) * 9
		if r > 32 then return nil end
		return if z < -14 then 5 elseif x > 14 and z < 4 then 3 else 1
	end,
	top = function(x, _, level) return if level == 1 and math.abs(x + 2) < 4 then "path" else "grass" end,
	side = function(_, _, hi, lo) return if hi - lo > 1 then "cliff" else "dirt" end,
})
local on = ground.place -- on(x, z, yaw): a spot standing on the ground

kit:house({
	at = on(-14, -2, 200), width = 15, depth = 12, height = 9, rise = 7, quoins = "trim", plinth = "rock",
	front = {
		{ x = 3, y = 0, w = 4, h = 7, arch = true, frame = "trim", fill = "door" },
		{ x = -3.6, y = 3, w = 3, h = 3.4, frame = "trim", fill = "glow" },
	},
	right = { { x = 0, y = 3, w = 3, h = 3.4, frame = "trim", fill = "glow" } },
})
kit:sway(kit:tree({ at = on(16, 4, 0), height = 17, crown = 6.5, family = "blossom" }), 0.6, 6)
kit:tree({ at = on(5, -22, 0), height = 17, crown = 5, style = "pine", detail = 0.5 })
kit:tree({ at = on(-12, -23, 0), height = 13, crown = 4.2, style = "pine", detail = 0.5 })

-- Small things in groups, where a person would have left them.
kit:lantern({ at = on(4.5, 8, 90), style = "post", height = 8 })
kit:crate({ at = on(-20, 12, 20) })
kit:barrel({ at = on(-16.6, 13, 0) })
kit:steppingStones({ points = { V3(-2, 2, 28), V3(-3, 2, 14), V3(-8, 2, 8) }, width = 4 })
kit:scatter({
	ground = ground, count = 26, gap = 5, seed = 2,
	where = function(x) return math.abs(x + 2) > 6 end,
	place = function(cf, rng) if rng:chance(0.7) then kit:tuft({ at = cf }) else kit:flower({ at = cf, family = "accent" }) end end,
})

-- Air, then light, then the camera.
kit:shaft({ to = V3(2, 2, 14), width = 6, strength = 0.12 })
kit:shaft({ to = V3(9, 2, 2), width = 4, strength = 0.12 })
kit:motes({ at = CF(0, 10, 8), size = V3(44, 16, 40) })
StudLight.apply("golden", { view = view, key = "back-left", elevation = 34, focus = focus })
StudLight.frame(view, focus, 46)
kit:spawn({ at = on(-2, 24, 0) })
print(kit:finish().text)
