--[[
	Lantern Quay: a night diorama on a slab.

	What to notice
	  * About four fifths of the picture is dark teal and plum. Light is the subject.
	  * Two light colours only, amber and cyan, plus one pink sign. Each has a
	    fixture you can point at and spills onto the blocks beside it.
	  * The back corner is tall and the front is low, so nothing hides anything.
	  * The canal doubles every light in the scene for the price of a few blocks.
]]
local RS = game:GetService("ReplicatedStorage")
local StudKit = require(RS.StudKit)
require(RS.StudCity)(StudKit)
local StudLight = require(RS.StudLight)
local V3, CF, Angles, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

local focus = V3(-5, 12, -6)
local view = CFrame.lookAt(V3(76, 70, 104), focus)
local sun = StudLight.sunDirection(view, -30, 48)

local kit = StudKit.new({
	parent = workspace, name = "LanternQuay", seed = 23, sun = sun,
	palette = {
		wallA = "#66696C", wallB = "#6E6468", wallC = "#6C706C", trim = "#3C3E4A", metal = "#575C64", road = "#4B4C56",
		stone = "#8C8F92", wood = "#7C5442", trunk = "#4C3A3C", cloth = "#D8574A", accent = "#E0A33E", leaf = "#3E6B5C",
		lamp = "#FFB255", cyan = "#54E6E4", pink = "#FF6FAE", water = "#1F4C5C", glass = "#26323F", rock = "#5D6470", roof = "#46566E",
	},
})
local HALF = 38
local quay = 10 -- the street stops here and the canal begins

---------------------------------------------------------------- base
-- One footprint for everything. The quay is only 5 deep, and the black well under
-- it leaves room for the upside-down lights that make the canal reflect.
kit:slab({ at = CF(0, 0, -2), width = HALF * 2, depth = 72, thick = 5.4, well = 27, core = false })
kit:block(kit.parent, V3(HALF * 2 - 1, 5, 47), CF(0, -2.7, -14), kit:family("trim")[1], { plain = true, collide = true, name = "Core" })
kit:block(kit.parent, V3(HALF * 2 - 1, 5, 5.4), CF(0, -3.2, 31), kit:family("trim")[1], { plain = true, collide = true, name = "Core" })
kit:wall({ at = CF(0, -5.4, quay + 0.4), width = HALF * 2 - 1, height = 5.4, depth = 1.4, family = "stone", brick = 1.8, relief = 0.25, shade = function(_, v) return v * 0.3 - 0.24 end, cap = "stone", capHeight = 0.8 })
kit:wall({ at = CF(0, -5.4, 28) * Angles(0, math.pi, 0), width = HALF * 2 - 1, height = 5, depth = 1.2, family = "stone", brick = 1.8, relief = 0.2, cap = "stone", capHeight = 0.6 })
kit:paving({ at = CF(0, -0.3, 31.4), width = HALF * 2 - 2, depth = 5, tile = 2.5, family = "road" })
kit:group("Canal", CF(), function(m)
	for i = 0, 7 do
		kit:block(m, V3(HALF * 2 / 8 - 0.1, 0.4, 17), CF(-HALF + (i + 0.5) * HALF * 2 / 8, -3.2, 19.2), kit:family("water")[2 + i % 2], { transparency = 0.5, shadow = false, plain = true, name = "Water" })
	end
end)

---------------------------------------------------------------- street
kit:paving({ at = CF(0, 0.5, -5.5), width = HALF * 2 - 2, depth = 30, tile = 3, family = "road", spread = 0.34 })
kit:crosswalk({ at = CF(9, 0.5, -3) * Angles(0, rad(90), 0), length = 9, stripes = 6 })
for _, x in { -24, 25 } do
	kit:rivets(kit.parent, CF(x, 0.6, 8.4), 20, 1.8, "stone", 0.7)
end

---------------------------------------------------------------- buildings: tall at the back left, stepping down
kit:building({
	name = "TeaHouse", at = CF(-19, 0.5, -21) * Angles(0, math.pi, 0), width = 30, depth = 15, floors = 5, ground = 9, floor = 6.6,
	family = "wallA", trim = "trim", front = { "window", "shop", "door", "shutter" }, shop = "lamp", lit = 0.5, glow = { "lamp", "lamp", "cyan" }, door = "cloth",
	upper = { "window", "window", "window", "air", "vent", "louvre" }, pipes = 3,
})
kit:building({
	name = "Workshop", at = CF(10, 0.5, -21) * Angles(0, math.pi, 0), width = 26, depth = 15, floors = 3, ground = 9.6, floor = 6.4,
	family = "wallB", trim = "trim", front = { "door", "shop", "window" }, shop = "cyan", lit = 0.25, glow = { "cyan", "lamp" }, door = "accent",
	upper = { "window", "air", "vent", "window", "louvre" }, pipes = 2,
})
kit:building({
	name = "Corner", at = CF(-26, 0.5, -7) * Angles(0, rad(-90), 0), width = 26, depth = 11, floors = 2, ground = 8.6, floor = 6.4,
	family = "wallC", trim = "trim", front = { "shutter", "window", "door" }, shop = "lamp", lit = 0.4, glow = { "lamp", "lamp", "pink" }, door = "roof",
	upper = { "window", "louvre", "window", "air" }, sides = true, pipes = 1,
})
kit:lattice({ at = CF(30.5, 0.5, -30), width = 9, depth = 9, height = 31, bay = 6.2, decks = 2 })
kit:tower({ at = CF(30.5, 31.5, -30), radius = 4.6, height = 7, brick = 1.2, family = "wood", cap = "metal", collision = "none", bands = { { from = 1.2, to = 2.2, family = "metal" }, { from = 5, to = 6, family = "metal" } } })
kit:antenna({ at = CF(30.5, 38.6, -30), height = 5, family = "lamp" })
kit:ladder({ at = CF(30.5, 0.5, -25.4) * Angles(0, math.pi, 0), height = 30 })

---------------------------------------------------------------- the tram line cuts across the back
kit:track({ from = V3(HALF, 0.5, -30), to = V3(-3, 0.5, -30), height = 25, span = 40 })
do
	local start = CF(33, 26.6, -30) * Angles(0, rad(90), 0) -- faces along -X
	local tram = kit:model("Tram", start)
	local f = kit:family("cloth")
	kit:block(tram, V3(5, 1, 13), start * CF(0, 0.2, 0), kit:family("trim")[1], { name = "Chassis" })
	kit:block(tram, V3(5.2, 1.9, 13.4), start * CF(0, 1.6, 0), f[3], { studs = "all", name = "Skirt" })
	kit:block(tram, V3(5.2, 1.2, 13.4), start * CF(0, 5.6, 0), f[4], { studs = "all", name = "Roof" })
	kit:block(tram, V3(4, 0.7, 9), start * CF(0, 6.5, 0), kit:family("metal")[3], { name = "Roof" })
	for i = 0, 5 do
		kit:block(tram, V3(5, 2.6, 1.7), start * CF(0, 3.8, -5.4 + i * 2.16), kit:family("lamp")[4], { material = Enum.Material.Neon, shadow = false, name = "Window" })
		kit:block(tram, V3(5.24, 2.6, 0.4), start * CF(0, 3.8, -6.5 + i * 2.16), f[2], { name = "Pillar" })
	end
	kit:block(tram, V3(5.24, 2.6, 0.5), start * CF(0, 3.8, 6.4), f[2], { name = "Pillar" })
	for _, e in { -1, 1 } do
		kit:block(tram, V3(0.8, 0.6, 0.3), start * CF(e * 1.6, 1.8, -6.8), kit:family("cyan")[4], { material = Enum.Material.Neon, shadow = false, name = "Headlight" })
	end
	local glow = kit:block(tram, V3(0.2, 0.2, 0.2), start * CF(0, 3, -7.6), Color3.new(), { transparency = 1, name = "Glow" })
	kit:light(glow, { brightness = 2, range = 20 })
	kit:shuttle(tram, 40, 9, 5)
end

-- a dark doorway in the tea house swallows the tram
kit:group("Portal", CF(-3.6, 26, -30), function(m)
	kit:block(m, V3(0.5, 8.4, 7), CF(-3.7, 29.4, -30), Color3.fromRGB(8, 9, 14), { shadow = false, name = "Dark" })
	for _, e in { -1, 1 } do
		kit:block(m, V3(1.4, 9.4, 1), CF(-3.5, 29.5, -30 + e * 4), kit:family("trim")[4], { studs = "all", name = "Jamb" })
	end
	kit:block(m, V3(1.8, 1.2, 9.6), CF(-3.4, 34.4, -30), kit:family("trim")[4], { studs = "all", name = "Lintel" })
	local strip = kit:block(m, V3(0.3, 0.35, 6.6), CF(-2.7, 33.5, -30), kit:family("lamp")[3], { material = Enum.Material.Neon, shadow = false, name = "Strip" })
	kit:light(strip, { range = 11, brightness = 1.4 })
end)

---------------------------------------------------------------- signs: one bright panel, the rest letters
-- the big one stands on the roof on legs, where nothing can get in front of it
kit:sign({ at = CF(-19, 41.6, -23) * Angles(0, math.pi, 0), text = "TEA", pixel = 1, family = "cyan", style = "panel", range = 24, brightness = 2 })
for _, x in { -24, -14 } do
	kit:block(kit.parent, V3(0.5, 7, 0.5), CF(x, 38.5, -24), kit:family("metal")[2], { name = "Strut" })
	kit:block(kit.parent, V3(0.4, 0.4, 7), CF(x, 38.6, -26.6) * Angles(rad(38), 0, 0), kit:family("metal")[3], { name = "Strut" })
end
kit:sign({ at = CF(-3.6, 17, -18.6) * Angles(0, rad(-90), 0) * CF(0, 0, 0), text = "NOODLE", pixel = 0.42, family = "lamp", style = "blade", range = 15 })
kit:sign({ at = CF(10, 13, -20.6) * Angles(0, math.pi, 0), text = "REPAIR", pixel = 0.52, family = "cyan", range = 16 })
kit:sign({ at = CF(-25.6, 11, -14) * Angles(0, rad(-90), 0), text = "NO.9", pixel = 0.5, family = "pink", range = 14, flicker = true })
kit:sign({ at = CF(19.5, 25, -27) * Angles(0, math.pi, 0), text = "QUAY", pixel = 0.62, family = "lamp", range = 14 })

---------------------------------------------------------------- the noodle stall: warmest spot, front and centre
local stall = CF(-9, 0.5, 2) * Angles(0, math.pi, 0)
kit:stall({ at = stall, width = 9, cloth = "cloth", alt = "stone", goods = { "accent", "cloth", "leaf" } })
local hot = kit:block(kit.parent, V3(6, 0.25, 0.4), stall * CF(0, 6.9, -0.6), kit:family("lamp")[4], { material = Enum.Material.Neon, shadow = false, name = "Tube" })
kit:light(hot, { brightness = 3, range = 19 })
kit:steam({ at = stall * CF(-2, 4, -1), size = 1.3, opacity = 0.2 })
for i = -1, 2 do
	local c = stall * CF(i * 2.1 - 1, 0, -4.4)
	kit:block(kit.parent, V3(1.5, 0.35, 1.5), c * CF(0, 1.9, 0), kit:family("cloth")[3], { studs = "top", name = "Stool" })
	kit:block(kit.parent, V3(0.4, 1.8, 0.4), c * CF(0, 0.9, 0), kit:family("metal")[2], { name = "Stool" })
end
for _, x in { -4.2, 4.2 } do
	local lamp = kit:lantern({ at = stall * CF(x, 6.6, -3.9), style = "hang", range = 11, brightness = 1.2 })
	kit:sway(lamp, 5, 3.4, V3(1, 0, 0))
end

---------------------------------------------------------------- street furniture
kit:vending({ at = CF(-1.5, 0.5, -19.4) * Angles(0, math.pi, 0), family = "cloth", glow = "cyan" })
kit:vending({ at = CF(1.8, 0.5, -19.4) * Angles(0, math.pi, 0), family = "roof", glow = "lamp" })
kit:streetlight({ at = CF(25, 0.5, 5) * Angles(0, rad(90), 0), height = 13, reach = 3.4, haze = 0.13 })
kit:streetlight({ at = CF(-24, 0.5, 6.4) * Angles(0, rad(-90), 0), height = 13, reach = 3.4, haze = 0.13 })
kit:streetlight({ at = CF(5, 0.5, -15) * Angles(0, rad(180), 0), height = 12, reach = 3, family = "cyan", haze = 0.1 })
kit:barrier({ at = CF(19, 0.5, -11) * Angles(0, rad(160), 0) }) kit:barrier({ at = CF(27, 0.5, -10) * Angles(0, rad(190), 0) })
kit:crate({ at = CF(-18.4, 0.5, -16) * Angles(0, 0.3, 0), size = 2.8 }) kit:crate({ at = CF(-18, 3.3, -16.2) * Angles(0, 0.9, 0), size = 2 })
kit:barrel({ at = CF(-21.4, 0.5, -15.4), height = 3.2 }) kit:barrel({ at = CF(27, 0.5, -17) }) kit:barrel({ at = CF(29.6, 0.5, -16) })
kit:sacks({ at = CF(-15, 0.5, -17) * Angles(0, 0.4, 0) })
kit:cable({ from = V3(-24, 14.6, 3), to = V3(22, 17, -20), sag = 5, bulbs = 13 })
kit:cable({ from = V3(-24, 14.6, 3), to = V3(25, 13.2, 5), sag = 3.4, bulbs = 13 })
kit:cable({ from = V3(-4, 29, -21), to = V3(26, 26, -26), sag = 3 })
kit:fence({ from = V3(-36, 0.5, 9), to = V3(-14, 0.5, 9), height = 2.6, family = "metal" })
kit:fence({ from = V3(17, 0.5, 9), to = V3(36, 0.5, 9), height = 2.6, family = "metal" })

---------------------------------------------------------------- footbridge and boat
kit:group("Footbridge", CF(6, 0, 20), function(m)
	local n = 14
	for i = 0, n - 1 do
		local u = (i + 0.5) / n
		local z, y = 9 + u * 21, 0.6 + 3.2 * math.sin(u * math.pi) - u * 0.6
		kit:block(m, V3(5.4, 0.5, 21 / n + 0.12), CF(6, y, z) * Angles(math.cos(u * math.pi) * -0.42, 0, 0), kit:family("wood")[3 + i % 2], { studs = "top", collide = true, name = "Plank" })
		for _, e in { -1, 1 } do
			if i % 2 == 0 then
				kit:block(m, V3(0.4, 2.7, 0.4), CF(6 + e * 2.7, y + 1.4, z), kit:family("trim")[3], { name = "Post" })
			end
			kit:block(m, V3(0.36, 0.36, 21 / n + 0.2), CF(6 + e * 2.7, y + 2.7, z) * Angles(math.cos(u * math.pi) * -0.42, 0, 0), kit:family("cloth")[3], { name = "Rail" })
		end
	end
	kit:lantern({ at = CF(3.3, 6.2, 15.4) * CF(0, 0, 0), style = "hang", range = 12 }) kit:lantern({ at = CF(8.7, 6.6, 20.4), style = "hang", range = 12 })
end)
do
	local at = CF(-17, -3, 20) * Angles(0, rad(82), 0)
	local boat = kit:model("Boat", at)
	for i, k in { 0.72, 0.9, 1 } do
		kit:block(boat, V3(4.6 * k, 0.8, 11 * (0.82 + 0.06 * i)), at * CF(0, -0.4 + i * 0.75, 0), kit:family(if i == 3 then "stone" else "cloth")[2 + (i % 2)], { studs = "top", name = "Hull" })
	end
	kit:block(boat, V3(3.2, 1, 2), at * CF(0, 1.9, -6), kit:family("cloth")[3], { shape = "Wedge", name = "Bow" })
	kit:block(boat, V3(3.4, 2.4, 4), at * CF(0, 3.3, 1.6), kit:family("wood")[3], { name = "Cabin" })
	kit:block(boat, V3(3.5, 1, 2.6), at * CF(0, 3.5, 1.6), kit:family("lamp")[4], { material = Enum.Material.Neon, shadow = false, name = "Window" })
	kit:block(boat, V3(4, 0.4, 4.8), at * CF(0, 4.7, 1.6), kit:family("roof")[3], { studs = "top", name = "Roof" })
	kit:block(boat, V3(0.3, 4, 0.3), at * CF(0, 3.6, -2.6), kit:family("trim")[3], { name = "Mast" })
	local lamp = kit:block(boat, V3(0.7, 0.8, 0.7), at * CF(0, 5.8, -2.6), kit:family("lamp")[4], { material = Enum.Material.Neon, shadow = false, name = "Lamp" })
	kit:light(lamp, { range = 14, brightness = 1.6 })
	kit:bob(boat, 0.22, 4)
end

---------------------------------------------------------------- near bank: dark leaves frame the bottom edge
for i, x in { -34, -28, -20, 20, 27, 34 } do
	kit:bush({ at = CF(x, -0.3, 32), size = 1.5 + i % 3 * 0.4, family = "leaf", seed = i })
end
for _, x in { -12, 14 } do
	kit:lantern({ at = CF(x, -0.3, 31.6), range = 10, brightness = 1.2 })
end

kit:motes({ at = CF(0, 10, 0), size = V3(60, 18, 34), rate = 7, color = Color3.fromRGB(150, 210, 220) })
kit:steam({ at = CF(20, 24, -27), size = 1.6, opacity = 0.12 }) kit:steam({ at = CF(-24, 37, -30), size = 1.8, opacity = 0.12 })
kit:mirror({ y = -3, depth = 27, dim = 0.85 })

StudLight.apply("neon", { view = view, focus = focus, key = -30, elevation = 48 })
StudLight.frame(view, focus, 33)
kit:spawn({ at = CF(2, 0.5, -3) })
print(kit:finish().text)
