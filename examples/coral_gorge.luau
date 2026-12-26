--[[
	Coral Gorge: a sunny walk-through scene.

	What to notice
	  * One hue owns the ground (mint), its opposite owns the trees (coral), and
	    everything else stays quiet. Lamps and the teal roofs are the only accents.
	  * Three depths: dark tree close by, the mill and the walker in the middle,
	    the broken gate fading into haze at the end of the path.
	  * The sun comes from behind and to the left of the camera's view, so walls
	    get bright edges, shadows run toward you and light shafts are visible.
]]
local RS = game:GetService("ReplicatedStorage")
local StudKit = require(RS.StudKit)
local StudLight = require(RS.StudLight)
local V3, CF, Angles = Vector3.new, CFrame.new, CFrame.Angles

local view = CFrame.lookAt(V3(5, 13, 76), V3(-3, 9.5, 0))
local focus = V3(-2, 8, 8)
local sun = StudLight.sunDirection(view, -58, 33)

local kit = StudKit.new({
	parent = workspace, name = "CoralGorge", seed = 11, sun = sun,
	palette = {
		grass = "#58B98C", path = "#E7C596", dirt = "#8B5344", cliff = "#C98C66", rock = "#8189A8",
		stone = "#E9DBBB", maple = "#F4836C", amber = "#F6AE58", pine = "#2E8C86", trunk = "#6A4138",
		roof = "#2FA3A8", trim = "#46406F", wood = "#A5673F", water = "#4FD3C6", clay = "#D9774F", leaf = "#3F9F72",
	},
})

local function middle(z) return 7 * math.sin(z * 0.035) end
local function wobble(z, k) return math.noise(z * 0.11, k * 3.7, 0.5) * 3.2 end

---------------------------------------------------------------- ground
local ground = kit:terrain({
	at = CF(0, 0, -20), cells = { 38, 50 }, step = 2, stones = "rock", vines = "leaf", patches = 0.07,
	level = function(x, zLocal)
		local z = zLocal - 20
		local d = x - middle(z)
		local calm = math.clamp((math.abs(z + 8) - 12) / 10, 0, 1) -- no wobble beside the mill
		if d > -21 + wobble(z, 1) * calm and d < -11.5 + wobble(z, 2) * calm then
			return 0 -- stream bed
		elseif math.abs(d) < 9 + wobble(z, 3) then
			return 1 -- path
		elseif d > 0 and d < 21 + wobble(z, 4) then
			return 2
		elseif d < 0 and d > -40 + wobble(z, 5) then
			return if d > -13 then 1 else 2
		end
		-- cliffs: sampled on a coarse grid and in tall steps, so they stay chunky and cheap
		local cx, cz = math.floor(x / 12) * 12, math.floor(z / 12) * 12
		local far = math.max(0, math.abs(d) - (if d > 0 then 21 else 40))
		local rise = 6 + far * 0.22 + math.noise(cx * 0.06, cz * 0.05, 3) * 8 + (if z < -40 then 3 else 0)
		return math.clamp(math.floor(rise / 3 + 0.5) * 3, 5, 17)
	end,
	top = function(x, zLocal, level)
		local z = zLocal - 20
		return if level == 1 and math.abs(x - middle(z)) < 9 then "path" elseif level == 0 then "path" else "grass"
	end,
	side = function(_, _, hi, lo) return if hi - lo > 2 or hi > 3 then "cliff" else "dirt" end,
})
local function on(x, z, yaw) return ground.place(x, z + 20, yaw) end -- world x,z to a spot on the ground

-- water: see-through slab over the stream bed, with foam where it meets the wheel
kit:group("Stream", CF(), function(m)
	for z = -120, 72, 8 do
		kit:block(m, V3(17, 0.6, 8), CF(middle(z) - 16.6, 1.15, z), kit:family("water")[3 + (z / 8) % 2], { transparency = 0.22, shadow = false, name = "Water", plain = true })
	end
	local rng = StudKit.Rng.new(5)
	for _ = 1, 26 do
		local z = rng:range(-60, 60)
		kit:block(m, V3(rng:range(1, 3), 0.12, rng:range(0.4, 0.9)), CF(middle(z) - 16.4 + rng:range(-3.6, 3.6), 1.5, z), kit:family("cloud")[4], { shadow = false, name = "Foam" })
	end
end)

local stones = {}
for z = 70, -96, -6 do
	table.insert(stones, V3(middle(z) + 1.4 * math.sin(z * 0.2), 2, z))
end
kit:steppingStones({ points = stones, family = "stone", foot = "path", spacing = 7, width = 4.4 })

---------------------------------------------------------------- the mill
local bank = middle(-8) - 21.4 -- the mill stands right on the water's edge
local millAt = CF(bank, 4, -8) * Angles(0, math.rad(-90), 0) -- front faces the path
kit:house({
	name = "Mill", at = millAt, width = 18, depth = 13, height = 12, rise = 8.4, family = "stone", quoins = "rock", plinth = "rock", trim = "trim", roof = "roof",
	front = {
		{ x = -5.2, w = 4.4, h = 7.6, arch = true, frame = "trim", fill = "door", door = "maple" },
		{ x = -0.2, y = 5, w = 3, h = 3.4, frame = "trim", fill = "glow" },
	},
	left = { { x = 0, y = 5, w = 3, h = 3.4, frame = "trim", fill = "glow" } },
	right = { { x = 0, y = 5, w = 3, h = 3.4, frame = "trim", fill = "glow" } },
})
kit:tower({ at = millAt * CF(5, 13, 8), radius = 1.5, height = 8.4, family = "clay", brick = 1, cap = "trim" })
kit:light(kit:block(kit.parent, V3(0.2, 0.2, 0.2), millAt * CF(-0.2, 7, -2), Color3.new(), { transparency = 1, name = "WindowSpill" }), { range = 14, brightness = 1.4 })
do
	-- the wheel turns about its own middle, so its model gets that pivot
	local hub = millAt * CF(5.6, 3.4, -3.4)
	local wheel = kit:model("Wheel", hub)
	local R, n = 6.2, 14
	for i = 1, n do
		local arm = hub * Angles(0, 0, i / n * 2 * math.pi)
		kit:block(wheel, V3(0.5, R - 0.6, 0.5), arm * CF(0, R / 2, 0), kit:family("wood")[2 + i % 2], { name = "Spoke" })
		for _, z in { -1.5, 1.5 } do
			kit:block(wheel, V3(2 * math.pi * R / n + 0.1, 0.7, 0.5), arm * CF(0, R - 0.4, z), kit:family("wood")[3 + i % 2], { name = "Rim" })
		end
		kit:block(wheel, V3(0.4, 1.9, 3.4), arm * CF(0, R - 0.1, 0), kit:family("wood")[4], { name = "Paddle" })
	end
	kit:block(wheel, V3(5.4, 1.6, 1.6), hub * CF(0, 0, 0.8) * Angles(0, math.rad(90), 0), kit:family("trim")[2], { shape = "Cylinder", name = "Hub" })
	kit:spin(wheel, V3(0, 0, 1), 11)
end
-- plank bridge from the path to the mill door
kit:group("Bridge", CF(bank + 5, 2, -13.2), function(m)
	for i = 0, 7 do
		kit:block(m, V3(1.38, 0.45, 5), CF(bank + 0.6 + i * 1.45, 3.4 + 0.8 * math.sin(i / 7 * math.pi), -13.2) * Angles(0, 0.03 * (i % 3 - 1), 0), kit:family("wood")[3 + i % 2], { studs = "top", collide = true, name = "Plank" })
	end
	for _, z in { -15.8, -10.6 } do
		kit:fence({ from = V3(bank + 1.4, 3.4, z), to = V3(bank + 11, 3.4, z), height = 2.6, post = 3.2 })
	end
end)

---------------------------------------------------------------- the broken gate
local gate = CF(middle(-52), 2, -52)
kit:group("Gate", gate, function()
	kit:wall({
		at = gate, width = 40, height = 25, depth = 5, brick = 2, family = "stone", relief = 0.3, plinth = "rock",
		top = function(x) return 21 + 5 * math.noise(x * 0.16, 1.3, 0) * 2 - math.max(0, math.abs(x) - 11) * 0.55 end,
		openings = {
			{ x = 0, w = 13, h = 18, arch = true, frame = "trim" },
			{ x = -14, y = 9, w = 3, h = 5, arch = true, frame = "trim" }, { x = 14, y = 9, w = 3, h = 5, arch = true, frame = "trim" },
		},
	})
	for i, p in { V3(-11, 0, 9), V3(12, 0, 8), V3(9.5, 0, 12.5) } do
		kit:rock({ at = gate * CF(p) * Angles(0, i, 0), size = 5 - i * 0.7, family = "stone", layers = 2 })
	end
end)

---------------------------------------------------------------- trees
local function tree(x, z, h, crown, fam, style, detail)
	return kit:tree({ at = on(x, z, x * 31), height = h, crown = crown, family = fam, style = style, detail = detail })
end
local hero = tree(24, 45, 25, 10, "maple") -- dark frame on the near right
kit:sway(hero, 0.5, 6)
tree(middle(-24) - 36, -25, 21, 7.4, "amber")
tree(middle(6) + 17, 10, 15, 5.4, "maple")
tree(middle(-22) + 15, -21, 17, 6.2, "amber")
tree(middle(-36) - 28, -34, 18, 7, "maple")
tree(middle(-40) + 19, -44, 14, 5, "maple", nil, 0.7)
tree(middle(-70) - 14, -74, 16, 6, "amber", nil, 0.6)
tree(middle(-74) + 14, -80, 18, 6.4, "maple", nil, 0.6)
kit:scatter({
	ground = ground, count = 26, gap = 9, seed = 4,
	where = function(_, z, l) return l >= 6 and z - 20 < 40 end,
	place = function(cf, rng, i)
		if i % 4 == 0 then
			kit:tree({ at = cf, height = rng:range(11, 16), crown = rng:range(4.6, 6.4), family = if i % 8 == 0 then "amber" else "maple", detail = 0.45 })
		else
			kit:tree({ at = cf, height = rng:range(12, 21), crown = rng:range(3.6, 5), style = "pine", family = "pine", detail = 0.45 })
		end
	end,
})

---------------------------------------------------------------- small life
local function notPath(x, z, l) return l >= 1 and l <= 3 and math.abs(x - middle(z - 20)) > 8 and z - 20 < 62 end
kit:scatter({ ground = ground, count = 60, gap = 4, seed = 7, where = notPath, place = function(cf, rng)
	kit:tuft({ at = cf, size = rng:range(1.3, 2.4), family = if rng:chance(0.7) then "leaf" else "pine" })
end })
kit:scatter({ ground = ground, count = 22, gap = 5, seed = 9, where = notPath, place = function(cf) kit:flower({ at = cf, family = "maple", size = 1.8 }) end })
kit:scatter({ ground = ground, count = 13, gap = 11, seed = 12, where = notPath, place = function(cf, rng)
	if rng:chance(0.5) then kit:bush({ at = cf, size = rng:range(1.8, 2.8), family = "leaf" }) else kit:rock({ at = cf, size = rng:range(2.4, 4.4) }) end
end })

-- two prop clusters: one tall, a few middling, something small, one bright thing
kit:signpost({ at = on(middle(40) - 11, 41, 200), tags = { "maple", "water", "accent" } })
kit:barrel({ at = on(middle(33) + 12.5, 33) }) kit:crate({ at = on(middle(29) + 13.6, 29.4, 14), size = 3.4 })
kit:crate({ at = on(middle(29) + 13.2, 29.2, 40) * CF(0, 3.4, 0), size = 2.4 }) kit:lantern({ at = on(middle(29) + 11, 26.6) })
kit:sacks({ at = on(middle(33) + 15.6, 32.6, 30), family = "path" })
kit:crate({ at = on(bank - 3, 5.5, 20), size = 3 }) kit:barrel({ at = on(bank - 6.4, 4.6) }) kit:sacks({ at = on(bank - 3.4, 9.4, 70), family = "path" })
for _, z in { 18, -16, -40 } do
	kit:lantern({ at = CF(middle(z) + 9.6, 4, z) * Angles(0, math.rad(90), 0), style = "post", height = 8 })
end
kit:fence({ from = V3(middle(4) + 11, 4, 3), to = V3(middle(-12) + 11, 4, -14) })

---------------------------------------------------------------- the pot walker
local route = {}
for _, p in { { 3.6, 34 }, { 4.2, 12 }, { 3.6, -14 }, { 0, -24 }, { -3.6, -14 }, { -4.2, 12 }, { -3.6, 34 }, { 0, 42 } } do
	table.insert(route, V3(middle(p[2]) + p[1], 2.05, p[2]))
end
kit:walker({
	name = "PotWalker", at = CF(route[1]), hip = 6.2, girth = 1.35, spread = 1.35, speed = 4.4, cycle = 1.9, path = route, steps = 24,
	legs = { { x = 2.5, z = -2.3 }, { x = -2.5, z = -2.3 }, { x = 2.5, z = 2.3 }, { x = -2.5, z = 2.3 } },
	frame = "trim", plate = "roof", joint = "stone",
	body = function(k, body, cf)
		k:tower({ at = cf * CF(0, -0.4, 0), radius = 3, taper = 1.28, height = 5.2, brick = 1.05, family = "clay", collision = "none", bands = { { from = 1.9, to = 2.9, family = "stone" } }, cap = "clay" })
		k:block(body, V3(0.5, 6.4, 6.4), cf * CF(0, 4.7, 0) * Angles(0, 0, math.rad(90)), k:family("dirt")[2], { shape = "Cylinder", name = "Soil" })
		k:block(body, V3(5.4, 0.9, 5.4), cf * CF(0, -0.8, 0), k:family("trim")[2], { name = "Chassis" })
		-- two round windows that read as eyes
		for _, e in { -1, 1 } do
			local eye = cf * CF(e * 1.35, 2.9, -3.32) * Angles(math.rad(8), math.rad(-e * 22), 0)
			k:block(body, V3(0.5, 1.7, 1.7), eye * Angles(0, math.rad(90), 0), k:family("trim")[2], { shape = "Cylinder", name = "EyeRim" })
			local lens = k:block(body, V3(0.6, 1.2, 1.2), eye * Angles(0, math.rad(90), 0), k:family("lamp")[4], { shape = "Cylinder", material = Enum.Material.Neon, shadow = false, name = "Eye" })
			if e == 1 then k:light(lens, { brightness = 1.2, range = 12 }) end
		end
		local cargo = k:tree({ at = cf * CF(0, 4.8, 0), height = 10, crown = 4.3, family = "maple", girth = 1.2 })
		k:sway(cargo, 3.2, 1.9, V3(0, 0, 1))
		local lamp = k:lantern({ at = cf * CF(3.6, 4.6, -1.6), style = "hang", range = 14 })
		k:sway(lamp, 9, 1.9, V3(1, 0, 0.4))
		for i, p in { V3(-2, 5, 1.4), V3(1.4, 5, 2.2), V3(-1.6, 5, -1.9) } do
			k:tuft({ at = cf * CF(p), size = 1.4, seed = i })
		end
	end,
})

---------------------------------------------------------------- air
for _, p in { { -2, -44, 7 }, { 5, -49, 5 }, { -9, -30, 8 }, { 8, -8, 6 }, { -14, 14, 7 } } do
	kit:shaft({ to = V3(middle(p[2]) + p[1], 2, p[2]), length = 52, width = p[3], strength = 0.12 })
end
kit:motes({ at = CF(0, 12, 8), size = V3(50, 22, 80), rate = 12 })
kit:drift({ at = CF(0, 16, 14), size = V3(70, 30, 90), count = 46, family = "maple", block = 0.62, wind = V3(4.5, -1.7, 2.6) })
for i, c in { { -150, 118, -330, 92 }, { 20, 150, -400, 120 }, { 170, 126, -300, 84 }, { -60, 178, -260, 70 }, { 95, 190, -240, 60 } } do
	kit:cloud({ at = CF(c[1], c[2], c[3]), size = c[4], slabs = 5 + i % 3 })
end

StudLight.apply("golden", { view = view, key = -58, elevation = 33 })
StudLight.frame(view, focus, 52)
kit:spawn({ at = on(middle(50) + 1, 50, 0) })
print(kit:finish().text)
