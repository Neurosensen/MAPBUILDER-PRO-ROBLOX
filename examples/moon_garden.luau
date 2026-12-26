--[[
	Moon Garden: the curves scene. Straight blocks everywhere, but hardly a straight line.

	Worth copying
	  One long S from the camera to the tower. Path, bridge and lamps all follow it.
	  Three kinds of round: blocks laid along a curve, blocks stacked in rings, and a few
	  truly smooth shapes (the moon, the lamp globes). Smooth is the accent, so keep it rare.
	  The trees, crates and ground stay blocky. Curves only show up next to corners.
]]
local RS = game:GetService("ReplicatedStorage")
local StudKit, StudLight = require(RS.StudKit), require(RS.StudLight)
local V3, CF, Angles = Vector3.new, CFrame.new, CFrame.Angles

local focus = V3(0, 9, -6)
local view = CFrame.lookAt(V3(-10, 25, 58), focus)
local sun = StudLight.sunDirection(view, "back-left", 20)
local kit = StudKit.new({
	parent = workspace, name = "MoonGarden", seed = 6, sun = sun,
	palette = {
		grass = "#6DBB8E", path = "#D3B088", stone = "#E6D6C2", cliff = "#B5826E", dirt = "#8A5646", water = "#58B8C4",
		roof = "#4A6FB5", trim = "#4A4272", wood = "#B06B48", blossom = "#F08C86", lamp = "#FFD58A", rock = "#8A8FB0",
	},
})

local function river(x) return -1 + math.sin(x * 0.09) * 4 end
local ground = kit:terrain({
	cells = { 26, 26 }, cell = 4, step = 2, base = -6, border = true, stones = "rock",
	level = function(x, z)
		local r = math.sqrt(x * x + z * z) + math.noise(x * 0.06, z * 0.06, 3) * 8
		if r > 46 then return nil end
		if math.abs(z - river(x)) < 6 then return -1 end
		return if z < -30 then 3 else 1
	end,
	top = function(_, _, l) return if l == -1 then "sand" else "grass" end,
	side = function(_, _, hi, lo) return if hi - lo > 2 then "cliff" else "dirt" end,
})
local on = ground.place
for x = -42, 42, 4 do -- the river, in strips that follow its bend
	kit:block(kit.root, V3(4.1, 0.4, 17), CF(x, 0.6 + (x % 8) * 0.005, river(x)), kit:family("water")[3],
		{ transparency = 0.35, shadow = false, plain = true, name = "Water" })
end

-- One S for everything: near path, bridge, far path
local near = StudKit.curve({ V3(-12, 2, 36), V3(-14, 2, 26), V3(-4, 2, 19), V3(0, 2, 10) })
local far = StudKit.curve({ V3(0, 2, -13), V3(5, 2, -19), V3(13, 2, -21) })
kit:ribbon({ curve = near, width = 7, family = "path", trim = "stone" })
kit:ribbon({ curve = far, width = 6, family = "path", trim = "stone" })
kit:bridge({ from = V3(0, 2, 10), to = V3(0, 2, -13), rise = 2.8, width = 7 })

-- Lamps along the curve: smooth globes on square posts
for i, f in near.every(11) do
	if i > 1 then
		local foot = f * CF(if i % 2 == 0 then 5.6 else -5.6, 0, 0)
		local m = kit:model("Globe", foot)
		kit:block(m, V3(1.6, 0.8, 1.6), foot * CF(0, 0.4, 0), kit:family("stone")[2])
		kit:block(m, V3(0.6, 5, 0.6), foot * CF(0, 2.9, 0), kit:family("trim")[2], { collide = true })
		local globe = kit:block(m, V3(1.5, 1.5, 1.5), foot * CF(0, 6, 0), kit:family("lamp")[4],
			{ shape = "Ball", material = Enum.Material.Neon, shadow = false })
		kit:light(globe, { range = 14, brightness = 0.9 })
	end
end

-- The round house: rings of blocks under an onion roof
local home = on(19, -22, 0)
kit:tower({ at = home, radius = 7, height = 13, family = "stone", cap = "trim", bands = { { from = 0, to = 1.6, family = "rock" } } })
kit:dome({ at = home * CF(0, 13.6, 0), radius = 7.4, height = 13, style = "onion", family = "roof" })
local door = home * Angles(0, math.rad(215), 0) * CF(0, 0, -6.7)
kit:block(kit.root, V3(4, 6, 0.9), door * CF(0, 3, 0), kit:family("wood")[2], { collide = true, name = "Door" })
for i = 0, 8 do -- a ring of stones over it
	local a = math.pi * i / 8
	kit:block(kit.root, V3(1.2, 1.5, 1.2), door * CF(math.cos(a) * 2.5, 6 + math.sin(a) * 2.2, -0.1) * Angles(0, 0, a - math.pi / 2),
		kit:family("trim")[3 + i % 2], { name = "Arch" })
end

-- A garden wall that sweeps round and falls away at one end
kit:curvedWall({
	points = StudKit.arc(V3(-17, 2, -18), 13, 100, 290), height = 7, depth = 1.8, family = "cliff", plinth = "rock",
	top = function(s) return 2.4 + 4.6 * math.min(1, s / 26) end,
	shade = function(_, v) return v * 0.2 - 0.1 end,
})
kit:dome({ at = on(26, 16, 0), radius = 5, height = 3.6, family = "grass", tip = false, name = "Mound" })
-- The moon gate's moon: the one big smooth thing
kit:bob(kit:group("Moon", CF(-15, 27, -26), function(m)
	kit:block(m, V3(9, 9, 9), CF(-15, 27, -26), kit:family("lamp")[5], { shape = "Ball", material = Enum.Material.Neon, shadow = false, name = "Moon" })
end), 0.5, 7)

for _, t in { { -17, -18, 13, 5.4 }, { 30, -4 - 8, 11, 4.2 }, { 22, 26, 12, 4.8 } } do
	kit:sway(kit:tree({ at = on(t[1], t[2], 0), height = t[3], crown = t[4], family = "blossom" }), 0.7, 6)
end
kit:crate({ at = on(10, 22, 20) })
kit:barrel({ at = on(13.4, 24, 0) })
kit:scatter({
	ground = ground, count = 30, gap = 5, seed = 3,
	where = function(x, z, l) return l == 1 and (x > 7 or z < -14) and not (x > 9 and z < -12) end,
	place = function(cf, rng) if rng:chance(0.7) then kit:tuft({ at = cf }) else kit:flower({ at = cf, family = "blossom" }) end end,
})

kit:shaft({ to = V3(3, 2, 14), width = 6, strength = 0.1 })
kit:motes({ at = CF(0, 10, 4), size = V3(60, 16, 50) })
StudLight.apply("dusk", { view = view, key = "back-left", elevation = 20, focus = focus })
StudLight.frame(view, focus, 52)
kit:spawn({ at = CF(-12, 2.7, 33) })
print(kit:finish().text)
