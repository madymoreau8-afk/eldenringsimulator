--!strict
-- Génère l'île (ou réutilise une île « cuite » dans Studio), règle la lumière, gère les Épreuves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Build = require(Shared.World.Build)
local TerrainGen = require(Shared.World.TerrainGen)
local Height = require(Shared.World.Height)
local Layout = require(Shared.World.Layout)
local Sessions = require(script.Parent.Sessions)
local Enemies = require(script.Parent.Enemies)
local Progress = require(script.Parent.Progress)

local World = {}
World.ready = false
World.progress = 0

function World.lighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Realistic;
		(Lighting :: any).PrioritizeLightingQuality = true
	end)
	local function get(class: string, name: string): any
		local i = Lighting:FindFirstChild(name)
		if not i then
			i = Instance.new(class)
			i.Name = name
			i.Parent = Lighting
		end
		return i
	end
	local a = get("Atmosphere", "Air")
	a.Density, a.Offset, a.Haze, a.Glare = 0.3, 0.1, 1.7, 0.3
	a.Color, a.Decay = Color3.fromRGB(236, 170, 150), Color3.fromRGB(98, 104, 160)
	local b = get("BloomEffect", "Bloom")
	b.Intensity, b.Size, b.Threshold = 0.55, 26, 1.15
	local c = get("ColorCorrectionEffect", "Grade")
	c.Contrast, c.Saturation = 0.1, 0.06
	local r = get("SunRaysEffect", "Rays")
	r.Intensity, r.Spread = 0.09, 0.7
	local d = get("DepthOfFieldEffect", "Depth")
	d.FarIntensity, d.FocusDistance, d.InFocusRadius, d.NearIntensity = 0.12, 60, 90, 0
	local terrain = workspace.Terrain
	pcall(function()
		(terrain :: any).Decoration = true;
		(terrain :: any).GrassLength = 0.42
	end)
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover, clouds.Density, clouds.Color = 0.58, 0.62, Color3.fromRGB(236, 208, 204)
	clouds.Parent = terrain
end

function World.generate(yielding: boolean)
	Height.init()
	World.lighting()
	local baked = workspace:FindFirstChild("Island")
	if not baked or baked:GetAttribute("Baked") ~= true then
		if baked then
			baked:Destroy()
		end
		local root = Instance.new("Folder")
		root.Name = "Island"
		root.Parent = workspace
		Build.all(root, 900, if yielding then function()
			task.wait()
		end else nil)
		TerrainGen.run(workspace.Terrain, function(p: number)
			World.progress = p
		end)
		baked = root
	end
	Enemies.setWorld({ workspace.Terrain, baked :: Instance })
	World.progress = 1
	World.ready = true
end

-- Épreuves du Glas ---------------------------------------------------------------------------------------------
type Trial = { def: any, on: boolean, wave: number, alive: number, start: number, players: { [Sessions.Session]: boolean }, empty: number }
local trials: { [string]: Trial } = {}
for _, t in Layout.trials do
	trials[t.id] = { def = t, on = false, wave = 0, alive = 0, start = 0, players = {}, empty = 0 }
end

local function tell(t: Trial, name: string, ...: any)
	for s in t.players do
		if Sessions.all[s.plr] == s then
			Net.to(s.plr, name, ...)
		end
	end
end
local function inside(t: Trial, s: Sessions.Session, extra: number): boolean
	local p = Sessions.pos(s)
	return p ~= nil and (p.X - t.def.x) ^ 2 + (p.Z - t.def.z) ^ 2 < (t.def.r + extra) ^ 2
end

local function clear(t: Trial)
	t.on = false
	for _, e in Enemies.list do
		if e.temp and e.temp.trial == t then
			Enemies.remove(e)
		end
	end
end

local function wave(t: Trial)
	t.wave += 1
	local w = t.def.waves[t.wave]
	if not w then
		clear(t)
		local secs = os.clock() - t.start
		for s in t.players do
			if Sessions.all[s.plr] == s and not s.dead then
				local rec = s.data.trials[t.def.id]
				local first = rec == nil
				local best = if rec then math.min(rec, secs) else secs
				s.data.trials[t.def.id] = math.floor(best * 10) / 10
				Sessions.patch(s, "trials")
				Net.to(s.plr, "trial", "win", t.def.id, secs, best, first)
				Sessions.addEchoes(s, t.def.reward * (if first then 2 else 1))
				Progress.give(s, "mat", if t.def.region == "lin" then "eclat" else "lingot", 3)
				if first then
					Progress.give(s, "mat", "larme", 1)
				end
				Progress.event(s, "trial")
			end
		end
		return
	end
	local n = w[2]
	local count = 0
	for _ in t.players do
		count += 1
	end
	n += math.max(0, count - 1)
	t.alive = n
	tell(t, "trial", "wave", t.def.id, t.wave, #t.def.waves)
	for i = 1, n do
		local a = i / n * 2 * math.pi + t.wave
		local x, z = t.def.x + math.cos(a) * (t.def.r - 6), t.def.z + math.sin(a) * (t.def.r - 6)
		local e = Enemies.spawn(w[1], Vector3.new(x, Height.at(x, z) + 1, z), {
			temp = {
				trial = t,
				onDeath = function()
					t.alive -= 1
					if t.alive <= 0 and t.on then
						task.delay(1.4, function()
							if t.on then
								wave(t)
							end
						end)
					end
				end,
			},
		})
		for s in t.players do
			e.target = s
			break
		end
		e.state = "chase"
		e.pause = 1.2 + i * 0.3
	end
end

function World.trial(s: Sessions.Session, id: any)
	local t: Trial? = if type(id) == "string" then trials[id] else nil
	if not t or t.on or s.dead or not inside(t, s, 0) then
		return
	end
	t.on, t.wave, t.start, t.empty, t.players = true, 0, os.clock(), 0, {}
	for _, o in Sessions.all do
		if inside(t, o, 4) and not o.dead then
			t.players[o] = true
		end
	end
	tell(t, "trial", "start", t.def.id)
	task.delay(1.5, function()
		if t.on then
			wave(t)
		end
	end)
end

function World.tick(dt: number)
	for _, t in trials do
		if t.on then
			local any = false
			for s in t.players do
				if Sessions.all[s.plr] == s and not s.dead and inside(t, s, 16) then
					any = true
				end
			end
			t.empty = if any then 0 else t.empty + dt
			if t.empty > 3 then
				tell(t, "trial", "fail", t.def.id)
				clear(t)
			end
		end
	end
end

return World
