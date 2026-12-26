--[[
	Snow Ramen: one small building at night. Built from the guide alone, as a test of it.

	The plan it follows
	  Owner hue    blue snow and air, about two thirds
	  Answer       amber windows and lamps; the red curtain is the accent
	  Values       dark and middle everywhere, only the shopfront is light
	  Silhouette   steep snowy roof in the middle, tall pines behind, a lamp post on the right
	  Light        night preset, moon from the back right, warm spill on the snow

	Worth copying: the snow is just another row of blocks laid along the roof slope,
	and the curtain is five hanging models that each sway on their own.
]]
local RS = game:GetService("ReplicatedStorage")
local StudKit, StudLight = require(RS.StudKit), require(RS.StudLight)
require(RS.StudCity)(StudKit)
local V3, CF, Angles = Vector3.new, CFrame.new, CFrame.Angles

local focus = V3(0, 7, -2)
local view = CFrame.lookAt(V3(20, 13, 44), focus)
local sun = StudLight.sunDirection(view, "back-right", 42)
local kit = StudKit.new({
	parent = workspace, name = "SnowRamen", seed = 8, sun = sun,
	palette = {
		snow = "#A9BAD6", stone = "#6F7C96", wood = "#7A5140", trunk = "#5A4038", trim = "#39405E", roof = "#4B587C",
		pine = "#3E6F74", cloth = "#D8483C", lamp = "#FFB45C", rock = "#7484A2", path = "#8E9BB4",
	},
})
local ground = kit:terrain({
	cells = { 20, 18 }, cell = 4, step = 1.5, stones = "rock", patches = 0.07,
	level = function(x, z)
		return if z < -20 then 5 elseif z < -14 or math.abs(x) > 28 then 3 elseif math.abs(x) > 19 then 2 else 1
	end,
	top = function(x, z, l) return if l == 1 and math.abs(x - 2) < 5 and z > 4 then "path" else "snow" end,
	side = function() return "stone" end,
})
local on = ground.place

-- the shop
local shop, top = kit:house({
	at = on(0, 4, 180), width = 22, depth = 13, height = 9, rise = 7,
	family = "wood", quoins = "trim", plinth = "rock",
	front = {
		{ x = -6.6, y = 0, w = 4, h = 7, frame = "trim", fill = "door" },
		{ x = 2.6, y = 3, w = 10, h = 4.5, frame = "trim", fill = "glow" },
	},
	left = { { x = 0, y = 3, w = 4, h = 3.4, frame = "trim", fill = "glow" } },
	right = { { x = 0, y = 3, w = 4, h = 3.4, frame = "trim", fill = "glow" } },
})
-- the light that comes out of the big window
local spill = kit:block(shop, V3(0.2, 0.2, 0.2), on(-2.6, 6, 180) * CF(0, 5, 0), Color3.new(), { transparency = 1, shadow = false, name = "Spill" })
kit:light(spill, { range = 20, brightness = 2.4 })
-- snow on the roof: a thicker, broken row of blocks along each slope
kit:group("RoofSnow", top, function(m)
	local rng = kit:rngFor("snow", top)
	for side = 0, 1 do
		local face = top * Angles(0, side * math.pi, 0) * CF(0, 7.4, 0) * Angles(math.rad(-47), 0, 0)
		for r = 1, 6 do
			for _, p in StudKit.layCourse(rng, -12.2, 12.2, 2, 0.7) do
				if r < 5 or rng:chance(0.55) then
					kit:block(m, V3(p[2] - p[1] - 0.05, 0.7, 1.95), face * CF((p[1] + p[2]) / 2, 0.75, -(r - 0.35) * 1.85),
						kit:shade("snow", 0.62, rng, 0.3), { studs = "top", name = "Snow" })
				end
			end
		end
	end
end)
-- curtain over the counter window, swaying a little
local rail = on(-2.6, 5.4, 180) * CF(0, 8.4, 0)
for i = -2, 2 do
	local flap = kit:model("Curtain", rail * CF(i * 1.9, 0, 0))
	kit:block(flap, V3(1.8, 2.2, 0.2), rail * CF(i * 1.9, -1.1, 0),
		kit:family("cloth")[if i % 2 == 0 then 3 else 2], { name = "Flap" })
	kit:sway(flap, 5, 3.4, V3(1, 0, 0))
end
kit:sign({ at = on(0, 4.6, 180) * CF(0, 12, -0.6), text = "RAMEN", pixel = 0.55, family = "lamp", range = 14 })
for i = 0, 3 do
	local s = on(1.4 - i * 2.6, 8.4, 0)
	kit:block(kit.root, V3(1.3, 0.4, 1.3), s * CF(0, 2.2, 0), kit:family("cloth")[3], { studs = "top", collide = true, name = "Stool" })
	kit:block(kit.root, V3(0.4, 2.1, 0.4), s * CF(0, 1.05, 0), kit:family("trim")[2], { name = "Leg" })
end
kit:lantern({ at = on(9.4, 5.4, 0) * CF(0, 8.6, 0), style = "hang", range = 12 })
kit:lantern({ at = on(17, 13, 60), style = "post", height = 9, range = 20, brightness = 2 })
kit:crate({ at = on(12, 6, 20), family = "wood" })
kit:barrel({ at = on(14.6, 9, 0) })
kit:steam({ at = on(-6, -2, 0) * CF(0, 15, 0), size = 1.4, opacity = 0.14 })
-- pines, big at the back, one dark one close by
for i, p in { { -30, -28, 24 }, { -19, -26, 19 }, { -6, -30, 27 }, { 8, -27, 21 }, { 20, -30, 25 }, { 32, -26, 20 }, { -32, -4, 18 } } do
	kit:tree({
		at = on(p[1], p[2], 0), height = p[3], crown = p[3] * 0.3, style = "pine", detail = 0.5,
		family = if i % 3 == 0 then "snow" else "pine",
	})
end
kit:scatter({
	ground = ground, count = 14, gap = 6, seed = 4,
	where = function(x, _, level) return level == 2 or (level == 1 and math.abs(x) > 12) end,
	place = function(cf, rng)
		kit:rock({ at = cf, size = rng:range(1.4, 2.6), family = if rng:chance(0.5) then "snow" else "rock" })
	end,
})
kit:drift({ at = CF(0, 14, 10), size = V3(70, 30, 60), count = 70, family = "snow", block = 0.34, wind = V3(1.2, -3.2, 0.6) })

StudLight.apply("night", { view = view, key = "back-right", elevation = 42, focus = focus })
StudLight.frame(view, focus, 48)
kit:spawn({ at = on(2, 26, 0) })
print(kit:finish().text)
