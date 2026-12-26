--!nonstrict
--[[
	StudCity: streets, shopfronts, signs and machinery for StudKit.

		local StudKit = require(ReplicatedStorage.StudKit)
		require(ReplicatedStorage.StudCity)(StudKit)   -- adds the methods below

	Night scenes work backwards from day ones: build everything dark, then let a
	few small lights decide what the player sees. So each light here comes as a
	set: a fixture you can point at, a Neon block that glows, and a real light
	that spills its colour on the blocks around it.
]]

local V3, CF = Vector3.new, CFrame.new
local rad, floor, max, min, abs, sin, cos, pi = math.rad, math.floor, math.max, math.min, math.abs, math.sin, math.cos, math.pi

-- 3 x 5 pixel letters, one octal digit per row from the top
local FONT = {
	A = "25755", B = "65656", C = "34443", D = "65556", E = "74647", F = "74644", G = "34553", H = "55755",
	I = "72227", J = "11152", K = "55655", L = "44447", M = "57755", N = "65555", O = "25552", P = "65644",
	Q = "25563", R = "65655", S = "34216", T = "72222", U = "55557", V = "55552", W = "55775", X = "55255",
	Y = "55222", Z = "71247", ["0"] = "75557", ["1"] = "26227", ["2"] = "61247", ["3"] = "61216", ["4"] = "55711",
	["5"] = "74616", ["6"] = "34652", ["7"] = "71222", ["8"] = "25252", ["9"] = "25316", ["-"] = "00700",
	["."] = "00002", ["!"] = "22202", ["?"] = "61202", [":"] = "02020", ["+"] = "02720", [" "] = "00000",
}

return function(StudKit)
	local layCourse = StudKit.layCourse
	local Neon = Enum.Material.Neon

	-------------------------------------------------------------------------
	-- Words and signs
	-------------------------------------------------------------------------

	--[[ kit:pixelText({ at, text = "TEA", pixel = 0.4, family = "cyan", glow = true, depth = 0.3, stack = false })
		`at` is the middle of the text, reading from its front (-Z). stack = true
		puts letters under each other for blade signs. Returns model, width, height. ]]
	function StudKit:pixelText(o)
		local text, px = string.upper(o.text), o.pixel or 0.4
		local m = self:model(o.name or "Text", o.at)
		local n = #text
		local w = if o.stack then 3 * px else (n * 4 - 1) * px
		local h = if o.stack then (n * 6 - 1) * px else 5 * px
		local color = self:family(o.family or "lamp")[o.shade or 3]
		for i = 1, n do
			local glyph = FONT[string.sub(text, i, i)] or FONT["?"]
			local ox = if o.stack then 0 else (i - 1) * 4
			local oy = if o.stack then (i - 1) * 6 else 0
			for row = 1, 5 do
				local bits = tonumber(string.sub(glyph, row, row))
				local col = 0
				while col < 3 do
					if bit32.band(bits, bit32.rshift(4, col)) ~= 0 then
						local run = 1
						while col + run < 3 and bit32.band(bits, bit32.rshift(4, col + run)) ~= 0 do
							run += 1
						end
						-- someone facing the sign sees +X on their left
						local x = w / 2 - (ox + col + run / 2) * px
						local y = h / 2 - (oy + row - 0.5) * px
						self:block(m, V3(run * px * 0.98, px * 0.98, o.depth or 0.3), o.at * CF(x, y, 0), color,
							{ material = if o.glow == false then nil else Neon, shadow = false, name = "Pixel" })
						col += run
					else
						col += 1
					end
				end
			end
		end
		return m, w, h
	end

	--[[ kit:sign({ at, text = "TEA", pixel = 0.45, family = "cyan", style = "letters" | "panel" | "blade",
		frame = "trim", light = true, range = 16, brightness = 2, flicker = false })
		letters  glowing letters on a dark board
		panel    a glowing board with dark letters: the brightest thing on a street, so use one or two
		blade    letters stacked on a narrow board that sticks out from the wall ]]
	function StudKit:sign(o)
		local style, px = o.style or "letters", o.pixel or 0.45
		local fam, frame = o.family or "cyan", o.frame or "trim"
		local text = o.text or "OPEN"
		local n = #text
		local stack = style == "blade"
		local w = (if stack then 3 else n * 4 - 1) * px + px * 2.4
		local h = (if stack then n * 6 - 1 else 5) * px + px * 2.4
		local m = self:model(o.name or "Sign", o.at)
		local before = self.parent
		self.parent = m
		local panel = style == "panel"
		self:block(m, V3(w + px, h + px, 0.5), o.at * CF(0, 0, 0.2), self:family(frame)[1], { name = "Board", plain = true })
		self:block(m, V3(w, h, 0.3), o.at * CF(0, 0, -0.08), if panel then self:family(fam)[4] else self:family(frame)[1],
			{ material = if panel then Neon else nil, shadow = false, name = "Face", plain = true })
		self:pixelText({
			at = o.at * CF(0, 0, -0.28), text = text, pixel = px, family = if panel then frame else fam,
			shade = if panel then 1 else 3, glow = not panel, stack = stack,
		})
		for _, e in { -1, 1 } do -- a lip top and bottom, and brackets back to the wall
			self:block(m, V3(w + px * 1.6, px * 0.6, 0.9), o.at * CF(0, e * (h / 2 + px * 0.5), 0), self:family(frame)[3], { name = "Rim" })
			self:block(m, V3(0.3, 0.3, 1.2), o.at * CF(e * w * 0.3, h * 0.22, 0.9), self:family(frame)[2], { name = "Bracket" })
		end
		if o.light ~= false then
			local lamp = self:block(m, V3(0.2, 0.2, 0.2), o.at * CF(0, 0, -0.9), Color3.new(), { transparency = 1, shadow = false, name = "Spill" })
			self:light(lamp, { family = fam, range = o.range or 16, brightness = o.brightness or 2 })
		end
		if o.flicker then
			self:flicker(m)
		end
		self.parent = before
		return m
	end

	-------------------------------------------------------------------------
	-- Things that stick to walls. `at` is the point on the wall, facing out.
	-------------------------------------------------------------------------

	-- Runs of pipe with a collar at every bend. Points in world space.
	function StudKit:pipe(o)
		local pts, r = o.points, o.radius or 0.35
		local fam = self:family(o.family or "metal")
		local m = self:model(o.name or "Pipe", CF(pts[1]))
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			local cf = CFrame.lookAt(a:Lerp(b, 0.5), b, if abs((b - a).Unit.Y) > 0.9 then V3(1, 0, 0) else V3(0, 1, 0))
			self:block(m, V3(r * 2, r * 2, len), cf, fam[3], { name = "Pipe", plain = true })
			for k = 1, max(1, floor(len / 5)) do
				self:block(m, V3(r * 2.7, r * 2.7, 0.35), cf * CF(0, 0, len / 2 - k * len / (floor(len / 5) + 1)), fam[2], { name = "Clamp" })
			end
			self:block(m, V3(r * 2.7, r * 2.7, r * 2.7), CF(b), fam[4], { name = "Joint" })
		end
		self:block(m, V3(r * 2.7, r * 2.7, r * 2.7), CF(pts[1]), fam[4], { name = "Joint" })
		return m
	end

	-- A round fan behind slats, or a square louvre
	function StudKit:vent(o)
		local s, fam = o.size or 4, self:family(o.family or "metal")
		local m = self:model(o.name or "Vent", o.at)
		if o.round ~= false then
			local n = 14
			for i = 1, n do
				local a = i / n * 2 * pi
				self:block(m, V3(pi * s / n + 0.05, 0.5, 0.9), o.at * CF(cos(a) * s / 2, sin(a) * s / 2, -0.3) * CFrame.Angles(0, 0, a - pi / 2),
					fam[if i % 2 == 0 then 3 else 4], { name = "Ring" })
			end
			self:block(m, V3(0.3, s * 0.96, s * 0.96), o.at * CF(0, 0, 0) * CFrame.Angles(0, rad(90), 0), fam[1], { shape = "Cylinder", name = "Dark" })
			for i = 1, 5 do
				local y = (i - 3) * s * 0.16
				self:block(m, V3(2 * math.sqrt(max(0.1, (s * 0.46) ^ 2 - y * y)), s * 0.07, 0.3), o.at * CF(0, y, -0.35) * CFrame.Angles(rad(28), 0, 0), fam[2], { name = "Slat" })
			end
		else
			self:block(m, V3(s, s * 0.7, 0.4), o.at, fam[1], { name = "Dark" })
			for i = 1, 5 do
				self:block(m, V3(s * 0.92, s * 0.07, 0.3), o.at * CF(0, (i - 3) * s * 0.125, -0.3) * CFrame.Angles(rad(28), 0, 0), fam[3], { name = "Slat" })
			end
			for _, e in { -1, 1 } do
				self:block(m, V3(0.3, s * 0.78, 0.6), o.at * CF(e * s / 2, 0, -0.1), fam[2])
				self:block(m, V3(s + 0.3, 0.3, 0.6), o.at * CF(0, e * s * 0.37, -0.1), fam[2])
			end
		end
		return m
	end

	function StudKit:airUnit(o)
		local s = o.size or 2.6
		local body, dark = self:family(o.family or "stone"), self:family("metal")
		local m = self:model(o.name or "AirUnit", o.at)
		local c = o.at * CF(0, 0, -s * 0.36)
		self:block(m, V3(s * 1.35, s * 0.86, s * 0.7), c, body[3])
		self:block(m, V3(s * 1.4, s * 0.1, s * 0.76), c * CF(0, s * 0.45, 0), body[5], { name = "Lid" })
		self:block(m, V3(0.12, s * 0.66, s * 0.66), c * CF(s * 0.24, 0, -s * 0.36) * CFrame.Angles(0, rad(90), 0), dark[1], { shape = "Cylinder", name = "Fan" })
		for i = 0, 1 do
			self:block(m, V3(s * 0.62, s * 0.08, 0.14), c * CF(s * 0.24, 0, -s * 0.4) * CFrame.Angles(0, 0, i * pi / 2 + 0.4), dark[4], { name = "Blade" })
		end
		for i = 1, 3 do
			self:block(m, V3(s * 0.4, s * 0.07, 0.14), c * CF(-s * 0.4, s * (0.22 - i * 0.14), -s * 0.36), dark[2], { name = "Slot" })
		end
		self:block(m, V3(s * 1.1, 0.2, s * 0.6), c * CF(0, -s * 0.5, 0), dark[2], { name = "Shelf" })
		return m
	end

	function StudKit:ladder(o)
		local h, fam = o.height or 10, self:family(o.family or "metal")
		local m = self:model(o.name or "Ladder", o.at)
		for _, e in { -1, 1 } do
			self:block(m, V3(0.22, h, 0.22), o.at * CF(e * 0.8, h / 2, -0.5), fam[3])
		end
		for i = 1, floor(h / 1.2) do
			self:block(m, V3(1.6, 0.18, 0.18), o.at * CF(0, i * 1.2 - 0.4, -0.5), fam[4], { name = "Rung" })
		end
		return m
	end

	-------------------------------------------------------------------------
	-- Buildings
	-------------------------------------------------------------------------

	--[[ kit:building({
		at, width, depth = 14, floors = 3, ground = 9, floor = 7,
		family = "stone", trim = "trim", brick = 1.5,
		front = { "shop", "door", "window" },      ground floor, left to right as you face it
		upper = { "window", "window", "vent", "air", "louvre", "blank" },   picked per bay
		lit = 0.25, glow = { "lamp", "lamp", "cyan" },   share of lit windows and their colours
		shop = "cyan",                             colour of the light inside open shops
		sides = true, roof = true,
	}) The front faces -Z of `at`; `at` is the middle of the front wall's foot. ]]
	function StudKit:building(o)
		local at, W, D = o.at, o.width, o.depth or 14
		local gh, fh, floors = o.ground or 9, o.floor or 7, o.floors or 3
		local H = gh + fh * (floors - 1)
		local fam, trim = o.family or "stone", o.trim or "trim"
		local rng = self:rngFor("building", at, o.seed)
		local front = o.front or { "shop", "door", "window" }
		local glowing = o.glow or { "lamp", "lamp", "cyan" }
		local lit = o.lit or 0.25
		local m = self:model(o.name or "Building", at)
		local before = self.parent
		self.parent = m
		local T = 1.6

		local openings, extras = {}, {}
		local bw = W / #front
		for i, kind in front do
			local x = W / 2 - (i - 0.5) * bw -- first bay is on the viewer's left
			if kind == "shop" or kind == "shutter" then
				table.insert(openings, { x = x, w = bw - 2.2, h = gh - 2.4, frame = trim })
				table.insert(extras, { kind = kind, x = x, y = 0, w = bw - 2.2, h = gh - 2.4 })
			elseif kind == "door" then
				table.insert(openings, { x = x, w = min(4, bw - 1.6), h = 7, frame = trim, fill = "door", door = o.door or "accent" })
				table.insert(extras, { kind = "doorlamp", x = x, y = 8, w = 1, h = 1 })
			elseif kind == "window" then
				local on = rng:chance(max(lit, 0.6))
				table.insert(openings, { x = x, y = 2.6, w = min(5, bw - 1.8), h = 3.8, frame = trim, fill = if on then "glow" else "dark", glow = rng:pick(glowing) })
			end
		end
		local upper = o.upper or { "window", "window", "vent", "air", "louvre", "blank" }
		local ubays = max(1, floor(W / 6.2 + 0.5))
		local ubw = W / ubays
		for f = 2, floors do
			local y = gh + (f - 2) * fh
			for i = 1, ubays do
				local kind = rng:pick(upper)
				local x = W / 2 - (i - 0.5) * ubw
				if kind == "window" or kind == "air" then
					local ww, wh = min(3.6, ubw - 1.8), if kind == "air" then 2.6 else 3.6
					table.insert(openings, {
						x = x, y = y + (if kind == "air" then 3.4 else 2), w = ww, h = wh, frame = trim,
						fill = if rng:chance(lit) then "glow" else "dark", glow = rng:pick(glowing),
					})
				end
				if kind ~= "window" and kind ~= "blank" then
					table.insert(extras, { kind = kind, x = x, y = y, w = ubw, h = fh })
				end
			end
		end

		self:wall({
			at = at * CF(0, 0, T / 2), width = W, height = H, depth = T, family = fam, brick = o.brick or 1.5,
			spread = o.spread or 0.28, relief = 0.14, openings = openings, quoins = o.quoins, name = "Front",
		})
		if o.sides ~= false then
			for _, e in { -1, 1 } do
				local holes = {}
				for f = 1, floors do
					local y = if f == 1 then 3 else gh + (f - 2) * fh + 2
					for k = 1, floor(D / 7) do
						if rng:chance(0.6) then
							table.insert(holes, {
								x = -D / 2 + (k - 0.5) * D / floor(D / 7), y = y, w = 2.8, h = 3, frame = trim,
								fill = if rng:chance(lit) then "glow" else "dark", glow = rng:pick(glowing),
							})
						end
					end
				end
				self:wall({
					at = at * CF(e * (W / 2 - T / 2), 0, T + (D - T) / 2) * CFrame.Angles(0, rad(-90 * e), 0),
					width = D - T, height = H, depth = T, family = fam, brick = o.brick or 1.5, spread = o.spread or 0.28,
					relief = 0.14, openings = holes, name = "Side",
				})
			end
		end

		-- insides: a dark body, hollow behind open shopfronts
		local room = 5
		self:block(m, V3(W - T * 2, H - gh + 1, D - T - 0.4), at * CF(0, gh + (H - gh) / 2 - 0.3, T + (D - T) / 2), self:family(fam)[1], { plain = true, collide = true, name = "Core" })
		self:block(m, V3(W - T * 2, gh, D - T - room), at * CF(0, gh / 2, T + room + (D - T - room) / 2), self:family(fam)[1], { plain = true, collide = true, name = "Core" })
		self:block(m, V3(W - T * 2, 0.4, room), at * CF(0, 0.12, T + room / 2), self:family("stone")[4], { plain = true, collide = true, name = "Floor" })
		self:block(m, V3(W, 0.6, D), at * CF(0, H + 0.2, D / 2), self:family(fam)[2], { plain = true, collide = true, studs = "top", name = "RoofDeck" })

		-- floor bands and parapet
		for f = 1, floors do
			local y = if f == floors then H else gh + (f - 1) * fh
			local top = f == floors
			for _, p in layCourse(rng, -W / 2 - 0.4, W / 2 + 0.4, 2.2, 0.7) do
				self:block(m, V3(p[2] - p[1] - 0.05, if top then 1.5 else 0.7, T + 0.9), at * CF((p[1] + p[2]) / 2, y + (if top then 0.5 else 0), T / 2),
					self:shade(trim, 0.5, rng, 0.3), { studs = "top", name = "Band" })
			end
			if top then
				for _, e in { -1, 1 } do
					for _, p in layCourse(rng, 0, D, 2.2, 0.7) do
						self:block(m, V3(T + 0.4, 1.5, p[2] - p[1] - 0.05), at * CF(e * (W / 2 - T / 2 + 0.2), y + 0.5, (p[1] + p[2]) / 2 + T * 0.5),
							self:shade(trim, 0.5, rng, 0.3), { studs = "top", name = "Band" })
					end
				end
			end
		end

		for _, x in extras do
			local p = at * CF(x.x, x.y, 0)
			if x.kind == "shop" or x.kind == "shutter" then
				local glow = o.shop or "cyan"
				local back = self:family(glow)
				-- the bright back wall does the work; stock stands in front as silhouettes
				self:block(m, V3(x.w + 1.2, x.h, 0.3), p * CF(0, x.h / 2, T + room - 0.3), back[5], { plain = true, name = "BackWall" })
				local tube = self:block(m, V3(x.w * 0.6, 0.25, 0.5), p * CF(0, x.h - 0.4, T + room * 0.5), back[4], { material = Neon, shadow = false, name = "Tube" })
				self:light(tube, { family = glow, brightness = o.shopLight or 2.6, range = 17, shadows = o.shopShadows == true })
				for s = 1, 2 do
					self:block(m, V3(x.w * 0.8, 0.2, 1), p * CF(0, s * 2.1, T + room - 1), self:family("metal")[2], { name = "Shelf" })
					for g = 1, floor(x.w * 0.8 / 0.9) do
						if rng:chance(0.7) then
							local gh2 = rng:range(0.5, 1.1)
							self:block(m, V3(0.6, gh2, 0.5), p * CF(-x.w * 0.4 + g * 0.88, s * 2.1 + 0.1 + gh2 / 2, T + room - 1),
								self:shade(rng:pick({ "accent", "cloth", "stone", "metal" }), 0.5, rng, 0.5), { name = "Stock" })
						end
					end
				end
				self:block(m, V3(x.w * 0.5, 2.6, 1.4), p * CF(x.w * 0.18, 1.3, T + room * 0.42), self:family(trim)[3], { name = "Counter" })
				-- roller shutter box, pulled part-way down
				local drop = if x.kind == "shutter" then x.h * 0.45 else x.h * 0.12
				for s = 1, max(1, floor(drop / 0.55)) do
					self:block(m, V3(x.w, 0.48, 0.3), p * CF(0, x.h - (s - 0.5) * 0.55, 0.35 + (s % 2) * 0.08), self:family("metal")[if s % 2 == 0 then 3 else 4], { name = "Shutter" })
				end
				self:block(m, V3(x.w + 1.4, 1.1, 1.2), p * CF(0, x.h + 0.9, -0.3), self:family(trim)[3], { studs = { "front" }, name = "Hood" })
				self:block(m, V3(x.w + 0.8, 0.5, 2), p * CF(0, 0.2, -0.8), self:family("stone")[2], { studs = "top", collide = true, name = "Step" })
			elseif x.kind == "doorlamp" then
				self:block(m, V3(1.3, 0.35, 1), p * CF(0, 0.35, -0.5), self:family(trim)[2], { name = "Hood" })
				local b = self:block(m, V3(0.7, 0.4, 0.5), p * CF(0, 0.02, -0.5), self:family("lamp")[3], { material = Neon, shadow = false, name = "Bulb" })
				self:light(b, { family = "lamp", brightness = 1.6, range = 11 })
				self:block(m, V3(4.6, 0.5, 1.6), at * CF(x.x, 0.2, -0.7), self:family("stone")[2], { studs = "top", collide = true, name = "Step" })
			elseif x.kind == "vent" then
				self:vent({ at = p * CF(0, x.h * 0.5, 0), size = min(4.6, x.w - 1.4) })
			elseif x.kind == "louvre" then
				self:vent({ at = p * CF(0, x.h * 0.5, -0.1), size = min(4.4, x.w - 1.2), round = false })
			elseif x.kind == "air" then
				self:airUnit({ at = p * CF(rng:range(-0.3, 0.3), 1.9, 0), size = 2.4 })
			end
		end

		-- a couple of pipe runs that dodge round the windows
		for _ = 1, o.pipes or 2 do
			local side = rng:pick({ -1, 1 })
			local x = side * (W / 2 - rng:range(0.5, 1))
			local y0, y1 = gh + 0.6, H - rng:range(1, 2.5)
			local jog = -side * rng:range(1, 2.2)
			local z = -0.6
			local ym = y0 + (y1 - y0) * rng:range(0.3, 0.7)
			self:pipe({
				points = { (at * CF(x, 0.6, z)).Position, (at * CF(x, ym, z)).Position, (at * CF(x + jog, ym, z)).Position, (at * CF(x + jog, y1, z)).Position },
				radius = rng:range(0.2, 0.34), family = rng:pick({ "metal", trim }),
			})
		end

		if o.roof ~= false then
			local r = at * CF(0, H + 0.5, D / 2)
			for _ = 1, max(2, floor(W * D / 110)) do
				local s = rng:range(1.6, 3.4)
				local cf = r * CF(rng:range(-W / 2 + 3, W / 2 - 3), 0, rng:range(-D / 2 + 3.4, D / 2 - 3))
				self:block(m, V3(s * 1.4, s, s), cf * CF(0, s / 2, 0), self:shade("metal", 0.4, rng, 0.4), { name = "RoofBox" })
				self:block(m, V3(s * 1.5, 0.25, s * 1.1), cf * CF(0, s, 0), self:shade("metal", 0.7, rng, 0.2), { name = "RoofBox" })
				self:block(m, V3(s * 0.4, s * 0.5, s * 0.4), cf * CF(s * 0.3, s * 1.25, 0), self:family("metal")[2], { name = "Stack" })
			end
			self:antenna({ at = r * CF(rng:range(-W / 2 + 2, W / 2 - 2), 0, D / 2 - 2), height = rng:range(5, 9) })
		end
		self.parent = before
		return m
	end

	-- A mast with a red light on top. Dots like this are what make a skyline read at night.
	function StudKit:antenna(o)
		local h, fam = o.height or 8, self:family("metal")
		local m = self:model(o.name or "Antenna", o.at)
		self:block(m, V3(0.9, 0.6, 0.9), o.at * CF(0, 0.3, 0), fam[2])
		self:block(m, V3(0.28, h, 0.28), o.at * CF(0, h / 2, 0), fam[3])
		for i = 1, 3 do
			self:block(m, V3(2.6 - i * 0.6, 0.16, 0.16), o.at * CF(0, h * (0.45 + i * 0.14), 0), fam[4])
		end
		local tip = self:block(m, V3(0.5, 0.5, 0.5), o.at * CF(0, h + 0.2, 0), self:family(o.family or "cloth")[4], { material = Neon, shadow = false, name = "Beacon" })
		self:light(tip, { family = o.family or "cloth", brightness = 1, range = 6 })
		return m
	end

	-------------------------------------------------------------------------
	-- Steelwork
	-------------------------------------------------------------------------

	--[[ kit:lattice({ at, width = 6, depth = 6, height = 24, bay = 6, family = "metal" }) open steel tower ]]
	function StudKit:lattice(o)
		local W, D, H = o.width or 6, o.depth or 6, o.height or 24
		local bay, fam = o.bay or 6, self:family(o.family or "metal")
		local rng = self:rngFor("lattice", o.at, o.seed)
		local m = self:model(o.name or "Lattice", o.at)
		local n = max(1, floor(H / bay + 0.5))
		local bh = H / n
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				self:block(m, V3(0.6, H, 0.6), o.at * CF(sx * W / 2, H / 2, sz * D / 2), fam[2], { collide = true, name = "Post", plain = true })
				self:block(m, V3(1.3, 0.8, 1.3), o.at * CF(sx * W / 2, 0.4, sz * D / 2), fam[3], { name = "Foot" })
			end
		end
		for i = 1, n do
			local y = i * bh
			for _, e in { -1, 1 } do
				self:block(m, V3(W + 0.8, 0.4, 0.4), o.at * CF(0, y, e * D / 2), fam[3], { name = "Beam" })
				self:block(m, V3(0.4, 0.4, D + 0.8), o.at * CF(e * W / 2, y, 0), fam[3], { name = "Beam" })
				local up = if (i + (e + 1) / 2) % 2 == 0 then 1 else -1
				self:block(m, V3(math.sqrt(W * W + bh * bh) - 0.5, 0.26, 0.26), o.at * CF(0, y - bh / 2, e * D / 2) * CFrame.Angles(0, 0, up * math.atan2(bh, W)), fam[4], { name = "Brace" })
				self:block(m, V3(0.26, 0.26, math.sqrt(D * D + bh * bh) - 0.5), o.at * CF(e * W / 2, y - bh / 2, 0) * CFrame.Angles(up * math.atan2(bh, D), 0, 0), fam[4], { name = "Brace" })
			end
			if o.decks and i % o.decks == 0 then
				for _, p in layCourse(rng, -W / 2, W / 2, 1.4, 0.7) do
					self:block(m, V3(p[2] - p[1] - 0.06, 0.3, D), o.at * CF((p[1] + p[2]) / 2, y + 0.3, 0), self:shade(o.family or "metal", 0.4, rng, 0.3), { studs = "top", name = "Deck" })
				end
			end
		end
		return m
	end

	--[[ kit:track({ from, to, height = 0 }) rails on sleepers. With height, it runs on a girder and pillars. ]]
	function StudKit:track(o)
		local a, b, H = o.from, o.to, o.height or 0
		local len = (b - a).Magnitude
		local dir = CFrame.lookAt(a, b)
		local rng = self:rngFor("track", a, o.seed)
		local fam, dark = self:family("metal"), self:family(o.family or "trim")
		local m = self:model(o.name or "Track", dir)
		for i = 0, floor(len / 1.6) do
			self:block(m, V3(5, 0.35, 0.8), dir * CF(0, H + 0.2, -min(i * 1.6 + 0.4, len - 0.4)), self:shade("trunk", 0.35, rng, 0.4), { name = "Sleeper" })
		end
		for _, e in { -1, 1 } do
			self:block(m, V3(0.35, 0.4, len), dir * CF(e * 1.6, H + 0.55, -len / 2), fam[5], { name = "Rail", plain = true })
		end
		if H > 0 then
			for _, e in { -1, 1 } do
				self:block(m, V3(0.7, 1.9, len), dir * CF(e * 2.6, H - 0.6, -len / 2), dark[2], { name = "Girder", plain = true, collide = true })
				self:rivets(m, dir * CF(e * 2.99, H - 0.1, -len / 2) * CFrame.Angles(0, rad(90), 0), len, 1.6, o.family or "trim", 0.24)
				for i = 0, floor(len / 3.2) do
					self:block(m, V3(0.24, 1.6, 0.24), dir * CF(e * 2.9, H + 1.2, -min(i * 3.2 + 0.3, len - 0.2)), dark[3], { name = "RailPost" })
				end
				self:block(m, V3(0.24, 0.24, len), dir * CF(e * 2.9, H + 2, -len / 2), dark[4], { name = "HandRail" })
			end
			for i = 1, max(1, floor(len / (o.span or 20))) do
				local z = -(i - 0.5) * len / max(1, floor(len / (o.span or 20)))
				self:block(m, V3(6.4, 1, 2), dir * CF(0, H - 2, z), dark[3], { name = "Head" })
				for _, e in { -1, 1 } do
					self:block(m, V3(1.3, H - 2.4, 1.3), dir * CF(e * 2, (H - 2.4) / 2, z), dark[2], { collide = true, name = "Pillar" })
				end
			end
		end
		return m
	end

	-------------------------------------------------------------------------
	-- Street
	-------------------------------------------------------------------------

	--[[ kit:slab({ at, width, depth, thick = 4, well = 0 }) the plinth of a diorama. at = middle of its top.
		Everything stops at its edge, which is what makes the scene feel like a model.
		well = 26 hangs a black box under it, so mirrored lights have somewhere to be. ]]
	function StudKit:slab(o)
		local W, D, T = o.width, o.depth, o.thick or 4
		local rng = self:rngFor("slab", o.at, o.seed)
		local fam = o.family or "trim"
		local m = self:model(o.name or "Slab", o.at)
		if (o.well or 0) > 0 then
			local ink, w = Color3.fromRGB(7, 10, 16), o.well
			for side = 0, 3 do
				local along, out = if side % 2 == 0 then W else D, if side % 2 == 0 then D else W
				self:block(m, V3(along - 0.2, w, 0.6), o.at * CFrame.Angles(0, side * pi / 2, 0) * CF(0, -T - w / 2, -out / 2 + 0.6), ink, { plain = true, shadow = false, name = "Well" })
			end
			self:block(m, V3(W, 0.6, D), o.at * CF(0, -T - w, 0), ink, { plain = true, shadow = false, name = "Well" })
		end
		if o.core ~= false then
			self:block(m, V3(W - 0.6, T, D - 0.6), o.at * CF(0, -T / 2 - 0.05, 0), self:family(fam)[1], { plain = true, collide = true, name = "Core" })
		end
		for side = 0, 3 do
			local along = if side % 2 == 0 then W else D
			local out = if side % 2 == 0 then D else W
			local f = o.at * CFrame.Angles(0, side * pi / 2, 0) * CF(0, 0, -out / 2)
			-- a bright lip, courses of block set back a little, and a foot
			local courses = { { h = 0.9, y = -0.45, z = 0.1, t = 0.62 }, { h = 0.8, y = -T + 0.4, z = -0.1, t = 0.5 } }
			local n = max(1, floor((T - 1.7) / 2 + 0.5))
			for i = 1, n do
				local h = (T - 1.7) / n
				table.insert(courses, { h = h, y = -0.9 - (i - 0.5) * h, z = 0.35, t = 0.42 - 0.12 * i / n })
			end
			local below
			for r, row in courses do
				local seams = {}
				for _, p in layCourse(rng, -along / 2, along / 2, if r < 3 then 2.6 else row.h, 0.7, below) do
					self:block(m, V3(p[2] - p[1] - 0.05, row.h - 0.05, 0.9 + (if r > 2 then rng:pick({ 0, 0, 0.12 }) else 0)), f * CF((p[1] + p[2]) / 2, row.y, row.z),
						self:shade(fam, row.t, rng, 0.24), { studs = if r == 1 then "top" else nil, name = "Edge" })
					table.insert(seams, p[2])
				end
				below = seams
			end
		end
		return m
	end

	--[[ kit:paving({ at, width, depth, tile = 3, family = "road", spread = 0.3, worn = 0.04 })
		Tiles in one family. at = middle of the top face. ]]
	function StudKit:paving(o)
		local rng = self:rngFor("paving", o.at, o.seed)
		local tile, fam = o.tile or 3, o.family or "road"
		local salt = rng:range(0, 40)
		local m = self:model(o.name or "Paving", o.at)
		local rows = max(1, floor(o.depth / tile + 0.5))
		local td = o.depth / rows
		local below
		for r = 1, rows do
			local z = -o.depth / 2 + (r - 0.5) * td
			local seams = {}
			for _, p in layCourse(rng, -o.width / 2, o.width / 2, td, o.wide or 0.35, below) do
				local x = (p[1] + p[2]) / 2
				local dip = if rng:chance(o.worn or 0.04) then 0.12 else 0
				self:block(m, V3(p[2] - p[1] - 0.05, 0.8, td - 0.05), o.at * CF(x, -0.4 - dip, z),
					self:shade(fam, 0.46 + 0.4 * math.noise(x * 0.07 + salt, z * 0.07, salt), rng, o.spread or 0.3), { studs = if o.studs == false then nil else "top", collide = true, name = "Tile" })
				table.insert(seams, p[2])
			end
			below = seams
		end
		return m
	end

	-- Stripes laid just proud of the road
	function StudKit:crosswalk(o)
		local rng = self:rngFor("crosswalk", o.at, o.seed)
		local m = self:model(o.name or "Crosswalk", o.at)
		local n = o.stripes or 6
		for i = 1, n do
			local x = (i - (n + 1) / 2) * 1.9
			for _, p in layCourse(rng, -(o.length or 6) / 2, (o.length or 6) / 2, 1.1, 0.7) do
				if rng:chance(0.93) then -- a few worn away
					self:block(m, V3(1.05, 0.1, p[2] - p[1] - 0.04), o.at * CF(x, 0.04, (p[1] + p[2]) / 2), self:shade(o.family or "stone", 0.62, rng, 0.3), { name = "Stripe" })
				end
			end
		end
		return m
	end

	--[[ kit:streetlight({ at, height = 11, reach = 3, family = "lamp" }) with a pool of light and a faint cone ]]
	function StudKit:streetlight(o)
		local h, reach, glow = o.height or 11, o.reach or 3, o.family or "lamp"
		local f = self:family(o.metal or "trim")
		local m = self:model(o.name or "Streetlight", o.at)
		self:block(m, V3(1.5, 0.8, 1.5), o.at * CF(0, 0.4, 0), f[2], { collide = true })
		self:block(m, V3(0.55, h, 0.55), o.at * CF(0, h / 2, 0), f[3], { collide = true })
		self:block(m, V3(0.9, 0.5, 0.9), o.at * CF(0, h * 0.35, 0), f[2])
		self:block(m, V3(0.4, 0.4, reach + 0.4), o.at * CF(0, h - 0.1, -reach / 2), f[3])
		local head = o.at * CF(0, h - 0.4, -reach)
		self:block(m, V3(1.3, 0.4, 2), head * CF(0, 0.1, 0), f[2])
		local bulb = self:block(m, V3(0.9, 0.22, 1.5), head * CF(0, -0.2, 0), self:family(glow)[4], { material = Neon, shadow = false, name = "Bulb" })
		self:light(bulb, { kind = "spot", family = glow, face = "bottom", angle = o.angle or 95, range = h * 1.9, brightness = o.brightness or 3, shadows = o.shadows == true })
		if o.cone ~= false then
			local a = (head * CF(0, -0.4, 0)).Position
			self:shaft({ from = a, to = a - V3(0, h - 1, 0), width = 1.6, spread = 5, color = self:family(glow)[4], strength = o.haze or 0.1 })
		end
		return m
	end

	-- Red-and-white board on two legs, with a little lamp
	function StudKit:barrier(o)
		local w = o.width or 6
		local m = self:model(o.name or "Barrier", o.at)
		local n = floor(w / 0.9)
		for _, e in { -1, 1 } do
			self:block(m, V3(0.4, 3, 0.4), o.at * CF(e * w * 0.36, 1.5, 0), self:family("metal")[2], { collide = true })
			self:block(m, V3(0.5, 0.3, 2.2), o.at * CF(e * w * 0.36, 0.15, 0), self:family("metal")[2])
		end
		for i = 1, n do
			self:block(m, V3(w / n, 1.1, 0.35), o.at * CF(-w / 2 + (i - 0.5) * w / n, 2.6, -0.2), self:family(if i % 2 == 0 then "cloth" else "stone")[if i % 2 == 0 then 3 else 4], { name = "Stripe" })
		end
		if o.lamp ~= false then
			local b = self:block(m, V3(0.6, 0.6, 0.6), o.at * CF(w * 0.36, 3.5, 0), self:family("lamp")[3], { material = Neon, shadow = false, name = "Bulb" })
			self:light(b, { brightness = 0.8, range = 7 })
		end
		return m
	end

	--[[ kit:cable({ from, to, sag = 2, bulbs = 7, family = "lamp" }) a hanging wire, with or without festoon bulbs ]]
	function StudKit:cable(o)
		local a, b, sag = o.from, o.to, o.sag or 2
		local m = self:model(o.name or "Cable", CF(a:Lerp(b, 0.5)))
		local n = o.segments or max(8, floor((b - a).Magnitude / 2.2))
		local function at(u)
			return a:Lerp(b, u) - V3(0, sag * 4 * u * (1 - u), 0)
		end
		for i = 1, n do
			local p, q = at((i - 1) / n), at(i / n)
			self:block(m, V3(0.14, 0.14, (q - p).Magnitude + 0.05), CFrame.lookAt(p:Lerp(q, 0.5), q), self:family("trim")[1], { shadow = false, name = "Wire" })
		end
		local k = o.bulbs or 0
		for i = 1, k do
			local p = at((i - 0.5) / k)
			self:block(m, V3(0.18, 0.4, 0.18), CF(p - V3(0, 0.25, 0)), self:family("trim")[1], { shadow = false, name = "Cap" })
			local bulb = self:block(m, V3(0.5, 0.55, 0.5), CF(p - V3(0, 0.7, 0)), self:family(o.family or "lamp")[if i % 3 == 0 then 4 else 3], { material = Neon, shadow = false, name = "Bulb" })
			if i % 2 == 1 then -- every other bulb carries a light; the eye fills in the rest
				self:light(bulb, { family = o.family or "lamp", brightness = 0.9, range = 11 })
			end
		end
		return m
	end

	function StudKit:vending(o)
		local m = self:model(o.name or "Vending", o.at)
		local rng = self:rngFor("vending", o.at, o.seed)
		local body, glow = self:family(o.family or "cloth"), o.glow or "cyan"
		self:block(m, V3(3, 6, 2.2), o.at * CF(0, 3, 0), body[2], { collide = true })
		self:block(m, V3(3.2, 0.4, 2.4), o.at * CF(0, 6.1, 0), body[4])
		local face = self:block(m, V3(2.5, 3, 0.2), o.at * CF(0, 4.1, -1.1), self:family(glow)[4], { material = Neon, shadow = false, name = "Face" })
		for r = 0, 2 do
			for c = 0, 3 do
				self:block(m, V3(0.36, 0.6, 0.2), o.at * CF(-0.84 + c * 0.56, 3.2 + r * 0.95, -1.25), self:shade(rng:pick({ "accent", "cloth", "leaf", "pink" }), 0.4, rng, 0.4), { shadow = false, name = "Can" })
			end
		end
		self:block(m, V3(2, 0.7, 0.2), o.at * CF(0, 1.4, -1.12), self:family("trim")[1])
		self:light(face, { kind = "surface", family = glow, face = "front", angle = 130, range = 12, brightness = 1.8 })
		return m
	end

	-- Soft rising steam. Uses the engine's own Smoke, so there is no texture to upload.
	function StudKit:steam(o)
		local p = self:block(self.parent, V3(1, 0.2, 1), o.at, Color3.new(1, 1, 1), { transparency = 1, shadow = false, name = "Steam" })
		local s = Instance.new("Smoke")
		s.Color = o.color or Color3.fromRGB(210, 222, 228)
		s.Opacity = o.opacity or 0.12
		s.RiseVelocity = o.rise or 2.5
		s.Size = o.size or 1
		s.Parent = p
		self.stats.emitters += 1
		return p
	end

	--[[ kit:mirror({ y = waterLevel, within = { x0, x1, z0, z1 }, depth = 24, dim = 0.45 })
		Fake reflections: copies glowing blocks upside down below a see-through
		floor. Call it last. The floor needs Transparency around 0.25 and nothing
		solid beneath it. Boxes mirror exactly, so it holds up from every angle. ]]
	function StudKit:mirror(o)
		local m = self:model(o.name or "Reflections", CF(0, o.y, 0))
		local w, made = o.within, 0
		for _, p in self.root:GetDescendants() do
			if p:IsA("Part") and p.Material == Neon and p.Transparency < 0.5 and p.Parent.Name ~= m.Name then
				local c = p.CFrame
				local h = c.Y - o.y
				if h > 0.2 and h < (o.depth or 24) and (not w or (c.X > w[1] and c.X < w[2] and c.Z > w[3] and c.Z < w[4])) then
					local x, _, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = c:GetComponents()
					local f = CF(x, o.y - h, z, r00, -r01, r02, -r10, r11, -r12, r20, -r21, r22)
					local fade = (o.dim or 0.45) * (1 - 0.5 * h / (o.depth or 24))
					self:block(m, p.Size, f, Color3.new(p.Color.R * fade, p.Color.G * fade, p.Color.B * fade), { material = Neon, shadow = false, name = "Mirror", plain = true })
					made += 1
				end
			end
		end
		return m, made
	end

	return StudKit
end
