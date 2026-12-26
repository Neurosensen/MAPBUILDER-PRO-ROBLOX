--!nonstrict
--[[
	StudLight: one call that sets sun, sky fill, haze, glow and colour grade
	together, because they only look right as a set.

	The rule behind every preset: warm key, cool fill. Sun-facing blocks go
	golden, shaded blocks go blue-violet, and the haze takes the sun's colour so
	far things melt into it. Point the sun relative to the camera, not the map:
	from behind and to one side ("back-left") gives rims, long shadows and light
	shafts. From behind the camera everything goes flat.

	StudLight.apply("golden", { view = cameraCFrame, key = "back-left", elevation = 26 })
	StudLight.apply("golden", { set = { Density = 0.3, Contrast = 0.1 } })
]]

local StudLight = {}
local RGB = Color3.fromRGB

-- degrees clockwise from where the camera is looking
local KEYS = {
	["back"] = 0, ["back-right"] = 48, ["right"] = 90, ["front-right"] = 135,
	["front"] = 180, ["front-left"] = -135, ["left"] = -90, ["back-left"] = -48,
}

-- Moonlight: the engine's moon is a much weaker lamp than its sun, so the two
-- night presets carry a higher Brightness than they look like they need. If roofs
-- vanish into black in your place, raise it; if night looks like a blue day, lower it.
StudLight.presets = {
	-- low sun, long shadows, honey haze: the default for beauty shots
	golden = {
		elevation = 26, clock = 17.2,
		Lighting = {
			Brightness = 3, ExposureCompensation = 0.05, ShadowSoftness = 0.22,
			Ambient = RGB(92, 80, 100), OutdoorAmbient = RGB(142, 130, 160),
			ColorShift_Top = RGB(52, 30, 6), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.55, EnvironmentSpecularScale = 0.35,
		},
		Atmosphere = { Density = 0.32, Offset = 0.1, Haze = 1.7, Glare = 0.4, Color = RGB(255, 216, 168), Decay = RGB(150, 126, 168), StartDistance = 40 },
		Bloom = { Intensity = 0.55, Size = 32, Threshold = 1.1 },
		SunRays = { Intensity = 0.11, Spread = 0.75 },
		Grade = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.14, TintColor = RGB(255, 249, 240) },
		Clouds = { Cover = 0.5, Density = 0.3, Color = RGB(255, 236, 218) },
	},
	-- high clear sun and saturated sky: cheerful, best for gameplay
	noon = {
		elevation = 52, clock = 13.5,
		Lighting = {
			Brightness = 2.8, ExposureCompensation = 0.08, ShadowSoftness = 0.15,
			Ambient = RGB(84, 88, 112), OutdoorAmbient = RGB(134, 142, 172),
			ColorShift_Top = RGB(24, 18, 4), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.35,
		},
		Atmosphere = { Density = 0.26, Offset = 0.2, Haze = 0.9, Glare = 0.15, Color = RGB(222, 236, 255), Decay = RGB(140, 170, 214), StartDistance = 90 },
		Bloom = { Intensity = 0.35, Size = 24, Threshold = 1.3 },
		SunRays = { Intensity = 0.06, Spread = 0.6 },
		Grade = { Brightness = 0.02, Contrast = 0.08, Saturation = 0.16, TintColor = RGB(255, 253, 248) },
		Clouds = { Cover = 0.45, Density = 0.25, Color = RGB(255, 255, 255) },
	},
	-- pale, close fog with visible shafts: forests, ruins, quiet places
	mist = {
		elevation = 34, clock = 8.2,
		Lighting = {
			Brightness = 2.4, ExposureCompensation = 0.12, ShadowSoftness = 0.4,
			Ambient = RGB(80, 92, 104), OutdoorAmbient = RGB(130, 146, 160),
			ColorShift_Top = RGB(30, 26, 10), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.7, EnvironmentSpecularScale = 0.25,
		},
		Atmosphere = { Density = 0.42, Offset = 0, Haze = 2.2, Glare = 0.3, Color = RGB(222, 236, 226), Decay = RGB(128, 156, 166), StartDistance = 15 },
		Bloom = { Intensity = 0.5, Size = 40, Threshold = 1.1 },
		SunRays = { Intensity = 0.16, Spread = 0.9 },
		Grade = { Brightness = 0.02, Contrast = 0.05, Saturation = 0.06, TintColor = RGB(250, 255, 250) },
		Clouds = { Cover = 0.7, Density = 0.4, Color = RGB(240, 246, 244) },
	},
	-- sun just gone, lamps on: magenta sky against teal shade
	dusk = {
		elevation = 7, clock = 18.1,
		Lighting = {
			Brightness = 2, ExposureCompensation = 0.25, ShadowSoftness = 0.45,
			Ambient = RGB(72, 60, 108), OutdoorAmbient = RGB(104, 88, 150),
			ColorShift_Top = RGB(70, 24, 20), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.4,
		},
		Atmosphere = { Density = 0.36, Offset = 0.1, Haze = 2, Glare = 0.7, Color = RGB(255, 170, 150), Decay = RGB(96, 80, 150), StartDistance = 30 },
		Bloom = { Intensity = 0.9, Size = 44, Threshold = 0.95 },
		SunRays = { Intensity = 0.08, Spread = 1 },
		Grade = { Brightness = 0, Contrast = 0.12, Saturation = 0.12, TintColor = RGB(255, 242, 250) },
		Clouds = { Cover = 0.55, Density = 0.35, Color = RGB(255, 190, 190) },
	},
	-- moonlit blue; every warm thing in frame should be a lamp or a window
	night = {
		elevation = 40, clock = 0.6, moon = true,
		Lighting = {
			Brightness = 3, ExposureCompensation = 0.25, ShadowSoftness = 0.35,
			Ambient = RGB(34, 40, 76), OutdoorAmbient = RGB(48, 58, 108),
			ColorShift_Top = RGB(10, 18, 40), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.5,
		},
		Atmosphere = { Density = 0.34, Offset = 0.05, Haze = 1.4, Glare = 0, Color = RGB(56, 74, 138), Decay = RGB(24, 30, 68), StartDistance = 20 },
		Bloom = { Intensity = 1.1, Size = 48, Threshold = 0.9 },
		SunRays = { Intensity = 0.02, Spread = 1 },
		Grade = { Brightness = 0.01, Contrast = 0.1, Saturation = 0.08, TintColor = RGB(232, 238, 255) },
		Clouds = { Cover = 0.45, Density = 0.3, Color = RGB(120, 136, 196) },
	},
	-- under the surface: light only from above, and the far end lost in blue-green
	reef = {
		elevation = 68, clock = 12.5, backdrop = "haze",
		Lighting = {
			Brightness = 2.6, ExposureCompensation = 0.1, ShadowSoftness = 0.6,
			Ambient = RGB(34, 74, 92), OutdoorAmbient = RGB(62, 122, 140),
			ColorShift_Top = RGB(10, 40, 40), ColorShift_Bottom = RGB(0, 10, 20),
			EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.2,
		},
		Atmosphere = { Density = 0.5, Offset = 0, Haze = 2, Glare = 0, Color = RGB(74, 170, 184), Decay = RGB(18, 70, 104), StartDistance = 25 },
		Bloom = { Intensity = 0.6, Size = 40, Threshold = 1.05 },
		SunRays = { Intensity = 0.05, Spread = 1 },
		Grade = { Brightness = 0.01, Contrast = 0.1, Saturation = 0.1, TintColor = RGB(226, 250, 250) },
		Clouds = { Cover = 0, Density = 0, Color = RGB(90, 170, 184) },
	},
	-- almost no sky light, thick teal air: signs, windows and lamps do all the work
	neon = {
		elevation = 48, clock = 0.4, moon = true, backdrop = "haze",
		Lighting = {
			Brightness = 2.2, ExposureCompensation = 0.2, ShadowSoftness = 0.5,
			Ambient = RGB(28, 31, 43), OutdoorAmbient = RGB(52, 64, 86),
			ColorShift_Top = RGB(6, 16, 26), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.7,
		},
		Atmosphere = { Density = 0.36, Offset = 0, Haze = 2, Glare = 0, Color = RGB(58, 86, 98), Decay = RGB(24, 32, 46), StartDistance = 30 },
		Bloom = { Intensity = 0.7, Size = 26, Threshold = 1 },
		SunRays = { Intensity = 0, Spread = 0 },
		Grade = { Brightness = 0, Contrast = 0.12, Saturation = 0.02, TintColor = RGB(246, 250, 255) },
		Clouds = { Cover = 0, Density = 0, Color = RGB(40, 52, 70) },
		Focus = { FarIntensity = 0.3, NearIntensity = 0.3, InFocusRadius = 45 },
	},
}

--[[ A whole mood from one colour, for places where a single hue should own the picture.
	StudLight.apply(StudLight.mood("#E08A35", { depth = 0.4 }), { view = view })
	depth 0 is bright haze, 1 is nearly black. The haze carries the colour, so far
	things are the palest and near things the darkest: silhouettes for free.
	Pair it with StudKit.harmonise(palette, sameColour, 0.6, { yourAccent }). ]]
function StudLight.mood(colour, o)
	o = o or {}
	local h, s = (if type(colour) == "string" then Color3.fromHex(colour) else colour):ToHSV()
	local d = math.clamp(o.depth or 0.4, 0, 1)
	-- shade slides a little toward blue-violet, the same trick the block shades use
	local arc = ((0.70 - h + 0.5) % 1) - 0.5
	local cool = (h + math.clamp(arc, -0.045, 0.045)) % 1
	local hsv = Color3.fromHSV
	return {
		elevation = o.elevation or (14 + 16 * (1 - d)), clock = 17.5,
		Lighting = {
			Brightness = 2.9 - 1.3 * d, ExposureCompensation = 0.05 + 0.1 * d, ShadowSoftness = 0.3,
			Ambient = hsv(cool, s * 0.42, 0.40 - 0.24 * d), OutdoorAmbient = hsv(cool, s * 0.40, 0.58 - 0.28 * d),
			ColorShift_Top = hsv(h, s, 0.24 - 0.14 * d), ColorShift_Bottom = RGB(0, 0, 0),
			EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.35,
		},
		Atmosphere = {
			Density = 0.38, Offset = 0, Haze = 2.3, Glare = 0.5 - 0.35 * d,
			Color = hsv(h, s * 0.72, 1 - 0.42 * d), Decay = hsv(cool, s * 0.75, 0.66 - 0.44 * d), StartDistance = 26,
		},
		Bloom = { Intensity = 0.6, Size = 34, Threshold = 1.05 },
		SunRays = { Intensity = 0.12 - 0.08 * d, Spread = 0.9 },
		Grade = { Brightness = 0, Contrast = 0.13, Saturation = 0.04, TintColor = hsv(h, s * 0.10, 1) },
		Clouds = { Cover = 0.55, Density = 0.35, Color = hsv(h, s * 0.45, 1 - 0.4 * d) },
	}
end

-- Newer properties may be missing on an older Studio, so never let one stop the rest.
local function set(instance, props)
	for key, value in props do
		local ok = pcall(function()
			instance[key] = value
		end)
		if not ok then
			warn(("StudLight: %s.%s was not set"):format(instance.ClassName, key))
		end
	end
end

local function only(parent, class)
	local found = parent:FindFirstChildOfClass(class)
	if not found then
		found = Instance.new(class)
		found.Parent = parent
	end
	return found
end

-- Unit vector pointing at the sun, for a camera CFrame and a key name or degrees
function StudLight.sunDirection(view, key, elevation)
	local look = if view then view.LookVector else Vector3.new(0, 0, -1)
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude < 0.01 then Vector3.new(0, 0, -1) else flat.Unit
	local turn = math.rad(if type(key) == "number" then key else KEYS[key or "back-left"] or -48)
	local up = math.rad(elevation or 28)
	local s, c = math.sin(turn), math.cos(turn)
	local dir = Vector3.new(flat.X * c - flat.Z * s, 0, flat.X * s + flat.Z * c)
	return Vector3.new(dir.X * math.cos(up), math.sin(up), dir.Z * math.cos(up)).Unit
end

-- The engine only takes a clock and a latitude, so search for the pair whose
-- sun (or moon) lands closest to the direction we want.
function StudLight.aim(direction, moon)
	local Lighting = game:GetService("Lighting")
	local function read()
		return if moon then Lighting:GetMoonDirection() else Lighting:GetSunDirection()
	end
	if not pcall(read) then
		return nil -- not running in Roblox
	end
	local best, bestClock, bestLat = -2, 14, 0
	local function try(clock, lat)
		Lighting.ClockTime = clock % 24
		Lighting.GeographicLatitude = lat
		local d = read():Dot(direction)
		if d > best then
			best, bestClock, bestLat = d, clock, lat
		end
	end
	for lat = -88, 88, 8 do
		for clock = 0, 23.5, 0.5 do
			try(clock, lat)
		end
	end
	local c0, l0 = bestClock, bestLat
	for lat = l0 - 8, l0 + 8, 1 do
		for clock = c0 - 0.5, c0 + 0.5, 0.05 do
			try(clock, lat)
		end
	end
	Lighting.ClockTime = bestClock % 24
	Lighting.GeographicLatitude = bestLat
	return math.deg(math.acos(math.clamp(best, -1, 1))) -- degrees off target
end

--[[ options
	view       camera CFrame the shot is composed for
	key        "back-left" (default), "back-right", "left", ... or degrees
	elevation  sun height in degrees; low = long shadows
	focus      Vector3 the camera is looking at; sets the depth-of-field distance
	miniature  true adds the tilt-shift blur that makes a scene look like a model
	set        flat table of overrides, e.g. { Density = 0.25, Saturation = 0.1 }
]]
function StudLight.apply(preset, options)
	options = options or {}
	local p = if type(preset) == "table" then preset else StudLight.presets[preset]
	assert(p, "StudLight: unknown preset " .. tostring(preset))
	local over = options.set or {}
	local function merged(group)
		local out = {}
		for k, v in p[group] do
			out[k] = if over[k] ~= nil then over[k] else v
		end
		return out
	end

	local Lighting = game:GetService("Lighting")
	set(Lighting, { GlobalShadows = true, LightingStyle = Enum.LightingStyle.Realistic, PrioritizeLightingQuality = true })
	set(Lighting, merged("Lighting"))

	local direction = StudLight.sunDirection(options.view, options.key, options.elevation or p.elevation)
	Lighting:SetAttribute("SunDirection", direction)
	Lighting:SetAttribute("Preset", if type(preset) == "string" then preset else "custom")
	Lighting:SetAttribute("Backdrop", p.backdrop or "sky")
	Lighting:SetAttribute("Moonlit", p.moon == true)
	Lighting.ClockTime = p.clock
	local plain, clouds = p.backdrop == "haze", merged("Clouds")
	local miss = StudLight.aim(direction, p.moon)

	local far = if options.focus and options.view then (options.focus - options.view.Position).Magnitude else nil
	local haze = merged("Atmosphere")
	if far and over.StartDistance == nil then
		-- shot from a long way off, the haze has to start near the subject or it greys everything
		haze.StartDistance = math.max(haze.StartDistance, far * 0.72)
	end
	set(only(Lighting, "Atmosphere"), haze)
	set(only(Lighting, "BloomEffect"), merged("Bloom"))
	set(only(Lighting, "SunRaysEffect"), merged("SunRays"))
	set(only(Lighting, "ColorCorrectionEffect"), merged("Grade"))
	local blur = p.Focus or (options.miniature and { FarIntensity = 0.4, NearIntensity = 0.5, InFocusRadius = 22 })
	if blur then
		p = { Focus = blur }
		local f = merged("Focus")
		f.FocusDistance = far or 80
		set(only(Lighting, "DepthOfFieldEffect"), f)
	end
	if plain then
		-- no stars or moon behind a model on a table
		set(only(Lighting, "Sky"), { StarCount = 0, CelestialBodiesShown = false })
	end
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		set(only(terrain, "Clouds"), clouds) -- clouds only draw under Terrain
	end
	return direction, miss
end

-- Puts the camera on the shot the scene was composed for (in Studio, that is your viewport)
function StudLight.frame(view, focus, fov)
	local cam = workspace.CurrentCamera or Instance.new("Camera")
	cam.CFrame = view
	cam.Focus = if focus then CFrame.new(focus) else view * CFrame.new(0, 0, -60)
	cam.FieldOfView = fov or 50
	cam.Parent = workspace
	return cam
end

return StudLight
