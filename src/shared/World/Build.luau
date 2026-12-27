--!strict
-- Architecture procédurale de l'île. Tout est fait de pièces ancrées et peu nombreuses.
local P = require(script.Parent.Parent.Rig.Palette)
local Layout = require(script.Parent.Layout)
local Height = require(script.Parent.Height)

local M = Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local rgb = Color3.fromRGB

local Build = {}

type Opt = { sh: string?, t: number?, solid: boolean?, shadow: boolean?, name: string?, refl: number? }

local function part(parent: Instance, s: Vector3, cf: CFrame, c: Color3, m: Enum.Material?, o: Opt?): BasePart
	local op: Opt = o or {}
	local p: any
	if op.sh == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
		if op.sh == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
		elseif op.sh == "Ball" then
			p.Shape = Enum.PartType.Ball
		end
	end
	p.Anchored = true
	p.Size = s
	p.CFrame = cf
	p.Color = c
	p.Material = m or M.Slate
	p.Transparency = op.t or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if op.solid == false then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	if op.shadow == false or p.Material == M.Neon then
		p.CastShadow = false
	end
	p.Name = op.name or "p"
	p.Parent = parent
	return p
end
Build.part = part

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
-- Enveloppe des pièces solides ; le client les remplace par un maillage three.js (Controllers/Skinner).
local function skin(parent: Instance, mesh: string, cf: CFrame, scale: Vector3, c1: Color3?, c2: Color3?): Model
	local m = model(parent, "Skin")
	pcall(function()
		(m :: any).ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	m:SetAttribute("Mesh", "prop_" .. mesh)
	m:SetAttribute("At", cf)
	m:SetAttribute("Size", scale)
	if c1 then
		m:SetAttribute("C1", c1)
	end
	if c2 then
		m:SetAttribute("C2", c2)
	end
	m:AddTag("Skin")
	return m
end
local function light(p: BasePart, c: Color3, range: number, b: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = c, range, b, false
	l.Parent = p
end
local function fire(p: BasePart, c: Color3, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(c, c:Lerp(P.night, 0.5))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Rate = 16
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(14, 14)
	e.Rotation = NumberRange.new(0, 360)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Parent = p
end
local function ground(x: number, z: number): number
	return Height.at(x, z)
end

-- Cloche creuse faite de douves suivant un profil ; `missing` ouvre des brèches lumineuses.
local PROFILE = { { 0, 1.0 }, { 0.12, 0.9 }, { 0.3, 0.74 }, { 0.52, 0.63 }, { 0.74, 0.56 }, { 0.9, 0.42 }, { 1.0, 0.16 } }
function Build.bell(parent: Instance, cf: CFrame, radius: number, height: number, seg: number, c: Color3, glow: Color3, missing: ((number, number) -> boolean)?, solid: boolean?)
	for row = 1, #PROFILE - 1 do
		local a, b = PROFILE[row], PROFILE[row + 1]
		local y0, y1, r0, r1 = a[1] * height, b[1] * height, a[2] * radius, b[2] * radius
		local rm, dy, dr = (r0 + r1) / 2, y1 - y0, r0 - r1
		local len = math.sqrt(dy * dy + dr * dr)
		local tilt = math.atan2(dr, dy)
		for s = 0, seg - 1 do
			local an = s / seg * 2 * pi
			local w = 2 * math.max(r0, r1) * math.tan(pi / seg) * 1.03
			local gone = missing and missing(s, row)
			local base = cf * CF(0, (y0 + y1) / 2, 0) * A(0, an, 0) * CF(0, 0, -rm) * A(tilt, 0, 0)
			if not gone then
				part(parent, V(w, len * 1.04, radius * 0.07), base, c:Lerp(P.night, ((s * 7 + row * 3) % 5) * 0.035 + (row % 2) * 0.05), M.Metal, { solid = solid })
			elseif row > 1 and row < #PROFILE - 1 then
				part(parent, V(w * 0.16, len, radius * 0.05), base * CF(w * 0.42, 0, 0), glow, M.Neon, { solid = false })
			end
		end
	end
	-- lèvre et couronne
	for s = 0, seg - 1 do
		if not (missing and missing(s, 1)) then
			local an = (s + 0.5) / seg * 2 * pi
			part(parent, V(2 * radius * math.tan(pi / seg) * 1.08, height * 0.05, radius * 0.12), cf * A(0, an, 0) * CF(0, 0, -radius * 1.0), c:Lerp(P.white, 0.12), M.Metal, { solid = solid })
		end
	end
	part(parent, V(height * 0.14, radius * 0.3, radius * 0.3), cf * CF(0, height * 1.05, 0) * A(0, 0, pi / 2), c:Lerp(P.night, 0.3), M.Metal, { sh = "Cyl", solid = solid })
end

-- Flèche pyramidale : chaque face est faite de deux coins.
local function spire(parent: Instance, cf: CFrame, w: number, h: number, c: Color3, mat: Enum.Material)
	local t = math.atan2(w / 2, h)
	local hs = math.sqrt(h * h + w * w / 4)
	for k = 0, 3 do
		local f = cf * A(0, k * pi / 2, 0) * CF(0, 0, -w / 2) * A(t, 0, 0)
		for s = -1, 1, 2 do
			part(parent, V(0.8, hs, w / 2), f * CF(s * w / 4, hs / 2, 0) * A(0, -s * pi / 2, 0), c:Lerp(P.night, k % 2 * 0.12), mat, { sh = "Wedge" })
		end
	end
	part(parent, V(0.5, h * 0.22, 0.5), cf * CF(0, h * 1.05, 0), P.bronze, M.Metal, { solid = false })
end

function Build.shrine(root: Instance, id: string, x: number, z: number)
	local y = ground(x, z)
	local m = model(root, "Shrine_" .. id)
	local o = CF(x, y, z)
	part(m, V(0.9, 13, 13), o * CF(0, 0.1, 0) * A(0, 0, pi / 2), P.slate, M.Slate, { sh = "Cyl" })
	part(m, V(0.9, 9.6, 9.6), o * CF(0, 0.55, 0) * A(0, 0, pi / 2), P.bone:Lerp(P.slate, 0.4), M.Marble, { sh = "Cyl" })
	for i = 0, 7 do
		local a = i * pi / 4
		part(m, V(0.5, 0.1, 1.5), o * A(0, a, 0) * CF(0, 1.03, -3.7), P.teal, M.Neon, { solid = false, name = "Rune" })
	end
	-- deux cornes qui se rejoignent
	for s = -1, 1, 2 do
		local pts = { V(s * 3.5, 0.6, 0), V(s * 4.3, 4.2, 0), V(s * 3.7, 7.6, 0), V(s * 2, 10, 0), V(s * 0.3, 10.8, 0) }
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local w = 1.25 - i * 0.17
			part(m, V(w, w, (b - a).Magnitude + 0.4), o * CFrame.lookAt((a + b) / 2, b, V(0, 0, 1)), P.bone:Lerp(P.slate, 0.22), M.Marble)
		end
	end
	part(m, V(0.14, 2, 0.14), o * CF(0, 9.7, 0), P.ironDark, M.Metal, { solid = false })
	Build.bell(skin(m, "bell", o * CF(0, 8.8, 0), V(3.3, 3.3, 3.3)), o * CF(0, 5.5, 0), 1.75, 3.2, 8, P.bronze, P.teal, nil, false)
	local core = part(m, V(0.9, 0.9, 0.9), o * CF(0, 5.3, 0), P.teal, M.Neon, { sh = "Ball", solid = false, name = "Core" })
	light(core, P.teal, 26, 1.6)
	m.PrimaryPart = core
end

local function arch(parent: Instance, cf: CFrame, w: number, h: number, th: number, c: Color3, mat: Enum.Material, broken: number?)
	for s = -1, 1, 2 do
		if not (broken == s) then
			part(parent, V(th, h * 0.62, th * 1.2), cf * CF(s * w / 2, h * 0.31, 0), c, mat)
			part(parent, V(th * 1.35, th * 0.5, th * 1.5), cf * CF(s * w / 2, h * 0.62, 0), c:Lerp(P.white, 0.1), mat)
		else
			part(parent, V(th, h * 0.3, th * 1.2), cf * CF(s * w / 2, h * 0.15, 0), c, mat)
		end
	end
	-- ogive
	for s = -1, 1, 2 do
		if broken ~= s then
			local pts = { V(s * w / 2, h * 0.64, 0), V(s * w * 0.42, h * 0.8, 0), V(s * w * 0.24, h * 0.93, 0), V(0, h, 0) }
			for i = 1, 3 do
				local a, b = pts[i], pts[i + 1]
				part(parent, V(th * 0.95, th * 0.8, (b - a).Magnitude + th * 0.5), cf * CFrame.lookAt((a + b) / 2, b, V(0, 0, 1)), c, mat)
			end
		end
	end
end

local function column(parent: Instance, cf: CFrame, h: number, r: number, c: Color3, mat: Enum.Material, broken: boolean?)
	parent = skin(parent, if broken then "pillar_broken" else "pillar", cf, V(r / 1.25, h / (if broken then 6.5 else 10.4), r / 1.25), c)
	part(parent, V(r * 0.5, r * 2.7, r * 2.7), cf * CF(0, r * 0.25, 0) * A(0, 0, pi / 2), c:Lerp(P.night, 0.15), mat, { sh = "Cyl" })
	part(parent, V(h, r * 2, r * 2), cf * CF(0, h / 2, 0) * A(0, 0, pi / 2), c, mat, { sh = "Cyl" })
	if not broken then
		part(parent, V(r * 2.9, r * 0.6, r * 2.9), cf * CF(0, h, 0), c:Lerp(P.white, 0.08), mat)
	else
		part(parent, V(r * 1.7, r * 1.4, r * 1.7), cf * CF(r * 0.2, h, 0) * A(rad(22), rad(30), rad(14)), c, mat)
	end
end

local function rock(parent: Instance, x: number, y: number, z: number, s: number, c: Color3, mat: Enum.Material, r: Random)
	local cf = CF(x, y, z) * A(r:NextNumber(-0.4, 0.4), r:NextNumber(0, 6.28), r:NextNumber(-0.4, 0.4))
	parent = skin(parent, if mat == M.Basalt then "shard" else "rock", CF(x, y - s * 0.15, z) * A(0, r:NextNumber(0, 6.28), 0), V(s, s, s) * (if mat == M.Basalt then 0.16 else 0.22), c, c:Lerp(P.moss, 0.6))
	part(parent, V(s * r:NextNumber(0.8, 1.3), s * r:NextNumber(0.7, 1.1), s * r:NextNumber(0.8, 1.3)), cf, c, mat)
	part(parent, V(s * 0.8, s * 0.7, s * 0.9), cf * CF(s * 0.35, s * 0.1, s * 0.2) * A(0.5, 0.7, 0.4), c:Lerp(P.night, 0.1), mat)
end

-- Flore -------------------------------------------------------------------------------------------
local function segs(parent: Instance, pts: { Vector3 }, w0: number, w1: number, c: Color3, mat: Enum.Material, solid: boolean?)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local w = w0 + (w1 - w0) * (i - 1) / math.max(1, #pts - 2)
		part(parent, V(w, w, (b - a).Magnitude + w * 0.4), CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.95 then V(1, 0, 0) else V(0, 1, 0)), c, mat, { solid = solid ~= false and i == 1 })
	end
end
local function blob(parent: Instance, pos: Vector3, s: Vector3, c: Color3, mat: Enum.Material, yaw: number)
	local p = part(parent, s, CF(pos) * A(0, yaw, 0), c, mat, { solid = false })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
end

function Build.tree(parent: Instance, region: string, x: number, y: number, z: number, r: Random)
	local k = r:NextNumber(0.8, 1.45)
	local yaw = r:NextNumber(0, 6.28)
	local o = V(x, y - 0.6, z)
	local wind = V(0.7, 0, -0.4)
	local pal = { rgb(206, 104, 84), rgb(226, 138, 98), rgb(182, 84, 88), rgb(120, 122, 80) }
	local col = pal[r:NextInteger(1, 4)]
	local burnt = r:NextNumber() < 0.55
	parent = skin(parent, if region == "lin" then "tree_landes" elseif region == "encre" then "tree_marais" elseif region == "givre" then "pine" elseif burnt then "basalt" else "tree_burnt",
		-- les pins de Lin penchent tous dans le sens du vent
		CF(o) * A(0, if region == "lin" then 0.52 + r:NextNumber(-0.35, 0.35) else yaw, 0), V(k, k, k), col, col:Lerp(P.white, 0.18))
	if region == "lin" then
		-- pins couchés par le vent, feuillage corail en nappes
		local h = 13 * k
		local a, b, c = o + V(0, h * 0.42, 0) + wind * 0.8 * k, o + V(0, h * 0.78, 0) + wind * 3 * k, o + V(0, h, 0) + wind * 6 * k
		segs(parent, { o, a, b, c }, 1.25 * k, 0.6 * k, rgb(94, 72, 62), M.Wood)
		blob(parent, c + V(0, 0.8 * k, 0), V(11, 3.2, 9) * k, col, M.LeafyGrass, yaw)
		blob(parent, b + V(-2.6, 1.4, 1.6) * k, V(8, 2.6, 7) * k, col:Lerp(P.night, 0.12), M.LeafyGrass, yaw + 1)
		blob(parent, c + V(3.4, 1.9, -1.4) * k, V(7, 2.4, 6) * k, col:Lerp(P.white, 0.12), M.LeafyGrass, yaw + 2)
	elseif region == "encre" then
		local h = 15 * k
		local t = V(cos(yaw), 0, sin(yaw))
		local a, b, c = o + V(0, h * 0.35, 0) + t * 1.8, o + V(0, h * 0.7, 0) - t * 1.4, o + V(0, h, 0) + t * 2.6
		segs(parent, { o, a, b, c }, 1.5 * k, 0.45 * k, rgb(38, 32, 50), M.Wood)
		segs(parent, { b, b + V(sin(yaw) * 4, 2.6, cos(yaw) * 4) * k, b + V(sin(yaw) * 5.4, 1, cos(yaw) * 5.4) * k }, 0.5 * k, 0.25 * k, rgb(38, 32, 50), M.Wood, false)
		segs(parent, { a, a + V(-sin(yaw) * 4, 3.4, -cos(yaw) * 4) * k }, 0.5 * k, 0.3 * k, rgb(38, 32, 50), M.Wood, false)
		-- champignons lumineux
		for i = 0, 2 do
			local p = o + V(0, (2.2 + i * 2.4) * k, 0) + t * (0.9 + i * 0.3) * (if i % 2 == 0 then 1 else -1)
			part(parent, V(0.3, 1.9 - i * 0.3, 1.9 - i * 0.3) * k, CF(p) * A(0, 0, pi / 2), if i == 1 then P.violet else rgb(98, 74, 170), if i == 1 then M.Neon else M.SmoothPlastic, { sh = "Cyl", solid = false })
		end
		blob(parent, c + V(0, 0.6, 0), V(7, 2, 6) * k, rgb(50, 58, 74), M.LeafyGrass, yaw)
	elseif region == "braise" then
		if burnt then
			-- aiguilles d'obsidienne
			for i = 0, 2 do
				local s = (9 - i * 2.4) * k
				part(parent, V(1.9 - i * 0.4, s, 1.9 - i * 0.4), CF(o + V(cos(yaw + i * 2.1) * i * 1.5, s * 0.4, sin(yaw + i * 2.1) * i * 1.5)) * A(rad(10 * i), yaw + i, rad(12 - i * 14)), rgb(40, 34, 42), M.Basalt)
			end
			part(parent, V(0.24, 5 * k, 0.24), CF(o + V(0.9, 2.6 * k, -0.7)) * A(rad(6), yaw, rad(12)), P.ember, M.Neon, { solid = false })
		else
			local h = 11 * k
			local t = V(cos(yaw), 0, sin(yaw))
			segs(parent, { o, o + V(0, h * 0.5, 0) + t, o + V(0, h, 0) - t * 0.6 }, 1.1 * k, 0.4 * k, rgb(34, 28, 30), M.Wood)
			segs(parent, { o + V(0, h * 0.5, 0) + t, o + V(0, h * 0.8, 0) + t * 4.6 }, 0.45 * k, 0.2 * k, rgb(34, 28, 30), M.Wood, false)
			segs(parent, { o + V(0, h * 0.6, 0), o + V(0, h * 0.95, 0) - t * 3.6 }, 0.4 * k, 0.2 * k, rgb(34, 28, 30), M.Wood, false)
		end
	elseif region == "givre" then
		local h = 16 * k
		part(parent, V(h * 0.4, 1.2 * k, 1.2 * k), CF(o + V(0, h * 0.2, 0)) * A(0, 0, pi / 2), rgb(74, 64, 66), M.Wood, { sh = "Cyl" })
		-- trois étages de quatre pans inclinés, saupoudrés de neige
		for i = 0, 2 do
			local s = (9.4 - i * 2.5) * k
			local cy, th = h * (0.24 + i * 0.23), h * 0.36
			local col = rgb(58, 88, 96):Lerp(P.white, 0.12 + i * 0.2)
			for q = 0, 3 do
				part(parent, V(s * 0.62, th, s / 2), CF(o + V(0, cy + th / 2, 0)) * A(0, yaw + q * pi / 2 + i * 0.78, 0) * CF(0, 0, -s / 4), if q % 2 == 0 then col else col:Lerp(P.white, 0.3), if q % 2 == 0 then M.LeafyGrass else M.Snow, { sh = "Wedge", solid = false, shadow = q < 2 })
			end
		end
		part(parent, V(0.5 * k, 2 * k, 0.5 * k), CF(o + V(0, h * 1.06, 0)) * A(0, yaw, 0), P.white, M.Snow, { solid = false })
	end
end

function Build.flora(root: Instance, count: number)
	local r = Random.new(4242)
	local f = model(root, "Flora")
	local near: { [number]: boolean } = {}
	local placed, tries = 0, 0
	local folders: { [number]: Model } = {}
	while placed < count and tries < count * 12 do
		tries += 1
		local a, d = r:NextNumber(0, 2 * pi), math.sqrt(r:NextNumber(0.05, 1)) * 1060
		local x, z = cos(a) * d, sin(a) * d
		local region = Height.region(x, z)
		if region == "cite" then
			continue
		end
		-- bosquets : le bruit concentre les arbres
		if math.noise(x * 0.011, z * 0.011, 31.7) < (if region == "braise" then 0.08 else -0.06) then
			continue
		end
		local h, road = Height.sample(x, z)
		if h < 3 or road > 0.02 then
			continue
		end
		local bad = false
		for _, p in Layout.pads do
			local dx, dz = x - p.x, z - p.z
			if dx * dx + dz * dz < (p.r + 8) ^ 2 then
				bad = true
				break
			end
		end
		if bad then
			continue
		end
		local n = Height.normal(x, z)
		if n.Y < 0.78 then
			continue
		end
		local k = (x // 9 + 400) * 1000 + z // 9 + 400
		if near[k] then
			continue
		end
		near[k] = true
		placed += 1
		-- un modèle par secteur : le streaming Roblox charge les bosquets par blocs
		local sk = (x // 128 + 20) * 100 + z // 128 + 20
		local sector = folders[sk]
		if not sector then
			sector = model(f, "Sector")
			folders[sk] = sector
		end
		Build.tree(sector, region, x, h, z, r)
		if r:NextNumber() < 0.34 then
			local c = if region == "givre" then rgb(150, 166, 188) elseif region == "braise" then rgb(56, 48, 54) elseif region == "encre" then rgb(58, 52, 76) else rgb(128, 124, 132)
			local rx, rz = x + r:NextNumber(-13, 13), z + r:NextNumber(-13, 13)
			rock(sector, rx, ground(rx, rz) + 0.3, rz, r:NextNumber(2, 6.5), c, if region == "braise" then M.Basalt else M.Slate, r)
		end
	end
	return placed
end

-- Points d'intérêt --------------------------------------------------------------------------------
function Build.nave(root: Instance)
	-- La Nef : une coque de navire retournée devenue chapelle.
	local m = model(root, "Nave")
	local y = ground(0, 885)
	local o = CF(0, y, 893)
	local wood, dark = rgb(112, 84, 62), rgb(76, 58, 48)
	local L, W, Hh = 58, 36, 26
	for i = 0, 8 do
		local t = i / 8
		local k = 1 - (math.abs(t - 0.5) * 2) ^ 3 * 0.55
		local z = (t - 0.5) * L
		if i ~= 2 then
			for s = -1, 1, 2 do
				local pts = { V(s * W / 2 * k, 0, z), V(s * W * 0.47 * k, Hh * 0.38 * k, z), V(s * W * 0.32 * k, Hh * 0.72 * k, z), V(0, Hh * k, z) }
				for j = 1, 3 do
					local a, b = pts[j], pts[j + 1]
					part(m, V(1.3, 1.3, (b - a).Magnitude + 0.8), o * CFrame.lookAt((a + b) / 2, b, V(0, 0, 1)), dark, M.Wood)
				end
			end
		end
	end
	-- bordage percé
	local r = Random.new(9)
	for i = 0, 7 do
		local k = 1 - (math.abs((i + 0.5) / 8 - 0.5) * 2) ^ 3 * 0.55
		local z = ((i + 0.5) / 8 - 0.5) * L
		for s = -1, 1, 2 do
			for j = 0, 5 do
				if r:NextNumber() < (if j < 2 and i > 1 and i < 6 then 0.35 else 0.78) then
					local t0 = (j + 0.5) / 6
					local ang = t0 * pi / 2
					local px, py = cos(ang) * W / 2 * k, sin(ang) ^ 0.9 * Hh * k
					part(m, V(0.5, Hh * 0.27 * k, L / 8 + 0.3), o * CF(s * (px + 0.5), py, z) * A(0, 0, s * ang * 0.92), wood:Lerp(dark, r:NextNumber(0, 0.6)), M.WoodPlanks)
				end
			end
		end
	end
	part(m, V(1.6, 1.8, L + 8), o * CF(0, Hh + 0.4, 0), dark, M.Wood)
	part(m, V(1, 14, 1), o * CF(0, Hh + 5, -L * 0.42) * A(rad(-24), 0, 0), dark, M.Wood)
	-- lanternes suspendues
	for i = -2, 2 do
		local l = part(m, V(1.2, 1.7, 1.2), o * CF(if i % 2 == 0 then 4 else -4, 12 + math.abs(i), i * 10), rgb(255, 196, 120), M.Neon, { solid = false })
		light(l, rgb(255, 180, 110), 22, 1.3)
		part(m, V(0.12, 9, 0.12), o * CF(if i % 2 == 0 then 4 else -4, 17 + math.abs(i), i * 10), P.ironDark, M.Metal, { solid = false })
	end
	-- forge de Brann
	local fx = CF(30, ground(30, 880), 880) * A(0, rad(-100), 0)
	part(m, V(7, 5, 5), fx * CF(0, 2.5, 5), P.ironDark, M.Basalt)
	part(m, V(3.6, 2, 0.6), fx * CF(0, 2.4, 2.4), P.ember, M.Neon, { solid = false })
	part(m, V(10, 2.4, 2.4), fx * CF(0, 9, 6) * A(0, 0, pi / 2), P.ironDark, M.Metal, { sh = "Cyl" })
	local coal = part(m, V(3, 0.5, 2), fx * CF(0, 5.1, 5), P.ember, M.CrackedLava)
	light(coal, P.ember, 24, 2)
	fire(coal, P.ember, 1.8)
	part(m, V(1.4, 1.6, 1.4), fx * CF(-1, 0.8, -1), P.wood, M.Wood)
	part(m, V(1.2, 0.9, 3), fx * CF(-1, 2, -1), P.iron, M.Metal)
	-- étal de Pell
	local sx = CF(-31, ground(-31, 890), 890) * A(0, rad(70), 0)
	part(m, V(8, 0.5, 3), sx * CF(0, 3, 0), wood, M.WoodPlanks)
	part(m, V(7.4, 2.8, 2.4), sx * CF(0, 1.4, 0), dark, M.WoodPlanks)
	for i = -1, 1 do
		part(m, V(3.1, 0.2, 5.6), sx * CF(i * 3, 8.4 - math.abs(i) * 0.3, 0) * A(rad(-12), 0, 0), if i == 0 then P.linen else P.coral, M.Fabric, { solid = false })
	end
	for s = -1, 1, 2 do
		part(m, V(0.4, 8.4, 0.4), sx * CF(s * 4.2, 4.2, 1.6), dark, M.Wood)
	end
	for i = -1, 1 do
		part(m, V(0.9, 1 + math.abs(i) * 0.5, 0.9), sx * CF(i * 2.4, 3.8, 0), if i == 0 then P.teal else P.bronze, if i == 0 then M.Glass else M.Metal, { solid = false })
	end
end

function Build.lighthouse(root: Instance)
	local m = model(root, "Lighthouse")
	local x, z = 560, 905
	local y = ground(x, z) - 2
	local seg = 12
	for row = 0, 12 do
		local rr = 11.5 - row * 0.42
		for s = 0, seg - 1 do
			if not (row > 9 and (s + row) % 5 < 2) then
				local an = s / seg * 2 * pi + (row % 2) * pi / seg
				part(m, V(2 * rr * math.tan(pi / seg) * 1.02, 8.1, 1.6), CF(x, y + row * 8 + 4, z) * A(0, an, 0) * CF(0, 0, -rr), if row % 3 == 2 then rgb(178, 92, 80) else P.bone:Lerp(P.slate, 0.25 + ((s * 3 + row) % 4) * 0.05), M.Brick)
			end
		end
	end
	local top = y + 104
	part(m, V(1.6, 19, 19), CF(x, top, z) * A(0, 0, pi / 2), P.iron, M.Metal, { sh = "Cyl" })
	local lamp = part(m, V(6, 6, 6), CF(x, top + 6, z), P.coral, M.Neon, { sh = "Ball", solid = false, name = "Lamp" })
	light(lamp, P.coral, 60, 4)
	for s = 0, 5 do
		local an = s / 6 * 2 * pi
		if s ~= 2 then
			part(m, V(0.8, 12, 0.8), CF(x + cos(an) * 7, top + 6, z + sin(an) * 7), P.ironDark, M.Metal)
		end
	end
	part(m, V(7, 5, 7), CF(x, top + 14, z) * A(rad(12), 0.4, rad(8)), P.ironDark, M.Metal)
	-- deux faisceaux lointains, visibles depuis toute la côte
	for i = 0, 1 do
		part(m, V(260, 5, 5), CF(x, top + 6, z) * A(0, rad(35 + i * 180), rad(3)) * CF(130, 0, 0), P.coral, M.Neon, { solid = false, t = 0.93, sh = "Cyl", name = "Beam" })
	end
end

function Build.choir(root: Instance)
	local m = model(root, "Choir")
	local c = V(-900, ground(-900, -40), -40)
	local stone = rgb(82, 76, 104)
	for i = 0, 11 do
		local an = i / 12 * 2 * pi
		if i ~= 1 and i ~= 2 then
			local cf = CF(c + V(cos(an) * 74, -3, sin(an) * 74)) * A(0, -an + pi / 2, 0)
			arch(m, cf, 20, if i % 3 == 0 then 44 else 32, 3.4, stone, M.Slate, if i % 4 == 3 then 1 elseif i % 5 == 0 then -1 else nil)
		end
	end
	-- grand orgue noyé
	for i = -8, 8 do
		local h = 52 - math.abs(i) * 3.6 + (i % 2) * 5
		local cf = CF(c + V(-88, h / 2 - 5, i * 4.1))
		part(m, V(h, 3.4, 3.4), cf * A(0, 0, pi / 2), P.bronzeDark:Lerp(P.violet, 0.18), M.Metal, { sh = "Cyl" })
		part(m, V(0.4, 3, 1.7), cf * CF(1.6, -h / 2 + 9, 0), P.violet, M.Neon, { solid = false })
	end
end

function Build.foundry(root: Instance)
	local m = model(root, "Foundry")
	local c = V(910, ground(910, -50), -50)
	local r = Random.new(77)
	for i = 0, 6 do
		local an = rad(-70 + i * 24)
		local h = 58 + r:NextNumber(-10, 26)
		local b = CF(c + V(cos(an) * 94, 0, sin(an) * 94))
		part(m, V(h, 15, 15), b * CF(0, h / 2 - 4, 0) * A(0, 0, pi / 2), rgb(58, 46, 48), M.Brick, { sh = "Cyl" })
		part(m, V(4, 17, 17), b * CF(0, h - 5, 0) * A(0, 0, pi / 2), P.ironDark, M.Metal, { sh = "Cyl" })
		local top = part(m, V(1, 12, 12), b * CF(0, h - 2.6, 0) * A(0, 0, pi / 2), P.ember, M.Neon, { sh = "Cyl", solid = false })
		if i % 2 == 0 then
			light(top, P.ember, 50, 3)
			fire(top, P.ember, 7)
		end
	end
	-- creuset géant déversant le métal
	local cr = CF(c + V(92, 34, 0)) * A(0, rad(90), rad(0)) * A(rad(34), 0, 0)
	Build.bell(m, cr * A(pi, 0, 0), 17, 26, 12, P.ironDark, P.ember, nil)
	part(m, V(2, 30, 30), cr * CF(0, -1, 0) * A(0, 0, pi / 2), P.ember, M.Neon, { sh = "Cyl", solid = false })
	part(m, V(7, 38, 3), CF(c + V(75, 17, 0)) * A(0, rad(90), 0), P.ember, M.Neon, { solid = false, t = 0.08 })
	part(m, V(1, 26, 26), CF(c + V(73, 0.1, 0)) * A(0, 0, pi / 2), P.ember, M.CrackedLava, { sh = "Cyl", solid = false })
	for s = -1, 1, 2 do
		part(m, V(6, 64, 6), CF(c + V(96, 28, s * 22)), P.ironDark, M.CorrodedMetal)
	end
	part(m, V(6, 6, 56), CF(c + V(96, 60, 0)), P.ironDark, M.CorrodedMetal)
end

function Build.summit(root: Instance)
	local m = model(root, "Summit")
	local c = V(70, ground(70, -900), -900)
	-- deux épées de géant croisées, plantées dans la glace
	for s = -1, 1, 2 do
		local b = CF(c + V(s * 32, 0, -84)) * A(rad(-6), 0, rad(s * 24))
		part(m, V(11, 104, 3), b * CF(0, 46, 0), P.frost:Lerp(P.slate, 0.35), M.Glacier)
		part(m, V(1.6, 100, 3.6), b * CF(0, 46, 0), P.white, M.Neon, { solid = false, t = 0.35 })
		part(m, V(38, 6, 6), b * CF(0, 100, 0), P.slate, M.Metal)
		part(m, V(4, 30, 4), b * CF(0, 116, 0), rgb(60, 56, 70), M.Leather)
		part(m, V(9, 9, 9), b * CF(0, 133, 0), P.frost, M.Ice, { sh = "Ball" })
	end
	local r = Random.new(5)
	for i = 0, 26 do
		local an = i / 27 * 2 * pi
		if math.abs(an - pi / 2) > 0.34 then
			local d = 73 + r:NextNumber(0, 10)
			local h = r:NextNumber(12, 34)
			part(m, V(r:NextNumber(4, 8), h, r:NextNumber(4, 8)), CF(c + V(cos(an) * d, h * 0.3, sin(an) * d)) * A(r:NextNumber(-0.35, 0.35), an, r:NextNumber(-0.35, 0.35)), P.frost:Lerp(P.white, r:NextNumber(0, 0.5)), if i % 3 == 0 then M.Ice else M.Glacier, { t = if i % 3 == 0 then 0.15 else 0 })
		end
	end
end

function Build.oldwood(root: Instance)
	local m = model(root, "Oldwood")
	local c = V(-400, ground(-400, 780), 780)
	local r = Random.new(12)
	for i = 0, 13 do
		local an = i / 14 * 2 * pi
		if math.abs(an - 5.7) > 0.3 then
			local h = r:NextNumber(46, 72)
			local b = c + V(cos(an) * 88, -4, sin(an) * 88)
			local lean = V(-cos(an), 0, -sin(an))
			segs(m, { b, b + V(0, h * 0.4, 0) - lean * 5, b + V(0, h * 0.8, 0) + lean * 6, b + V(0, h, 0) + lean * 22 }, 7, 3, rgb(66, 58, 54), M.Wood)
			blob(m, b + V(0, h, 0) + lean * 18, V(44, 11, 38), rgb(74, 104, 92):Lerp(rgb(196, 110, 88), r:NextNumber(0, 0.7)), M.LeafyGrass, an)
			for j = 0, 2 do
				part(m, V(1.1, 1.1, 1.1), CF(b + V(0, h * (0.35 + j * 0.18), 0) + lean * (4 + j * 3)), P.teal, M.Neon, { sh = "Ball", solid = false })
			end
		end
	end
end

local function house(m: Instance, cf: CFrame, w: number, d: number, h: number, r: Random)
	local wall = rgb(84, 90, 104):Lerp(rgb(110, 104, 112), r:NextNumber())
	local roof = rgb(44, 62, 74):Lerp(rgb(58, 48, 70), r:NextNumber())
	part(m, V(w, h, d), cf * CF(0, h / 2 - 1, 0), wall, M.Limestone)
	part(m, V(w + 1, 1, d + 1), cf * CF(0, h * 0.5, 0), wall:Lerp(P.night, 0.3), M.Slate)
	local rh = w * r:NextNumber(0.8, 1.15)
	if r:NextNumber() < 0.8 then
		for s = -1, 1, 2 do
			part(m, V(d + 2, rh, w / 2 + 0.8), cf * CF(s * (w / 4 + 0.2), h - 1 + rh / 2, 0) * A(0, rad(90 * -s), 0), roof, M.RoofShingles, { sh = "Wedge" })
		end
		if r:NextNumber() < 0.5 then
			part(m, V(2.2, rh + 4, 2.2), cf * CF(w * 0.28, h + rh * 0.5, d * 0.25), wall:Lerp(P.night, 0.25), M.Brick)
		end
	else
		part(m, V(w * 0.7, h * 0.24, d * 0.6), cf * CF(w * 0.1, h, 0) * A(rad(9), 0, rad(12)), wall, M.Limestone)
	end
	for s = -1, 1, 2 do
		if r:NextNumber() < 0.7 then
			local lit = r:NextNumber() < 0.34
			part(m, V(1.5, 3.4, 0.3), cf * CF(s * w * 0.26, h * 0.68, -d / 2 - 0.1), if lit then P.teal else P.night, if lit then M.Neon else M.Glass, { solid = false })
		end
	end
	part(m, V(2.6, 5, 0.4), cf * CF(0, 1.9, -d / 2 - 0.12), rgb(52, 44, 46), M.WoodPlanks, { solid = false })
end

function Build.city(root: Instance)
	local m = model(root, "City")
	local Y = 60
	local stone = rgb(96, 102, 118)
	local r = Random.new(1313)
	-- rempart
	local seg, R = 30, 201
	for s = 0, seg - 1 do
		local an = (s + 0.5) / seg * 2 * pi
		local gate = math.abs(an - pi / 2) < 0.12
		if not gate then
			local low = (s % 7 == 3)
			local h = if low then 19 else 34
			local cf = CF(cos(an) * R, Y - 6, sin(an) * R) * A(0, -an + pi / 2, 0)
			part(m, V(2 * R * math.tan(pi / seg) + 1, h, 7), cf * CF(0, h / 2, 0), stone:Lerp(P.night, (s % 3) * 0.05), M.Limestone)
			if not low then
				for i = -2, 2 do
					part(m, V(4.6, 4.4, 8), cf * CF(i * 8.4, h + 2, 0), stone:Lerp(P.night, 0.1), M.Limestone)
				end
			end
			if s % 3 == 0 then
				local th = 56 + (s % 2) * 12
				part(m, V(th, 17, 17), cf * CF(20, th / 2, 0) * A(0, 0, pi / 2), stone:Lerp(P.night, 0.14), M.Limestone, { sh = "Cyl" })
				part(m, V(4, 20, 20), cf * CF(20, th, 0) * A(0, 0, pi / 2), stone, M.Slate, { sh = "Cyl" })
				spire(m, cf * CF(20, th + 2, 0), 19, 34, rgb(44, 66, 80), M.RoofShingles)
				part(m, V(1.4, 5, 0.4), cf * CF(20, th * 0.72, 8.7), P.teal, M.Neon, { solid = false })
			end
		end
	end
	-- porte monumentale
	local g = CF(0, Y, 206)
	for s = -1, 1, 2 do
		part(m, V(16, 74, 18), g * CF(s * 21, 31, 0), stone, M.Limestone)
		part(m, V(18, 5, 20), g * CF(s * 21, 68, 0), stone:Lerp(P.white, 0.1), M.Slate)
		spire(m, g * CF(s * 21, 70.5, 0), 20, 46, rgb(44, 66, 80), M.RoofShingles)
		part(m, V(2, 34, 0.5), g * CF(s * 21, 34, 9.3), P.teal, M.Neon, { solid = false })
	end
	part(m, V(27, 14, 14), g * CF(0, 47, 0), stone, M.Limestone)
	Build.bell(m, g * CF(0, 27, 3), 7, 12, 12, P.bronze, P.teal, nil, false)
	-- avenue : réverbères-clochettes
	for i = 0, 7 do
		for s = -1, 1, 2 do
			local z = 186 - i * 14
			local lp = CF(s * 12, Y, z)
			part(m, V(0.7, 13, 0.7), lp * CF(0, 6.5, 0), P.ironDark, M.Metal)
			part(m, V(0.5, 0.5, 4), lp * CF(-s * 1.8, 12.8, 0) * A(0, pi / 2, 0), P.ironDark, M.Metal, { solid = false })
			local l = part(m, V(1.5, 1.9, 1.5), lp * CF(-s * 3.4, 11.4, 0), P.teal, M.Neon, { solid = false })
			if i % 2 == 0 then
				light(l, P.teal, 26, 1.7)
			end
		end
	end
	-- quartiers en couronnes
	for ring = 0, 1 do
		local rr = 112 + ring * 48
		local n = 20 + ring * 9
		for i = 0, n - 1 do
			local an = i / n * 2 * pi + ring * 0.12
			local x, z = cos(an) * rr, sin(an) * rr
			local clear = math.abs(x) < 24 and z > 0
			for _, c in Layout.camps do
				if c.region == "cite" and (c.x - x) ^ 2 + (c.z - z) ^ 2 < (c.r + 5) ^ 2 then
					clear = true
				end
			end
			if not clear and r:NextNumber() < 0.9 then
				house(m, CF(x, Y, z) * A(0, -an + pi / 2 + pi + r:NextNumber(-0.14, 0.14), 0), r:NextNumber(14, 20), r:NextNumber(12, 18), r:NextNumber(18, 36) + ring * 4, r)
			end
		end
	end
	-- Beffroi : colonnade ouverte sous la grande cloche
	for i = 0, 15 do
		local an = (i + 0.5) / 16 * 2 * pi
		if math.abs(an - pi / 2) > 0.3 then
			column(m, CF(cos(an) * 80, Y - 1, sin(an) * 80), if i % 5 == 2 then 22 else 46, 3.3, P.bone:Lerp(P.slate, 0.4), M.Marble, i % 5 == 2)
		end
	end
	for i = 0, 2 do
		part(m, V(0.6, 140 - i * 38, 140 - i * 38), CF(0, Y - 0.1 + i * 0.14, 0) * A(0, 0, pi / 2), if i % 2 == 0 then P.slate else P.bone:Lerp(P.slate, 0.5), M.Marble, { sh = "Cyl" })
	end
	for i = 0, 23 do
		part(m, V(0.7, 0.14, 7), CF(0, Y + 0.36, 0) * A(0, i / 24 * 2 * pi, 0) * CF(0, 0, -57), P.teal, M.Neon, { solid = false })
	end
end

-- La Cloche brisée : repère visible depuis toute l'île.
function Build.greatBell(root: Instance)
	local m = model(root, "GreatBell")
	pcall(function()
		(m :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	local top = CF(0, 236, 0) * A(rad(7), 0, rad(-6))
	Build.bell(skin(m, "bell_giant", top * CF(0, 156, 0), V(170, 156, 170)), top, 92, 156, 24, P.bronze:Lerp(P.night, 0.18), P.teal, function(s, row)
		-- brèche en éclair + éclats manquants
		local center = 11 + ({ 0, 1, 1, 2, 1, 1 })[row]
		return math.abs(s - center) <= (if row < 3 then 1 else 0) or (row == 2 and s == 20) or (row == 4 and s == 5) or (row == 3 and s == 2)
	end, false)
	-- battant
	part(m, V(8, 84, 8), top * CF(0, 40, 0) * A(rad(4), 0, 0), P.ironDark, M.Metal, { solid = false })
	part(m, V(30, 30, 30), top * CF(0, -8, 4), P.ironDark, M.Metal, { sh = "Ball", solid = false })
	local heart = part(m, V(22, 22, 22), top * CF(0, 72, 0), P.teal, M.Neon, { sh = "Ball", solid = false, t = 0.15, name = "Heart" })
	light(heart, P.teal, 60, 5)
	-- éclats en suspension
	local r = Random.new(66)
	for _ = 1, 14 do
		local an, d = r:NextNumber(0.2, 2), r:NextNumber(100, 150)
		part(m, V(r:NextNumber(6, 20), r:NextNumber(8, 24), 4), CF(cos(an) * d, r:NextNumber(200, 330), -sin(an) * d) * A(r:NextNumber(0, 6), r:NextNumber(0, 6), r:NextNumber(0, 6)), P.bronze:Lerp(P.night, r:NextNumber(0, 0.4)), M.Metal, { solid = false })
	end
	-- quatre chaînes géantes amarrées aux régions
	for i = 0, 3 do
		local an = pi / 4 + i * pi / 2
		local ax, az = cos(an) * 430, sin(an) * 430
		local a, b = V(cos(an) * 26, 398, sin(an) * 26), V(ax, ground(ax, az) - 4, az)
		local n = 22
		for k = 0, n - 1 do
			local t = (k + 0.5) / n
			local sag = -math.sin(t * pi) * 46
			local p = a:Lerp(b, t) + V(0, sag, 0)
			local t2 = t + 0.02
			local q = a:Lerp(b, t2) + V(0, -math.sin(t2 * pi) * 46, 0)
			local cf = CFrame.lookAt(p, q) * A(0, 0, if k % 2 == 0 then 0 else pi / 2)
			local len = (b - a).Magnitude / n * 1.16
			for s = -1, 1, 2 do
				part(m, V(2.4, 2.4, len), cf * CF(s * 3.6, 0, 0), P.iron:Lerp(P.night, 0.2), M.CorrodedMetal, { solid = false })
				part(m, V(9.6, 2.4, 2.4), cf * CF(0, 0, s * len / 2), P.iron:Lerp(P.night, 0.2), M.CorrodedMetal, { solid = false })
			end
		end
		part(m, V(26, 20, 26), CF(b + V(0, 5, 0)) * A(0, an, 0), rgb(70, 72, 86), M.Slate)
	end
end

-- Camps et ruines ---------------------------------------------------------------------------------
local STONE: { [string]: Color3 } = { lin = rgb(150, 140, 132), encre = rgb(78, 72, 100), braise = rgb(66, 54, 58), givre = rgb(142, 156, 178), cite = rgb(96, 102, 118) }

function Build.camps(root: Instance)
	for i, c in Layout.camps do
		if not c.kind then
			continue
		end
		local r = Random.new(500 + i)
		local m = model(root, "Camp" .. i)
		local stone = STONE[c.region]
		local function at(a: number, d: number, up: number?): CFrame
			local x, z = c.x + cos(a) * d, c.z + sin(a) * d
			return CF(x, ground(x, z) + (up or 0), z)
		end
		if c.kind == "camp" then
			local f = at(0, 0, 0)
			for k = 0, 4 do
				part(m, V(0.7, 0.7, 4), f * A(0, k * 1.25, 0) * CF(0, 0.6, -0.8) * A(rad(26), 0, 0), P.wood, M.Wood, { solid = false })
			end
			local col = if c.region == "givre" then P.frost elseif c.region == "encre" then P.violet else P.ember
			local e = part(m, V(1.8, 0.6, 1.8), f * CF(0, 0.5, 0), col, M.Neon, { solid = false })
			light(e, col, 28, 2)
			fire(e, col, 2.6)
			for k = 0, 2 do
				local a = k * 2.1 + r:NextNumber(0, 1)
				local t = at(a, 15) * A(0, -a + pi / 2, 0)
				local cl = ({ rgb(150, 84, 70), rgb(120, 112, 96), rgb(84, 88, 110) })[k + 1]
				for s = -1, 1, 2 do
					part(m, V(0.3, 10.6, 11), t * CF(s * 3.1, 3.9, 0) * A(0, 0, rad(s * 36)), cl:Lerp(P.night, if s == 1 then 0.12 else 0), M.Fabric)
				end
				part(m, V(0.5, 0.5, 13), t * CF(0, 8, 0), P.wood, M.Wood, { solid = false })
			end
			for k = 0, 3 do
				local a = k * 1.57 + 0.6
				local b = at(a, c.r * 0.86) * A(0, -a + pi / 2, 0)
				for s = -1, 1 do
					part(m, V(0.8, 7, 0.8), b * CF(s * 2.2, 2.4, 0) * A(rad(34), 0, rad(s * 6)), P.wood, M.Wood)
				end
				part(m, V(7, 0.7, 0.7), b * CF(0, 2.4, 0), P.wood, M.Wood)
			end
		elseif c.kind == "ruin" then
			for k = 0, 4 do
				local a = k * 1.26 + r:NextNumber(-0.2, 0.2)
				local b = at(a, c.r * 0.78, -1) * A(0, -a + pi / 2 + r:NextNumber(-0.2, 0.2), 0)
				if k % 2 == 0 then
					local h = r:NextNumber(8, 17)
					part(m, V(13, h, 2.4), b * CF(0, h / 2, 0), stone, M.Limestone)
					part(m, V(6, h * 0.5, 2.4), b * CF(-9, h / 4, 0), stone:Lerp(P.night, 0.1), M.Limestone)
					part(m, V(2.4, h * 0.44, 7), b * CF(6.4, h + h * 0.2, 0) * A(0, pi / 2, 0) * CF(0, 0, 3), stone, M.Limestone, { sh = "Wedge" })
				else
					column(m, b, r:NextNumber(9, 19), 1.7, stone:Lerp(P.white, 0.1), M.Marble, k == 1)
				end
			end
			arch(m, at(r:NextNumber(0, 6), c.r * 0.5, -1) * A(0, r:NextNumber(0, 6), 0), 13, 20, 2.2, stone, M.Limestone, if i % 2 == 0 then 1 else nil)
			local st = at(r:NextNumber(0, 6), c.r * 0.55) * A(0, r:NextNumber(0, 6), 0)
			part(skin(m, "statue", st, V(1.25, 1.25, 1.25), stone), V(4.6, 10, 4.2), st * CF(0, 5, 0), stone, M.Slate)
			for k = 0, 4 do
				local g = at(k * 0.32 + i, c.r * 0.95) * A(0, k * 0.3, rad(k * 5 - 10))
				part(skin(m, "grave", g, V(1.2, 1.2, 1.2), stone), V(2, 3.6, 0.7), g * CF(0, 1.4, 0), stone, M.Slate)
			end
		elseif c.kind == "arch" then
			for k = 0, 3 do
				local a = k * 1.6 + 0.3
				arch(m, at(a, c.r * 0.7, -2) * A(0, -a + pi / 2, 0), 15, r:NextNumber(20, 30), 2.4, stone, M.Slate, if k == 2 then 1 elseif k == 3 then -1 else nil)
			end
			local e = part(m, V(1.6, 1.6, 1.6), at(0, 0, 5), P.violet, M.Neon, { sh = "Ball", solid = false })
			light(e, P.violet, 30, 1.8)
		elseif c.kind == "forge" then
			for k = 0, 2 do
				local a = k * 2.1 + 0.5
				local b = at(a, c.r * 0.7, -1)
				part(m, V(20, 7, 7), b * CF(0, 9, 0) * A(0, 0, pi / 2), rgb(62, 50, 52), M.Brick, { sh = "Cyl" })
				part(m, V(1.6, 8.4, 8.4), b * CF(0, 19, 0) * A(0, 0, pi / 2), P.ironDark, M.Metal, { sh = "Cyl" })
				local e = part(m, V(3, 4, 7.6), b * CF(0, 3, 0) * A(0, -a, 0), P.ember, M.Neon, { solid = false })
				if k == 0 then
					light(e, P.ember, 32, 2)
				end
			end
			part(m, V(1, 10, 10), at(0, 0, 0.2) * A(0, 0, pi / 2), P.ember, M.CrackedLava, { sh = "Cyl", solid = false })
		elseif c.kind == "wreck" then
			local b = at(0, 0, 0) * A(0, r:NextNumber(0, 6), rad(16))
			for k = -3, 3 do
				for s = -1, 1, 2 do
					local w = 8 - math.abs(k) * 1.1
					part(m, V(0.9, 10 - math.abs(k), 0.9), b * CF(s * w * 0.8, 3.4, k * 4.6) * A(0, 0, rad(-s * 24)), rgb(88, 68, 56), M.Wood)
				end
			end
			part(m, V(1.6, 1.6, 32), b * CF(0, 0, 0), rgb(76, 58, 48), M.Wood)
			part(m, V(9, 0.6, 16), b * CF(1, 1, -3), rgb(104, 82, 64), M.WoodPlanks)
			part(m, V(1.1, 26, 1.1), b * CF(0, 12, 2) * A(rad(10), 0, rad(-26)), rgb(76, 58, 48), M.Wood)
			part(m, V(0.2, 11, 9), b * CF(7, 14, 1) * A(rad(10), 0, rad(-26)), P.linen, M.Fabric, { solid = false })
		end
	end
end

function Build.trials(root: Instance)
	for _, t in Layout.trials do
		local m = model(root, "Trial_" .. t.id)
		local y = ground(t.x, t.z)
		local o = CF(t.x, y, t.z)
		local stone = STONE[t.region]
		for i = 0, 11 do
			local an = i / 12 * 2 * pi
			local h = 11 + (i * 5 % 4) * 2.4
			part(m, V(4.4, h, 2.2), o * A(0, an, 0) * CF(0, h / 2 - 1, -t.r - 3) * A(rad(4), 0, rad((i % 3 - 1) * 4)), stone, M.Slate)
			part(m, V(0.4, h * 0.4, 0.3), o * A(0, an, 0) * CF(0, h * 0.5, -t.r - 1.8) * A(rad(4), 0, 0), P.coral, M.Neon, { solid = false, name = "Rune" })
		end
		part(m, V(0.7, 14, 14), o * CF(0, 0.1, 0) * A(0, 0, pi / 2), stone:Lerp(P.white, 0.12), M.Marble, { sh = "Cyl" })
		for s = -1, 1, 2 do
			part(m, V(0.9, 8, 0.9), o * CF(s * 3, 4, 0), P.wood, M.Wood)
		end
		part(m, V(7.6, 0.9, 1.1), o * CF(0, 8, 0), P.wood, M.Wood)
		Build.bell(skin(m, "bell", o * CF(0, 7.6, 0), V(3.1, 3.1, 3.1)), o * CF(0, 4.6, 0), 1.7, 2.9, 8, P.coral:Lerp(P.bronze, 0.6), P.coral, nil, false)
	end
end

function Build.chests(root: Instance)
	for _, c in Layout.chests do
		local y = ground(c.x, c.z)
		local m = model(root, "Chest_" .. c.id)
		local o = CF(c.x, y, c.z) * A(0, (c.x * 0.13 + c.z * 0.07) % 6.28, 0)
		part(m, V(4.2, 1.9, 2.6), o * CF(0, 0.95, 0), rgb(72, 54, 50), M.Wood)
		for s = -1, 1 do
			part(m, V(0.4, 2, 2.72), o * CF(s * 1.7, 0.96, 0), P.bronze, M.Metal, { solid = false })
		end
		local lid = model(m, "Lid")
		local hinge = part(lid, V(4.3, 0.2, 0.2), o * CF(0, 1.95, 1.25), P.bronzeDark, M.Metal, { solid = false })
		part(lid, V(4.3, 0.9, 2.7), o * CF(0, 2.35, 0), rgb(88, 66, 58), M.Wood, { solid = false })
		part(lid, V(0.7, 0.8, 0.2), o * CF(0, 2, -1.4), P.teal, M.Neon, { solid = false, name = "Lock" })
		lid.PrimaryPart = hinge
	end
end

function Build.all(root: Instance, trees: number, yieldFn: (() -> ())?)
	Height.init()
	local y = yieldFn or function() end
	for _, s in Layout.shrines do
		Build.shrine(root, s.id, s.x, s.z)
	end
	y()
	Build.nave(root)
	Build.lighthouse(root)
	y()
	Build.choir(root)
	Build.foundry(root)
	Build.summit(root)
	Build.oldwood(root)
	y()
	Build.city(root)
	y()
	Build.greatBell(root)
	y()
	Build.camps(root)
	Build.trials(root)
	Build.chests(root)
	y()
	Build.flora(root, trees)
end

return Build
