--[[
	Sunken Gate: a scene that sits entirely under water.

	The plan it follows
	  Owner hue    blue-green, nearly everything
	  Answer       coral pink and one orange shoal, close to the camera where colour survives
	  Values       pale in the distance, dark up close: the ladder is steeper than in air
	  Silhouette   a broken gate against the glow, weed reaching up on both sides
	  Light        reef preset: only from above, in shafts, with a moving net on the floor

	Worth copying
	  Distance is the whole effect. Far things lose their colour first, then their outline.
	  Everything leans and rises: weed sways slowly, bubbles climb, fish circle. Nothing drops fast.
	  The lamps still burn. One impossible warm light tells the story.
]]
local RS = game:GetService("ReplicatedStorage")
local StudKit, StudLight = require(RS.StudKit), require(RS.StudLight)
require(RS.StudWater)(StudKit)
local V3, CF = Vector3.new, CFrame.new

local focus = V3(0, 9, -8)
local view = CFrame.lookAt(V3(9, 7, 40), focus)
local SURFACE = 32
local kit = StudKit.new({
	parent = workspace, name = "SunkenGate", seed = 12, sun = StudLight.sunDirection(view, "back-left", 68),
	palette = {
		sand = "#A99F7C", stone = "#A9B8AC", rock = "#5E7C84", trim = "#4B6A78", water = "#4FA9B4", deep = "#1C566C",
		weed = "#3F9C78", coral = "#FF6F61", koi = "#F29A4A", lamp = "#FFD08A", wood = "#6E6A5C",
	},
})
local ground = kit:terrain({
	cells = { 22, 18 }, cell = 4, step = 1.5, stones = "rock", patches = 0.06,
	level = function(x, z)
		local dune = math.noise(x * 0.05, z * 0.05, 7) * 3
		local rim = math.max(0, math.abs(x) - 22) * 0.35 + math.max(0, -z - 18) * 0.3
		return math.max(0, math.floor(dune + rim + 0.6))
	end,
	top = function() return "sand" end, side = function() return "rock" end,
})
local on = ground.place
kit:water({ ground = ground, y = SURFACE, murk = 60, web = 0.8, clear = 0.3, lit = true, glints = 0.3, shore = false, swim = true })

-- The gate: two worn walls and an arch, one shoulder broken off
kit:wall({
	at = on(0, -9, 180), width = 30, height = 22, depth = 4, brick = 2, relief = 0.4, spread = 0.45, plinth = "trim",
	openings = { { x = 0, y = 0, w = 10, h = 14, arch = true, frame = "trim" } },
	top = function(x) return 19 + math.sin(x * 0.7) * 1.5 - math.max(0, -x - 5) * 1.3 end,
	shade = function(_, v) return v * 0.3 - 0.2 end,
})
for i, p in { { -15, 4, 9 }, { 17, 6, 5 }, { 16, -24, 14 }, { -13, -27, 11 } } do
	kit:tower({ at = on(p[1], p[2], 0), radius = 2.2, height = p[3], family = "stone", brick = 1.6, seed = i })
end
kit:curvedWall({ points = { V3(-30, 1.4, -10), V3(-24, 1.4, 2), V3(-25, 1.4, 14) }, height = 5, family = "stone", top = function(s) return 5 - s * 0.14 end })
-- a fallen drum of column, half buried
kit:group("Fallen", on(8, 13, 0), function(m)
	for i = 0, 2 do
		kit:block(m, V3(2.6, 3.6, 3.6), on(8 + i * 2.75, 13 - i * 0.8, 16) * CF(0, 1.1, 0), kit:shade("stone", 0.4 + i * 0.1, kit:rngFor("drum", on(i, 0, 0))), { shape = "Cylinder", collide = true })
	end
end)
-- the lamps that should have gone out
kit:lantern({ at = on(-3.6, -12, 0) * CF(0, 12.6, 6.4), style = "hang", range = 20, brightness = 2.2 })
kit:lantern({ at = on(9.4, -3, 0), style = "stand", range = 14 })

for i, w in { { -11, 17, 10 }, { -14, 14, 13 }, { -7, 21, 6 }, { 19, 16, 11 }, { 23, 9, 14 }, { 12, 22, 5 }, { -21, -6, 13 }, { 24, -14, 15 }, { -27, -20, 14 }, { 5, -22, 9 } } do
	kit:weed({ at = on(w[1], w[2], i * 40), height = w[3], blades = 5 })
end
for i, c in { { -4.6, 23, 3.6 }, { 15, 19, 3.2 }, { -17, 9, 4 }, { 12, 3, 2.6 }, { -8, 5, 2.4 }, { 21, 1, 4 } } do
	kit:coral({ at = on(c[1], c[2], i * 70), size = c[3] * 1.7, family = if i % 3 == 0 then "koi" else "coral" })
end
for _, r in { { -12, 21, 4 }, { 18, 21, 5 }, { -20, 1, 5 }, { 25, -6, 7 }, { 3, 25, 2 } } do
	kit:rock({ at = on(r[1], r[2], 0), size = r[3] })
end
kit:bubbles({ at = on(13, 16, 0), height = SURFACE, count = 16 })
kit:bubbles({ at = on(-16, -14, 0), height = SURFACE, count = 14, spread = 2 })

-- a shoal: one loop, a little spread, staggered starts
for i = 0, 8 do
	local up, out = (i % 3) * 1.5, (i % 4) * 1.3
	kit:fish({
		path = { V3(-9 - out, 9 + up, 10), V3(2, 11 + up, 15 + out), V3(12 + out, 9 + up, 4), V3(1, 8 + up, -17 - out), V3(-10 - out, 12 + up, -4) },
		length = 2.2 + (i % 3) * 0.3, family = "koi", speed = 5, start = i * 0.035, seed = i,
	})
end
kit:fish({ path = { V3(20, 17, -10), V3(-20, 19, -20), V3(-24, 16, 0), V3(6, 18, 4) }, length = 6, family = "trim", patch = "stone", speed = 3, start = 0.05 })

for i, s in { { -8, 6, 7 }, { 4, -2, 9 }, { 15, -14, 6 }, { -20, -12, 7 } } do
	kit:shaft({ to = V3(s[1], 1, s[2]), length = 30, width = s[3] * 0.6, spread = 2, strength = 0.1 + (i % 2) * 0.04, color = Color3.fromHex("#BFF4EC") })
end
kit:motes({ at = CF(0, 11, 8), size = V3(56, 22, 46), rate = 9, color = Color3.fromHex("#CFF7EE") })
StudLight.apply("reef", { view = view, key = "back-left", focus = focus })
StudLight.frame(view, focus, 58)
kit:spawn({ at = on(4, 24, 0) })
print(kit:finish().text)
