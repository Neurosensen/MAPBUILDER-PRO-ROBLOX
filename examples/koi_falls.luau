--[[
	Koi Falls: the water scene. A two-step waterfall into a pond that is cut open at the front.

	The plan it follows
	  Owner hue    mint and teal, water and leaves together, over half the picture
	  Answer       orange, in very small doses: the fish, a few flowers, one lantern
	  Values       mostly middle; white only where water breaks
	  Silhouette   cliff with the falls back left, trees stepping down to a jetty on the right
	  Light        noon, from the side and a little in front, so the falling water is lit

	Worth copying
	  The pond floor gets darker with depth. That is paint, not transparency.
	  White is saved for four places: streaks, foam, the shoreline and the waterline round posts.
	  The front is cut, so you see inside: fish, weed, bubbles, the slope of the floor.
	  Water moves in 10 steps a second. Trees do not.
]]
local RS = game:GetService("ReplicatedStorage")
local StudKit, StudLight = require(RS.StudKit), require(RS.StudLight)
require(RS.StudWater)(StudKit)
local V3, CF, Angles = Vector3.new, CFrame.new, CFrame.Angles

local focus = V3(-1, 2, 2)
local view = CFrame.lookAt(V3(21, 21, 66), focus)
local KEY, ELEVATION = -118, 46
local kit = StudKit.new({
	parent = workspace, name = "KoiFalls", seed = 9, sun = StudLight.sunDirection(view, KEY, ELEVATION),
	palette = {
		grass = "#5F9C66", leaf = "#4F8F62", lime = "#A9C45A", rock = "#7E8B80", cliff = "#6B6660", dirt = "#6A5148", sand = "#C9B98C",
		water = "#6DB5A6", deep = "#23585C", wood = "#8E735A", trunk = "#5E4438", trim = "#3C4A52", accent = "#E9813F", path = "#D8C79A",
	},
})

-- Ground: a cliff at the back, a bowl in the middle, open at the front
local TOP, POND = 15.3, 1.1
local function bowl(x, z)
	local dx, dz = (x + 3) / 23, (z - 14) / 21
	return math.sqrt(dx * dx + dz * dz) + math.noise(x * 0.09, z * 0.09, 4) * 0.22
end
local ground = kit:terrain({
	cells = { 17, 15 }, cell = 4, step = 2, border = true, stones = "rock", patches = 0.05, vines = "leaf", base = -6,
	level = function(x, z)
		if z < -14 then
			if math.abs(x + 10) < 6 then return if z < -26 then 8 else 7 end -- the channel that feeds the falls
			return if x < 6 then 8 elseif x < 16 then 6 else 4
		end
		if math.abs(x + 10) < 8 and z < 2 then return -2 end -- the pool at their foot
		local b = bowl(x, z)
		if b < 1 then return if b < 0.42 then -4 elseif b < 0.62 then -3 elseif b < 0.82 then -2 else -1 end
		return if x > 20 or z > -6 then 1 else 2
	end,
	top = function(x, z, l) return if l < 0 then "sand" elseif x > 21 and z > -4 and z < 8 then "path" else "grass" end,
	side = function(_, _, hi, lo) return if hi - lo > 3 then "cliff" else "dirt" end,
})
local on = ground.place

-- Water: one pond, one channel above it, and the falls between them
kit:water({ ground = ground, y = POND, where = function(_, z) return z > -14 end, cut = true, murk = 10, swim = true })
kit:water({ ground = ground, y = TOP, where = function(x, z) return z < -14 and math.abs(x + 10) < 6 end, web = 0, name = "Channel" })
kit:waterfall({
	at = CF(-10, TOP, -14) * Angles(0, math.pi, 0), width = 9, rocks = "rock", shoulder = 3.4,
	steps = { { drop = 6.4, throw = 1.5, ledge = 4 }, { drop = TOP - POND - 6.4, throw = 1.8 } },
})

-- Boulders in the water, each with its pale ring
for _, r in { { -21, 2, 6 }, { 8, -3, 5 }, { 0, -6, 3.4 }, { 17, 20, 4 } } do
	kit:rock({ at = CF(r[1], POND - r[3] * 0.42, r[2]), size = r[3], family = "rock" })
	kit:waterline({ at = CF(r[1], POND, r[2]), size = r[3] * 0.92 })
end

-- The jetty, with somebody's things left on it
kit:pier({ points = { V3(26, 2.5, 2), V3(17, 2.5, 3), V3(8, 2.5, 8) }, width = 5, water = POND, bottom = -8 })
kit:lantern({ at = CF(9.4, 2.5, 5.4), style = "stand", family = "trim", range = 14 })
kit:barrel({ at = CF(19.6, 2.5, 4.4) })
kit:crate({ at = on(28, -3, 20) })

-- What lives in it
kit:fish({ path = { V3(-14, -1, 16), V3(-2, -2.4, 21), V3(6, -1.4, 17), V3(-4, -0.4, 8) }, length = 3.4, start = 0.3 })
kit:fish({ path = { V3(4, -3.6, 23), V3(-10, -4.6, 24), V3(-14, -3.4, 18), V3(0, -3, 16) }, length = 3, start = 0.75, family = "accent", speed = 2.1 })
kit:fish({ path = { V3(-6, 0, 6), V3(2, 0, 10), V3(-4, 0, 14), V3(-13, 0, 9) }, length = 2.6, start = 0.1, family = "foam", patch = "koi" })
for _, w in { { -14, 25, 6 }, { -10, 26, 4 }, { 5, 26, 5 }, { 11, 25, 4 }, { -18, 20, 4 } } do
	kit:weed({ at = on(w[1], w[2], 0), height = w[3] })
end
kit:bubbles({ at = on(-3, 25.5, 0), height = POND + 7, count = 9 })
for _, r in { { -7, 26, 2.6 }, { 1, 25, 2 }, { 8, 26.5, 1.8 } } do
	kit:rock({ at = on(r[1], r[2], 0), size = r[3], family = "rock" })
end
for i, p in { { 12, 14 }, { 15, 12.5 }, { 11.4, 17 }, { -20, 11 }, { -18, 13.4 }, { 6, 4 }, { -16, 22 } } do
	kit:lily({ at = CF(p[1], POND, p[2]), size = 2 + i % 3 * 0.5, flower = if i == 2 or i == 5 then "blossom" else nil })
end

-- Green on three sides, with lime where the sun catches it
for _, t in { { -28, -4, 15, 5.6, "leaf" }, { 24, -20, 17, 6.4, "leaf" }, { 2, -24, 12, 5, "lime" }, { 31, -10, 11, 4.4, "lime" }, { -29, -24, 13, 5, "leaf" } } do
	kit:sway(kit:tree({ at = on(t[1], t[2], 0), height = t[3], crown = t[4], family = t[5] }), 0.5, 6.5)
end
for _, b in { { -29, 9, 2.6, "lime" }, { -30, 20, 2.2, "leaf" }, { 8, -11, 2.4, "lime" }, { 14, -11, 3, "leaf" }, { 18, -9, 2, "lime" }, { 25, 25, 2.2, "lime" }, { -23, -10, 2.6, "lime" } } do
	kit:bush({ at = on(b[1], b[2], 0), size = b[3], family = b[4] })
end
kit:scatter({
	ground = ground, count = 34, gap = 4, seed = 5, where = function(x, z, l) return l >= 1 and not (x > 20 and z > -5 and z < 9) and not (math.abs(x + 10) < 9 and z < -6) end,
	place = function(cf, rng) if rng:chance(0.72) then kit:tuft({ at = cf }) else kit:flower({ at = cf, family = "accent" }) end end,
})

kit:shaft({ to = V3(-4, 1, 6), width = 6, strength = 0.09 })
kit:drift({ at = CF(0, 12, 4), size = V3(60, 18, 44), count = 24, family = "lime", block = 0.4, wind = V3(2.4, -1.2, 1) })
StudLight.apply("noon", { view = view, key = KEY, elevation = ELEVATION, focus = focus })
StudLight.frame(view, focus, 44)
kit:spawn({ at = on(26, 4, 90) })
print(kit:finish().text)
