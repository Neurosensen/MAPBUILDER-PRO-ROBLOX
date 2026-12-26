--!nonstrict
--[[
	StudKit: builds low-poly "studs" worlds out of many small blocks.

	Idea in one line: nothing big is ever one part. A wall is a stack of small
	blocks (squares and 16:9 bricks) in front of a dark core. The core is the
	collision AND the mortar you see between the blocks, so the detail is free
	to be pretty while physics only ever touches a few plain boxes.

	Conventions
	  * Units are studs. `at` is always the bottom-centre of the thing.
	  * The front of everything faces -Z of its CFrame (Roblox LookVector).
	  * Colours are named families from the palette, never raw Color3s.
	    A family is 5 shades: 1 deep, 2 shade, 3 base, 4 light, 5 glint.
	  * Randomness is seeded per object from its position, so moving one wall
	    never reshuffles the rest of the world.

	local kit = StudKit.new({ parent = workspace, name = "Gorge", seed = 7, palette = {...} })
	kit:wall({ at = CFrame.new(0, 0, 0), width = 30, height = 12, family = "stone" })
	print(kit:report().text)
]]

local StudKit = {}
StudKit.__index = StudKit
StudKit.VERSION = "1.2.0"

local HOME = script.Parent -- StudMotion sits beside this module

-- Some pieces live in add-on modules; say which instead of "nil value"
local ADDONS = {
	StudCity = " pixelText sign pipe vent airUnit ladder building antenna lattice track slab paving crosswalk streetlight barrier cable vending steam mirror ",
	StudWater = " water waterfall stream foam spray ripples waterline pier lily fish weed bubbles coral dive fillWater ",
}
setmetatable(StudKit, {
	__index = function(_, key)
		for module, names in ADDONS do
			if type(key) == "string" and string.find(names, " " .. key .. " ", 1, true) then
				error(("kit:%s is in %s. Add require(game.ReplicatedStorage.%s)(StudKit) first"):format(key, module, module), 2)
			end
		end
		return nil
	end,
})

local V3 = Vector3.new
local CF = CFrame.new
local rad, floor, ceil, clamp = math.rad, math.floor, math.ceil, math.clamp
local max, min, abs, sin, cos, pi = math.max, math.min, math.abs, math.sin, math.cos, math.pi

local WIDE = 16 / 9
StudKit.WIDE = WIDE

---------------------------------------------------------------------------
-- Randomness
---------------------------------------------------------------------------
local Rng = {}
Rng.__index = Rng

function Rng.new(seed)
	local s = floor(abs(seed)) % 2147483647
	return setmetatable({ s = if s == 0 then 1 else s }, Rng)
end

function Rng:next() -- 0..1
	self.s = (self.s * 48271) % 2147483647
	return self.s / 2147483647
end

function Rng:range(a, b)
	return a + (b - a) * self:next()
end

function Rng:int(a, b)
	return floor(self:range(a, b + 0.99999))
end

function Rng:pick(list)
	return list[self:int(1, #list)]
end

function Rng:chance(p)
	return self:next() < p
end

StudKit.Rng = Rng

function StudKit:rngFor(kind, at, seed)
	local h = (self.seed * 7919 + 17) % 2147483647
	for i = 1, #kind do
		h = (h * 31 + string.byte(kind, i)) % 2147483647
	end
	if seed then
		h = (h * 48271 + floor(seed * 13)) % 2147483647
	else
		local p = if typeof(at) == "CFrame" then at.Position else at
		for _, c in { p.X, p.Y, p.Z } do
			h = (h * 48271 + floor(c * 4 + 0.5) + 100003) % 2147483647
		end
	end
	local rng = Rng.new(h)
	rng:next()
	rng:next()
	return rng
end

---------------------------------------------------------------------------
-- Colour families
---------------------------------------------------------------------------

-- Turns one colour into a 5-shade family. Darker shades lean blue-violet and
-- gain saturation, lighter shades lean yellow and lose it. That hue shift is
-- what makes a wall look sunlit instead of just "same colour but darker".
function StudKit.ramp(base, strength)
	strength = strength or 1
	local h, s, v = base:ToHSV()
	local out = {}
	for i = -2, 2 do
		local a = abs(i) * strength
		local target = if i < 0 then 0.70 else 0.13
		local arc = ((target - h + 0.5) % 1) - 0.5
		-- browns and oranges turn red very quickly, so warm hues shift half as far
		local most = (if h < 0.14 or h > 0.93 then 0.011 else 0.022) * a
		local hue = (h + clamp(arc, -most, most)) % 1
		local sat, val
		if i <= 0 then
			sat = clamp(max(s + (1 - s) * s * 0.24 * a, 0.05 * a), 0, 1)
			val = v * (1 - 0.155 * a)
		else
			sat = clamp(s * (1 - 0.15 * a), 0, 1)
			val = clamp(v * (1 + 0.095 * a), 0, 1)
		end
		out[i + 3] = Color3.fromHSV(hue, sat, val)
	end
	return out
end

local function toColor(value)
	return if type(value) == "string" then Color3.fromHex(value) else value
end

--[[ Pulls a whole palette toward one hue, so that hue owns the place.
	StudKit.harmonise(palette, "#D9822B", 0.6, { "cloth", "lamp" })
	amount 0.3 ties a loose palette together, 0.6 gives a one-hue place. Families
	named in `keep` stay as they are: that is your accent, so name one or two. ]]
function StudKit.harmonise(palette, owner, amount, keep)
	local oh, os = toColor(owner):ToHSV()
	local skip, out = {}, {}
	for _, name in keep or {} do
		skip[name] = true
	end
	local full = table.clone(StudKit.DefaultPalette)
	for name, value in palette do
		full[name] = value
	end
	for name, value in full do
		if skip[name] or type(value) == "table" then
			out[name] = value
		else
			local c = toColor(value)
			local _, s, v = c:ToHSV()
			-- same brightness, owner's hue, and roughly the colour strength it had
			out[name] = c:Lerp(Color3.fromHSV(oh, clamp(os * 0.45 + s * 0.4, 0, 0.85), v), amount)
		end
	end
	return out
end

-- palette entries may be a hex string, a Color3, or a hand-made list of 5 Color3
local function buildPalette(src)
	local out = {}
	for name, value in src do
		if type(value) == "string" then
			out[name] = StudKit.ramp(Color3.fromHex(value))
		elseif typeof(value) == "Color3" then
			out[name] = StudKit.ramp(value)
		else
			out[name] = value
		end
	end
	return out
end

StudKit.DefaultPalette = {
	grass = "#6DBE5A", dirt = "#8A5440", rock = "#7F8CA6", cliff = "#D09A6C", sand = "#EBC46A",
	stone = "#E6D6B4", wood = "#9A5F3D", trunk = "#6E4334", leaf = "#4FA84E", blossom = "#F08FA0",
	roof = "#2E7BD6", trim = "#2B3A6B", metal = "#5B6478", cloth = "#E9533F", accent = "#F2B632",
	water = "#3CB8CF", lamp = "#FFC56B", cloud = "#F4F6FB",
	glass = "#2A3A4E", road = "#4A4E5E", cyan = "#5CF0F0", pink = "#FF6FB5",
}

function StudKit:family(name)
	local fam = self.palette[name]
	if not fam then
		error(("StudKit: no colour family called %q in this palette"):format(tostring(name)), 3)
	end
	return fam
end

-- t is brightness 0..1 (0.5 = base). spread is how far a block may wander.
function StudKit:shade(name, t, rng, spread)
	local fam = self:family(name)
	local x = t + (rng:next() - 0.5) * (spread or 0.34)
	return fam[clamp(floor(x * 5) + 1, 1, 5)]
end

---------------------------------------------------------------------------
-- Context and primitives
---------------------------------------------------------------------------

--[[ options
	parent    Instance to build under (required)
	name      Name of the Folder that holds the build; an old one is replaced
	seed      Any integer
	palette   { family = "#hex" | Color3 | {5 Color3} }, merged over the defaults
	studs     "classic" (Plastic + Studs surfaces, no uploads), "none",
	          or the name of a MaterialVariant made from assets/stud_*.png
	sun       Vector3 pointing toward the sun; used to pre-shade round things
	collision default collision mode for walls: "core" | "blocks" | "none"
]]
function StudKit.new(o)
	assert(o and o.parent, "StudKit.new needs a parent")
	local src = table.clone(StudKit.DefaultPalette)
	for k, v in o.palette or {} do
		src[k] = v
	end
	local self = setmetatable({}, StudKit)
	self.name = o.name or "StudBuild"
	self.seed = o.seed or 1
	self.palette = buildPalette(src)
	self.studs = o.studs or "classic"
	self.collision = o.collision or "core"
	self.sunDir = (o.sun or V3(-0.5, 0.75, -0.45)).Unit
	self.stats = { parts = 0, colliders = 0, lights = 0, beams = 0, emitters = 0, plain = {} }

	local old = o.parent:FindFirstChild(self.name)
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = self.name
	root.Parent = o.parent
	self.root = root
	self.parent = root
	return self
end

function StudKit:model(name, pivot, parent)
	local m = Instance.new("Model")
	m.Name = name
	if pivot then
		m:PivotTo(pivot) -- still empty, so this only sets the pivot
	end
	m.Parent = parent or self.parent
	return m
end

-- Everything built inside fn goes under one Model (a region, a building...)
function StudKit:group(name, pivot, fn)
	local before = self.parent
	local m = self:model(name, pivot)
	self.parent = m
	local ok, err = pcall(fn, m)
	self.parent = before
	if not ok then
		error(err, 2)
	end
	return m
end

local FACES = {
	top = "TopSurface", bottom = "BottomSurface", front = "FrontSurface",
	back = "BackSurface", left = "LeftSurface", right = "RightSurface",
}
local ALL_FACES = { "top", "bottom", "front", "back", "left", "right" }

--[[ One part. opts:
	studs   "top" | "all" | { "top", "front" }   which faces show studs
	shape   Enum.PartType name: "Wedge", "CornerWedge", "Cylinder", "Ball"
	collide, shadow, material, transparency, name
	plain   true = "this is meant to be one big flat part" (skips the audit)
]]
function StudKit:block(parent, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = opts.name or "Block"
	if opts.shape then
		p.Shape = Enum.PartType[opts.shape]
	end
	p.Anchored = true
	p.Size = V3(max(size.X, 0.05), max(size.Y, 0.05), max(size.Z, 0.05))
	p.CFrame = cf
	p.Color = color
	local solid = opts.collide == true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	if opts.shadow == false then
		p.CastShadow = false
	end
	if opts.transparency then
		p.Transparency = opts.transparency
	end

	local faces = opts.studs
	if opts.material then
		p.Material = opts.material
	elseif faces and self.studs == "classic" then
		-- Studs surfaces only draw on Plastic
		p.Material = Enum.Material.Plastic
		for _, f in if faces == "all" then ALL_FACES elseif type(faces) == "table" then faces else { faces } do
			p[FACES[f]] = Enum.SurfaceType.Studs
		end
	elseif faces and self.studs ~= "none" then
		p.Material = Enum.Material.Plastic
		p.MaterialVariant = self.studs
	else
		p.Material = Enum.Material.SmoothPlastic
	end

	local st = self.stats
	st.parts += 1
	if solid then
		st.colliders += 1
	end
	if not opts.plain and not opts.shape then
		local a, b, c = p.Size.X, p.Size.Y, p.Size.Z
		local face = max(a * b, b * c, a * c)
		if face > 90 then
			table.insert(st.plain, { name = p.Name, size = p.Size, at = cf.Position, area = face })
		end
	end
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------
-- Laying blocks
---------------------------------------------------------------------------

-- Fills a..b with squares (h x h) and wides (16:9). Every block is stretched
-- by the same few percent so the row ends flush with no slivers, and seams
-- avoid lining up with the row below, which is what makes it read as built.
local function layCourse(rng, a, b, h, wideChance, below)
	local span = b - a
	if span <= h * 0.9 then
		return { { a, b } }
	end
	local best, bestScore
	for _ = 1, 7 do
		local widths, sum = {}, 0
		while sum < span - h * 0.45 do
			local w = if rng:next() < wideChance then h * WIDE else h
			table.insert(widths, w)
			sum += w
		end
		local k = span / sum
		local score = abs(math.log(k)) * 3
		local x, pieces = a, {}
		for i, w in widths do
			local x1 = x + w * k
			if below and i < #widths then
				for _, s in below do
					if abs(s - x1) < h * 0.24 then
						score += 1
						break
					end
				end
			end
			table.insert(pieces, { x, x1 })
			x = x1
		end
		if not bestScore or score < bestScore then
			best, bestScore = pieces, score
		end
	end
	return best
end
StudKit.layCourse = layCourse

-- free x-intervals of a row after subtracting the holes that cross it
local function freeSpans(a, b, y0, y1, holes)
	local spans = { { a, b } }
	local mid = (y0 + y1) / 2
	for _, h in holes do
		if mid > h.y0 and mid < h.y1 then
			local nextSpans = {}
			for _, s in spans do
				if h.x1 <= s[1] or h.x0 >= s[2] then
					table.insert(nextSpans, s)
				else
					if h.x0 > s[1] + 0.05 then
						table.insert(nextSpans, { s[1], h.x0 })
					end
					if h.x1 < s[2] - 0.05 then
						table.insert(nextSpans, { h.x1, s[2] })
					end
				end
			end
			spans = nextSpans
		end
	end
	return spans
end

-- solid rectangles left after cutting holes: the core / collision
local function solidRects(a, b, height, holes)
	local xs = { a, b }
	for _, h in holes do
		if h.x0 > a and h.x0 < b then
			table.insert(xs, h.x0)
		end
		if h.x1 > a and h.x1 < b then
			table.insert(xs, h.x1)
		end
	end
	table.sort(xs)
	local rects, open = {}, {}
	for i = 1, #xs - 1 do
		local x0, x1 = xs[i], xs[i + 1]
		if x1 - x0 > 0.02 then
			local ys = { { 0, height } }
			local mid = (x0 + x1) / 2
			for _, h in holes do
				if mid > h.x0 and mid < h.x1 then
					local out = {}
					for _, y in ys do
						if h.y1 <= y[1] or h.y0 >= y[2] then
							table.insert(out, y)
						else
							if h.y0 > y[1] + 0.02 then
								table.insert(out, { y[1], h.y0 })
							end
							if h.y1 < y[2] - 0.02 then
								table.insert(out, { h.y1, y[2] })
							end
						end
					end
					ys = out
				end
			end
			local stillOpen = {}
			for _, y in ys do
				local key = ("%.2f:%.2f"):format(y[1], y[2])
				local r = open[key]
				if r and abs(r.x1 - x0) < 0.03 then
					r.x1 = x1
				else
					r = { x0 = x0, x1 = x1, y0 = y[1], y1 = y[2] }
					table.insert(rects, r)
				end
				stillOpen[key] = r
			end
			open = stillOpen
		end
	end
	return rects
end

-- Low-frequency light and dark areas, so shading comes in patches the size of
-- a door rather than per-block static.
local function patch(x, y, salt)
	return math.noise(x * 0.09 + salt, y * 0.13 + salt * 1.7, salt * 0.37)
end

---------------------------------------------------------------------------
-- Walls
---------------------------------------------------------------------------

--[[ kit:wall({
	at, width, height, depth = 2,
	family = "stone",
	brick = 1.5            height of a course; blocks are 1:1 or 16:9 of this
	wide = 0.6             share of 16:9 blocks
	relief = 0.18          how far blocks step in and out (this catches light)
	gap = 0.06             seam width
	spread = 0.34          per-block colour wander inside the family
	shade = function(u, v, x, y) return bias end    -0.5..0.5, your own shading
	gable = 0              extra triangular height on top, for house ends
	top = function(x) return height end      broken or stepped top edge, for ruins
	cap, plinth, quoins    family names for top trim, base row, corner blocks
	collision              "core" | "blocks" | "none"
	core = true            false leaves out the mortar, for walls that will be broken apart
	openings = { {
		x = 0, y = 0, w = 5, h = 8,   x is measured from the wall centre
		arch = true,                  stepped arch with a ring of arch stones
		frame = "trim",               jambs, lintel and sill
		fill = "door" | "glow" | "glass" | "dark",
		door = "wood", glow = "lamp"  families for the door and the lit pane
	} },
}) ]]
function StudKit:wall(o)
	local at, W, H, D = o.at, o.width, o.height, o.depth or 2
	local fam = o.family or "stone"
	local rng = self:rngFor("wall", at, o.seed)
	local salt = rng:range(0, 40)
	local gap, relief = o.gap or 0.06, o.relief or 0.18
	local spread, wide = o.spread or 0.34, o.wide or 0.6
	local rows = max(1, floor(H / (o.brick or 1.5) + 0.5))
	local rh = H / rows
	local mode = o.collision or self.collision
	local gable = o.gable or 0
	local m = self:model(o.name or "Wall", at)
	-- a wall with no core has nothing else to collide with, so its blocks must
	local solidBlocks = mode == "blocks" or (mode == "core" and o.core == false)

	-- openings snap to whole courses, arches become a stack of narrower slots
	local holes, doors = {}, {}
	for _, op in o.openings or {} do
		local y0 = floor((op.y or 0) / rh + 0.5) * rh
		local y1 = max(y0 + rh, floor(((op.y or 0) + op.h) / rh + 0.5) * rh)
		local x0, x1 = op.x - op.w / 2, op.x + op.w / 2
		local spring = y1
		if op.arch then
			local r = op.w / 2
			spring = max(y0, floor((y1 - r) / rh + 0.5) * rh)
			local steps = max(1, floor((y1 - spring) / rh + 0.5))
			for i = 1, steps do
				local f = (i - 0.35) / steps
				local half = r * math.sqrt(max(0.06, 1 - f * f))
				table.insert(holes, {
					x0 = op.x - half, x1 = op.x + half,
					y0 = spring + (i - 1) * rh, y1 = spring + i * rh,
				})
			end
		end
		if spring > y0 then
			table.insert(holes, { x0 = x0, x1 = x1, y0 = y0, y1 = spring })
		end
		table.insert(doors, { op = op, x0 = x0, x1 = x1, y0 = y0, y1 = y1, spring = spring })
	end

	if o.top then
		local n = max(3, floor(W / (rh * 1.3) + 0.5))
		for i = 1, n do
			local x0 = -W / 2 + (i - 1) * W / n
			local y = floor(o.top(x0 + W / n / 2) / rh + 0.5) * rh
			if y < H - 0.01 then
				table.insert(holes, { x0 = x0 - 0.01, x1 = x0 + W / n + 0.01, y0 = max(0, y), y1 = H + rh })
			end
		end
	end

	-- the blocks
	local total = rows + ceil(gable / rh)
	local below
	for r = 1, total do
		local y0, y1 = (r - 1) * rh, r * rh
		local half = W / 2
		if r > rows then
			half = W / 2 * (1 - (y1 - H - rh * 0.25) / gable)
			if half < rh * 0.4 then
				break
			end
		end
		local qa, qb = 0, 0
		if o.quoins and r <= rows then
			local long, short = rh * WIDE, rh
			qa = if r % 2 == 0 then long else short
			qb = if r % 2 == 0 then short else long
			for side, q in { [-1] = qa, [1] = qb } do
				self:block(m, V3(q - gap, rh - gap, D + relief * 2 + 0.16),
					at * CF(side * (half - q / 2 + 0.05), (y0 + y1) / 2, 0),
					self:shade(o.quoins, 0.56 + 0.12 * (y0 / H), rng, 0.26), { collide = solidBlocks, name = "Quoin" })
			end
		end
		local seams = {}
		for _, s in freeSpans(-half + qa, half - qb, y0, y1, holes) do
			for _, p in layCourse(rng, s[1], s[2], rh, wide, below) do
				local x = (p[1] + p[2]) / 2
				local y = (y0 + y1) / 2
				local u, v = (x + W / 2) / W, y / (H + gable)
				local t = 0.42 + 0.17 * v + 0.42 * patch(x, y, salt)
				if o.shade then
					t += o.shade(u, v, x, y) or 0
				end
				local roll = rng:next()
				local out = if roll < 0.55 then 0 elseif roll < 0.85 then relief * 0.5 else relief
				self:block(m, V3(p[2] - p[1] - gap, rh - gap, D + out * 2),
					at * CF(x, y, 0), self:shade(fam, t, rng, spread), { collide = solidBlocks })
				table.insert(seams, p[2])
			end
		end
		below = seams
	end

	-- the core: dark mortar you can see in the seams, and the collision
	if o.core ~= false then
		local deep = self:family(fam)[1]
		for _, r in solidRects(-W / 2 + 0.05, W / 2 - 0.05, H - 0.05, holes) do
			self:block(m, V3(r.x1 - r.x0, r.y1 - r.y0, D - 0.24),
				at * CF((r.x0 + r.x1) / 2, (r.y0 + r.y1) / 2, 0), deep,
				{ collide = mode == "core", name = "Core", plain = true })
		end
		if gable > 0 then
			for side = -1, 1, 2 do
				self:block(m, V3(D - 0.24, gable, W / 2),
					at * CF(side * W / 4, H + gable / 2, 0) * CFrame.Angles(0, rad(90 * -side), 0),
					deep, { shape = "Wedge", collide = mode == "core", name = "Core" })
			end
		end
	end

	if o.plinth then
		for _, s in freeSpans(-W / 2 - 0.3, W / 2 + 0.3, 0, rh, holes) do
			for _, p in layCourse(rng, s[1], s[2], rh * 1.15, wide) do
				self:block(m, V3(p[2] - p[1] - gap, rh * 0.9, D + 0.7),
					at * CF((p[1] + p[2]) / 2, rh * 0.45, 0), self:shade(o.plinth, 0.38, rng, 0.3), { name = "Plinth" })
			end
		end
	end
	if o.cap and gable == 0 and not o.top then
		local ch = o.capHeight or rh * 0.6
		for _, p in layCourse(rng, -W / 2 - 0.35, W / 2 + 0.35, rh * 1.3, 0.75) do
			self:block(m, V3(p[2] - p[1] - gap, ch, D + 0.9),
				at * CF((p[1] + p[2]) / 2, H + ch / 2, 0), self:shade(o.cap, 0.62, rng, 0.26),
				{ studs = "top", name = "Cap" })
		end
	end

	for _, d in doors do
		self:_dressOpening(m, at, d, D, rh, rng, relief)
	end
	return m
end

function StudKit:_dressOpening(m, at, d, D, rh, rng, relief)
	local op = d.op
	local w, x = d.x1 - d.x0, op.x
	local jw = min(0.7, w * 0.14)
	local proud = D + relief * 2 + 0.3
	if op.frame then
		-- jambs: short blocks, alternating width so they key into the wall
		for side = -1, 1, 2 do
			local n = max(1, floor((d.spring - d.y0) / (rh * 1.1) + 0.5))
			local jh = (d.spring - d.y0) / n
			for i = 1, n do
				local bw = jw + (if i % 2 == 0 then 0.35 else 0)
				self:block(m, V3(bw, jh - 0.05, proud),
					at * CF(x + side * (w / 2 - jw + bw / 2), d.y0 + (i - 0.5) * jh, 0),
					self:shade(op.frame, 0.5, rng, 0.3), { name = "Jamb" })
			end
		end
		if op.arch then
			local r = w / 2
			local n = max(5, floor(pi * r / 1.7))
			if n % 2 == 0 then
				n += 1 -- odd count gives a keystone
			end
			for i = 1, n do
				local a = pi * (i - 0.5) / n
				local key = i == (n + 1) / 2
				local th = if key then 1.5 else 1.1
				local arc = pi * (r + 0.5) / n
				self:block(m, V3(arc - 0.06, th, proud + (if key then 0.35 else 0)),
					at * CF(x + cos(a) * (r + th / 2 - 0.35), d.spring + sin(a) * (r + th / 2 - 0.35), 0)
						* CFrame.Angles(0, 0, a - pi / 2),
					self:shade(op.frame, if key then 0.75 else 0.5, rng, 0.36), { name = "Voussoir" })
			end
		else
			self:block(m, V3(w + 1.1, rh * 0.62, proud + 0.25),
				at * CF(x, d.y1 + rh * 0.31 - 0.1, 0), self:shade(op.frame, 0.56, rng, 0.2), { name = "Lintel" })
		end
		if d.y0 > 0.1 then
			self:block(m, V3(w + 0.8, 0.45, proud + 0.6),
				at * CF(x, d.y0 + 0.1, 0), self:shade(op.frame, 0.68, rng, 0.1), { studs = "top", name = "Sill" })
		end
	end
	if op.fill then
		local h = d.y1 - d.y0
		local iw = w - (if op.frame then jw * 2 else 0)
		at = at * CF(0, 0, -D / 2 + 0.55) -- shallow recess, so it still reads from the side
		if op.fill == "door" then
			local fam = op.door or "wood"
			local n = max(3, floor(iw / 0.85 + 0.5))
			for i = 1, n do
				local px = -iw / 2 + (i - 0.5) * iw / n
				local ph = h
				if op.arch then
					local k = abs(px) / (w / 2)
					ph = (d.spring - d.y0) + (w / 2) * math.sqrt(max(0, 1 - k * k)) - 0.1
				end
				self:block(m, V3(iw / n - 0.05, ph, 0.5 + (i % 2) * 0.08),
					at * CF(x + px, d.y0 + ph / 2, 0), self:shade(fam, 0.5, rng, 0.42),
					{ collide = true, name = "Plank" })
			end
			for _, f in { 0.2, 0.62 } do
				self:block(m, V3(iw - 0.2, 0.42, 0.86), at * CF(x, d.y0 + h * f, 0), self:family(fam)[1], { name = "Brace" })
			end
			self:block(m, V3(0.32, 0.32, 1.2), at * CF(x + iw * 0.32, d.y0 + h * 0.42, 0), self:family("accent")[4], { name = "Knob" })
		else
			local glow, clear = op.fill == "glow", op.fill == "glass"
			self:block(m, V3(iw, h, 0.2), at * CF(x, d.y0 + h / 2, 0),
				if glow then self:family(op.glow or "lamp")[3] elseif clear then self:family("water")[4] else self:shade("glass", 0.4, rng, 0.4),
				{
					material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
					transparency = if clear then 0.35 else 0, shadow = false, collide = true, name = "Pane", plain = true,
				})
			local bar = self:family(op.frame or "trim")[2]
			local nv = max(1, floor(iw / 2.2))
			for i = 1, nv do
				self:block(m, V3(0.24, h, 0.5), at * CF(x - iw / 2 + i * iw / (nv + 1), d.y0 + h / 2, 0), bar, { name = "Mullion" })
			end
			local nh = max(1, floor(h / 2.4))
			for i = 1, nh do
				self:block(m, V3(iw, 0.24, 0.5), at * CF(x, d.y0 + i * h / (nh + 1), 0), bar, { name = "Mullion" })
			end
		end
	end
end

---------------------------------------------------------------------------
-- Roofs
---------------------------------------------------------------------------

--[[ kit:roof({ at, length, span, rise, family, trim, overhang = 1.2, shingle = 1.5 })
	`at` is the middle of the wall tops. The ridge runs along X. ]]
function StudKit:roof(o)
	local at, L, S, rise = o.at, o.length, o.span, o.rise
	local fam, trim = o.family or "roof", o.trim or "trim"
	local ov, sh = o.overhang or 1.2, o.shingle or 1.5
	local rng = self:rngFor("roof", at, o.seed)
	local salt = rng:range(0, 40)
	local m = self:model(o.name or "Roof", at)
	local th = math.atan2(rise, S / 2)
	local slope = math.sqrt((S / 2) ^ 2 + rise ^ 2) + ov
	local rows = max(2, floor(slope / (sh * 0.86) + 0.5))
	local step = slope / rows
	local tilt = rad(5)
	for side = 0, 1 do
		local face = at * CFrame.Angles(0, side * pi, 0)
			* CF(0, -ov * sin(th), -S / 2 - ov * cos(th)) * CFrame.Angles(-th, 0, 0)
		self:block(m, V3(L + ov * 2 - 0.3, 0.35, slope), face * CF(0, 0, slope / 2),
			self:family(fam)[1], { collide = true, name = "Core", plain = true })
		local below
		for r = 1, rows do
			local seams = {}
			for _, p in layCourse(rng, -L / 2 - ov, L / 2 + ov, sh, o.wide or 0.62, below) do
				local x = (p[1] + p[2]) / 2
				local t = 0.44 + 0.12 * (r / rows) + 0.4 * patch(x, r * sh, salt)
				self:block(m, V3(p[2] - p[1] - 0.05, 0.36, step * 1.22),
					face * CF(x, 0.36 + rng:range(0, 0.1), (r - 0.5) * step) * CFrame.Angles(tilt, 0, 0),
					self:shade(fam, t, rng, 0.62), { name = "Shingle" })
				table.insert(seams, p[2])
			end
			below = seams
		end
		-- barge boards
		for e = -1, 1, 2 do
			self:block(m, V3(0.55, 1.1, slope + 0.2), face * CF(e * (L / 2 + ov + 0.1), 0.05, slope / 2),
				self:family(trim)[if side == 0 then 3 else 4], { name = "Barge" })
		end
	end
	for _, p in layCourse(rng, -L / 2 - ov - 0.3, L / 2 + ov + 0.3, 1.7, 0.7) do
		self:block(m, V3(p[2] - p[1] - 0.06, 0.8, 1.5), at * CF((p[1] + p[2]) / 2, rise + 0.55, 0),
			self:shade(trim, 0.5, rng, 0.3), { studs = "top", name = "Ridge" })
	end
	return m
end

--[[ kit:house({ at, width = 17, depth = 13, height = 12, rise = 8,
	family = "stone", trim = "trim", roof = "roof", quoins, plinth, brick, collision,
	front = { openings }, back = {}, left = {}, right = {},   same tables as kit:wall
	floor = "wood" or false })
	`at` is the middle of the front wall's foot. Returns the model and the CFrame
	of the middle of the wall tops, handy for chimneys. ]]
function StudKit:house(o)
	local at, W, D, H = o.at, o.width, o.depth, o.height
	local T = o.thick or 2
	local top = at * CF(0, H, D / 2)
	local m = self:group(o.name or "House", at, function(model)
		local function wall(cf, width, openings, gable)
			return self:wall({
				at = cf, width = width, height = H, depth = T, family = o.family or "stone", brick = o.brick, spread = o.spread,
				quoins = gable == nil and o.quoins or nil, plinth = o.plinth, openings = openings, gable = gable, collision = o.collision,
			})
		end
		-- long walls carry the corners, gable walls sit between them
		wall(at * CF(0, 0, T / 2), W, o.front)
		wall(at * CF(0, 0, D - T / 2) * CFrame.Angles(0, pi, 0), W, o.back)
		for _, e in { -1, 1 } do
			wall(at * CF(e * (W / 2 - T / 2 - 0.12), 0, D / 2) * CFrame.Angles(0, rad(-90 * e), 0), D - T * 2 + 0.1, if e < 0 then o.left else o.right, (o.rise or 8) * (1 - T * 2 / D))
		end
		if o.floor ~= false then
			for _, p in layCourse(self:rngFor("floor", at), -W / 2 + T, W / 2 - T, 2.4, 0.4) do
				self:block(model, V3(p[2] - p[1] - 0.05, 0.4, D - T * 2), at * CF((p[1] + p[2]) / 2, 0.2, D / 2), self:shade(o.floor or "wood", 0.45, self:rngFor("plank", at, p[1]), 0.4), { collide = true, name = "Floorboard", plain = true })
			end
		end
		self:roof({ at = top, length = W, span = D, rise = o.rise or 8, family = o.roof or "roof", trim = o.trim or "trim" })
	end)
	return m, top
end

---------------------------------------------------------------------------
-- Round things
---------------------------------------------------------------------------

--[[ kit:tower({ at, radius, height, family, brick = 1.5, taper = 1 (top radius ratio),
	bands = { { from = 4, to = 6, family = "accent" } }, cap = "trim", collision }) ]]
function StudKit:tower(o)
	local at, R, H = o.at, o.radius, o.height
	local fam = o.family or "stone"
	local rng = self:rngFor("tower", at, o.seed)
	local salt = rng:range(0, 40)
	local rows = max(1, floor(H / (o.brick or 1.5) + 0.5))
	local rh = H / rows
	local taper = o.taper or 1
	local thick = o.thick or 1.2
	local mode = o.collision or self.collision
	local m = self:model(o.name or "Tower", at)
	local sun = at:VectorToObjectSpace(self.sunDir)
	for r = 1, rows do
		local y = (r - 0.5) * rh
		local rr = R * (1 + (taper - 1) * (y / H))
		local n = max(6, floor(2 * pi * rr / (rh * 1.4) + 0.5))
		local bw = 2 * pi * rr / n
		local use = fam
		for _, b in o.bands or {} do
			if y >= b.from and y <= b.to then
				use = b.family
			end
		end
		for i = 1, n do
			local a = (i + (r % 2) * 0.5) / n * 2 * pi
			local nx, nz = cos(a), sin(a)
			local facing = nx * sun.X + nz * sun.Z
			local t = 0.42 + 0.16 * facing + 0.1 * (y / H) + 0.34 * patch(a * 4, y, salt)
			local roll = rng:next()
			local out = if roll < 0.6 then 0 elseif roll < 0.88 then 0.1 else 0.2
			self:block(m, V3(bw * 1.02, rh - 0.06, thick + out),
				at * CF(nx * (rr - thick / 2 + out / 2), y, nz * (rr - thick / 2 + out / 2)) * CFrame.Angles(0, -a - pi / 2, 0),
				self:shade(use, t, rng, 0.34), { collide = mode == "blocks" })
		end
	end
	if o.core ~= false then
		local n = if taper == 1 then 1 else max(2, floor(H / 5))
		for i = 1, n do
			local y = (i - 0.5) * H / n
			local rr = R * (1 + (taper - 1) * (y / H)) - 0.35
			self:block(m, V3(H / n, rr * 2, rr * 2), at * CF(0, y, 0) * CFrame.Angles(0, 0, pi / 2),
				self:family(fam)[1], { shape = "Cylinder", collide = mode == "core", name = "Core" })
		end
	end
	if o.cap then
		local rr = R * taper + 0.45
		local n = max(8, floor(2 * pi * rr / 1.9))
		for i = 1, n do
			local a = i / n * 2 * pi
			self:block(m, V3(2 * pi * rr / n - 0.04, 0.8, 1.6), at * CF(cos(a) * (rr - 0.8), H + 0.4, sin(a) * (rr - 0.8))
				* CFrame.Angles(0, -a - pi / 2, 0), self:shade(o.cap, 0.6, rng, 0.3), { studs = "top", name = "Cap" })
		end
	end
	return m
end

---------------------------------------------------------------------------
-- Curves
---------------------------------------------------------------------------

--[[ A smooth line through points, measured in studs.
	local c = StudKit.curve({ Vector3, ... }, closed)
	c.length, c.radius (its tightest bend)
	c.at(s)         CFrame s studs along it, -Z pointing onward, +X to the right
	c.every(gap)    a list of those, evenly spaced: lamps, trees, fence posts ]]
function StudKit.curve(points, closed)
	local n = #points
	assert(n >= (if closed then 3 else 2), "a curve needs 2 points, or 3 when closed")
	local function P(i)
		if closed then
			return points[(i - 1) % n + 1]
		elseif i < 1 then
			return points[1] * 2 - points[2]
		elseif i > n then
			return points[n] * 2 - points[n - 1]
		end
		return points[i]
	end
	local pts, dist = { points[1] }, { 0 }
	for i = 1, if closed then n else n - 1 do
		local a, b, c, d = P(i - 1), P(i), P(i + 1), P(i + 2)
		-- centripetal spacing: no loops or overshoot when points sit unevenly
		local t1 = max((b - a).Magnitude, 1e-3) ^ 0.5
		local t2 = t1 + max((c - b).Magnitude, 1e-3) ^ 0.5
		local t3 = t2 + max((d - c).Magnitude, 1e-3) ^ 0.5
		local steps = max(4, ceil((c - b).Magnitude * 2))
		for k = 1, steps do
			local t = t1 + (t2 - t1) * k / steps
			local a1 = a * ((t1 - t) / t1) + b * (t / t1)
			local a2 = b * ((t2 - t) / (t2 - t1)) + c * ((t - t1) / (t2 - t1))
			local a3 = c * ((t3 - t) / (t3 - t2)) + d * ((t - t2) / (t3 - t2))
			local b1 = a1 * ((t2 - t) / t2) + a2 * (t / t2)
			local b2 = a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			local q = b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))
			table.insert(dist, dist[#dist] + (q - pts[#pts]).Magnitude)
			table.insert(pts, q)
		end
	end
	local total = dist[#dist]
	local function pos(s)
		if closed then
			s %= total
		end
		local lo, hi = 1, #pts
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if dist[mid] <= s then lo = mid else hi = mid end
		end
		-- not clamped: a little past either end carries straight on
		return pts[lo] + (pts[hi] - pts[lo]) * ((s - dist[lo]) / max(dist[hi] - dist[lo], 1e-6))
	end
	local function at(s)
		local here = pos(s)
		return CFrame.lookAt(here, here + (pos(s + 0.6) - pos(s - 0.6)).Unit)
	end
	local tight = math.huge
	for s = 2, total - 2 do -- over 4 studs, about the size of a block
		local turn = math.acos(clamp(at(s - 2).LookVector:Dot(at(s + 2).LookVector), -1, 1))
		tight = min(tight, 4 / max(turn, 1e-3))
	end
	return {
		length = total, closed = closed, at = at, radius = tight,
		every = function(gap)
			local count = max(1, floor(total / gap + 0.5))
			local list = {}
			for i = 0, if closed then count - 1 else count do
				table.insert(list, at(i / count * total))
			end
			return list
		end,
	}
end

-- Points on part of a circle around centre (degrees, 0 = +X, 90 = +Z)
function StudKit.arc(centre, radius, from, to, count)
	local list = {}
	count = count or max(3, ceil(abs(to - from) / 30) + 1)
	for i = 0, count - 1 do
		local a = rad(from + (to - from) * i / (count - 1))
		table.insert(list, centre + V3(cos(a) * radius, 0, sin(a) * radius))
	end
	return list
end

local function toCurve(o)
	return o.curve or StudKit.curve(o.points, o.closed)
end

--[[ A winding path, road, stream bed or ramp: short slabs laid across the curve.
	kit:ribbon({ points | curve, closed, width = 8, family = "road", slab = 2,
		thick = 0.6, trim = family for a kerb, spread, worn = 0 (share of missing slabs), collision }) ]]
function StudKit:ribbon(o)
	local c = toCurve(o)
	local W, T = o.width or 8, o.thick or 0.6
	local fam = o.family or "road"
	local at = c.at(0)
	local rng = self:rngFor("ribbon", at, o.seed)
	local m = self:model(o.name or "Ribbon", at)
	local rows = max(1, floor(c.length / (o.slab or 2) + 0.5))
	local step = c.length / rows
	-- how long the line x studs to the side is: longer outside a bend, shorter inside
	local function reach(s, x, len)
		local a, b = c.at(s - len / 2) * CF(x, 0, 0), c.at(s + len / 2) * CF(x, 0, 0)
		return max(0.4, (b.Position - a.Position).Magnitude)
	end
	local below
	for i = 1, rows do
		local s = (i - 0.5) * step
		local f = c.at(s)
		local cuts = {}
		for _, p in layCourse(rng, -W / 2, W / 2, max(step, W / 5), o.wide or 0.6, below) do
			table.insert(cuts, p[2])
			if not rng:chance(o.worn or 0) then
				-- neighbours overlap on the inside of a bend; a small height step stops flicker
				local lift = (i % 2) * 0.05 + rng:range(0, 0.04)
				self:block(m, V3(p[2] - p[1] - 0.06, T, max(reach(s, p[1], step), reach(s, p[2], step)) - 0.06), f * CF((p[1] + p[2]) / 2, T / 2 + lift, 0),
					self:shade(fam, 0.52, rng, o.spread or 0.34), { studs = o.studs, name = "Slab" })
			end
		end
		below = cuts
		if o.trim then
			for _, e in { -1, 1 } do
				self:block(m, V3(0.9, T + 0.5, reach(s, e * (W / 2 + 0.6), step) + 0.05), f * CF(e * (W / 2 + 0.45), (T + 0.5) / 2 + (i % 2) * 0.05, 0),
					self:shade(o.trim, 0.5, rng, 0.25), { studs = o.studs, name = "Kerb" })
			end
		end
	end
	if (o.collision or self.collision) ~= "none" then
		-- short enough that a straight box never bulges out of the bend
		local n = max(1, ceil(c.length / clamp(math.sqrt(c.radius * 0.8), 1.5, 8)))
		local long = c.length / n
		for i = 1, n do
			local s = (i - 0.5) * long
			local wide = W + (if o.trim then 1.2 else -0.2)
			self:block(m, V3(wide, T, max(reach(s, -wide / 2, long), reach(s, wide / 2, long)) + 0.1), c.at(s) * CF(0, T / 2 - 0.13, 0),
				self:family(fam)[1], { collide = true, plain = true, name = "Core" })
		end
	end
	return m
end

--[[ A wall that follows a curve. The points are its foot, the middle of its thickness.
	kit:curvedWall({ points | curve, closed, height, depth = 2, family = "stone", brick = 1.5,
		relief, spread, shade(u, v, s, y), top(s) -> height, plinth, cap, collision })
	No openings: end the curve, set a straight kit:wall with the door, start another. ]]
function StudKit:curvedWall(o)
	local c = toCurve(o)
	local H, D = o.height, o.depth or 2
	local fam = o.family or "stone"
	local at = c.at(0)
	local rng = self:rngFor("curvedWall", at, o.seed)
	local salt = rng:range(0, 40)
	local mode = o.collision or self.collision
	local m = self:model(o.name or "CurvedWall", at)
	local rows = max(1, floor(H / (o.brick or 1.5) + 0.5))
	local rh = H / rows
	local open = 1 + min(D / 2 / c.radius, 0.9)
	-- long blocks cannot hug a tight bend
	local wide = if c.radius > rh * 7 then o.wide or 0.6 else 0.1
	local relief = o.relief or 0.18
	local function upright(s)
		local f = c.at(s)
		local flat = f.LookVector * V3(1, 0, 1)
		return CFrame.lookAt(f.Position, f.Position + flat.Unit)
	end
	local below
	for r = 1, rows do
		local y = (r - 0.5) * rh
		local cuts = {}
		for _, p in layCourse(rng, 0, c.length, rh, wide, below) do
			table.insert(cuts, p[2])
			local s = (p[1] + p[2]) / 2
			if not o.top or y <= o.top(s) then
				local use = if r == 1 and o.plinth then o.plinth else fam
				local t = 0.42 + 0.34 * patch(s * 0.5, y, salt)
				if o.shade then
					t += o.shade(s / c.length, y / H, s, y)
				end
				local roll = rng:next()
				local out = (if roll < 0.6 then 0 elseif roll < 0.88 then 0.5 else 1) * relief + (if use == o.plinth then 0.3 else 0)
				self:block(m, V3(D + out * 2, rh - 0.06, (p[2] - p[1]) * open - 0.06), upright(s) * CF(0, y, 0),
					self:shade(use, t, rng, o.spread or 0.34), { collide = mode == "blocks" })
			end
		end
		below = cuts
	end
	local n = max(1, ceil(c.length / clamp(math.sqrt(c.radius * 1.2), 1.5, 8)))
	for i = 1, n do
		local s = (i - 0.5) / n * c.length
		local h = if o.top then min(o.top(s), H) else H
		if h > rh then
			self:block(m, V3(max(D - 0.5, 0.3), h - 0.12, c.length / n * open - 0.2), upright(s) * CF(0, h / 2 - 0.06, 0),
				self:family(fam)[1], { collide = mode == "core", plain = true, name = "Core" })
		end
	end
	if o.cap and not o.top then
		local k = max(1, floor(c.length / min(2.6, max(1.2, c.radius / 3)) + 0.5))
		for i = 1, k do
			self:block(m, V3(D + 0.9, 0.8, c.length / k * open - 0.04), upright((i - 0.5) / k * c.length) * CF(0, H + 0.4 + (i % 2) * 0.05, 0),
				self:shade(o.cap, 0.6, rng, 0.3), { studs = "top", name = "Cap" })
		end
	end
	return m
end

--[[ An arched bridge. from and to are Vector3s where it meets the ground.
	kit:bridge({ from, to, rise = an eighth of the length, width = 7, family = "wood",
		trim = "trim", rail = true, side = "stone" or false }) ]]
function StudKit:bridge(o)
	local a, b = o.from, o.to
	local span = (b - a).Magnitude
	local rise = o.rise or span / 8
	local W = o.width or 7
	local pts = {}
	for i = 0, 12 do
		local t = i / 12
		-- eased at both feet, so there is no lip to trip on
		table.insert(pts, a:Lerp(b, t) + V3(0, rise * (0.5 - 0.5 * cos(2 * pi * t)) ^ 0.8, 0))
	end
	local c = StudKit.curve(pts)
	return self:group(o.name or "Bridge", c.at(0), function(m)
		local rng = self:rngFor("bridge", c.at(0), o.seed)
		self:ribbon({ curve = c, width = W, family = o.family or "wood", slab = 1.5, wide = 0.9, name = "Deck", collision = o.collision })
		local n = max(4, floor(c.length / 1.7 + 0.5))
		if o.side ~= false then
			for _, e in { -1, 1 } do
				for i = 1, n do
					local f = c.at((i - 0.5) / n * c.length)
					self:block(m, V3(1, 1.7, c.length / n * 1.05), f * CF(e * (W / 2 - 0.35), -0.8 - (i % 2) * 0.12, 0),
						self:shade(o.side or "stone", 0.45, rng, 0.34), { name = "ArchStone" })
				end
			end
		end
		if o.rail ~= false then
			local trim = o.trim or "trim"
			local posts = c.every(4)
			for _, e in { -1, 1 } do
				for _, f in posts do
					self:block(m, V3(0.7, 3.4, 0.7), CF((f * CF(e * (W / 2 - 0.35), 0, 0)).Position) * CF(0, 1.9, 0) * f.Rotation,
						self:shade(trim, 0.5, rng, 0.2), { name = "Post" })
				end
				for i = 1, n do
					local f = c.at((i - 0.5) / n * c.length)
					self:block(m, V3(0.9, 0.5, c.length / n * (1.08 + 3.6 / c.radius)), f * CF(e * (W / 2 - 0.35), 3.4 + (i % 2) * 0.04, 0),
						self:shade(trim, 0.6, rng, 0.2), { name = "Rail", collide = false })
				end
				local k = max(2, ceil(c.length / 5))
				for i = 1, k do
					self:block(m, V3(0.5, 4, c.length / k + 0.2), c.at((i - 0.5) / k * c.length) * CF(e * (W / 2 - 0.35), 2, 0),
						self:family(trim)[1], { collide = true, transparency = 1, shadow = false, plain = true, name = "Collider" })
				end
			end
		end
	end)
end

--[[ A round roof or hill of blocks; at is the middle of its foot.
	kit:dome({ at, radius, height = radius, family = "roof", style = "dome" | "cone" | "onion",
		brick = 1.5, spread, tip = "trim", collision }) ]]
function StudKit:dome(o)
	local at, R = o.at, o.radius
	local H = o.height or R
	local fam, style = o.family or "roof", o.style or "dome"
	local rng = self:rngFor("dome", at, o.seed)
	local mode = o.collision or self.collision
	local m = self:model(o.name or "Dome", at)
	local sun = at:VectorToObjectSpace(self.sunDir)
	local function profile(v)
		if style == "cone" then
			return R * (1 - v)
		elseif style == "onion" then
			return R * (1 - v) ^ 0.62 * (1 + 0.55 * sin(pi * min(v * 1.45, 1)))
		end
		return R * math.sqrt(max(0, 1 - v * v))
	end
	-- walk up the outline in equal steps, so the crown is as fine as the foot
	local line, run = { { r = profile(0), y = 0, s = 0 } }, 0
	for i = 1, 60 do
		local q, w = line[#line], { r = profile(i / 60), y = H * i / 60 }
		run += math.sqrt((w.r - q.r) ^ 2 + (w.y - q.y) ^ 2)
		w.s = run
		table.insert(line, w)
	end
	local function on(s)
		for i = 2, #line do
			local p, q = line[i - 1], line[i]
			if q.s >= s then
				local k = (s - p.s) / max(q.s - p.s, 1e-6)
				return p.r + (q.r - p.r) * k, p.y + (q.y - p.y) * k
			end
		end
		return 0, H
	end
	local rows = max(3, floor(run / (o.brick or 1.5) + 0.5))
	local rh = run / rows
	for r = 1, rows do
		local r0, y0 = on((r - 1) * rh)
		local r1, y1 = on(r * rh)
		local mid, y = (r0 + r1) / 2, (y0 + y1) / 2
		local lean = math.atan2(r0 - r1, y1 - y0)
		local n = max(5, floor(2 * pi * mid / (rh * 1.35) + 0.5))
		for i = 1, n do
			local a = (i + (r % 2) * 0.5) / n * 2 * pi
			local out = if rng:chance(0.3) then 0.12 else 0
			local facing = cos(a) * sun.X * cos(lean) + sin(a) * sun.Z * cos(lean) + sin(lean) * sun.Y
			-- each row overlaps the one above, like shingles
			self:block(m, V3(2 * pi * max(mid, r0 * 0.96) / n * 1.03, rh * 1.14, 0.8 + out),
				at * CF(cos(a) * mid, y, sin(a) * mid) * CFrame.Angles(0, -a - pi / 2, 0) * CFrame.Angles(lean, 0, 0) * CF(0, 0, out / 2),
				self:shade(fam, 0.42 + 0.2 * facing, rng, o.spread or 0.3), { name = "Shingle", collide = mode == "blocks" })
		end
	end
	local slices = max(2, ceil(H / 2.5))
	for i = 1, slices do
		local rr = profile((i - 0.5) / slices) - 0.5
		if rr > 0.4 then
			self:block(m, V3(H / slices, rr * 2, rr * 2), at * CF(0, (i - 0.5) * H / slices, 0) * CFrame.Angles(0, 0, pi / 2),
				self:family(fam)[1], { shape = "Cylinder", collide = mode == "core", name = "Core" })
		end
	end
	if o.tip ~= false then
		self:block(m, V3(0.9, 1.4, 0.9), at * CF(0, H + 0.4, 0), self:family(o.tip or "trim")[3], { name = "Tip" })
		self:block(m, V3(1.5, 1.5, 1.5), at * CF(0, H + 1.7, 0), self:family(o.tip or "trim")[4], { shape = "Ball", name = "Ball" })
	end
	return m
end

---------------------------------------------------------------------------
-- Ground
---------------------------------------------------------------------------

--[[ kit:terrain({
	at = CFrame,                     centre of the grid at level 0
	cells = { nx, nz }, cell = 4,    grid size, and studs per cell
	step = 2,                        studs per level
	level = function(x, z) -> int    nil = no ground there
	top = function(x, z, lvl) -> family for the surface
	side = function(x, z, hi, lo) -> family for exposed sides (default "dirt")
	stones = "rock",                 little cubes tucked where a bank meets the floor
	patches = 0.05,                  raised slabs per cell
	border = false,                  true finishes the outer edge (floating islands)
	ledges = 0.12, vines = nil,      extras on tall cliffs
}) returns { model, height(x, z), level(x, z), place(x, z, yawDegrees) } ]]
function StudKit:terrain(o)
	local cell, step = o.cell or 4, o.step or 2
	local nx, nz = o.cells[1], o.cells[2]
	local at = o.at or CF()
	local x0, z0 = -nx * cell / 2, -nz * cell / 2
	local rng = self:rngFor("terrain", at, o.seed)
	local salt = rng:range(0, 40)
	local m = self:model(o.name or "Ground", at)
	local lvl, fam = {}, {}
	local lowest = math.huge
	for ix = 1, nx do
		lvl[ix], fam[ix] = {}, {}
		for iz = 1, nz do
			local x, z = x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell
			local l = o.level(x, z)
			if l then
				l = floor(l + 0.5)
				lvl[ix][iz] = l
				fam[ix][iz] = if o.top then o.top(x, z, l) else "grass"
				lowest = min(lowest, l)
			end
		end
	end
	local function L(ix, iz)
		return lvl[ix] and lvl[ix][iz]
	end
	local base = (o.base or lowest - 1) * step

	-- tops: greedy-merged rectangles, so flat ground stays a handful of parts
	local used = {}
	for ix = 1, nx do
		used[ix] = {}
	end
	local maxRun = o.maxRun or 8
	for iz = 1, nz do
		for ix = 1, nx do
			local l = L(ix, iz)
			if l and not used[ix][iz] then
				local f = fam[ix][iz]
				local w, d = 1, 1
				while w < maxRun and L(ix + w, iz) == l and fam[ix + w][iz] == f and not used[ix + w][iz] do
					w += 1
				end
				local grow = true
				while grow and d < maxRun do
					for k = 0, w - 1 do
						if L(ix + k, iz + d) ~= l or fam[ix + k][iz + d] ~= f or used[ix + k][iz + d] then
							grow = false
							break
						end
					end
					if grow then
						d += 1
					end
				end
				for a = 0, w - 1 do
					for b = 0, d - 1 do
						used[ix + a][iz + b] = true
					end
				end
				local cx, cz = x0 + (ix - 1 + w / 2) * cell, z0 + (iz - 1 + d / 2) * cell
				local y = l * step
				self:block(m, V3(w * cell, 1, d * cell), at * CF(cx, y - 0.5, cz), self:family(f)[3],
					{ studs = "top", collide = true, name = "Top", plain = true })
				if y - 1 - base > 0.1 then
					local s = if o.side then o.side(cx, cz, l, l) else "dirt"
					self:block(m, V3(w * cell, y - 1 - base, d * cell), at * CF(cx, (y - 1 + base) / 2, cz),
						self:family(s)[1], { collide = true, name = "Core", plain = true })
				end
			end
		end
	end

	-- edges: bright lip on top, recessed blocks below, stones at the foot
	local lipT, over = 0.9, 0.75
	local DIRS = { { 1, 0, -90 }, { -1, 0, 90 }, { 0, 1, 180 }, { 0, -1, 0 } }
	for _, dir in DIRS do
		local dx, dz, yaw = dir[1], dir[2], dir[3]
		local alongZ = dx ~= 0
		local outer, inner = if alongZ then nx else nz, if alongZ then nz else nx
		for a = 1, outer do
			local b = 1
			while b <= inner do
				local ix, iz = if alongZ then a else b, if alongZ then b else a
				local hi, lo = L(ix, iz), L(ix + dx, iz + dz)
				if hi and lo == nil and o.border then
					lo = o.base or lowest - 1
				end
				if hi and lo and lo < hi then
					local f = fam[ix][iz]
					local e = b
					while e + 1 <= inner do
						local jx, jz = if alongZ then a else e + 1, if alongZ then e + 1 else a
						local h2, l2 = L(jx, jz), L(jx + dx, jz + dz)
						if h2 and l2 == nil and o.border then
							l2 = o.base or lowest - 1
						end
						if h2 ~= hi or l2 ~= lo or fam[jx][jz] ~= f then
							break
						end
						e += 1
					end
					-- is each end a convex corner? then this lip owns the corner
					local function convex(k)
						local jx, jz = if alongZ then a else k, if alongZ then k else a
						local v = L(jx, jz)
						return v == nil or v < hi
					end
					local origin = if alongZ then z0 else x0
					local s0, s1 = origin + (b - 1) * cell, origin + e * cell
					if alongZ then
						if convex(b - 1) then s0 -= over end
						if convex(e + 1) then s1 += over end
					end
					local edge = if alongZ then x0 + (if dx > 0 then a else a - 1) * cell
						else z0 + (if dz > 0 then a else a - 1) * cell
					local mid, len = (s0 + s1) / 2, s1 - s0
					local topY = hi * step
					local frame = at * (if alongZ then CF(edge, topY, mid) else CF(mid, topY, edge)) * CFrame.Angles(0, rad(yaw), 0)
					self:_bank(m, frame, len, (hi - lo) * step, f,
						if o.side then o.side(if alongZ then edge else mid, if alongZ then mid else edge, hi, lo) else "dirt",
						o, rng, salt, if alongZ then 0.12 else 0.09, lipT, over, L(ix + dx, iz + dz) == nil)
					b = e + 1
				else
					b += 1
				end
			end
		end
	end

	-- raised patches break up the flat
	local density = o.patches or 0.05
	for ix = 1, nx do
		for iz = 1, nz do
			local l = L(ix, iz)
			if l and rng:chance(density) then
				local ok = true
				for _, dir in DIRS do
					local jx, jz = ix + dir[1], iz + dir[2]
					if L(jx, jz) ~= l or fam[jx][jz] ~= fam[ix][iz] then
						ok = false
					end
				end
				if ok and not (o.keepClear and o.keepClear(x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell)) then
					for k = 1, rng:int(1, 2) do
						local w, d = rng:range(2, 5), rng:range(1, 2.4)
						self:block(m, V3(w, 0.3, d),
							at * CF(x0 + (ix - 0.5) * cell + rng:range(-1.2, 1.2), l * step + 0.1 + k * 0.02, z0 + (iz - 0.5) * cell + rng:range(-1.2, 1.2)),
							self:shade(fam[ix][iz], if rng:chance(0.6) then 0.34 else 0.68, rng, 0.2), { studs = "top", name = "Patch" })
					end
				end
			end
		end
	end

	local function cellAt(x, z)
		return floor((x - x0) / cell) + 1, floor((z - z0) / cell) + 1
	end
	local t = { model = m, at = at, cells = o.cells, cell = cell, step = step, size = V3(nx * cell, 0, nz * cell) }
	function t.level(x, z)
		return L(cellAt(x, z))
	end
	function t.height(x, z)
		local l = t.level(x, z)
		return l and l * step
	end
	function t.place(x, z, yaw)
		return at * CF(x, t.height(x, z) or 0, z) * CFrame.Angles(0, rad(yaw or 0), 0)
	end
	return t
end

function StudKit:_bank(m, frame, len, drop, topFam, sideFam, o, rng, salt, lift, lipT, over, floating)
	-- lip
	for _, p in layCourse(rng, -len / 2, len / 2, 2.6, 0.7) do
		local jut = rng:range(-0.12, 0.2)
		local w = 1.5 + over + rng:range(0, 0.4)
		self:block(m, V3(p[2] - p[1], lipT, w), frame * CF((p[1] + p[2]) / 2, lift - lipT / 2, w / 2 - over - jut),
			self:shade(topFam, 0.72, rng, 0.2), { studs = "top", name = "Lip" })
	end
	-- side blocks
	local h = drop - lipT + lift
	if h > 0.2 then
		local rows = max(1, floor(h / (o.sideBrick or clamp(drop / 2.8, 1.6, 4.4)) + 0.5))
		local rh = h / rows
		local below
		for r = 1, rows do
			local y = lift - lipT - h + (r - 0.5) * rh
			local seams = {}
			for _, p in layCourse(rng, -len / 2, len / 2, rh, 0.62, below) do
				local x = (p[1] + p[2]) / 2
				local out = rng:pick({ 0.1, 0.1, 0.25, 0.4 }) + (if drop > 9 then rng:range(0, 0.45) else 0)
				local v = r / rows
				local t = 0.36 + 0.2 * v + 0.45 * patch(x + frame.X * 0.7, y + frame.Z, salt)
				if r == rows then
					t -= 0.13 -- the row tucked under the lip sits in shadow
				end
				self:block(m, V3(p[2] - p[1] - 0.05, rh - 0.05, 1 + out), frame * CF(x, y, 0.5 - out / 2 - 0.0),
					self:shade(sideFam, t, rng, 0.36))
				table.insert(seams, p[2])
				-- ledges and overhangs on proper cliffs
				if drop > 9 and r > 1 and r < rows and rng:chance(o.ledges or 0.14) then
					local lw, ld = rng:range(2.5, 5), rng:range(1.4, 2.8)
					self:block(m, V3(lw, rh * 0.7, ld), frame * CF(x, y, -ld / 2 + 0.2), self:shade(sideFam, 0.5, rng, 0.3))
					self:block(m, V3(lw + 0.5, 0.5, ld + 0.4), frame * CF(x, y + rh * 0.35 + 0.2, -ld / 2 + 0.1),
						self:shade(topFam, 0.7, rng, 0.2), { studs = "top", name = "Lip" })
				end
			end
			below = seams
		end
	end
	-- vines
	if o.vines and drop > 7 then
		for _ = 1, floor(len / 9) do
			if rng:chance(0.6) then
				local x, n = rng:range(-len / 2 + 1, len / 2 - 1), rng:int(2, floor(min(drop / 1.6, 7)))
				for i = 1, n do
					local s = 1.5 - i * 0.1
					self:block(m, V3(s * rng:range(0.8, 1.3), 1.4, 0.7),
						frame * CF(x + rng:range(-0.25, 0.25), -i * 1.25, -over - 0.25), self:shade(o.vines, 0.7 - i * 0.05, rng, 0.3))
				end
			end
		end
	end
	-- stones at the foot, if there is ground there to hold them
	if o.stones and not floating then
		for _ = 1, floor(len / 5 + rng:next()) do
			if rng:chance(0.6) then
				local s = rng:range(0.6, 1.35)
				self:block(m, V3(s * rng:pick({ 1, 1.3 }), s * 0.8, s),
					frame * CF(rng:range(-len / 2, len / 2), -drop + s * 0.3, -rng:range(0.7, 1.4)) * CFrame.Angles(0, rng:range(-0.6, 0.6), 0),
					self:shade(o.stones, 0.6, rng, 0.4), { name = "Pebble" })
			end
		end
	end
end

--[[ kit:scatter({ ground, count, gap = 4, where = function(x, z, lvl) -> bool,
	place = function(cf, rng, i) end, seed }) drops things on the ground without overlaps ]]
function StudKit:scatter(o)
	local g = o.ground
	local rng = self:rngFor("scatter", V3(0, 0, 0), o.seed or 1)
	local done, tries, placed = 0, 0, {}
	while done < o.count and tries < o.count * 40 do
		tries += 1
		local x, z = rng:range(-g.size.X / 2 + 1, g.size.X / 2 - 1), rng:range(-g.size.Z / 2 + 1, g.size.Z / 2 - 1)
		local l = g.level(x, z)
		if l and (not o.where or o.where(x, z, l)) then
			local clear = true
			for _, p in placed do
				if (p.X - x) ^ 2 + (p.Z - z) ^ 2 < (o.gap or 4) ^ 2 then
					clear = false
					break
				end
			end
			if clear then
				table.insert(placed, V3(x, 0, z))
				done += 1
				o.place(g.place(x, z, rng:range(0, 360)), rng, done)
			end
		end
	end
	return done
end

--[[ kit:steppingStones({ points = { Vector3... }, family = "stone", spacing = 5, width = 4 })
	Two slabs each: a darker, larger foot and a lighter top. ]]
function StudKit:steppingStones(o)
	local pts = o.points
	local rng = self:rngFor("steps", pts[1], o.seed)
	local m = self:model(o.name or "SteppingStones", CF(pts[1]))
	local fam, spacing, width = o.family or "stone", o.spacing or 5, o.width or 4
	local carry = 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local d = (b - a).Magnitude
		while carry < d do
			local p = a:Lerp(b, carry / d)
			local dir = CFrame.lookAt(p, p + (b - a).Unit)
			local side = 0
			for _ = 1, rng:pick({ 1, 2, 2, 3 }) do
				local w, dep = width * rng:range(0.7, 1.05), rng:range(1.5, 2.2)
				local cf = dir * CF(rng:range(-1, 1) * width * 0.45, 0, side) * CFrame.Angles(0, rng:range(-0.14, 0.14), 0)
				self:block(m, V3(w + 0.8, 0.4, dep + 0.8), cf * CF(0, 0.12, 0), self:shade(o.foot or fam, 0.27, rng, 0.2),
					{ name = "Foot", collide = true })
				self:block(m, V3(w, 0.4, dep), cf * CF(0, 0.42, 0), self:shade(fam, 0.64, rng, 0.32),
					{ studs = "top", name = "Stone", collide = true })
				side -= dep + 0.9
			end
			carry += spacing * rng:range(0.8, 1.3) - side * 0.5
		end
		carry -= d
	end
	return m
end

--[[ kit:stairs({ at, width, steps, rise = 1, run = 1.6, family }) climbs toward -Z ]]
function StudKit:stairs(o)
	local rng = self:rngFor("stairs", o.at, o.seed)
	local m = self:model(o.name or "Stairs", o.at)
	local rise, run, fam = o.rise or 1, o.run or 1.6, o.family or "stone"
	for i = 1, o.steps do
		local h = i * rise
		for _, p in layCourse(rng, -o.width / 2, o.width / 2, run * 1.1, 0.75) do
			self:block(m, V3(p[2] - p[1] - 0.05, h, run + 0.05), o.at * CF((p[1] + p[2]) / 2, h / 2, -(i - 0.5) * run),
				self:shade(fam, 0.42 + 0.25 * i / o.steps, rng, 0.3), { studs = "top", collide = true, name = "Step" })
		end
	end
	return m
end

---------------------------------------------------------------------------
-- Plants and rocks
---------------------------------------------------------------------------

-- A leafy lump: small blocks over an ellipsoid, coloured by which way they
-- face. The palette does the first half of the lighting, the sun the rest.
function StudKit:foliage(m, centre, radius, fam, size, rng, inside)
	local rx, ry, rz = radius.X, radius.Y, radius.Z
	local area = 4 * pi * ((((rx * ry) ^ 1.6 + (rx * rz) ^ 1.6 + (ry * rz) ^ 1.6) / 3) ^ (1 / 1.6))
	local n = max(10, floor(area / (size * size * 1.25)))
	local golden = pi * (3 - math.sqrt(5))
	local spin = rng:range(0, 6)
	for i = 1, n do
		local y = 1 - 2 * (i - 0.5) / n
		local r = math.sqrt(1 - y * y)
		local a = golden * i + spin
		local nrm = V3(cos(a) * r, y, sin(a) * r)
		local p = centre * V3(nrm.X * rx, nrm.Y * ry, nrm.Z * rz)
		if not (inside and inside(p)) then
			local s = size * rng:range(0.75, 1.2)
			local wide = if rng:chance(0.55) then WIDE else 1
			local facing = centre:VectorToWorldSpace(nrm):Dot(self.sunDir)
			self:block(m, V3(s * wide, s * 0.72, s),
				CF(p) * CFrame.Angles(0, rng:pick({ 0, pi / 2 }) + rng:range(-0.2, 0.2), 0),
				self:shade(fam, 0.5 + 0.24 * facing + 0.12 * y, rng, 0.3), { name = "Leaf" })
		end
	end
end

--[[ kit:tree({ at, height = 14, crown = 5.5, style = "cloud" | "pine" | "palm", family = "leaf",
	trunk = "trunk", detail = 1 }) detail 0.5 halves the block count for far trees ]]
function StudKit:tree(o)
	local at, H, R = o.at, o.height or 14, o.crown or 5.5
	local fam, wood = o.family or "leaf", o.trunk or "trunk"
	local style, detail = o.style or "cloud", o.detail or 1
	local rng = self:rngFor("tree", at, o.seed)
	local m = self:model(o.name or "Tree", at)
	local size = 1.9 / math.sqrt(detail)

	if style == "palm" then
		local lean = rng:range(0.05, 0.13)
		local cf = at * CFrame.Angles(0, rng:range(0, 6.28), 0)
		local n = max(5, floor(H / 1.8))
		for i = 1, n do
			local w = 1.9 - 0.75 * i / n
			self:block(m, V3(w, H / n + 0.1, w), cf * CF(0, H / n / 2, 0) * CFrame.Angles(0, i * 0.5, 0),
				self:shade(wood, if i % 2 == 0 then 0.62 else 0.42, rng, 0.2), { collide = i < 6 })
			cf = cf * CF(0, H / n, 0) * CFrame.Angles(0, 0, lean * (i / n) * 1.6)
		end
		local fronds = 9
		for f = 1, fronds do
			local c = cf * CFrame.Angles(0, f / fronds * 2 * pi + rng:range(-0.15, 0.15), 0) * CFrame.Angles(rad(rng:range(14, 30)), 0, 0)
			local seg = R / 4.2
			for s = 1, 5 do
				local w = ({ 0.9, 1.9, 2.2, 1.7, 0.9 })[s]
				self:block(m, V3(w, 0.28, seg + 0.25), c * CF(0, 0, -seg / 2), self:shade(fam, 0.72 - s * 0.07, rng, 0.28), { name = "Frond" })
				if s >= 2 and s <= 4 then
					for e = -1, 1, 2 do
						self:block(m, V3(1.1, 0.2, seg * 0.55), c * CF(e * w * 0.62, -0.18, -seg * 0.55) * CFrame.Angles(0, -e * 0.5, -e * 0.5),
							self:shade(fam, 0.42, rng, 0.25), { name = "Frond" })
					end
				end
				c = c * CF(0, 0, -seg) * CFrame.Angles(rad(-15 - s * 4), 0, 0)
			end
		end
		for i = 1, 3 do
			self:block(m, V3(0.9, 0.9, 0.9), cf * CFrame.Angles(0, i * 2.1, 0) * CF(0, -0.6, -0.8), self:shade("wood", 0.4, rng, 0.2), { shape = "Ball" })
		end
		return m
	end

	-- trunk with a flared foot
	local th = if style == "pine" then H * 0.86 else H - R * 0.9
	local tw = o.girth or max(1.2, R * 0.3)
	local n = max(3, floor(th / 2.2))
	local cf = at
	for i = 1, n do
		local w = tw * (1.12 - 0.3 * i / n)
		self:block(m, V3(w, th / n + 0.08, w), cf * CF(0, th / n / 2, 0) * CFrame.Angles(0, rng:range(-0.18, 0.18), 0),
			self:shade(wood, 0.36 + 0.2 * i / n, rng, 0.36), { collide = true, name = "Trunk" })
		cf = cf * CF(rng:range(-0.16, 0.16), th / n, rng:range(-0.16, 0.16))
	end
	for i = 1, 4 do
		local a = i * pi / 2 + rng:range(-0.4, 0.4)
		self:block(m, V3(tw * 0.55, tw * 1.1, tw * 0.9), at * CFrame.Angles(0, a, 0) * CF(0, tw * 0.5, -tw * 0.8),
			self:shade(wood, 0.36, rng, 0.2), { shape = "Wedge", name = "Root" })
	end

	if style == "pine" then
		local skirt = H * 0.18
		if detail <= 0.6 then
			-- from a distance a pine is a stack of turned slabs; anything more is noise
			local n2 = max(4, floor((H - skirt) / 2.6))
			for t = 1, n2 do
				local f = (t - 1) / n2
				local r, h2 = R * (1 - f * 0.86), (H - skirt) / n2
				local c = at * CF(0, skirt + (t - 0.5) * h2, 0) * CFrame.Angles(0, t * 0.62 + rng:range(-0.1, 0.1), 0)
				self:block(m, V3(r * 1.75, h2 * 0.62, r * 1.75), c * CF(0, -h2 * 0.18, 0), self:shade(fam, 0.36 + 0.16 * f, rng, 0.24), { name = "Bough", plain = true })
				self:block(m, V3(r * 1.3, h2 * 0.5, r * 1.3), c * CF(0, h2 * 0.3, 0), self:shade(fam, 0.58 + 0.14 * f, rng, 0.24), { name = "Bough", plain = true })
			end
			self:block(m, V3(0.9, 2, 0.9), at * CF(0, H + 0.5, 0), self:family(fam)[4], { name = "Tip" })
			return m
		end
		local gap = 1.75 / math.sqrt(detail)
		local tiers = max(4, floor((H - skirt) / gap))
		for t = 1, tiers do
			local f = (t - 1) / (tiers - 1)
			local r = R * (1 - f * 0.84)
			local y = skirt + (H - skirt) * f + r * 0.2
			local cnt = max(5, floor(9 * (1 - f * 0.4) * math.sqrt(detail) + 0.5))
			for i = 1, cnt do
				local a = (i + t * 0.5) / cnt * 2 * pi
				local dir = at * CF(0, y, 0) * CFrame.Angles(0, a, 0)
				local facing = dir.LookVector:Dot(self.sunDir)
				self:block(m, V3(2 * pi * r / cnt * 0.86, gap * 0.62, r), dir * CFrame.Angles(rad(-27), 0, 0) * CF(0, 0, -r / 2),
					self:shade(fam, 0.4 + 0.2 * facing + 0.2 * f, rng, 0.26), { name = "Bough" })
				self:block(m, V3(2 * pi * r / cnt * 0.46, gap * 0.4, r * 0.42), dir * CFrame.Angles(rad(-32), 0, 0) * CF(0, 0.05, -r * 1.02),
					self:shade(fam, 0.56 + 0.2 * facing, rng, 0.26), { name = "Bough" })
			end
		end
		self:block(m, V3(0.9, 2.6, 0.9), at * CF(0, H + 0.1, 0) * CFrame.Angles(0, 0.6, 0), self:family(fam)[4], { name = "Tip" })
		return m
	end

	-- "cloud": a few overlapping lumps
	local lumps = { { c = cf * CF(0, R * 0.2, 0), r = V3(R, R * 0.74, R) } }
	for i = 1, o.lumps or 3 do
		local a = i / (o.lumps or 3) * 2 * pi + rng:range(-0.5, 0.5)
		local k = rng:range(0.52, 0.7)
		table.insert(lumps, {
			c = cf * CF(cos(a) * R * 0.78, rng:range(-0.18, 0.42) * R, sin(a) * R * 0.78),
			r = V3(R * k, R * k * 0.74, R * k),
		})
	end
	for i, lump in lumps do
		local d = min(lump.r.X, lump.r.Y, lump.r.Z) * 1.86
		self:block(m, V3(d, d, d), lump.c, self:family(fam)[1], { shape = "Ball", name = "Core" })
		self:foliage(m, lump.c, lump.r, fam, size, rng, function(p)
			for j, other in lumps do
				if j ~= i then
					local q = other.c:PointToObjectSpace(p)
					if (q.X / other.r.X) ^ 2 + (q.Y / other.r.Y) ^ 2 + (q.Z / other.r.Z) ^ 2 < 0.8 then
						return true
					end
				end
			end
			return false
		end)
		if i > 1 then
			local from = (cf * CF(0, -R * 0.5, 0)).Position
			local len = (lump.c.Position - from).Magnitude
			self:block(m, V3(tw * 0.42, tw * 0.42, len), CFrame.lookAt(from:Lerp(lump.c.Position, 0.5), lump.c.Position),
				self:shade(wood, 0.4, rng, 0.2), { name = "Branch" })
		end
	end
	return m
end

function StudKit:bush(o)
	local rng = self:rngFor("bush", o.at, o.seed)
	local m = self:model(o.name or "Bush", o.at)
	local r = o.size or 2
	self:block(m, V3(r * 1.4, r * 1.4, r * 1.4), o.at * CF(0, r * 0.45, 0), self:family(o.family or "leaf")[1], { shape = "Ball", name = "Core" })
	self:foliage(m, o.at * CF(0, r * 0.5, 0), V3(r, r * 0.75, r), o.family or "leaf", o.block or 1.1, rng)
	return m
end

-- 2 to 5 upright blades. One tuft reads better than a lawn of them.
function StudKit:tuft(o)
	local rng = self:rngFor("tuft", o.at, o.seed)
	local m = self:model(o.name or "Tuft", o.at)
	for i = 1, rng:int(2, o.blades or 4) do
		local h = (o.size or 1.6) * rng:range(0.6, 1.25)
		self:block(m, V3(0.34, h, 0.5), o.at * CFrame.Angles(0, i * 2.1 + rng:range(-0.5, 0.5), 0) * CF(0, h / 2 - 0.1, -0.3)
			* CFrame.Angles(rng:range(-0.4, -0.1), 0, 0), self:shade(o.family or "leaf", 0.42, rng, 0.4), { shape = "Wedge", name = "Blade" })
	end
	return m
end

function StudKit:flower(o)
	local rng = self:rngFor("flower", o.at, o.seed)
	local m = self:model(o.name or "Flower", o.at)
	local h = (o.size or 1.6) * rng:range(0.8, 1.2)
	self:block(m, V3(0.18, h, 0.18), o.at * CF(0, h / 2, 0), self:family(o.stem or "grass")[2], { name = "Stem" })
	for i = 1, 4 do
		self:block(m, V3(0.42, 0.2, 0.42), o.at * CF(0, h, 0) * CFrame.Angles(0, i * pi / 2 + 0.4, 0) * CF(0, 0, -0.36),
			self:shade(o.family or "blossom", 0.6, rng, 0.3), { name = "Petal" })
	end
	self:block(m, V3(0.36, 0.3, 0.36), o.at * CF(0, h + 0.06, 0), self:family("accent")[4], { name = "Heart" })
	return m
end

-- Stacked slabs with a lighter top face. size is roughly the width.
function StudKit:rock(o)
	local rng = self:rngFor("rock", o.at, o.seed)
	local m = self:model(o.name or "Rock", o.at)
	local s, fam = o.size or 4, o.family or "rock"
	local y = 0
	for i = 1, o.layers or 3 do
		local k = 1 - (i - 1) * 0.24
		local h = s * rng:range(0.2, 0.3)
		local cf = o.at * CF(rng:range(-0.08, 0.08) * s, y + h / 2 - 0.15, rng:range(-0.08, 0.08) * s) * CFrame.Angles(0, rng:range(-0.45, 0.45), 0)
		self:block(m, V3(s * k * rng:range(0.85, 1), h, s * k * rng:range(0.65, 0.85)), cf, self:shade(fam, 0.3 + 0.16 * i, rng, 0.2), { collide = true })
		y += h * 0.92
	end
	for _ = 1, rng:int(1, 3) do
		local k = s * rng:range(0.16, 0.3)
		local a = rng:range(0, 6.28)
		self:block(m, V3(k * 1.3, k, k), o.at * CF(cos(a) * s * 0.62, k * 0.35, sin(a) * s * 0.55) * CFrame.Angles(0, rng:range(0, 3), 0),
			self:shade(fam, 0.5, rng, 0.4))
	end
	return m
end

-- Flat stacked slabs. Keep them high, wide and few.
function StudKit:cloud(o)
	local rng = self:rngFor("cloud", o.at, o.seed)
	local m = self:model(o.name or "Cloud", o.at)
	local w = o.size or 40
	for _ = 1, o.slabs or 6 do
		local k = rng:range(0.3, 0.75)
		self:block(m, V3(w * k, w * 0.05, w * k * 0.5), o.at * CF(rng:range(-0.36, 0.36) * w, rng:range(0, 0.07) * w, rng:range(-0.16, 0.16) * w),
			self:shade("cloud", 0.7, rng, 0.3), { shadow = false, name = "Slab", plain = true })
	end
	return m
end

---------------------------------------------------------------------------
-- Props. Each is one job, a dozen or so blocks, and one accent.
---------------------------------------------------------------------------

function StudKit:crate(o)
	local rng = self:rngFor("crate", o.at, o.seed)
	local s, fam = o.size or 3, o.family or "wood"
	local m = self:model(o.name or "Crate", o.at)
	self:block(m, V3(s * 0.88, s * 0.94, s * 0.88), o.at * CF(0, s / 2, 0), self:family(fam)[1], { collide = true, name = "Core" })
	for side = 0, 3 do
		local f = o.at * CFrame.Angles(0, side * pi / 2, 0)
		for i = 1, 3 do
			self:block(m, V3(s * 0.8, s * 0.27, 0.18), f * CF(0, s * (0.2 + (i - 1) * 0.3), -s * 0.44), self:shade(fam, 0.5, rng, 0.42), { name = "Slat" })
		end
		self:block(m, V3(s * 0.16, s, s * 0.16), f * CF(s * 0.43, s / 2, -s * 0.43), self:family(fam)[2], { name = "Post" })
	end
	self:block(m, V3(s * 1.02, s * 0.12, s * 1.02), o.at * CF(0, s * 0.98, 0), self:family(fam)[4], { studs = "top", collide = true, name = "Lid" })
	return m
end

function StudKit:barrel(o)
	local rng = self:rngFor("barrel", o.at, o.seed)
	local h, fam = o.height or 3.6, o.family or "wood"
	local r = h * 0.36
	local m = self:model(o.name or "Barrel", o.at)
	for ring, k in { 0.86, 1, 0.86 } do
		local y = h * (ring - 0.5) / 3
		for i = 1, 10 do
			local a = (i + ring * 0.5) / 10 * 2 * pi
			self:block(m, V3(2 * pi * r / 10, h / 3, 0.4), o.at * CF(cos(a) * r * k, y, sin(a) * r * k) * CFrame.Angles(0, -a - pi / 2, 0),
				self:shade(fam, 0.5, rng, 0.42), { name = "Stave" })
		end
	end
	for _, y in { 0.33, 0.67 } do
		self:block(m, V3(h * 0.08, r * 2.12, r * 2.12), o.at * CF(0, h * y, 0) * CFrame.Angles(0, 0, pi / 2),
			self:family(o.hoop or "metal")[2], { shape = "Cylinder", name = "Hoop" })
	end
	self:block(m, V3(h * 0.94, r * 1.7, r * 1.7), o.at * CF(0, h * 0.47, 0) * CFrame.Angles(0, 0, pi / 2),
		self:family(fam)[2], { shape = "Cylinder", collide = true, name = "Core" })
	return m
end

function StudKit:pot(o)
	local s = o.size or 2.4
	local rng = self:rngFor("pot", o.at, o.seed)
	local m = self:model(o.name or "Pot", o.at)
	local rows = { 0.66, 0.92, 1, 0.8, 0.62 }
	for i, k in rows do
		local band = o.band and i == 3
		self:block(m, V3(s / 5 + 0.02, s * k, s * k), o.at * CF(0, (i - 0.5) * s / 5, 0) * CFrame.Angles(0, 0, pi / 2),
			if band then self:family(o.band)[4] else self:shade(o.family or "cloth", 0.36 + i * 0.07, rng, 0.15),
			{ shape = "Cylinder", collide = i == 3 })
	end
	self:block(m, V3(s * 0.12, s * 0.8, s * 0.8), o.at * CF(0, s * 1.04, 0) * CFrame.Angles(0, 0, pi / 2), self:family(o.family or "cloth")[4], { shape = "Cylinder" })
	return m
end

function StudKit:sacks(o)
	local rng = self:rngFor("sacks", o.at, o.seed)
	local m = self:model(o.name or "Sacks", o.at)
	for i, p in { { -1.1, 0, 0 }, { 1, 0, 0.3 }, { 0, 1.35, 0.1 } } do
		local cf = o.at * CF(p[1], p[2] + 0.75, p[3]) * CFrame.Angles(0, rng:range(-0.5, 0.5), rng:range(-0.1, 0.1))
		self:block(m, V3(2, 1.5, 1.6), cf, self:shade(o.family or "stone", 0.45, rng, 0.3), { collide = i < 3 })
		self:block(m, V3(1.6, 1.8, 1.25), cf, self:shade(o.family or "stone", 0.55, rng, 0.2))
		self:block(m, V3(0.6, 0.4, 0.5), cf * CF(0, 1, 0), self:family(o.family or "stone")[2])
	end
	return m
end

--[[ kit:lantern({ at, style = "stand" | "post" | "hang", height = 7, light = true })
	For "hang", at is the hook. ]]
function StudKit:lantern(o)
	local style = o.style or "stand"
	local fam = o.family or "trim"
	local f = self:family(fam)
	local m = self:model(o.name or "Lantern", o.at)
	local head = o.at * CF(0, 1.1, 0)
	if style == "post" then
		local h = o.height or 7
		self:block(m, V3(1.4, 0.7, 1.4), o.at * CF(0, 0.35, 0), f[2], { collide = true })
		self:block(m, V3(0.6, h, 0.6), o.at * CF(0, h / 2, 0), f[3], { collide = true })
		self:block(m, V3(0.5, 0.5, 2.4), o.at * CF(0, h - 0.4, -1), f[2])
		self:block(m, V3(0.4, 1.6, 0.4), o.at * CF(0, h - 1.1, -0.55) * CFrame.Angles(rad(45), 0, 0), f[2])
		head = o.at * CF(0, h - 2.3, -1.9)
	elseif style == "hang" then
		self:block(m, V3(0.14, 1.2, 0.14), o.at * CF(0, -0.6, 0), f[1])
		head = o.at * CF(0, -2.2, 0)
	end
	self:block(m, V3(1.5, 0.25, 1.5), head * CF(0, -0.95, 0), f[2])
	self:block(m, V3(1.7, 0.3, 1.7), head * CF(0, 0.95, 0), f[2])
	self:block(m, V3(1.1, 0.35, 1.1), head * CF(0, 1.25, 0), f[3])
	self:block(m, V3(0.4, 0.35, 0.4), head * CF(0, 1.55, 0), f[1])
	for i = 0, 3 do
		self:block(m, V3(0.2, 1.8, 0.2), head * CFrame.Angles(0, i * pi / 2, 0) * CF(0.62, 0, 0.62), f[1])
	end
	local glow = self:block(m, V3(0.95, 1.5, 0.95), head, self:family("lamp")[4], { material = Enum.Material.Neon, shadow = false, name = "Glow" })
	if o.light ~= false then
		self:light(glow, { brightness = o.brightness or 1.6, range = o.range or 18 })
	end
	return m
end

--[[ kit:light(part, { kind = "point" | "spot" | "surface", family = "lamp", brightness = 1.5,
	range = 16, angle = 90, face = "front", shadows = false })
	Neon parts glow but light nothing. Every bright thing that should colour the
	blocks around it needs one of these. Keep shadows for the two or three that matter. ]]
local LIGHTS = { point = "PointLight", spot = "SpotLight", surface = "SurfaceLight" }
function StudKit:light(part, o)
	o = o or {}
	local kind = o.kind or "point"
	local l = Instance.new(LIGHTS[kind])
	l.Color = o.color or self:family(o.family or "lamp")[3]
	l.Brightness = o.brightness or 1.5
	l.Range = o.range or 16
	l.Shadows = o.shadows == true
	if kind ~= "point" then
		l.Angle = o.angle or 100
		local f = o.face or "front"
		l.Face = Enum.NormalId[string.upper(string.sub(f, 1, 1)) .. string.sub(f, 2)]
	end
	l.Parent = part
	self.stats.lights += 1
	return l
end

-- Where players appear. Invisible; facing the at CFrame's -Z.
function StudKit:spawn(o)
	local p = Instance.new("SpawnLocation")
	p.Name = o.name or "Spawn"
	p.Anchored, p.CanCollide, p.Transparency = true, false, 1
	p.Size = V3(5, 1, 5)
	p.CFrame = o.at * CF(0, 0.5, 0)
	p.CastShadow, p.Neutral, p.Duration = false, true, 0
	p.Parent = self.parent
	return p
end

-- Boards carry little dark blocks instead of words, plus one coloured tag.
function StudKit:signpost(o)
	local rng = self:rngFor("sign", o.at, o.seed)
	local m = self:model(o.name or "Signpost", o.at)
	local h, fam = o.height or 8, o.family or "wood"
	self:block(m, V3(0.9, h, 0.9), o.at * CF(0, h / 2, 0), self:family("trunk")[3], { collide = true, name = "Post" })
	self:block(m, V3(1.3, 0.4, 1.3), o.at * CF(0, h + 0.1, 0), self:family("trunk")[2])
	local tags = o.tags or { "accent", "water", "cloth" }
	for i, tag in tags do
		local dir = if i % 2 == 0 then -1 else 1
		local b = o.at * CF(0, h - 0.9 - (i - 1) * 1.8, -0.6) * CFrame.Angles(0, rng:range(-0.16, 0.16), rng:range(-0.05, 0.05))
		self:block(m, V3(5, 1.4, 0.4), b * CF(dir * 1.3, 0, 0), self:shade(fam, 0.62, rng, 0.2), { name = "Board" })
		for _, up in { 0, pi } do -- two wedges make the arrow point
			self:block(m, V3(0.4, 0.7, 0.9), b * CF(dir * 4.25, if up == 0 then 0.35 else -0.35, 0) * CFrame.Angles(0, rad(-90 * dir), 0) * CFrame.Angles(0, 0, up),
				self:family(fam)[4], { shape = "Wedge", name = "Point" })
		end
		for g = 0, 3 do
			self:block(m, V3(rng:pick({ 0.4, 0.75 }), rng:pick({ 0.35, 0.7 }), 0.14), b * CF(dir * (-0.5 + g * 0.9), 0, -0.25), self:family("trunk")[1], { name = "Glyph" })
		end
		self:block(m, V3(0.55, 0.55, 0.2), b * CF(dir * 3.3, 0, -0.26), self:family(tag)[4], { name = "Tag" })
	end
	return m
end

--[[ kit:fence({ from = Vector3, to = Vector3, height = 3, post = 4 }) ]]
function StudKit:fence(o)
	local a, b = o.from, o.to
	local rng = self:rngFor("fence", a, o.seed)
	local len = (b - a).Magnitude
	local n = max(1, floor(len / (o.post or 4) + 0.5))
	local h, fam = o.height or 3, o.family or "wood"
	local dir = CFrame.lookAt(a, b)
	local m = self:model(o.name or "Fence", dir)
	for i = 0, n do
		self:block(m, V3(0.7, h + rng:range(-0.15, 0.25), 0.7), dir * CF(0, h / 2, -i * len / n) * CFrame.Angles(0, rng:range(-0.1, 0.1), 0),
			self:shade(fam, 0.42, rng, 0.3), { name = "Post" })
		if i < n then
			for _, y in { 0.42, 0.8 } do
				self:block(m, V3(0.3, 0.5, len / n + 0.3), dir * CF(0, h * y + rng:range(-0.08, 0.08), -(i + 0.5) * len / n) * CFrame.Angles(rng:range(-0.03, 0.03), 0, 0),
					self:shade(fam, 0.6, rng, 0.3), { name = "Rail" })
			end
		end
	end
	self:block(m, V3(0.5, h + 1, len), dir * CF(0, h / 2, -len / 2), self:family(fam)[1], { collide = true, transparency = 1, shadow = false, name = "Collider", plain = true })
	return m
end

function StudKit:stall(o)
	local rng = self:rngFor("stall", o.at, o.seed)
	local at, w = o.at, o.width or 8
	local m = self:model(o.name or "Stall", at)
	local cloth, alt = o.cloth or "cloth", o.alt or "stone"
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local h = if sz < 0 then 6.9 else 8.4
			self:block(m, V3(0.6, h, 0.6), at * CF(sx * w / 2, h / 2, sz * 2), self:family("trunk")[3], { collide = true, name = "Post" })
		end
	end
	for _, p in layCourse(rng, -w / 2, w / 2, 1.4, 0.6) do
		self:block(m, V3(p[2] - p[1] - 0.05, 2.6, 1.6), at * CF((p[1] + p[2]) / 2, 1.3, -1.4), self:shade("wood", 0.45, rng, 0.4), { name = "Counter" })
	end
	self:block(m, V3(w + 0.8, 0.35, 2.4), at * CF(0, 2.8, -1.4), self:family("wood")[4], { studs = "top", collide = true, name = "Top" })
	-- striped awning, each stripe ends in a little drop
	local n = max(5, floor(w / 1.3))
	if n % 2 == 0 then n += 1 end
	local sw = (w + 1.6) / n
	for i = 1, n do
		local x = -(w + 1.6) / 2 + (i - 0.5) * sw
		local c = self:family(if i % 2 == 1 then cloth else alt)
		self:block(m, V3(sw, 0.3, 6.4), at * CF(x, 7.6, -0.6) * CFrame.Angles(rad(-20), 0, 0), c[4], { name = "Awning" })
		self:block(m, V3(sw, if i % 2 == 1 then 1.3 else 1.05, 0.25), at * CF(x, 6, -3.6), c[3], { name = "Drop" })
	end
	-- goods
	for i = 1, floor(w / 1.4) do
		local s = rng:range(0.6, 0.95)
		self:block(m, V3(s, s, s), at * CF(-w / 2 + i * 1.3, 3 + s / 2, -1.4 + rng:range(-0.5, 0.5)) * CFrame.Angles(0, rng:range(0, 1.5), 0),
			self:shade(rng:pick(o.goods or { "accent", "cloth", "leaf" }), 0.6, rng, 0.3), { name = "Goods" })
	end
	return m
end

-- Small evenly spaced blocks along an edge. The cheapest way to add scale.
function StudKit:rivets(parent, cf, length, spacing, family, size)
	local s = size or 0.3
	local n = max(1, floor(length / spacing + 0.5))
	for i = 1, n do
		self:block(parent, V3(s, s, s * 0.8), cf * CF(-length / 2 + (i - 0.5) * length / n, 0, 0), self:family(family)[4], { name = "Rivet", shadow = false })
	end
end

---------------------------------------------------------------------------
-- Air: beams, dust, drifting bits
---------------------------------------------------------------------------

--[[ kit:shaft({ to, from = nil, length = 45, width = 6, spread = 1.5, color, strength = 0.16 })
	A light shaft made of three nested beams, so it falls off in steps like
	everything else here and needs no texture. Leave `from` out and it lines up
	with the kit's sun, ending at `to`. ]]
function StudKit:shaft(o)
	o = table.clone(o)
	o.from = o.from or o.to + self.sunDir * (o.length or 45)
	local holder = self:block(self.parent, V3(0.2, 0.2, 0.2), CF(o.from), Color3.new(1, 1, 1), { transparency = 1, shadow = false, name = "Shaft" })
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "A0", "A1"
	a0.Parent, a1.Parent = holder, holder
	a1.CFrame = CF(o.to - o.from)
	local s = o.strength or 0.16
	for i, k in { 1, 0.62, 0.3 } do
		local b = Instance.new("Beam")
		b.Name = "Shaft" .. i
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = true
		b.Width0 = (o.width or 6) * k
		b.Width1 = (o.width or 6) * (o.spread or 1.5) * k
		b.Color = ColorSequence.new(o.color or self:family("lamp")[5])
		b.LightEmission, b.LightInfluence = 1, 0
		b.Segments = 10
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 1 - s),
			NumberSequenceKeypoint.new(0.8, 1 - s * 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
		b.Parent = holder
		self.stats.beams += 1
	end
	return holder
end

--[[ kit:motes({ at = CFrame, size = Vector3, rate = 6 }) slow dust that catches the light ]]
function StudKit:motes(o)
	local box = self:block(self.parent, o.size, o.at, Color3.new(1, 1, 1), { transparency = 1, shadow = false, name = "Motes", plain = true })
	local e = Instance.new("ParticleEmitter")
	e.Rate = o.rate or 6
	e.Lifetime = NumberRange.new(6, 11)
	e.Speed = NumberRange.new(0.2, 0.7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(o.color or self:family("lamp")[5])
	e.LightEmission, e.LightInfluence = 0.8, 0
	e.Drag, e.WindAffectsDrag = 0.6, true
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.16), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = box
	self.stats.emitters += 1
	return box
end

--[[ kit:drift({ at = CFrame, size = Vector3, count = 30, family = "leaf", block = 0.45 })
	Real little blocks on the wind. StudMotion spawns and moves them on each
	client, so the server never sees them. ]]
function StudKit:drift(o)
	local box = self:block(self.parent, o.size, o.at, Color3.new(1, 1, 1), { transparency = 1, shadow = false, name = "Drift", plain = true })
	box:SetAttribute("Motion", "drift")
	box:SetAttribute("Count", o.count or 30)
	box:SetAttribute("Block", o.block or 0.45)
	box:SetAttribute("Wind", o.wind or V3(5, -1.6, 2))
	local fam = self:family(o.family or "leaf")
	for i, c in { fam[2], fam[3], fam[4] } do
		box:SetAttribute("Color" .. i, c)
	end
	box:AddTag("StudMotion")
	return box
end

---------------------------------------------------------------------------
-- Motion markers (StudMotion plays them on the client)
---------------------------------------------------------------------------

-- Models turn about their pivot, so pass one when you create them.
function StudKit:spin(model, axis, secondsPerTurn)
	model:SetAttribute("Motion", "spin")
	model:SetAttribute("Axis", axis or V3(0, 0, 1))
	model:SetAttribute("Period", secondsPerTurn or 8)
	model:AddTag("StudMotion")
	return model
end

function StudKit:sway(model, degrees, period, axis)
	model:SetAttribute("Motion", "sway")
	model:SetAttribute("Axis", axis or V3(0, 0, 1))
	model:SetAttribute("Degrees", degrees or 4)
	model:SetAttribute("Period", period or 4)
	model:AddTag("StudMotion")
	return model
end

function StudKit:bob(model, studs, period)
	model:SetAttribute("Motion", "bob")
	model:SetAttribute("Studs", studs or 0.4)
	model:SetAttribute("Period", period or 4)
	model:AddTag("StudMotion")
	return model
end

-- Runs forward (its pivot's -Z) for `distance`, waits, starts again. Trams, boats, lifts.
function StudKit:shuttle(model, distance, seconds, pause)
	model:SetAttribute("Motion", "shuttle")
	model:SetAttribute("Distance", distance or 60)
	model:SetAttribute("Period", seconds or 10)
	model:SetAttribute("Pause", pause or 0)
	model:AddTag("StudMotion")
	return model
end

-- A dying neon tube. One per street is plenty.
function StudKit:flicker(model)
	model:SetAttribute("Motion", "flicker")
	model:AddTag("StudMotion")
	return model
end

-- Hold each pose for a beat (12 per second feels hand-animated)
function StudKit:steps(model, perSecond)
	model:SetAttribute("Steps", perSecond or 12)
	return model
end

---------------------------------------------------------------------------
-- Walking machines
---------------------------------------------------------------------------

--[[ kit:walker({
	at = CFrame,                    on the ground, facing -Z
	hip = 7,                        hip height
	legs = { { x = 3, z = -3 }, ... },   hip positions seen from above
	spread = 1.3,                   how far out the feet stand, as a multiple
	girth = 1.6,                    leg thickness
	knee = "out" | "front" | "back",
	frame, plate, joint = "trim", "roof", "stone",      colour families
	speed = 5, cycle = 1.7,         studs per second, seconds per full stride
	path = { Vector3... },          closed loop, 3 or more points; nil walks straight on
	steps = nil,                    12 gives it a stop-motion gait
	body = function(kit, model, cf) end,   build the body around cf (its base)
}) Legs lift in diagonal pairs (4), tripods (6) or turn by turn (2, 3).
	Everything the body carries should be its own model with kit:sway on it:
	the lag between body and cargo is what sells the weight. ]]
function StudKit:walker(o)
	local StudMotion = require(HOME.StudMotion)
	local rng = self:rngFor("walker", o.at, o.seed)
	local n = #o.legs
	local hipY, g = o.hip or 7, o.girth or 1.6
	local ankle = g * 0.75
	local spread = o.spread or 1.3
	local m = self:model(o.name or "Walker", o.at)

	local reach = 0
	for i, leg in o.legs do
		local home = V3(leg.x * spread, 0, leg.z * (o.spreadZ or 1))
		local pole = if o.knee == "front" then V3(leg.x * 0.12, 0.2, -1)
			elseif o.knee == "back" then V3(leg.x * 0.12, 0.2, 1)
			else V3(leg.x, abs(leg.x) * 0.5, 0)
		local phase = if n == 4 then (if (i == 1 or i == 4) then 0 else 0.5) elseif n == 6 then (i % 2) * 0.5 else (i - 1) / n
		m:SetAttribute("Hip" .. i, V3(leg.x, 0, leg.z))
		m:SetAttribute("Home" .. i, home)
		m:SetAttribute("Pole" .. i, pole.Unit)
		m:SetAttribute("Phase" .. i, phase)
		reach = max(reach, V3(home.X - leg.x, hipY - ankle, home.Z - leg.z).Magnitude)
	end
	local speed, cycle, duty = o.speed or 5, o.cycle or 1.7, if n <= 3 then 0.72 else 0.62
	-- long enough to reach the end of a stride without locking the knee
	local stride = speed * cycle * duty / 2
	local total = math.sqrt(reach * reach + stride * stride) * 1.07
	local upper, lower = total * 0.49, total * 0.51
	for k, v in {
		Motion = "walker", Legs = n, Speed = speed, Cycle = cycle, Duty = duty, Upper = upper, Lower = lower,
		Ankle = ankle, Lift = o.lift or hipY * 0.17, HipHeight = hipY,
	} do
		m:SetAttribute(k, v)
	end
	if o.steps then
		m:SetAttribute("Steps", o.steps)
	end
	if o.path then
		local parts = {}
		for _, p in o.path do
			table.insert(parts, ("%.2f,%.2f,%.2f"):format(p.X, p.Y, p.Z))
		end
		m:SetAttribute("Path", table.concat(parts, ";"))
		m:SetAttribute("Built", m:GetPivot())
	end
	m:AddTag("StudMotion")

	local pose = StudMotion.walker(m)(0)
	local body = self:model("Body", pose.Body, m)
	local before = self.parent
	self.parent = body
	o.body(self, body, pose.Body)
	self.parent = before

	local frame, plate, joint = o.frame or "trim", o.plate or "roof", o.joint or "stone"
	local function disc(parent, cf, r, w, color)
		self:block(parent, V3(w, r * 2, r * 2), cf, color, { shape = "Cylinder" })
	end
	local function segment(name, cf, len, k)
		local s = self:model(name, cf, m)
		local w = g * k
		self:block(s, V3(w * 0.8, len, w * 0.72), cf * CF(0, -len / 2, 0), self:family(frame)[2])
		for _, e in { -1, 1 } do
			self:block(s, V3(w * 0.16, len * 0.72, w * 0.9), cf * CF(e * w * 0.46, -len * 0.52, 0), self:family(frame)[3])
		end
		-- overlapping armour plates, each a touch prouder at its lower edge
		local count = 3
		local ph = len * 0.66 / count
		for i = 1, count do
			local pc = cf * CF(0, -len * 0.2 - (i - 0.5) * ph, -w * 0.44) * CFrame.Angles(rad(-5), 0, 0)
			self:block(s, V3(w * 0.92, ph * 1.06, w * 0.2), pc, self:shade(plate, 0.72 - i * 0.07, rng, 0.2), { studs = { "front" }, name = "Plate" })
			for _, e in { -1, 1 } do
				self:block(s, V3(0.2, 0.2, 0.16), pc * CF(e * w * 0.32, ph * 0.3, -w * 0.13), self:family(frame)[1], { shadow = false, name = "Rivet" })
			end
		end
		-- joint at the top: bigger than the limb, ring in a contrasting colour
		disc(s, cf, w * 0.72, w * 1.12, self:family(frame)[3])
		for _, e in { -1, 1 } do
			disc(s, cf * CF(e * w * 0.6, 0, 0), w * 0.5, w * 0.12, self:family(joint)[4])
			disc(s, cf * CF(e * w * 0.68, 0, 0), w * 0.27, w * 0.12, self:family(frame)[1])
		end
	end
	for i = 1, n do
		segment("Thigh" .. i, pose["Thigh" .. i], upper, 1.08)
		segment("Shin" .. i, pose["Shin" .. i], lower, 0.9)
		local fc = pose["Foot" .. i]
		local f = self:model("Foot" .. i, fc, m)
		disc(f, fc, g * 0.44, g * 0.92, self:family(joint)[4])
		self:block(f, V3(g * 0.8, ankle * 0.8, g * 0.9), fc * CF(0, -ankle * 0.35, 0.1), self:family(frame)[3])
		self:block(f, V3(g * 1.35, ankle * 0.5, g * 1.3), fc * CF(0, -ankle * 0.75, 0.15), self:family(frame)[2])
		for t = -1, 1 do
			local tc = fc * CFrame.Angles(0, -t * 0.42, 0) * CF(t * g * 0.28, -ankle * 0.72, -g * 1.02)
			self:block(f, V3(g * 0.46, ankle * 0.56, g * 0.95), tc, self:shade(plate, 0.7, rng, 0.16), { studs = "top", name = "Toe" })
			self:block(f, V3(g * 0.46, ankle * 0.5, g * 0.4), tc * CF(0, -0.03, -g * 0.66) * CFrame.Angles(0, 0, 0), self:family(frame)[2], { shape = "Wedge", name = "Claw" })
		end
	end
	return m
end

---------------------------------------------------------------------------
-- Finishing
---------------------------------------------------------------------------

--[[ kit:finish({ leave = { model, ... }, regions = 64 }) goes last. Returns the report.
	Still models get SLIM, the engine's automatic level of detail. Big ones each get
	their own; small props are gathered into one model per 64-stud square first,
	because thousands of tiny SLIM models cost more than they save.
	leave    models you will assemble, break or edit while the game runs
	regions  false keeps small props where they are, without SLIM
	SLIM itself only works in a place saved to Roblox, with streaming and Team Create on. ]]
function StudKit:finish(o)
	o = o or {}
	local slim = Enum.ModelLevelOfDetail.SLIM
	local cell = if o.regions == nil then 64 else o.regions
	local leave, regions = {}, {}
	for _, m in o.leave or {} do
		leave[m] = true
	end
	local function busy(instance)
		return leave[instance] or instance:HasTag("StudMotion")
	end
	for _, child in self.root:GetChildren() do
		if child:IsA("Model") and not busy(child) then
			local inside, still = child:GetDescendants(), true
			for _, d in inside do
				if busy(d) then
					still = false
					break
				end
			end
			if still and #inside >= 60 then
				child.LevelOfDetail = slim
			elseif still and cell then
				local p = child:GetPivot().Position
				local key = ("%d, %d"):format(floor(p.X / cell + 0.5), floor(p.Z / cell + 0.5))
				if not regions[key] then
					regions[key] = self:model("Props " .. key, nil, self.root)
					regions[key].LevelOfDetail = slim
				end
				child.Parent = regions[key]
			end
		end
	end
	for _, d in self.root:GetDescendants() do
		if d:IsA("Model") and d:HasTag("StudMotion") then
			-- a mover has to arrive whole, or parts that stream in late get left behind
			d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		end
	end
	return self:report()
end

function StudKit:report()
	local st = self.stats
	local lines = {
		("%s: %d parts, %d collide, %d lights, %d beams, %d emitters")
			:format(self.name, st.parts, st.colliders, st.lights, st.beams, st.emitters),
	}
	table.sort(st.plain, function(a, b) return a.area > b.area end)
	for i = 1, min(#st.plain, 8) do
		local p = st.plain[i]
		table.insert(lines, ("  big flat part: %s %.0fx%.0fx%.0f at %.0f, %.0f, %.0f. Build it from blocks, or pass plain = true")
			:format(p.name, p.size.X, p.size.Y, p.size.Z, p.at.X, p.at.Y, p.at.Z))
	end
	if #st.plain > 8 then
		table.insert(lines, ("  ...and %d more big flat parts"):format(#st.plain - 8))
	end
	return { parts = st.parts, colliders = st.colliders, lights = st.lights, plain = #st.plain, text = table.concat(lines, "\n") }
end

return StudKit
