--!strict
-- Effets : particules mutualisées, ondes, zones télégraphiées, chiffres de dégâts, secousses.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage.Shared
local P = require(Shared.Rig.Palette)
local Height = require(Shared.World.Height)
local Audio = require(script.Parent.Audio)

local Fx = {}
local T = "rbxasset://textures/particles/"
local V3, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local pi = math.pi
local folder: Folder
local root: BasePart
local cam: Camera

Fx.trauma = 0
function Fx.shake(k: number, pos: Vector3?)
	if pos then
		k *= math.clamp(1 - (pos - cam.CFrame.Position).Magnitude / 130, 0, 1)
	end
	Fx.trauma = math.min(1, Fx.trauma + k)
end

-- Émetteurs : un attachement déplacé puis Emit(). ---------------------------------------------------------
type Emit = { at: Attachment, list: { { ParticleEmitter } }, n: { number } }
local emitters: { [string]: { any } } = {}
local ecur: { [string]: number } = {}

local function seq(...: number): NumberSequence
	local a = { ... }
	local k = {}
	for i = 1, #a, 2 do
		table.insert(k, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(k)
end

local function emitter(parent: Instance, o: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.Texture = o.tex
	e.Color = if typeof(o.c) == "ColorSequence" then o.c else ColorSequence.new(o.c)
	e.Size = o.size
	e.Transparency = o.tr or seq(0, 0, 0.6, 0.2, 1, 1)
	e.Lifetime = NumberRange.new(o.life[1], o.life[2])
	e.Speed = NumberRange.new(o.speed[1], o.speed[2])
	e.SpreadAngle = o.spread or Vector2.new(180, 180)
	e.Acceleration = V3(0, o.g or 0, 0)
	e.Drag = o.drag or 0
	e.LightEmission = o.le or 0.8
	e.LightInfluence = o.li or 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(o.rot or 0), o.rot or 0)
	e.ZOffset = o.z or 0.5
	if o.streak then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(90)
		e.RotSpeed = NumberRange.new(0)
		e.Squash = seq(0, o.streak, 1, o.streak)
	end
	e.Parent = parent
	return e
end

local WHITE = P.white
local PRESET: { [string]: { any } } = {
	spark = {
		{ n = 14, tex = T .. "fire_sparks_main.dds", c = ColorSequence.new(rgb(255, 244, 214), rgb(255, 150, 70)), size = seq(0, 0.7, 1, 0.1), life = { 0.14, 0.4 }, speed = { 16, 44 }, g = -70, drag = 3 },
		{ n = 2, tex = T .. "sparkles_main.dds", c = WHITE, size = seq(0, 2.6, 1, 0), life = { 0.08, 0.14 }, speed = { 0, 0 }, le = 1 },
	},
	blood = {
		{ n = 12, tex = T .. "smoke_main.dds", c = ColorSequence.new(rgb(70, 26, 40), rgb(20, 14, 26)), size = seq(0, 0.4, 0.3, 0.9, 1, 0.2), life = { 0.2, 0.5 }, speed = { 8, 26 }, g = -60, drag = 3, le = 0, li = 1, tr = seq(0, 0.1, 1, 1) },
		{ n = 8, tex = T .. "fire_sparks_main.dds", c = P.teal, size = seq(0, 0.5, 1, 0.05), life = { 0.2, 0.5 }, speed = { 12, 34 }, g = -40, drag = 3 },
	},
	parry = {
		{ n = 30, tex = T .. "fire_sparks_main.dds", c = ColorSequence.new(rgb(255, 255, 255), rgb(120, 255, 232)), size = seq(0, 0.9, 1, 0.1), life = { 0.2, 0.7 }, speed = { 26, 70 }, g = -50, drag = 4, le = 1 },
		{ n = 1, tex = T .. "explosion01_shockwave_main.dds", c = rgb(170, 255, 240), size = seq(0, 1, 1, 14), life = { 0.26, 0.26 }, speed = { 0, 0 }, le = 1, tr = seq(0, 0.1, 1, 1) },
		{ n = 2, tex = T .. "sparkles_main.dds", c = WHITE, size = seq(0, 8, 1, 0), life = { 0.12, 0.2 }, speed = { 0, 0 }, le = 1 },
	},
	perfect = {
		{ n = 1, tex = T .. "forcefield_vortex_main.dds", c = P.teal, size = seq(0, 3, 1, 13), life = { 0.4, 0.4 }, speed = { 0, 0 }, le = 1, tr = seq(0, 0.2, 1, 1), rot = 220 },
		{ n = 16, tex = T .. "sparkles_main.dds", c = P.teal, size = seq(0, 0.6, 1, 0), life = { 0.4, 0.8 }, speed = { 6, 20 }, drag = 3, le = 1 },
	},
	crit = {
		{ n = 40, tex = T .. "fire_sparks_main.dds", c = ColorSequence.new(rgb(255, 255, 255), rgb(255, 104, 84)), size = seq(0, 1.2, 1, 0.1), life = { 0.3, 0.8 }, speed = { 24, 80 }, g = -60, drag = 4, le = 1 },
		{ n = 1, tex = T .. "explosion01_shockwave_main.dds", c = P.coral, size = seq(0, 2, 1, 22), life = { 0.34, 0.34 }, speed = { 0, 0 }, le = 1, tr = seq(0, 0, 1, 1) },
	},
	dust = {
		{ n = 9, tex = T .. "smoke_main.dds", c = rgb(196, 176, 156), size = seq(0, 1, 1, 4), life = { 0.4, 0.9 }, speed = { 4, 11 }, drag = 3, le = 0, li = 1, tr = seq(0, 0.72, 1, 1), rot = 60, spread = Vector2.new(85, 85) },
	},
	slam = {
		{ n = 22, tex = T .. "smoke_main.dds", c = rgb(190, 172, 156), size = seq(0, 2, 1, 9), life = { 0.5, 1.3 }, speed = { 12, 32 }, drag = 4, le = 0, li = 1, tr = seq(0, 0.6, 1, 1), rot = 60, spread = Vector2.new(88, 88) },
		{ n = 20, tex = T .. "fire_sparks_main.dds", c = P.bronze, size = seq(0, 0.9, 1, 0.1), life = { 0.4, 1 }, speed = { 20, 60 }, g = -90, drag = 2 },
	},
	heal = {
		{ n = 22, tex = T .. "sparkles_main.dds", c = ColorSequence.new(rgb(255, 214, 130), P.teal), size = seq(0, 0.2, 0.3, 0.9, 1, 0), life = { 0.6, 1.3 }, speed = { 3, 9 }, g = 12, drag = 2, le = 1 },
		{ n = 1, tex = T .. "forcefield_glow_main.dds", c = rgb(255, 200, 120), size = seq(0, 3, 1, 10), life = { 0.5, 0.5 }, speed = { 0, 0 }, le = 1, tr = seq(0, 0.5, 1, 1) },
	},
	death = {
		{ n = 34, tex = T .. "sparkles_main.dds", c = ColorSequence.new(P.teal, rgb(210, 255, 246)), size = seq(0, 0.3, 0.3, 0.8, 1, 0), life = { 0.8, 2 }, speed = { 2, 10 }, g = 9, drag = 1.4, le = 1 },
		{ n = 10, tex = T .. "smoke_main.dds", c = rgb(30, 40, 52), size = seq(0, 2, 1, 6), life = { 0.6, 1.4 }, speed = { 2, 8 }, drag = 2, le = 0, li = 1, tr = seq(0, 0.5, 1, 1) },
	},
	fire = {
		{ n = 26, tex = T .. "fire_main.dds", c = ColorSequence.new(rgb(255, 210, 120), rgb(230, 60, 30)), size = seq(0, 3, 0.4, 6, 1, 0), life = { 0.3, 0.8 }, speed = { 8, 30 }, g = 24, drag = 2, le = 0.9, spread = Vector2.new(40, 40), rot = 90 },
		{ n = 14, tex = T .. "fire_sparks_main.dds", c = P.ember, size = seq(0, 0.8, 1, 0), life = { 0.5, 1.2 }, speed = { 20, 46 }, g = -20, drag = 1 },
	},
	ink = {
		{ n = 26, tex = T .. "smoke_main.dds", c = ColorSequence.new(rgb(84, 56, 150), rgb(16, 10, 30)), size = seq(0, 2, 0.4, 5, 1, 0), life = { 0.4, 0.9 }, speed = { 10, 30 }, g = -20, drag = 2, le = 0.1, li = 0.4, spread = Vector2.new(50, 50), rot = 90 },
		{ n = 10, tex = T .. "sparkles_main.dds", c = P.violet, size = seq(0, 0.9, 1, 0), life = { 0.4, 0.9 }, speed = { 10, 26 }, drag = 2, le = 1 },
	},
	ice = {
		{ n = 24, tex = T .. "sparkles_main.dds", c = ColorSequence.new(WHITE, P.frost), size = seq(0, 1.2, 1, 0), life = { 0.4, 1 }, speed = { 12, 40 }, g = -50, drag = 2, le = 1, spread = Vector2.new(60, 60) },
		{ n = 10, tex = T .. "smoke_main.dds", c = P.frost, size = seq(0, 2, 1, 7), life = { 0.4, 0.9 }, speed = { 6, 16 }, drag = 3, le = 0.3, tr = seq(0, 0.6, 1, 1) },
	},
	bell = {
		{ n = 30, tex = T .. "sparkles_main.dds", c = ColorSequence.new(WHITE, P.teal), size = seq(0, 1.2, 1, 0), life = { 0.4, 1 }, speed = { 14, 46 }, g = -30, drag = 2, le = 1, spread = Vector2.new(70, 70) },
		{ n = 1, tex = T .. "explosion01_shockwave_main.dds", c = P.teal, size = seq(0, 2, 1, 26), life = { 0.4, 0.4 }, speed = { 0, 0 }, le = 1, tr = seq(0, 0.2, 1, 1) },
	},
	cast = {
		{ n = 12, tex = T .. "sparkles_main.dds", c = P.violet, size = seq(0, 0.8, 1, 0), life = { 0.3, 0.7 }, speed = { 4, 14 }, drag = 2, le = 1 },
		{ n = 1, tex = T .. "forcefield_glow_main.dds", c = P.violet, size = seq(0, 5, 1, 1), life = { 0.3, 0.3 }, speed = { 0, 0 }, le = 1, tr = seq(0, 0.4, 1, 1) },
	},
	glint = { { n = 1, tex = T .. "sparkles_main.dds", c = rgb(255, 250, 226), size = seq(0, 0, 0.4, 5.5, 1, 0), life = { 0.26, 0.26 }, speed = { 0, 0 }, le = 1, z = 3, tr = seq(0, 0, 1, 0.2) } },
	danger = {
		{ n = 1, tex = T .. "sparkles_main.dds", c = rgb(255, 60, 60), size = seq(0, 0, 0.4, 9, 1, 0), life = { 0.4, 0.4 }, speed = { 0, 0 }, le = 1, z = 3, tr = seq(0, 0, 1, 0.2) },
		{ n = 1, tex = T .. "forcefield_glow_main.dds", c = rgb(255, 40, 40), size = seq(0, 2, 1, 8), life = { 0.4, 0.4 }, speed = { 0, 0 }, le = 1, z = 2, tr = seq(0, 0.3, 1, 1) },
	},
}
PRESET.burn, PRESET.frost, PRESET.bleed = PRESET.fire, PRESET.ice, PRESET.crit

function Fx.burst(name: string, pos: Vector3, k: number?, dir: Vector3?)
	local pool = emitters[name]
	if not pool or (pos - cam.CFrame.Position).Magnitude > 260 then
		return
	end
	ecur[name] = ecur[name] % #pool + 1
	local e = pool[ecur[name]]
	e.at.CFrame = if dir and dir.Magnitude > 0.01 then CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-pi / 2, 0, 0) else CF(pos)
	for i, em in e.list do
		em:Emit(math.max(1, math.floor(e.n[i] * (k or 1))))
	end
end

-- Lumières d'impact -------------------------------------------------------------------------------------------
local lights: { { p: Part, l: PointLight, t: number, d: number, b: number } } = {}
local lcur = 0
function Fx.light(pos: Vector3, c: Color3, range: number, bright: number, dur: number)
	lcur = lcur % #lights + 1
	local s = lights[lcur]
	s.p.CFrame = CF(pos)
	s.l.Color, s.l.Range, s.l.Brightness, s.l.Enabled = c, range, bright, true
	s.t, s.d, s.b = 0, dur, bright
end

-- Anneaux au sol ------------------------------------------------------------------------------------------------
type Ring = { parts: { BasePart }, cf: { CFrame }, on: boolean, pos: Vector3, r0: number, r1: number, t: number, d: number, h: number, color: Color3 }
local rings: { Ring } = {}
local SEG = 26
function Fx.ring(pos: Vector3, r0: number, r1: number, dur: number, color: Color3, h: number?)
	for _, r in rings do
		if not r.on then
			r.on, r.pos, r.r0, r.r1, r.t, r.d, r.h, r.color = true, pos, r0, r1, 0, dur, h or 1.6, color
			for _, p in r.parts do
				p.Color = color
			end
			return
		end
	end
end

-- Disques télégraphiés ---------------------------------------------------------------------------------------------
type Disc = { a: Part, b: Part, on: boolean, t: number, d: number, r: number, cf: CFrame }
local discs: { Disc } = {}
function Fx.disc(pos: Vector3, r: number, dur: number, color: Color3)
	for _, d in discs do
		if not d.on then
			local n = Height.normal(pos.X, pos.Z)
			d.on, d.t, d.d, d.r = true, 0, dur, r
			d.cf = CFrame.fromMatrix(pos + V3(0, 0.25, 0), n, n:Cross(V3(0, 0, 1)).Unit)
			d.a.Color, d.b.Color = color, color
			return
		end
	end
end

-- Chiffres de dégâts -------------------------------------------------------------------------------------------------
type Num = { g: BillboardGui, l: TextLabel, s: UIStroke, t: number, on: boolean, v: Vector3, p: Vector3, big: number }
local nums: { Num } = {}
local ncur = 0
function Fx.number(pos: Vector3, text: string, color: Color3, big: number?)
	ncur = ncur % #nums + 1
	local n = nums[ncur]
	n.on, n.t, n.big = true, 0, big or 1
	n.p = pos + V3(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 2
	n.v = V3((math.random() - 0.5) * 5, 10 + math.random() * 3, (math.random() - 0.5) * 5)
	n.l.Text = text
	n.l.TextColor3 = color
	n.g.Enabled = true
end

function Fx.init()
	cam = workspace.CurrentCamera
	folder = Instance.new("Folder")
	folder.Name = "Fx"
	folder.Parent = workspace
	root = Instance.new("Part")
	root.Name = "FxRoot"
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true, false, false, false
	root.Transparency = 1
	root.Size = V3(1, 1, 1)
	root.Parent = folder
	for name, list in PRESET do
		local pool = {}
		for _ = 1, (if name == "spark" or name == "blood" or name == "dust" then 5 else 3) do
			local at = Instance.new("Attachment")
			at.Parent = root
			local e = { at = at, list = {}, n = {} }
			for _, o in list do
				table.insert(e.list, emitter(at, o))
				table.insert(e.n, o.n)
			end
			table.insert(pool, e)
		end
		emitters[name], ecur[name] = pool, 0
	end
	local function ghost(size: Vector3, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Size = size
		p.Transparency = 1
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.CFrame = CF(0, -300, 0)
		p.Parent = folder
		return p
	end
	Fx.ghost = ghost
	for _ = 1, 8 do
		local p = ghost(V3(0.2, 0.2, 0.2))
		local l = Instance.new("PointLight")
		l.Enabled = false
		l.Shadows = false
		l.Parent = p
		table.insert(lights, { p = p, l = l, t = 1, d = 0, b = 0 })
	end
	for _ = 1, 8 do
		local r: Ring = { parts = {}, cf = table.create(SEG, CF(0, -300, 0)), on = false, pos = Vector3.zero, r0 = 0, r1 = 1, t = 0, d = 1, h = 1, color = P.teal }
		for _ = 1, SEG do
			table.insert(r.parts, ghost(V3(1, 1, 0.4)))
		end
		table.insert(rings, r)
	end
	for _ = 1, 26 do
		table.insert(discs, { a = ghost(V3(0.2, 1, 1), Enum.PartType.Cylinder), b = ghost(V3(0.24, 1, 1), Enum.PartType.Cylinder), on = false, t = 0, d = 1, r = 1, cf = CF() })
	end
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _ = 1, 22 do
		local g = Instance.new("BillboardGui")
		g.Size = UDim2.fromOffset(220, 60)
		g.AlwaysOnTop = true
		g.LightInfluence = 0
		g.Enabled = false
		g.Adornee = root
		g.ResetOnSpawn = false
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GrenzeGotisch
		l.TextSize = 30
		l.Text = ""
		l.Parent = g
		local s = Instance.new("UIStroke")
		s.Thickness = 2
		s.Color = rgb(16, 14, 24)
		s.Transparency = 0.2
		s.Parent = l
		g.Parent = gui
		table.insert(nums, { g = g, l = l, s = s, t = 0, on = false, v = Vector3.zero, p = Vector3.zero, big = 1 })
	end
end

function Fx.update(dt: number)
	for _, s in lights do
		if s.t < s.d then
			s.t += dt
			s.l.Brightness = s.b * math.max(0, 1 - s.t / s.d)
			if s.t >= s.d then
				s.l.Enabled = false
			end
		end
	end
	for _, r in rings do
		if r.on then
			r.t += dt
			local k = math.min(1, r.t / r.d)
			local e = k
			local rad = r.r0 + (r.r1 - r.r0) * e
			local w = rad * 2 * pi / SEG * 1.08
			local fade = 0.25 + 0.75 * k * k
			local h = r.h * (1 - k * 0.55)
			for i, p in r.parts do
				local a = i / SEG * 2 * pi
				local x, z = r.pos.X + math.sin(a) * rad, r.pos.Z + math.cos(a) * rad
				p.Size = V3(w, h, 0.35)
				p.Transparency = fade
				r.cf[i] = CF(x, Height.at(x, z) + h * 0.4, z) * CFrame.Angles(0, a, 0)
			end
			if k >= 1 then
				r.on = false
				for i in r.cf do
					r.cf[i] = CF(0, -300, 0)
				end
			end
			workspace:BulkMoveTo(r.parts, r.cf, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	for _, d in discs do
		if d.on then
			d.t += dt
			local k = d.t / d.d
			if k >= 1 then
				d.on = false
				d.a.CFrame, d.b.CFrame = CF(0, -300, 0), CF(0, -300, 0)
			else
				local s = d.r * 2
				d.a.Size = V3(0.2, s, s)
				d.b.Size = V3(0.24, s * k, s * k)
				d.a.Transparency = 0.82 - 0.1 * math.sin(d.t * 16)
				d.b.Transparency = 0.68 - 0.3 * k
				d.a.CFrame, d.b.CFrame = d.cf, d.cf
			end
		end
	end
	for _, n in nums do
		if n.on then
			n.t += dt
			n.v += V3(0, -20, 0) * dt
			n.p += n.v * dt
			n.g.StudsOffsetWorldSpace = n.p - root.CFrame.Position
			local pop = if n.t < 0.12 then 1.7 - n.t / 0.12 * 0.7 else 1
			n.l.TextSize = 28 * n.big * pop
			local f = math.clamp((n.t - 0.5) / 0.35, 0, 1)
			n.l.TextTransparency = f
			n.s.Transparency = 0.2 + 0.8 * f
			if n.t > 0.85 then
				n.on = false
				n.g.Enabled = false
			end
		end
	end
	Fx.trauma = math.max(0, Fx.trauma - dt * 1.9)
end

-- Raccourcis de gameplay -----------------------------------------------------------------------------------------------
local AOE = { fire = P.ember, ink = P.violet, ice = P.frost, bell = P.teal, root = rgb(120, 200, 110) }
function Fx.aoeColor(kind: string): Color3
	return AOE[kind] or P.coral
end
function Fx.aoe(kind: string, pos: Vector3, r: number)
	local name = if emitters[kind] then kind else "slam"
	Fx.burst(name, pos + V3(0, 0.6, 0), r / 7, V3(0, 1, 0))
	Fx.light(pos + V3(0, 3, 0), AOE[kind] or P.coral, r * 3.2, 4, 0.4)
	Fx.shake(0.12, pos)
	Audio.play(if kind == "bell" then "bell" else "boom", pos, 0.6, if kind == "ice" then 1.7 elseif kind == "ink" then 1.35 else 1)
end
function Fx.slam(pos: Vector3, r: number, color: Color3)
	Fx.burst("slam", pos + V3(0, 0.5, 0), 1, V3(0, 1, 0))
	Fx.ring(pos, 2, r, r / 52, color, 2.2)
	Fx.light(pos + V3(0, 3, 0), color, 36, 5, 0.45)
	Fx.shake(0.4, pos)
	Audio.play("boom", pos)
end

return Fx
