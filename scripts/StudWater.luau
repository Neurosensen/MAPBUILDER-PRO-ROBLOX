--!nonstrict
--[[
	StudWater: waterfalls, pools, streams and the world under the surface.

		local StudKit = require(ReplicatedStorage.StudKit)
		require(ReplicatedStorage.StudWater)(StudKit)   -- adds the methods below

	Water here is never one blue part. It is four things you can see:
	  a floor painted darker the deeper it lies, one see-through surface,
	  pale broken lines where water meets anything, and movement in small steps.
	StudMotion plays the movement on each player's device.
]]

local V3, CF, Angles = Vector3.new, CFrame.new, CFrame.Angles
local floor, ceil, max, min, sin, cos, pi, sqrt = math.floor, math.ceil, math.max, math.min, math.sin, math.cos, math.pi, math.sqrt
local clamp, rad = math.clamp, math.rad

return function(StudKit)
	local layCourse = StudKit.layCourse
	for name, hex in { foam = "#EAFBF4", deep = "#1B4F66", weed = "#4C9A6A", pad = "#7CC35A", koi = "#E8743B", coral = "#F2857B" } do
		StudKit.DefaultPalette[name] = StudKit.DefaultPalette[name] or hex
	end

	local function tagged(m, kind, attributes)
		m:SetAttribute("Motion", kind)
		m:SetAttribute("Built", m:GetPivot())   -- lets the path follow if the model is moved later
		for k, v in attributes do
			m:SetAttribute(k, v)
		end
		m:AddTag("StudMotion")
		return m
	end
	local function write(points)
		local out = {}
		for _, p in points do
			table.insert(out, ("%.2f,%.2f,%.2f"):format(p.X, p.Y, p.Z))
		end
		return table.concat(out, ";")
	end

	-----------------------------------------------------------------------
	-- Still water
	-----------------------------------------------------------------------

	--[[ Fills every dip in a kit:terrain up to one height, or makes a basin of its own.
	kit:water({
		ground = ground, y = 1.2,       the terrain table, and the surface height above its level 0
		where = function(x, z) -> bool  only fill here (needed when two pools sit at different heights)
		at, width, length, deep = 5     instead of ground: a basin; at is the middle of the SURFACE
		family = "water", bed = "sand", floor colour before the water tints it
		clear = 0.45                    how see-through the surface is
		murk = 9                        studs of depth until the floor is nearly the deep colour
		shore = true, web = 0.7, glints = 0.5    edge foam, light net on shallow floors, surface dashes
		cut = false                     true closes the open sides with panes, so you look INTO the water
		lit = false                     true makes the surface glow softly, for scenes seen from below
		swim = false                    true hides real Terrain water inside, so players can swim
	}) returns model ]]
	function StudKit:water(o)
		local g = o.ground
		local cell = if g then g.cell else 4
		local nx = if g then g.cells[1] else max(1, floor(o.width / cell + 0.5))
		local nz = if g then g.cells[2] else max(1, floor(o.length / cell + 0.5))
		local y = if g then o.y else 0
		local base = if g then g.at else o.at
		local x0, z0 = -nx * cell / 2, -nz * cell / 2
		local fam, bed = o.family or "water", o.bed or "sand"
		local rng = self:rngFor("water", base * CF(0, y, 0), o.seed)
		local m = self:model(o.name or "Water", base * CF(0, y, 0))
		local F, foam, deep = self:family(fam), self:family("foam"), self:family("deep")
		local murk = o.murk or 9

		-- depth of every cell; nil = dry, false = nothing there at all
		local D = {}
		for ix = 1, nx do
			D[ix] = {}
			for iz = 1, nz do
				local x, z = x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell
				local h = if g then g.height(x, z) else -(o.deep or 5)
				if h == nil then
					D[ix][iz] = false
				elseif y - h > 0.15 and (not o.where or o.where(x, z)) then
					D[ix][iz] = y - h
				end
			end
		end
		local function wet(ix, iz)
			return D[ix] ~= nil and type(D[ix][iz]) == "number"
		end
		local function open(ix, iz) -- no ground on that side
			return D[ix] == nil or iz < 1 or iz > nz or D[ix][iz] == false
		end

		-- floor: small tiles, each tinted by its own depth. Solid colour, so it costs no transparency
		local lx, lz, hx, hz, deepest = math.huge, math.huge, -math.huge, -math.huge, 0
		for ix = 1, nx do
			for iz = 1, nz do
				if wet(ix, iz) then
					local d = D[ix][iz]
					local x, z = x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell
					lx, lz, hx, hz = min(lx, x), min(lz, z), max(hx, x), max(hz, z)
					deepest = max(deepest, d)
					local k = clamp(d / murk, 0.12, 0.88)
					for _, p in layCourse(rng, -cell / 2, cell / 2, cell / 2, 0.5) do
						for half = 0, 1 do
							local c = self:shade(bed, 0.55, rng, 0.5):Lerp(if d > murk * 0.6 then deep[2] else F[2], k)
							self:block(m, V3(p[2] - p[1] - 0.05, 0.3 + rng:pick({ 0, 0, 0.12 }), cell / 2 - 0.05),
								base * CF(x + (p[1] + p[2]) / 2, y - d + 0.12, z - cell / 4 + half * cell / 2), c, { shadow = false, name = "Bed" })
						end
					end
				end
			end
		end
		if hx < lx then
			return m -- nothing below the surface
		end
		if not g then
			self:block(m, V3(nx * cell, 1, nz * cell), base * CF(0, -deepest - 0.5, 0), deep[1], { collide = true, plain = true, name = "Core" })
		end

		-- the banks and ledges under the surface get the same tint, or they glow through it
		if g then
			for _, p in g.model:GetDescendants() do
				if p:IsA("BasePart") then
					local c = base:PointToObjectSpace(p.CFrame.Position)
					local under = y - (c.Y + min(p.Size.X, p.Size.Y, p.Size.Z) / 2)
					-- a lip sits on the line between two cells, so look a little to each side of it,
					-- and only as deep as the water there: the dry outside of a cliff stays dry
					local depth = 0
					for _, q in { { 0, 0 }, { 1.4, 0 }, { -1.4, 0 }, { 0, 1.4 }, { 0, -1.4 } } do
						local ix, iz = floor((c.X + q[1] - x0) / cell) + 1, floor((c.Z + q[2] - z0) / cell) + 1
						if wet(ix, iz) then
							depth = max(depth, D[ix][iz])
						end
					end
					if under > 0 and y - c.Y < depth + 0.6 and not p:GetAttribute("Wet") then
						local k = clamp((under + 0.8) / murk, 0.2, 0.9)
						p.Color = p.Color:Lerp(if under > murk * 0.6 then deep[2] else F[2], k)
						p:SetAttribute("Wet", true)
					end
				end
			end
		end

		-- surface: runs of equal depth merged, one thin see-through layer
		local used, run = {}, if o.lit then 3 else 8
		for ix = 1, nx do
			used[ix] = {}
		end
		for iz = 1, nz do
			for ix = 1, nx do
				if wet(ix, iz) and not used[ix][iz] then
					local d, w, l = D[ix][iz], 1, 1
					while w < run and wet(ix + w, iz) and D[ix + w][iz] == d and not used[ix + w][iz] do
						w += 1
					end
					local grow = true
					while grow and l < run do
						for k = 0, w - 1 do
							if not wet(ix + k, iz + l) or D[ix + k][iz + l] ~= d or used[ix + k][iz + l] then
								grow = false
								break
							end
						end
						if grow then
							l += 1
						end
					end
					for a = 0, w - 1 do
						for b = 0, l - 1 do
							used[ix + a][iz + b] = true
						end
					end
					local sx, sz = x0 + (ix - 1 + w / 2) * cell, z0 + (iz - 1 + l / 2) * cell
					-- a lit surface is brightest overhead and gone at the rim, so no edge shows from below
					local rim = clamp(sqrt((sx / (hx - lx + 1)) ^ 2 + (sz / (hz - lz + 1)) ^ 2) * 2, 0, 1)
					local s = self:block(m, V3(w * cell, if o.lit then 0.05 else 0.3, l * cell), base * CF(sx, y - 0.15, sz),
						if o.lit then F[4] else F[3]:Lerp(F[2], clamp(d / murk, 0, 1) * 0.6), {
							transparency = if o.lit then 0.8 + 0.19 * rim else clamp((o.clear or 0.45) + 0.12 - d / murk * 0.25, 0.1, 0.9),
							material = if o.lit then Enum.Material.Neon else nil, shadow = false, plain = true, name = "Surface",
						})
					if o.swim then
						s:SetAttribute("Deep", d)
						s:AddTag("StudSwim")
					end
				end
			end
		end
		if o.swim then
			StudKit.fillWater(m)
		end

		-- where water touches land: a broken pale line that breathes in and out
		if o.shore ~= false then
			local shore = tagged(self:model("Shore", base * CF(0, y, 0), m), "boil", { Move = V3(0.16, 0.03, 0.16), Period = 2.6, Steps = 8 })
			for ix = 1, nx do
				for iz = 1, nz do
					if wet(ix, iz) then
						for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							local jx, jz = ix + dir[1], iz + dir[2]
							if not wet(jx, jz) and not open(jx, jz) then
								local x, z = x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell
								local out = cell / 2 - (if g then 0.95 else 0.2) -- terrain lips hang over the edge
								for _, p in layCourse(rng, -cell / 2, cell / 2, 1.1, 0.7) do
									if rng:chance(0.78) then
										local len, t = p[2] - p[1] - rng:range(0.05, 0.4), rng:range(0.22, 0.5)
										local side = (p[1] + p[2]) / 2
										self:block(shore, if dir[1] ~= 0 then V3(t, 0.14, len) else V3(len, 0.14, t),
											base * CF(x + dir[1] * (out - t / 2) + (if dir[1] == 0 then side else 0), y + 0.03, z + dir[2] * (out - t / 2) + (if dir[2] == 0 then side else 0)),
											foam[rng:int(3, 5)], { shadow = false, name = "Foam" })
									end
								end
							end
						end
					end
				end
			end
		end

		-- the net of light sun makes on a shallow floor: a wobbly honeycomb of thin lines
		local web = if o.web == nil then 0.7 else o.web or 0
		if web > 0 then
			local net = tagged(self:model("LightNet", base * CF(0, y, 0), m), "boil", { Move = V3(0.3, 0, 0.3), Period = 4.2, Steps = 10 })
			local gap = 3.1
			local function depthAt(x, z)
				local ix, iz = floor((x - x0) / cell) + 1, floor((z - z0) / cell) + 1
				return if wet(ix, iz) then D[ix][iz] else nil
			end
			local node = {}
			local cols, rows = ceil(nx * cell / gap), ceil(nz * cell / gap)
			for i = 0, cols do
				node[i] = {}
				for j = 0, rows do
					node[i][j] = V3(x0 + (i + rng:range(-0.34, 0.34) + (j % 2) * 0.25) * gap, 0, z0 + (j + rng:range(-0.34, 0.34)) * gap)
				end
			end
			local function line(a, b)
				if not a or not b or not rng:chance(web) then
					return
				end
				local da, db, mid = depthAt(a.X, a.Z), depthAt(b.X, b.Z), (a + b) / 2
				local dm = depthAt(mid.X, mid.Z)
				if da and da == db and da == dm and da < murk * 0.75 then
					local h = y - da + 0.36
					local p, q = V3(a.X, h, a.Z), V3(b.X, h, b.Z)
					self:block(net, V3(rng:range(0.1, 0.24), 0.06, (q - p).Magnitude + 0.1), base * CFrame.lookAt((p + q) / 2, q),
						F[5]:Lerp(foam[4], 0.5), { transparency = 0.15 + 0.5 * da / murk, shadow = false, name = "Light" })
				end
			end
			for i = 0, cols do
				for j = 0, rows do
					line(node[i][j], node[i + 1] and node[i + 1][j])
					if (i + j) % 2 == 0 then
						line(node[i][j], node[i][j + 1])
					end
				end
			end
		end

		-- short level dashes on top, all lying the same way
		local glints = if o.glints == nil then 0.5 else o.glints or 0
		if glints > 0 then
			local top = tagged(self:model("Glints", base * CF(0, y, 0), m), "boil", { Move = V3(0.7, 0, 0.05), Period = 5, Steps = 8 })
			for ix = 1, nx do
				for iz = 1, nz do
					if wet(ix, iz) and rng:chance(glints * 0.6) then
						local x, z = x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell
						for k = 0, rng:int(0, 1) do
							self:block(top, V3(rng:range(0.8, 2.4), 0.05, 0.2), base * CF(x + rng:range(-0.6, 0.6), y + 0.04, z + rng:range(-1, 0.6) + k * 0.5),
								F[rng:int(4, 5)], { transparency = 0.2, shadow = false, name = "Glint" })
						end
					end
				end
			end
		end

		-- cutaway panes: darker with depth, so the open side looks like a slice of water
		if o.cut then
			for ix = 1, nx do
				for iz = 1, nz do
					if wet(ix, iz) then
						for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							if open(ix + dir[1], iz + dir[2]) then
								local d = D[ix][iz]
								local n = max(1, floor(d / 1.6 + 0.5))
								local x, z = x0 + (ix - 0.5) * cell, z0 + (iz - 0.5) * cell
								for r = 1, n do
									local v = (r - 0.5) / n
									self:block(m, if dir[1] ~= 0 then V3(0.12, d / n, cell) else V3(cell, d / n, 0.12),
										base * CF(x + dir[1] * (cell / 2 - 0.06), y - v * d, z + dir[2] * (cell / 2 - 0.06)),
										F[3]:Lerp(deep[3], clamp(v * d / murk * 0.8, 0, 0.8)), { transparency = 0.72 - 0.22 * clamp(v * d / murk, 0, 1), shadow = false, plain = true, name = "Pane" })
								end
								-- bright waterline along the cut
								self:block(m, if dir[1] ~= 0 then V3(0.2, 0.22, cell) else V3(cell, 0.22, 0.2),
									base * CF(x + dir[1] * (cell / 2 - 0.04), y - 0.02, z + dir[2] * (cell / 2 - 0.04)), F[5], { shadow = false, name = "Waterline" })
							end
						end
					end
				end
			end
		end

		self:dive({
			at = base * CF((lx + hx) / 2, y - deepest / 2, (lz + hz) / 2), size = V3(hx - lx + cell, deepest, hz - lz + cell),
			family = fam, murk = murk, parent = m,
		})
		return m
	end

	--[[ Marks a box as "inside the water". While a player's camera is in it, their
		screen turns the water's colour and the far end fades out. kit:water adds one.
		kit:dive({ at = centre CFrame, size, family = "water", murk = 9 }) ]]
	function StudKit:dive(o)
		local p = self:block(o.parent or self.parent, o.size, o.at, self:family(o.family or "water")[2],
			{ transparency = 1, shadow = false, plain = true, name = "Inside" })
		p:SetAttribute("Murk", o.murk or 9)
		p:AddTag("StudDive")
		return p
	end

	--[[ Players can only swim in Terrain water. This puts some inside every pool made
		with swim = true and makes it clear and flat, so only the blocks show.
		StudKit.fillWater(build)         fill
		StudKit.fillWater(build, true)   drain again; do it before you move a pool ]]
	function StudKit.fillWater(build, drain)
		local terrain = workspace.Terrain
		local list = {}
		for _, p in build:GetDescendants() do
			if p:HasTag("StudSwim") then
				table.insert(list, p)
			end
		end
		local ok = pcall(function()
			for _, p in list do
				local d = p:GetAttribute("Deep")
				terrain:FillBlock(p.CFrame * CF(0, 0.15 - d / 2, 0), V3(p.Size.X, d, p.Size.Z), if drain then Enum.Material.Air else Enum.Material.Water)
			end
		end)
		if ok and #list > 0 and not drain then
			terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize = 1, 0, 0
		end
		return ok
	end

	-----------------------------------------------------------------------
	-- Falling water
	-----------------------------------------------------------------------

	--[[ kit:waterfall({
		at = CFrame,            middle of the edge it leaves, at the water's height; -Z points out and over
		width = 8,
		drop = 14, throw = 2.2  studs down, and how far out it lands
		steps = { { drop, throw, ledge }, ... }   instead of drop: a cascade; ledge = studs it runs before the next fall
		rocks = "rock"          family: also builds the cliff and ledges behind it
		speed = 1, block = 0.65, family = "water", foam = true, spray = true, mist = true, ripples = true
	}) returns model, CFrame where it lands ]]
	function StudKit:waterfall(o)
		local at, W, size = o.at, o.width or 8, o.block or 0.65
		local steps = o.steps or { { drop = o.drop or 14, throw = o.throw } }
		local fam = o.family or "water"
		local rng = self:rngFor("waterfall", at, o.seed)
		local m = self:model(o.name or "Waterfall", at)
		local foam = self:family("foam")

		-- one path from upstream to under the pool, sampled at equal TIMES, so blocks speed up as they fall
		local dt, slow, fall = 0.05, 4.5, 34
		local pts, z, y = {}, o.lead or 2.4, 0
		table.insert(pts, V3(0, -0.5, z))
		while z > 0 do
			table.insert(pts, V3(0, 0.1, z))
			z -= slow * dt
		end
		local landings, z1 = {}, 0
		for i, s in steps do
			local throw = s.throw or 0.6 + sqrt(s.drop) * 0.42
			local T = sqrt(2 * s.drop / fall)
			local n = max(3, ceil(T / dt))
			for k = 0, n - 1 do
				local u = k / n
				table.insert(pts, V3(0, y + 0.1 - s.drop * u * u, z1 - throw * u))
			end
			y -= s.drop
			z1 -= throw
			table.insert(landings, V3(0, y, z1))
			if i < #steps then
				local ledge = s.ledge or 3
				for k = 0, ceil(ledge / (slow * dt)) - 1 do
					table.insert(pts, V3(0, y + 0.1, z1 - k * slow * dt))
				end
				z1 -= ledge
			end
		end
		table.insert(pts, V3(0, y, z1 - 0.05))
		table.insert(pts, V3(0, y - 1.2, z1 - 0.15))
		local far = landings[#landings]

		local length, along = 0, { 0 }
		for i = 2, #pts do
			length += (pts[i] - pts[i - 1]).Magnitude
			along[i] = length
		end
		local function frame(i)
			local a, b = pts[max(i - 1, 1)], pts[min(i + 1, #pts)]
			local back = (a - b).Unit
			return CFrame.fromMatrix(pts[i], V3(1, 0, 0), back:Cross(V3(1, 0, 0)), back)
		end

		-- a still sheet behind, in the shaded tones: the falling blocks read against it
		local nextAt = 0
		for i = 2, #pts - 1 do
			if along[i] >= nextAt then
				local j = i
				while j < #pts and along[j] < nextAt + 1.5 do
					j += 1
				end
				local len = along[j] - along[i] + 0.35
				local f = frame(floor((i + j) / 2))
				for _, p in layCourse(rng, -W / 2, W / 2, 1.5, 0.7) do
					self:block(m, V3(p[2] - p[1], 0.5, len), at * f * CF((p[1] + p[2]) / 2, -0.42, 0),
						self:shade(fam, 0.34 + 0.12 * along[i] / length, rng, 0.25), { shadow = false, name = "Sheet" })
				end
				nextAt = along[j]
			end
		end

		-- the falling blocks, in columns; each column keeps its own tone so streaks run all the way down
		local world = {}
		for i, p in pts do
			world[i] = (at * CF(p)).Position
		end
		local flow = tagged(self:model("Flow", at, m), "flow", {
			Path = write(world), Right = at.RightVector, Period = (#pts - 1) * dt / (o.speed or 1), Steps = o.fps or 10,
		})
		local cols = max(2, floor(W / size + 0.5))
		local cw = W / cols
		local per = max(4, ceil(length / 2.5))
		for c = 1, cols do
			local x = -W / 2 + (c - 0.5) * cw
			local tone, off = rng:range(0.42, 0.74), rng:next()
			local edge = c == 1 or c == cols
			for k = 1, per do
				local white = rng:chance(if edge then 0.45 else 0.24)
				local p = self:block(flow, V3(cw * (if white then rng:range(0.45, 0.9) else 1), 0.3, rng:range(1.6, 4)),
					at * CF(x, 0, 0), if white then foam[rng:int(3, 5)] else self:shade(fam, tone, rng, 0.14), { shadow = false, name = "Fall" })
				p:SetAttribute("U", (off + (k + rng:range(-0.25, 0.25)) / per) % 1)
				p:SetAttribute("X", x)
				p:SetAttribute("Y", if white then rng:range(0.1, 0.32) else rng:range(-0.08, 0.12))
			end
		end

		if o.rocks then
			local R = o.rocks
			local wide = W + (o.shoulder or 3) * 2
			local top, face = 0, 0.9
			for i, s in steps do
				local bottom = y - 1
				self:wall({ at = at * CF(0, bottom, face), width = wide, height = top - bottom - 0.5, depth = 2, family = R, brick = 1.9, relief = 0.5, spread = 0.42, name = "Rockface" })
				for _, e in { -1, 1 } do -- shoulders that squeeze the water into its gap
					self:rock({ at = at * CF(e * (W / 2 + 1.4), top - 0.9, face - 0.2), size = rng:range(3, 4), family = R })
				end
				top -= s.drop
				if i < #steps then
					local back = face
					face = landings[i].Z - (s.ledge or 3) + 0.9
					self:block(m, V3(wide, 1, back - face + 1), at * CF(0, top - 1, (back + face) / 2), self:family(R)[3], { studs = "top", collide = true, plain = true, name = "Ledge" })
				end
			end
		end

		for i, l in landings do
			local last = i == #landings
			local h = steps[i].drop
			if o.foam ~= false then
				self:foam({ at = at * CF(l), width = W + (if last then 2 else 0.4), size = clamp(0.55 + h * 0.055, 0.6, 1.5), parent = m, seed = i })
			end
			if o.spray ~= false and h > 3 then
				self:spray({ at = at * CF(l), width = W, height = clamp(h * 0.24, 1, 4), parent = m })
			end
		end
		local land = at * CF(far)
		if o.mist ~= false and steps[#steps].drop > 6 then
			local holder = self:block(m, V3(W * 0.6, 0.4, 0.4), land * CF(0, 0.8, -1), foam[4], { transparency = 1, shadow = false, name = "Mist" })
			local s = Instance.new("Smoke")
			s.Color, s.Opacity, s.RiseVelocity, s.Size = foam[4], 0.07, 1.4, 1.6
			s.Parent = holder
			self.stats.emitters += 1
		end
		if o.ripples ~= false then
			self:ripples({ at = land * CF(0, 0.06, -1.5), radius = W * 0.9 + 3, from = W * 0.45, rings = 3, parent = m, half = true })
		end
		return m, land
	end

	--[[ Churning white water. at is the middle, on the surface; it spreads toward -Z.
		kit:foam({ at, width = 6, reach = 2.6, size = 1, count }) ]]
	function StudKit:foam(o)
		local at, W, s, reach = o.at, o.width or 6, o.size or 1, o.reach or 2.2 + (o.size or 1)
		local rng = self:rngFor("foam", at, o.seed)
		local m = tagged(self:model(o.name or "Foam", at, o.parent), "boil", { Move = V3(0.12, 0.3 * s, 0.12), Period = 0.9, Steps = 10 })
		local fam = self:family("foam")
		local n = o.count or floor(W * 2.6 + 6)
		for i = 1, n do
			-- packed high against the fall, thin and flat at the rim
			local u = (i - 0.5) / n
			local a = (rng:next() - 0.5) * 2
			local r = rng:next() ^ 1.5
			local b = s * (1.35 - 0.85 * r) * rng:range(0.75, 1.2)
			local x = a * W / 2 * sqrt(1 - 0.35 * r)
			self:block(m, V3(b * rng:pick({ 1, 1.3, 1.6 }), b * (0.95 - 0.5 * r), b), at * CF(x, b * 0.18, 0.5 - r * reach) * Angles(0, rng:range(-0.4, 0.4), 0),
				fam[if u < 0.25 then 3 else rng:int(4, 5)]:Lerp(self:family("water")[4], 0.12 + 0.35 * r), { shadow = false, name = "Foam" })
		end
		return m
	end

	--[[ Droplets thrown up in arcs. kit:spray({ at, width = 4, height = 2, count }) ]]
	function StudKit:spray(o)
		local at, W, h = o.at, o.width or 4, o.height or 2
		local rng = self:rngFor("spray", at, o.seed)
		local T = 0.55 + 0.12 * h
		local G = 8 * h / (T * T)
		local m = tagged(self:model(o.name or "Spray", at, o.parent), "splash", { Period = T, Gravity = G, Steps = 12 })
		for _ = 1, o.count or floor(W * 1.4 + 5) do
			local b = rng:range(0.18, 0.42)
			local p = self:block(m, V3(b, b, b), at * CF((rng:next() - 0.5) * W, -0.5, rng:range(-1.2, 0)), self:family("foam")[rng:int(3, 5)], { shadow = false, name = "Drop" })
			p:SetAttribute("U", rng:next())
			p:SetAttribute("V", at:VectorToWorldSpace(V3(rng:range(-1.6, 1.6), 0, -rng:range(0.4, 3.4))) + V3(0, G * T / 2 * rng:range(0.75, 1), 0))
		end
		return m
	end

	--[[ Rings that spread and sink. at is on the surface.
		kit:ripples({ at, radius = 5, from = 0.6, rings = 3, period = 3.2, half }) ]]
	function StudKit:ripples(o)
		local at, R, r0 = o.at, o.radius or 5, o.from or 0.6
		local rng = self:rngFor("ripples", at, o.seed)
		local rings = o.rings or 3
		local m = tagged(self:model(o.name or "Ripples", at, o.parent), "ripple", { From = r0, Reach = R, Period = o.period or 3.2, Steps = 10 })
		local fam = self:family("foam")
		for ring = 1, rings do
			local n = max(8, floor(R * 2.1))
			local turn = rng:next()
			for i = 1, n do
				local a = (i + turn) / n * (if o.half then pi else 2 * pi) + (if o.half then pi else 0)
				if rng:chance(0.8) then
					local p = self:block(m, V3(R * pi / n * rng:range(0.6, 1.1) * (if o.half then 0.8 else 1.1), 0.06, 0.17),
						at * CF(cos(a) * r0, 0, sin(a) * r0) * Angles(0, -a - pi / 2, 0), fam[4], { transparency = 0.25, shadow = false, name = "Ring" })
					p:SetAttribute("U", (ring - 1) / rings)
				end
			end
		end
		return m
	end

	--[[ Running water along a curve, with banks of stones.
		kit:stream({ curve | points, width = 5, family = "water", banks = "rock" | false, speed = 5 })
		Points are the water's surface; a dropping point makes rapids. ]]
	function StudKit:stream(o)
		local c = o.curve or StudKit.curve(o.points)
		local W, fam = o.width or 5, o.family or "water"
		local rng = self:rngFor("stream", c.at(0), o.seed)
		local m = self:model(o.name or "Stream", c.at(0))
		local keep = self.parent
		self.parent = m
		self:ribbon({ points = o.points, curve = c, width = W, family = fam, slab = 1.8, thick = 0.4, spread = 0.3, collision = "none", name = "Bed" })
		self.parent = keep
		-- even distances, both ends dipped so blocks appear and vanish out of sight
		local n = max(6, ceil(c.length / 1.2))
		local pts = {}
		for i = 0, n do
			local p = c.at(i / n * c.length).Position + V3(0, 0.44, 0)
			table.insert(pts, if i == 0 or i == n then p - V3(0, 0.8, 0) else p)
		end
		local flow = tagged(self:model("Flow", c.at(0), m), "flow", { Path = write(pts), Period = c.length / (o.speed or 5), Steps = o.fps or 10 })
		for _ = 1, floor(c.length * W * 0.16) do
			local white = rng:chance(0.35)
			local p = self:block(flow, V3(rng:range(0.2, 0.55), 0.1, rng:range(1, 3)), c.at(c.length / 2),
				if white then self:family("foam")[4] else self:family(fam)[rng:int(4, 5)], { shadow = false, name = "Dash" })
			p:SetAttribute("U", rng:next())
			p:SetAttribute("X", (rng:next() - 0.5) * (W - 0.8))
			p:SetAttribute("Y", rng:range(0, 0.08))
		end
		if o.banks ~= false then
			local gap = 1.5
			for i = 0, floor(c.length / gap) do
				for _, e in { -1, 1 } do
					local s = rng:range(0.7, 1.7)
					self:block(m, V3(s * rng:pick({ 1, 1.4 }), s * 0.75, s), c.at(min(i * gap + rng:range(0, 0.8), c.length)) * CF(e * (W / 2 + s * 0.35), s * 0.2, 0) * Angles(0, rng:range(-0.6, 0.6), 0),
						self:shade(o.banks or "rock", 0.55, rng, 0.45), { studs = if s > 1.3 then "top" else nil, name = "Bank" })
				end
			end
		end
		return m
	end

	-----------------------------------------------------------------------
	-- Things that live in and on it
	-----------------------------------------------------------------------

	--[[ A jetty. Points are the top of the deck.
		kit:pier({ curve | points, width = 5, water = y of the surface, bottom = y the posts reach, family = "wood" }) ]]
	function StudKit:pier(o)
		local c = o.curve or StudKit.curve(o.points)
		local W, fam = o.width or 5, o.family or "wood"
		local rng = self:rngFor("pier", c.at(0), o.seed)
		local m = self:model(o.name or "Pier", c.at(0))
		local s = 0
		while s < c.length do
			local w = min(rng:range(0.9, 1.6), c.length - s + 0.2)
			self:block(m, V3(W + rng:range(-0.2, 0.7), 0.4, w - 0.12), c.at(s + w / 2) * CF(rng:range(-0.2, 0.2), -0.2 - rng:pick({ 0, 0, 0.08 }), 0) * Angles(0, rad(rng:range(-2.5, 2.5)), 0),
				self:shade(fam, 0.55, rng, 0.5), { name = "Plank" })
			s += w
		end
		local n = max(1, ceil(c.length / clamp(sqrt(c.radius * 0.8), 1.5, 8)))
		for i = 1, n do
			self:block(m, V3(W, 0.5, c.length / n + 0.2), c.at((i - 0.5) / n * c.length) * CF(0, -0.32, 0), self:family(fam)[1], { collide = true, plain = true, name = "Core" })
		end
		local bottom = o.bottom or c.at(0).Y - 8
		for i, f in c.every(o.gap or 7) do
			for _, e in { -1, 1 } do
				local p = (f * CF(e * (W / 2 + 0.15), 0, 0)).Position
				local up = if i % 2 == 1 then 1.7 else 0.7
				self:block(m, V3(0.9, p.Y + up - bottom, 0.9), CF(p.X, (p.Y + up + bottom) / 2, p.Z), self:shade(fam, 0.3, rng, 0.3), { collide = true, name = "Post" })
				self:block(m, V3(1.1, 0.25, 1.1), CF(p.X, p.Y + up, p.Z), self:family(fam)[4], { name = "PostCap" })
				if o.water then
					self:waterline({ at = CF(p.X, o.water, p.Z), size = 0.9, parent = m })
				end
			end
		end
		return m
	end

	--[[ The pale ring where water meets a post or a rock. kit:waterline({ at = on the surface, size = 1 }) ]]
	function StudKit:waterline(o)
		local s = o.size or 1
		local m = tagged(self:model("Waterline", o.at, o.parent), "boil", { Move = V3(0.08, 0.02, 0.08), Period = 1.9, Steps = 8 })
		for i = 0, 3 do
			self:block(m, V3(s * (if i % 2 == 0 then 1.35 else 0.9), 0.12, 0.2), o.at * Angles(0, i * pi / 2, 0) * CF((i - 1.5) * 0.08, 0.04, -s / 2 - 0.16),
				self:family("foam")[4], { shadow = false, name = "Foam" })
		end
		return m
	end

	--[[ kit:lily({ at = on the surface, size = 2.2, flower = family }) ]]
	function StudKit:lily(o)
		local at, s = o.at, o.size or 2.2
		local rng = self:rngFor("lily", at, o.seed)
		local m = self:model("Lily", at * Angles(0, rng:next() * 6, 0))
		local f = m:GetPivot()
		local c = self:shade(o.family or "pad", 0.6, rng, 0.5)
		-- a pixel circle with a bite out of it
		for _, b in { { 0, -0.36, 0.56, 0.28 }, { 0, 0, 1, 0.46 }, { -0.16, 0.36, 0.32, 0.28 } } do
			self:block(m, V3(b[3] * s, 0.16, b[4] * s), f * CF(b[1] * s, 0.12, b[2] * s), c, { shadow = false, name = "Pad" })
		end
		self:block(m, V3(s * 0.5, 0.05, s * 0.1), f * CF(0.05 * s, 0.22, 0), self:family(o.family or "pad")[5], { shadow = false, name = "Vein" })
		if o.flower then
			local fam = self:family(o.flower)
			for i = 0, 3 do
				self:block(m, V3(0.34, 0.5, 0.34) * (s / 2.2), f * Angles(0, i * pi / 2, 0) * CF(0, 0.45, -0.26 * s / 2.2) * Angles(-0.5, 0, 0), fam[3 + i % 2], { name = "Petal" })
			end
			self:block(m, V3(0.3, 0.4, 0.3) * (s / 2.2), f * CF(0, 0.5, 0), self:family("lamp")[4], { name = "Heart" })
		end
		return self:bob(m, 0.07, rng:range(3, 4.5))
	end

	--[[ A blocky fish on a closed loop. kit:fish({ path = { 3 or more Vector3 }, length = 2.6, family = "koi", patch = "foam", speed = 2.6, start = 0..1 }) ]]
	function StudKit:fish(o)
		local L = o.length or 2.6
		local at = CFrame.lookAt(o.path[1], o.path[2])
		local rng = self:rngFor("fish", at, o.seed)
		local fam, patch = self:family(o.family or "koi"), self:family(o.patch or "foam")
		local m = tagged(self:model("Fish", at), "follow", { Path = write(o.path), Speed = o.speed or 2.6, Start = o.start or rng:next(), Steps = o.steps or 12 })
		local function bit(parent, w, h, l, z, dy, c)
			self:block(parent, V3(w * L, h * L, l * L), at * CF(0, (dy or 0) * L, z * L), c, { name = "Scale" })
		end
		bit(m, 0.22, 0.2, 0.2, -0.42, -0.01, fam[4]) -- head
		bit(m, 0.28, 0.27, 0.3, -0.18, 0, if rng:chance(0.5) then patch[4] else fam[3])
		bit(m, 0.24, 0.23, 0.24, 0.08, 0, fam[3])
		bit(m, 0.05, 0.12, 0.26, -0.08, 0.17, fam[2])
		for _, e in { -1, 1 } do
			self:block(m, V3(0.18, 0.03, 0.12) * L, at * CF(e * 0.2 * L, -0.08 * L, -0.2 * L) * Angles(0, e * 0.5, e * -0.3), patch[4], { name = "Fin" })
			self:block(m, V3(0.03, 0.05, 0.05) * L, at * CF(e * 0.112 * L, 0.04 * L, -0.44 * L), Color3.fromRGB(30, 28, 40), { name = "Eye" })
		end
		local tail = self:model("Tail", at * CF(0, 0, 0.18 * L), m)
		bit(tail, 0.14, 0.15, 0.18, 0.28, 0, fam[3])
		bit(tail, 0.05, 0.3, 0.16, 0.42, 0, patch[4])
		self:sway(tail, 20, 0.75, V3(0, 1, 0))
		return m
	end

	--[[ Weed that leans with the water. kit:weed({ at = on the floor, height = 5, blades = 4, family = "weed" }) ]]
	function StudKit:weed(o)
		local at, H = o.at, o.height or 5
		local rng = self:rngFor("weed", at, o.seed)
		return self:group("Weed", at, function()
			for i = 1, o.blades or 4 do
				local h = H * rng:range(0.55, 1.1)
				local f = at * CF(rng:range(-1, 1), 0, rng:range(-1, 1)) * Angles(0, rng:next() * 6, 0)
				local b = self:model("Blade", f)
				local n = max(2, floor(h / 1.1))
				for k = 1, n do
					self:block(b, V3(0.62 - 0.3 * k / n, h / n + 0.1, 0.2), f * CF(sin(k * 1.4 + i) * 0.16, (k - 0.5) * h / n, 0),
						self:shade(o.family or "weed", 0.25 + 0.55 * k / n, rng, 0.2), { shadow = false, name = "Leaf" })
				end
				self:sway(b, rng:range(6, 10), rng:range(3.4, 5))
			end
		end)
	end

	--[[ Bubbles from the floor to the surface. kit:bubbles({ at = on the floor, height, count = 10, spread = 1.2 }) ]]
	function StudKit:bubbles(o)
		local at, H = o.at, o.height or 8
		local rng = self:rngFor("bubbles", at, o.seed)
		local pts = {}
		for i = 0, 14 do -- a slow wobble on the way up
			table.insert(pts, (at * CF(sin(i * 0.9) * 0.35, -0.6 + (H + 0.4) * i / 14, cos(i * 0.7) * 0.35)).Position)
		end
		local m = tagged(self:model("Bubbles", at), "flow", { Path = write(pts), Right = at.RightVector, Period = H / (o.speed or 2.4), Steps = 12 })
		for _ = 1, o.count or 10 do
			local b, w = rng:range(0.16, 0.5), o.spread or 1.2
			local p = self:block(m, V3(b, b, b), at, self:family("foam")[5], { transparency = 0.25, shadow = false, name = "Bubble" })
			p:SetAttribute("U", rng:next())
			p:SetAttribute("X", rng:range(-w, w))
			p:SetAttribute("Y", rng:range(-w, w))
		end
		return m
	end

	--[[ kit:coral({ at = on the floor, size = 3, family = "coral" }) ]]
	function StudKit:coral(o)
		local at, s = o.at, o.size or 3
		local rng = self:rngFor("coral", at, o.seed)
		local m = self:model("Coral", at)
		local function branch(f, len, w, left)
			self:block(m, V3(w, len, w), f * CF(0, len / 2, 0), self:shade(o.family or "coral", 0.75 - left * 0.15, rng, 0.25), { name = "Branch" })
			if left > 0 then
				for _ = 1, rng:int(2, 3) do
					branch(f * CF(0, len * 0.9, 0) * Angles(rng:range(-0.7, 0.7), rng:next() * 6, rng:range(-0.7, 0.7)), len * 0.72, w * 0.76, left - 1)
				end
			end
		end
		branch(at, s * 0.42, s * 0.2, 2)
		return m
	end

	return StudKit
end
