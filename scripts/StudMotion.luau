--!nonstrict
--[[
	StudMotion: plays everything tagged "StudMotion". Runs on the client.

	Every motion is a pure function of time, so nothing drifts out of sync, a
	model that streams in late is already in the right place, and the server
	never has to move a part.

	In a LocalScript (StarterPlayerScripts):
		require(game.ReplicatedStorage.StudMotion).start()

	Motions, set by StudKit as attributes: spin, sway, bob, shuttle, flicker,
	drift, walker, and for water flow, splash, boil, ripple, follow. A "Steps" attribute (try 12) holds each pose for a beat, so a
	thing moves like stop-motion instead of gliding. Keep the camera smooth.
	Also: StudMotion.assemble(model) flies a build together block by block.
]]

local StudMotion = {}

local TAG = "StudMotion"
local V3, CF = Vector3.new, CFrame.new
local sin, cos, pi, floor, max, min, abs = math.sin, math.cos, math.pi, math.floor, math.max, math.min, math.abs

---------------------------------------------------------------------------
-- Pure poses: attributes + time -> offset from rest
---------------------------------------------------------------------------
function StudMotion.pose(kind, a, t, phase)
	phase = phase or 0
	if kind == "spin" then
		return CFrame.fromAxisAngle(a.Axis, (t / a.Period) * 2 * pi)
	elseif kind == "sway" then
		-- two sines, so it never looks like a metronome
		local w = 2 * pi / a.Period
		local k = 0.78 * sin(w * t + phase) + 0.22 * sin(w * 2.3 * t + phase * 1.7)
		return CFrame.fromAxisAngle(a.Axis, math.rad(a.Degrees) * k)
	elseif kind == "bob" then
		return CF(0, a.Studs * sin(2 * pi * t / a.Period + phase), 0)
	elseif kind == "shuttle" then
		-- runs forward along its own -Z, then starts again from the far end
		local whole = a.Period + (a.Pause or 0)
		return CF(0, 0, -a.Distance * math.clamp((t % whole) / a.Period, 0, 1))
	end
	return CF()
end

-- Time for one mover. Stepped movers hold each pose for 1/steps of a second.
function StudMotion.clock(a, t)
	return if a.Steps and a.Steps > 0 then floor(t * a.Steps) / a.Steps else t
end

-- 1 = lit, 0 = out. Mostly steady, with a stutter every few seconds.
function StudMotion.flicker(t, phase)
	local beat = floor((t + phase * 3) / 4.7)
	local into = (t + phase * 3) % 4.7
	if into > 0.7 or (beat * 7) % 3 == 0 then
		return 1
	end
	return if floor(into * 14) % 3 == 0 then 0.15 else 1
end

---------------------------------------------------------------------------
-- Walkers
---------------------------------------------------------------------------

local function parsePoints(text)
	local out = {}
	for chunk in string.gmatch(text or "", "[^;]+") do
		local x, y, z = string.match(chunk, "([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
		if x then
			table.insert(out, V3(tonumber(x), tonumber(y), tonumber(z)))
		end
	end
	return out
end

-- Closed Catmull-Rom loop, resampled so equal steps in s are equal distances
local function buildLoop(points)
	local n = #points
	local samples, total = {}, 0
	local last
	for i = 1, n do
		local p0, p1 = points[(i - 2) % n + 1], points[i]
		local p2, p3 = points[i % n + 1], points[(i + 1) % n + 1]
		for k = 0, 23 do
			local u = k / 24
			local u2, u3 = u * u, u * u * u
			local p = (p1 * 2 + (p2 - p0) * u + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * u2 + (p1 * 3 - p0 - p2 * 3 + p3) * u3) * 0.5
			if last then
				total += (p - last).Magnitude
			end
			table.insert(samples, { s = total, p = p })
			last = p
		end
	end
	total += (samples[1].p - last).Magnitude
	table.insert(samples, { s = total, p = samples[1].p })
	return {
		length = total,
		at = function(s)
			s = s % total
			local lo, hi = 1, #samples
			while hi - lo > 1 do
				local mid = floor((lo + hi) / 2)
				if samples[mid].s <= s then
					lo = mid
				else
					hi = mid
				end
			end
			local a, b = samples[lo], samples[hi]
			local span = max(b.s - a.s, 1e-4)
			return a.p:Lerp(b.p, (s - a.s) / span)
		end,
	}
end

local function smooth(u)
	return u * u * (3 - 2 * u)
end

-- Two-bone reach: where the knee goes, given hip, ankle and a direction to bend
local function kneeFor(hip, ankle, upper, lower, pole)
	local to = ankle - hip
	local d = math.clamp(to.Magnitude, math.abs(upper - lower) + 0.05, (upper + lower) * 0.998)
	local dir = to.Unit
	local along = (upper * upper - lower * lower + d * d) / (2 * d)
	local out = math.sqrt(max(0, upper * upper - along * along))
	local side = pole - dir * pole:Dot(dir)
	side = if side.Magnitude < 1e-3 then V3(0, 0, -1) else side.Unit
	return hip + dir * along + side * out, hip + dir * d
end

-- A mover's attributes, with its path carried along if the model was moved or
-- turned after it was built. Second value: how far it was turned.
function StudMotion.placed(model)
	local a = model:GetAttributes()
	if not a.Built then
		return a, CF()
	end
	local moved = model:GetPivot() * a.Built:Inverse()
	if a.Path and (moved.Position.Magnitude > 0.01 or moved.LookVector.Z > -0.9999 or moved.UpVector.Y < 0.9999) then
		local out = {}
		for _, p in parsePoints(a.Path) do
			local q = moved * p
			table.insert(out, ("%.3f,%.3f,%.3f"):format(q.X, q.Y, q.Z))
		end
		a.Path = table.concat(out, ";")
	end
	if a.Right then
		a.Right = moved:VectorToWorldSpace(a.Right)
	end
	return a, moved.Rotation
end

-- A limb hangs down its own -Y from its pivot, with its front (-Z) toward `front`
local function limb(from, to, front)
	local up = (from - to).Unit
	local f = front - up * front:Dot(up)
	f = if f.Magnitude < 1e-3 then V3(0, 0, -1) else f.Unit
	return CFrame.fromMatrix(from, up:Cross(-f), up, -f)
end

--[[ Reads a walker model made by kit:walker and returns solve(t) ->
	{ Body = CFrame, Thigh1 = CFrame, Shin1 = ..., Foot1 = ... } in world space.
	Feet are planted: each footfall is worked out from where the body will be
	halfway through that step, so feet never skate. ]]
function StudMotion.walker(model)
	local a = StudMotion.placed(model)
	local rest = model:GetPivot()
	local loop
	local pts = parsePoints(a.Path)
	if #pts >= 3 then
		loop = buildLoop(pts)
	end
	local n = a.Legs
	local legs = {}
	for i = 1, n do
		legs[i] = {
			hip = a["Hip" .. i], home = a["Home" .. i], pole = a["Pole" .. i], phase = a["Phase" .. i],
		}
	end
	local speed, cycle, duty = a.Speed, a.Cycle, a.Duty
	local upper, lower, ankle, lift, hipHeight = a.Upper, a.Lower, a.Ankle, a.Lift, a.HipHeight

	local function root(t)
		if not loop then
			return rest * CF(0, 0, -speed * t)
		end
		local s = speed * t
		local p, q = loop.at(s - 0.6), loop.at(s + 0.6)
		return CFrame.lookAt(loop.at(s), loop.at(s) + V3(q.X - p.X, 0, q.Z - p.Z))
	end

	local function hold(leg, k)
		local mid = (k - leg.phase + duty / 2) * cycle
		return (root(mid) * CF(leg.home)).Position
	end

	local function solve(t)
		local out = {}
		local r = root(t)
		local beat = 2 * pi * t / cycle
		local body = r * CF(0, hipHeight + 0.16 * lift * cos(beat * 2), 0)
			* CFrame.Angles(math.rad(1.1) * sin(beat * 2 + 0.6), 0, math.rad(1.9) * sin(beat))
		out.Body = body
		for i, leg in legs do
			local c = t / cycle + leg.phase
			local k, u = floor(c), c % 1
			local foot, pitch = hold(leg, k), 0
			if u > duty then
				local w = (u - duty) / (1 - duty)
				local e = smooth(w)
				foot = foot:Lerp(hold(leg, k + 1), e) + V3(0, lift * sin(pi * w) ^ 0.8, 0)
				pitch = -math.rad(24) * sin(2 * pi * w) * (1 - w * 0.4)
			end
			local hip = (body * CF(leg.hip)).Position
			local pole = body:VectorToWorldSpace(leg.pole)
			local knee, tip = kneeFor(hip, foot + V3(0, ankle, 0), upper, lower, pole)
			out["Thigh" .. i] = limb(hip, knee, pole)
			out["Shin" .. i] = limb(knee, tip, pole)
			out["Foot" .. i] = r.Rotation * CFrame.Angles(pitch, 0, 0) + tip
		end
		return out
	end
	return solve, if loop then loop.length / speed else nil
end

---------------------------------------------------------------------------
-- Swarms: models whose blocks each move on their own (water, mostly)
---------------------------------------------------------------------------
StudMotion.SWARMS = { flow = true, splash = true, boil = true, ripple = true }

-- Frames along a flow path, one per point; blocks slide through them
function StudMotion.pathFrames(a)
	local pts = parsePoints(a.Path)
	local right = a.Right or V3(1, 0, 0)
	local out = {}
	for i = 1, #pts do
		local go = (pts[min(i + 1, #pts)] - pts[max(i - 1, 1)]).Unit
		if not a.Right then
			local side = go:Cross(V3(0, 1, 0))
			if side.Magnitude > 0.2 then
				right = side.Unit
			end
		end
		local up = (-go):Cross(right).Unit
		out[i] = CFrame.fromMatrix(pts[i], up:Cross(-go).Unit, up, -go)
	end
	return out
end

-- Returns the parts and solve(i, t), the world CFrame of part i
function StudMotion.swarm(model)
	local a, turn = StudMotion.placed(model)
	local pivot = model:GetPivot()
	local parts, data = {}, {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(data, { rest = p.CFrame, u = p:GetAttribute("U") or 0, x = p:GetAttribute("X") or 0, y = p:GetAttribute("Y") or 0, v = turn * (p:GetAttribute("V") or V3()) })
		end
	end
	if a.Motion == "flow" then
		local frames = StudMotion.pathFrames(a)
		return parts, function(i, t)
			local d = data[i]
			local s = ((d.u + t / a.Period) % 1) * (#frames - 1) + 1
			local k = floor(s)
			return frames[k]:Lerp(frames[min(k + 1, #frames)], s - k) * CF(d.x, d.y, 0)
		end
	elseif a.Motion == "splash" then
		return parts, function(i, t)
			local d = data[i]
			local s = ((d.u + t / a.Period) % 1) * a.Period
			return d.rest + d.v * s - V3(0, a.Gravity * s * s / 2, 0)
		end
	elseif a.Motion == "ripple" then
		for _, d in data do
			local flat = (d.rest.Position - pivot.Position) * V3(1, 0, 1)
			d.dir = flat.Unit
		end
		return parts, function(i, t)
			local d = data[i]
			local u = (d.u + t / a.Period) % 1
			local sink = max(0, (u - 0.72) / 0.28)
			return d.rest + d.dir * ((a.Reach - a.From) * u) - V3(0, 0.45 * sink * sink, 0)
		end
	end
	-- boil: neighbours move nearly together, so lines hold and foam heaves
	return parts, function(i, t)
		local p = data[i].rest.Position
		local w = 2 * pi * t / a.Period
		local ph = p.X * 0.9 + p.Z * 0.7
		return data[i].rest + V3(a.Move.X * sin(w + ph), a.Move.Y * sin(w * 1.3 + ph * 2.1), a.Move.Z * cos(w * 0.8 + ph))
	end
end

-- A whole model following a closed loop: fish, birds, carts
function StudMotion.follower(a)
	local loop = buildLoop(parsePoints(a.Path))
	return function(t)
		local s = a.Speed * t + (a.Start or 0) * loop.length
		return CFrame.lookAt(loop.at(s), loop.at(s) + (loop.at(s + 0.7) - loop.at(s - 0.7)))
	end, loop.length / a.Speed
end

---------------------------------------------------------------------------
-- Client runtime
---------------------------------------------------------------------------

local function nearestMover(instance, stop)
	local p = instance.Parent
	while p and p ~= stop do
		if p:HasTag(TAG) and p:GetAttribute("Motion") ~= "drift" then
			return p
		end
		p = p.Parent
	end
	return nil
end

-- Collects parts that belong to this mover but not to a mover nested inside it
local function ownParts(model)
	local parts, offsets, pivot = {}, {}, model:GetPivot()
	local function walk(node)
		for _, child in node:GetChildren() do
			if not child:HasTag(TAG) then
				if child:IsA("BasePart") then
					table.insert(parts, child)
					table.insert(offsets, pivot:ToObjectSpace(child.CFrame))
				end
				walk(child)
			end
		end
	end
	if model:IsA("BasePart") then
		return { model }, { CF() }
	end
	walk(model)
	return parts, offsets
end

local function buildRig(model)
	local kind = model:GetAttribute("Motion")
	local rig = { kind = kind, model = model, a = StudMotion.placed(model), rest = model:GetPivot() }
	local p = rig.rest.Position
	rig.phase = model:GetAttribute("Phase") or (p.X * 0.37 + p.Z * 0.23) % (2 * pi)
	if kind == "walker" then
		rig.solve = StudMotion.walker(model)
		rig.limbs = {}
		for _, d in model:GetChildren() do
			if d:IsA("Model") then
				local parts, offsets = ownParts(d)
				rig.limbs[d.Name] = { parts = parts, offsets = offsets, rest = d:GetPivot() }
			end
		end
	elseif kind == "drift" then
		rig.bits = StudMotion.spawnBits(model)
	elseif kind == "flicker" then
		rig.glow, rig.lamps = {}, {}
		for _, d in model:GetDescendants() do
			if d:IsA("Light") then
				table.insert(rig.lamps, { light = d, full = d.Brightness })
			elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
				table.insert(rig.glow, d)
			end
		end
	elseif StudMotion.SWARMS[kind] then
		rig.parts, rig.each = StudMotion.swarm(model)
	else
		rig.parts, rig.offsets = ownParts(model)
		if kind == "follow" then
			rig.follow = StudMotion.follower(rig.a)
		end
	end
	return rig
end

-- What the world looks like from inside the water, on this screen only
local function diveView()
	local Lighting = game:GetService("Lighting")
	local tint, blur, saved
	return function(box)
		if not box then
			if saved then
				tint:Destroy()
				blur:Destroy()
				for air, values in saved do
					for k, v in values do
						air[k] = v
					end
				end
				saved = nil
			end
			return
		elseif saved then
			return
		end
		tint, blur, saved = Instance.new("ColorCorrectionEffect"), Instance.new("BlurEffect"), {}
		tint.Name, blur.Name = "StudDive", "StudDiveBlur"
		tint.TintColor = Color3.new(1, 1, 1):Lerp(box.Color, 0.5)
		tint.Contrast, tint.Brightness = 0.06, 0.04
		blur.Size = 3
		tint.Parent, blur.Parent = Lighting, Lighting
		local air = Lighting:FindFirstChildOfClass("Atmosphere")
		if air then
			saved[air] = { Density = air.Density, Color = air.Color, Decay = air.Decay, Haze = air.Haze, StartDistance = air.StartDistance }
			air.Density, air.Haze, air.StartDistance = math.clamp(6 / (box:GetAttribute("Murk") or 9), 0.4, 0.75), 2, 0
			air.Color, air.Decay = box.Color, box.Color
		end
	end
end

function StudMotion.spawnBits(box)
	local a = box:GetAttributes()
	local bits, rng = {}, Random.new(floor(box.CFrame.X * 7 + box.CFrame.Z * 13) + 5)
	local folder = Instance.new("Folder")
	folder.Name = "DriftBits"
	folder.Parent = workspace.CurrentCamera -- local only
	for _ = 1, a.Count do
		local s = a.Block * rng:NextNumber(0.6, 1.3)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Size = V3(s, s * 0.25, s * 1.4)
		p.Color = a["Color" .. rng:NextInteger(1, 3)]
		p.Parent = folder
		table.insert(bits, {
			part = p, start = V3(rng:NextNumber(), rng:NextNumber(), rng:NextNumber()) * box.Size,
			k = rng:NextNumber(0.6, 1.25), spin = rng:NextNumber(0.6, 2.2), phase = rng:NextNumber(0, 6.28),
		})
	end
	return { list = bits, size = box.Size, frame = box.CFrame, wind = a.Wind }
end

local function driftPose(rig, bit, t)
	local size, w = rig.size, rig.wind
	local s = bit.start + w * (t * bit.k)
		+ V3(sin(t * 0.7 + bit.phase) * 1.6, sin(t * 1.1 + bit.phase * 2) * 0.8, cos(t * 0.6 + bit.phase) * 1.6)
	local p = V3(s.X % size.X, s.Y % size.Y, s.Z % size.Z)
	local edge = min(p.X, size.X - p.X, p.Y, size.Y - p.Y, p.Z, size.Z - p.Z)
	return rig.frame * CF(p - size / 2) * CFrame.Angles(t * bit.spin + bit.phase, t * bit.spin * 0.7, bit.phase),
		math.clamp(1 - edge / 2, 0, 1)
end

--[[ options: range = 320 (studs; farther movers pause) ]]
function StudMotion.start(options)
	local RunService = game:GetService("RunService")
	local CollectionService = game:GetService("CollectionService")
	local range = options and options.range or 320
	local rigs, order = {}, {}
	local dive = diveView()

	local function rebuildOrder()
		table.clear(order)
		local function depth(rig)
			local d, p = 0, nearestMover(rig.model)
			while p do
				d += 1
				p = nearestMover(p)
			end
			return d
		end
		for _, rig in rigs do
			rig.depth = depth(rig)
			rig.parentRig = nil
			local host = nearestMover(rig.model)
			if host and rigs[host] then
				local h = rigs[host]
				if h.kind == "walker" then
					-- find which limb this sits on
					local node = rig.model
					while node.Parent ~= host do
						node = node.Parent
					end
					rig.parentLimb = h.limbs[node.Name]
				end
				rig.parentRig = h
			end
			table.insert(order, rig)
		end
		table.sort(order, function(x, y) return x.depth < y.depth end)
	end

	local dirty = false
	local function add(model)
		task.defer(function() -- let the rest of the model arrive first
			if model:IsDescendantOf(workspace) and not rigs[model] then
				rigs[model] = buildRig(model)
				dirty = true
			end
		end)
	end
	for _, model in CollectionService:GetTagged(TAG) do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
		if rigs[model] then
			rigs[model] = nil
			dirty = true
		end
	end)

	return RunService.PreRender:Connect(function()
		if dirty then
			rebuildOrder()
			dirty = false
		end
		local t = workspace:GetServerTimeNow() % 100000
		local eye = workspace.CurrentCamera.CFrame.Position
		local inside
		for _, box in CollectionService:GetTagged("StudDive") do
			local p, s = box.CFrame:PointToObjectSpace(eye), box.Size
			if abs(p.X) < s.X / 2 and abs(p.Y) < s.Y / 2 and abs(p.Z) < s.Z / 2 then
				inside = box
				break
			end
		end
		dive(inside)
		local parts, frames = {}, {}
		local function place(list, offsets, world)
			for i, part in list do
				table.insert(parts, part)
				table.insert(frames, world * offsets[i])
			end
		end
		for _, rig in order do
			if rig.kind == "drift" then
				if (rig.bits.frame.Position - eye).Magnitude < range then
					for _, bit in rig.bits.list do
						local cf, fade = driftPose(rig.bits, bit, t)
						table.insert(parts, bit.part)
						table.insert(frames, cf)
						bit.part.LocalTransparencyModifier = fade
					end
				end
			elseif rig.kind == "flicker" then
				local on = StudMotion.flicker(t, rig.phase)
				if on ~= rig.last then
					rig.last = on
					for _, part in rig.glow do
						part.LocalTransparencyModifier = (1 - on) * 0.8
					end
					for _, l in rig.lamps do
						l.light.Brightness = l.full * on
					end
				end
			elseif rig.kind == "walker" then
				local pose = rig.solve(StudMotion.clock(rig.a, t))
				for name, l in rig.limbs do
					l.world = pose[name]
					if l.world and (pose.Body.Position - eye).Magnitude < range then
						place(l.parts, l.offsets, l.world)
					end
				end
			elseif rig.each then
				-- stepped water holds still between steps, so most frames cost nothing
				local at = StudMotion.clock(rig.a, t)
				if at ~= rig.last and (rig.rest.Position - eye).Magnitude < range then
					rig.last = at
					for i, part in rig.parts do
						table.insert(parts, part)
						table.insert(frames, rig.each(i, at))
					end
				end
			elseif rig.kind == "follow" then
				rig.world = rig.follow(StudMotion.clock(rig.a, t))
				if (rig.world.Position - eye).Magnitude < range then
					place(rig.parts, rig.offsets, rig.world)
				end
			elseif rig.kind == "shuttle" or (rig.rest.Position - eye).Magnitude < range or rig.parentRig then
				local base = rig.rest
				local host = rig.parentLimb or rig.parentRig
				if host and host.world then
					base = host.world * host.rest:ToObjectSpace(rig.rest)
				end
				rig.world = base * StudMotion.pose(rig.kind, rig.a, StudMotion.clock(rig.a, t), rig.phase)
				place(rig.parts, rig.offsets, rig.world)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

---------------------------------------------------------------------------
-- Build-in: the reason to make worlds out of small blocks
---------------------------------------------------------------------------

-- Where one block is, `age` seconds after its turn came. 0 = not here yet, 1 = home.
function StudMotion.arrive(age, duration)
	local u = math.clamp(age / duration, 0, 1)
	local back = 1.4
	local e = 1 + (back + 1) * (u - 1) ^ 3 + back * (u - 1) ^ 2 -- small overshoot, then settle
	return e, u
end

--[[ StudMotion.assemble(model, {
	from = Vector3,       the wave starts here (default: the model's pivot)
	speed = 40,           studs per second the wave travels
	drop = 14,            how far blocks travel; negative rises from below
	each = 0.5,           seconds per block
}) yields until done. Client only. ]]
function StudMotion.assemble(model, o)
	o = o or {}
	local RunService = game:GetService("RunService")
	local from = o.from or model:GetPivot().Position
	local speed, drop, each = o.speed or 40, o.drop or 14, o.each or 0.5
	local queue = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local rel = p.CFrame.Position - from
			local wait = V3(rel.X, 0, rel.Z).Magnitude / speed + max(0, rel.Y) * 0.045 + math.random() * 0.12
			table.insert(queue, { part = p, home = p.CFrame, at = wait, turn = (math.random() - 0.5) * 2.4 })
			p.LocalTransparencyModifier = 1
		end
	end
	table.sort(queue, function(x, y) return x.at < y.at end)
	local clock, first = 0, 1
	while first <= #queue do
		clock += RunService.PreRender:Wait()
		local parts, frames = {}, {}
		for i = first, #queue do
			local q = queue[i]
			if q.at > clock then
				break
			end
			local e, u = StudMotion.arrive(clock - q.at, each)
			table.insert(parts, q.part)
			table.insert(frames, (q.home + V3(0, drop * (1 - e), 0)) * CFrame.Angles(0, q.turn * (1 - u), q.turn * 0.4 * (1 - u)))
			q.part.LocalTransparencyModifier = max(0, 1 - u * 4)
			if u >= 1 then
				frames[#frames] = q.home
				q.done = true
			end
		end
		while queue[first] and queue[first].done do
			first += 1
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

return StudMotion
