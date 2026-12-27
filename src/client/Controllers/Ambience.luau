--!strict
-- Lumière, brume, météo et animation du décor. Tout est interpolé : on ne voit jamais un « changement de zone ».
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Regions = require(Shared.Defs.Regions)
local Height = require(Shared.World.Height)
local Layout = require(Shared.World.Layout)
local Clock = require(Shared.Clock)
local P = require(Shared.Rig.Palette)
local State = require(script.Parent.Parent.Core.State)
local Fx = require(script.Parent.Fx)
local Audio = require(script.Parent.Audio)

local A = {}
local rgb = Color3.fromRGB
local V3 = Vector3.new
local air: any, grade: any, bloom: any, rays: any, clouds: any
local weather: BasePart
local motes: { [string]: ParticleEmitter } = {}
local T = "rbxasset://textures/particles/"

local NIGHT_HAZE, NIGHT_DECAY = rgb(58, 74, 122), rgb(18, 22, 48)
local TH_HAZE, TH_DECAY = rgb(66, 168, 150), rgb(12, 54, 58)

local cur: any = nil
local regionT = 0
local candidate = "lin"
local gateParts: { BasePart } = {}
local beams: { any } = {}
local acc = 0
local was13 = false

local function seq(...: number): NumberSequence
	local a, k = { ... }, {}
	for i = 1, #a, 2 do
		table.insert(k, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(k)
end

function A.init()
	air = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
	grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect", Lighting)
	bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect", Lighting)
	rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect", Lighting)
	clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	weather = Fx.ghost(V3(110, 40, 110))
	weather.Name = "Weather"
	local function mote(name: string, o: any)
		local e = Instance.new("ParticleEmitter")
		e.Texture = T .. o.tex
		e.Color = ColorSequence.new(o.c)
		e.Size = o.size
		e.Transparency = o.tr
		e.Lifetime = NumberRange.new(o.life * 0.6, o.life)
		e.Speed = NumberRange.new(o.speed * 0.4, o.speed)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = o.acc
		e.LightEmission = o.le
		e.LightInfluence = 1 - o.le
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Rate = 0
		e.Parent = weather
		motes[name] = e
	end
	mote("lin", { tex = "sparkles_main.dds", c = rgb(255, 214, 160), size = seq(0, 0, 0.3, 0.28, 1, 0), tr = seq(0, 0.2, 1, 0.6), life = 7, speed = 2, acc = V3(0.6, 0.2, 0.3), le = 0.8 })
	mote("encre", { tex = "smoke_main.dds", c = rgb(44, 32, 76), size = seq(0, 0, 0.4, 0.5, 1, 0), tr = seq(0, 0.1, 1, 0.6), life = 8, speed = 1.4, acc = V3(0, 0.8, 0), le = 0.1 })
	mote("braise", { tex = "fire_sparks_main.dds", c = rgb(255, 128, 50), size = seq(0, 0.5, 1, 0), tr = seq(0, 0, 1, 0.4), life = 5, speed = 5, acc = V3(1.4, 2.4, 0), le = 1 })
	mote("givre", { tex = "sparkles_main.dds", c = rgb(240, 248, 255), size = seq(0, 0.36, 1, 0.2), tr = seq(0, 0.1, 0.8, 0.2, 1, 1), life = 6, speed = 2, acc = V3(3.4, -3.6, 1), le = 0.4 })
	mote("cite", { tex = "sparkles_main.dds", c = rgb(120, 240, 220), size = seq(0, 0, 0.3, 0.34, 1, 0), tr = seq(0, 0.1, 1, 0.6), life = 8, speed = 1.2, acc = V3(0, 1.4, 0), le = 1 })
	-- Porte scellée : voile visible et solide tant que les trois voix chantent
	local g = Layout.gate
	local y = Height.at(g.x, g.z)
	for i = 0, 2 do
		local p = Fx.ghost(V3(g.half * 2, 34, 0.5))
		p.Material = Enum.Material.ForceField
		p.Color = ({ P.violet, P.ember, P.frost })[i + 1]
		p.CFrame = CFrame.new(g.x, y + 15, g.z + i * 0.9)
		p.Transparency = 0.1
		p.CanCollide = true
		table.insert(gateParts, p)
	end
	local function gate()
		if not State.prof then
			return
		end
		local open = true
		for i, id in g.need do
			local down = State.prof.bosses[id] == true
			open = open and down
			gateParts[i].Transparency = if down then 1 else 0.1
		end
		for _, p in gateParts do
			p.CanCollide = not open
		end
	end
	State.on("prof", gate)
	State.on("init", gate)
end

-- Décor animé : balaye le faisceau du phare, fait respirer les runes et le cœur de la grande cloche.
local scenery: { { p: BasePart, k: string, cf: CFrame } } = {}
function A.scan()
	local island = workspace:FindFirstChild("Island")
	if not island then
		return
	end
	local function consider(d: Instance)
		if d:IsA("BasePart") then
			if d.Name == "Beam" then
				table.insert(beams, { p = d, cf = d.CFrame })
			elseif d.Name == "Heart" or d.Name == "Lamp" or d.Name == "Core" then
				table.insert(scenery, { p = d, k = d.Name :: string, cf = d.CFrame })
			end
		end
	end
	for _, d in island:GetDescendants() do
		consider(d)
	end
	island.DescendantAdded:Connect(consider)
end

local function mix(a: any, b: any, k: number): any
	return if typeof(a) == "Color3" then a:Lerp(b, k) else a + (b - a) * k
end
local KEYS = { "tint", "haze", "decay", "water", "density", "hazeAmt", "glare", "sat", "contrast", "cover" }

function A.update(dt: number, cam: Camera)
	local pos = State.pos
	acc += dt
	-- région courante, avec inertie pour éviter le clignotement en bordure
	if acc > 0.2 then
		local id = Height.region(pos.X, pos.Z)
		if id ~= State.region then
			if id == candidate then
				regionT += acc
				if regionT > 1.2 then
					State.region = id
					if State.ready then
						State.emit("region", id)
					end
				end
			else
				candidate, regionT = id, 0
			end
		end
		acc = 0
	end
	local r = Regions[State.region]
	if not cur then
		cur = {}
		for _, k in KEYS do
			cur[k] = r[k]
		end
	end
	local k = 1 - math.exp(-dt * 0.9)
	for _, key in KEYS do
		cur[key] = mix(cur[key], r[key], k)
	end
	local h = Clock.hour()
	local on13, left = Clock.thirteenth()
	if on13 ~= was13 then
		was13 = on13
		if State.ready and on13 then
			State.emit("thirteenth")
			Audio.play("toll")
			Fx.shake(0.5)
		end
	end
	Lighting.ClockTime = h
	-- nuit : 0 le jour, 1 la nuit, transitions douces à l'aube et au crépuscule
	local night = math.clamp(if h > 12 then (h - 18.2) / 1.6 else (6.6 - h) / 1.6, 0, 1)
	local th = if on13 then math.min(1, math.min(110 - left, left) / 6) else 0
	local haze = cur.haze:Lerp(NIGHT_HAZE, night * 0.75):Lerp(TH_HAZE, th * 0.85)
	air.Color = haze
	air.Decay = cur.decay:Lerp(NIGHT_DECAY, night * 0.8):Lerp(TH_DECAY, th * 0.85)
	air.Density = cur.density + night * 0.04 + th * 0.06
	air.Haze = cur.hazeAmt + th
	air.Glare = cur.glare * (1 - night)
	air.Offset = 0.12
	Lighting.Brightness = 2.5 - night * 1.5 + th * 0.5
	Lighting.OutdoorAmbient = rgb(112, 110, 136):Lerp(rgb(62, 70, 112), night):Lerp(rgb(58, 122, 118), th)
	Lighting.Ambient = rgb(70, 70, 92):Lerp(rgb(46, 52, 84), night)
	Lighting.ExposureCompensation = 0.05 + night * 0.35
	Lighting.ColorShift_Top = haze
	local low = if State.dead then 1 else 0
	grade.TintColor = cur.tint:Lerp(rgb(190, 255, 240), th * 0.6)
	grade.Saturation += ((if State.dead then -0.85 else cur.sat) - grade.Saturation) * math.min(1, dt * 2.4)
	grade.Contrast = cur.contrast + low * 0.12
	bloom.Intensity = 0.5 + night * 0.35 + th * 0.3
	rays.Intensity = 0.09 * (1 - night)
	workspace.Terrain.WaterColor = cur.water:Lerp(rgb(14, 26, 46), night * 0.5):Lerp(rgb(20, 120, 110), th * 0.6)
	if clouds then
		clouds.Cover = cur.cover
		clouds.Color = haze:Lerp(rgb(255, 255, 255), 0.35)
	end
	-- météo
	weather.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 34)
	for id, e in motes do
		local want = if id == State.region then (if id == "givre" then 190 elseif id == "braise" then 60 else 42) else 0
		if on13 and id == "cite" then
			want = 120
		end
		e.Rate = e.Rate + (want - e.Rate) * math.min(1, dt * 1.6)
	end
	-- décor
	local t = os.clock()
	for i = #beams, 1, -1 do
		local b = beams[i]
		if b.p.Parent then
			local o = b.cf.Position
			local pivot = (b.cf * CFrame.new(-130, 0, 0)).Position
			b.p.CFrame = CFrame.new(pivot) * CFrame.Angles(0, t * 0.35, 0) * CFrame.new(-pivot) * b.cf
			local _ = o
		else
			table.remove(beams, i)
		end
	end
	for i = #scenery, 1, -1 do
		local s = scenery[i]
		if not s.p.Parent then
			table.remove(scenery, i)
		elseif s.k == "Core" and (s.cf.Position - pos).Magnitude < 160 then
			s.p.CFrame = s.cf * CFrame.new(math.sin(t * 1.7) * 0.25, math.sin(t * 2.3) * 0.2, 0)
		elseif s.k == "Heart" then
			s.p.Transparency = 0.2 + 0.2 * math.sin(t * 1.3)
		end
	end
	for i, p in gateParts do
		if p.Transparency < 1 then
			p.Transparency = 0.12 + 0.12 * math.sin(t * 1.6 + i)
		end
	end
end

return A
