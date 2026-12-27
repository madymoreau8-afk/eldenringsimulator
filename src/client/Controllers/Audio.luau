--!strict
-- Son : uniquement des fichiers fournis avec Roblox, accordés, filtrés et superposés.
-- Pour utiliser tes propres sons, renseigne CUSTOM ci-dessous (id de l'asset) : ils remplacent les sons par défaut.
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Regions = require(Shared.Defs.Regions)
local Clock = require(Shared.Clock)
local State = require(script.Parent.Parent.Core.State)

local Audio = {}

local CUSTOM: { [string]: string } = {
	-- hit = "rbxassetid://123456789",
	-- music_lin = "rbxassetid://…",
}

local B = "rbxasset://sounds/"
type Def = { id: string, v: number, p: number, r: number?, low: number? }
-- v volume, p hauteur, r variation aléatoire de hauteur
local DEF: { [string]: { Def } } = {
	swing = { { id = "action_falling.ogg", v = 0.34, p = 2.6, r = 0.35 } },
	swingH = { { id = "action_falling.ogg", v = 0.5, p = 1.5, r = 0.2 } },
	hit = { { id = "action_jump_land.mp3", v = 0.85, p = 1.25, r = 0.2 }, { id = "action_footsteps_plastic.mp3", v = 0.6, p = 0.7, r = 0.1 } },
	hitH = { { id = "impact_explosion_03.mp3", v = 0.4, p = 2.1, r = 0.15 }, { id = "action_jump_land.mp3", v = 1, p = 0.8, r = 0.1 } },
	hurt = { { id = "action_jump_land.mp3", v = 1, p = 0.62, r = 0.08 } },
	block = { { id = "action_jump_land.mp3", v = 0.9, p = 1.8, r = 0.1 }, { id = "volume_slider.ogg", v = 0.6, p = 0.55, r = 0.06 } },
	parry = { { id = "volume_slider.ogg", v = 1, p = 1.5 }, { id = "volume_slider.ogg", v = 0.9, p = 2.24 }, { id = "impact_explosion_03.mp3", v = 0.25, p = 3 } },
	brk = { { id = "impact_explosion_03.mp3", v = 0.6, p = 1.4 }, { id = "volume_slider.ogg", v = 1, p = 0.4 } },
	crit = { { id = "impact_explosion_03.mp3", v = 0.75, p = 1.05 }, { id = "action_jump_land.mp3", v = 1, p = 0.55 } },
	dodge = { { id = "action_falling.ogg", v = 0.3, p = 1.9, r = 0.15 } },
	perfect = { { id = "volume_slider.ogg", v = 0.9, p = 2 }, { id = "action_falling.ogg", v = 0.4, p = 0.8 } },
	step = { { id = "action_footsteps_plastic.mp3", v = 0.16, p = 0.85, r = 0.2 } },
	jump = { { id = "action_jump.mp3", v = 0.35, p = 0.9 } },
	land = { { id = "action_jump_land.mp3", v = 0.4, p = 0.9 } },
	boom = { { id = "impact_explosion_03.mp3", v = 0.8, p = 0.8, r = 0.1 } },
	cast = { { id = "volume_slider.ogg", v = 0.7, p = 1.2 }, { id = "action_falling.ogg", v = 0.3, p = 1.1 } },
	note = { { id = "volume_slider.ogg", v = 0.5, p = 1.6, r = 0.3 } },
	drink = { { id = "impact_water.mp3", v = 0.4, p = 1.7 } },
	heal = { { id = "volume_slider.ogg", v = 0.6, p = 1.33 }, { id = "volume_slider.ogg", v = 0.5, p = 2 } },
	splash = { { id = "impact_water.mp3", v = 0.7, p = 1 } },
	echo = { { id = "volume_slider.ogg", v = 0.35, p = 2.4, r = 0.25 } },
	ui = { { id = "volume_slider.ogg", v = 0.22, p = 1.8 } },
	uiBack = { { id = "volume_slider.ogg", v = 0.22, p = 1.2 } },
	level = { { id = "volume_slider.ogg", v = 0.9, p = 1 }, { id = "volume_slider.ogg", v = 0.8, p = 1.5 }, { id = "volume_slider.ogg", v = 0.7, p = 2 } },
	forge = { { id = "volume_slider.ogg", v = 1, p = 0.75 }, { id = "action_jump_land.mp3", v = 0.8, p = 1.7 } },
	bell = { { id = "volume_slider.ogg", v = 1, p = 0.25 }, { id = "volume_slider.ogg", v = 0.7, p = 0.5 }, { id = "volume_slider.ogg", v = 0.4, p = 0.6 } },
	toll = { { id = "impact_explosion_03.mp3", v = 1, p = 0.42 }, { id = "volume_slider.ogg", v = 1, p = 0.2 }, { id = "volume_slider.ogg", v = 0.8, p = 0.4 } },
	roar = { { id = "impact_explosion_03.mp3", v = 0.6, p = 0.55 }, { id = "action_falling.ogg", v = 0.7, p = 0.45 } },
	growl = { { id = "action_falling.ogg", v = 0.4, p = 0.6, r = 0.1 } },
	loot = { { id = "volume_slider.ogg", v = 0.7, p = 1.78 }, { id = "volume_slider.ogg", v = 0.6, p = 2.66 } },
	die = { { id = "action_falling.ogg", v = 0.6, p = 0.7 }, { id = "volume_slider.ogg", v = 0.5, p = 0.8 } },
	glint = { { id = "volume_slider.ogg", v = 0.3, p = 3 } },
}

local sfx: SoundGroup, music: SoundGroup, wet: SoundGroup
local pool: { Sound } = {}
local cursor = 0
local lastPlay: { [string]: number } = {}
local folder: Folder

local function src(name: string, d: Def): string
	return CUSTOM[name] or (B .. d.id)
end

-- pos : son 3D ; sinon son d'interface
function Audio.play(name: string, pos: Vector3?, vol: number?, pitch: number?)
	local defs = DEF[name]
	if not defs or not sfx then
		return
	end
	local now = os.clock()
	if now - (lastPlay[name] or 0) < 0.035 then
		return
	end
	lastPlay[name] = now
	local k = vol or 1
	if pos then
		-- atténuation calculée ici : pas besoin de Parts émettrices
		local d = (pos - workspace.CurrentCamera.CFrame.Position).Magnitude
		k *= math.clamp(1 - (d - 24) / 170, 0, 1) ^ 1.7
		if k < 0.02 then
			return
		end
	end
	for _, d in defs do
		cursor = cursor % #pool + 1
		local s = pool[cursor]
		s:Stop()
		s.SoundId = src(name, d)
		s.Volume = d.v * k
		s.PlaybackSpeed = d.p * (pitch or 1) * (1 + (math.random() * 2 - 1) * (d.r or 0))
		s.TimePosition = 0
		s.SoundGroup = if name == "bell" or name == "toll" or name == "parry" or name == "perfect" or name == "level" then wet else sfx
		s:Play()
	end
end

-- Musique générative : une cloche accordée joue la gamme de la région, plus dense en combat.
local voices: { Sound } = {}
local vCursor = 0
local nextNote, step = 0, 0
local rng = Random.new()
local drone: Sound
local intensity = 0

local function tone(semi: number, vol: number)
	vCursor = vCursor % #voices + 1
	local s = voices[vCursor]
	s:Stop()
	s.PlaybackSpeed = 2 ^ (semi / 12)
	s.Volume = vol
	s.TimePosition = 0
	s:Play()
end

function Audio.volumes()
	local st = State.prof and State.prof.settings
	sfx.Volume = if st then st.sfx else 0.9
	wet.Volume = if st then st.sfx else 0.9
	music.Volume = if st then st.music else 0.6
end

function Audio.init()
	folder = Instance.new("Folder")
	folder.Name = "Audio"
	folder.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function group(name: string): SoundGroup
		local g = Instance.new("SoundGroup")
		g.Name = name
		g.Parent = SoundService
		return g
	end
	sfx, music, wet = group("Sfx"), group("Music"), group("Wet")
	for g, k in { [music] = 1, [wet] = 0.6 } :: { [SoundGroup]: number } do
		local r = Instance.new("ReverbSoundEffect")
		r.DecayTime, r.Density, r.Diffusion, r.DryLevel, r.WetLevel = 7 * k + 1, 1, 1, -3, 2
		r.Parent = g
		local e = Instance.new("EchoSoundEffect")
		e.Delay, e.Feedback, e.DryLevel, e.WetLevel = 0.42, 0.42 * k, 0, -11
		e.Parent = g
	end
	local eq = Instance.new("EqualizerSoundEffect")
	eq.HighGain, eq.MidGain, eq.LowGain = -9, 0, 3
	eq.Parent = music
	for _ = 1, 28 do
		local s = Instance.new("Sound")
		s.Parent = folder
		table.insert(pool, s)
	end
	for _ = 1, 10 do
		local s = Instance.new("Sound")
		s.SoundId = CUSTOM.tone or (B .. "volume_slider.ogg")
		s.SoundGroup = music
		s.Parent = folder
		table.insert(voices, s)
	end
	drone = Instance.new("Sound")
	drone.SoundId = CUSTOM.wind or (B .. "action_falling.ogg")
	drone.Looped = true
	drone.PlaybackSpeed = 0.35
	drone.Volume = 0.1
	drone.SoundGroup = music
	drone.Parent = folder
	drone:Play()
	Audio.volumes()
end

function Audio.combat(n: number)
	intensity = math.max(intensity, n)
end

function Audio.update(dt: number)
	intensity = math.max(0, intensity - dt * 0.12)
	local now = os.clock()
	drone.Volume = 0.07 + 0.05 * math.sin(now * 0.13) + intensity * 0.05
	if now < nextNote then
		return
	end
	local reg = Regions[State.region] or Regions.lin
	local boss = State.boss ~= nil
	local thirteen = Clock.thirteenth()
	local beat = reg.tempo / 4 / (1 + intensity * (if boss then 2.6 else 1.4))
	nextNote = now + beat
	step += 1
	local scale = reg.scale
	local root = reg.root - 12 + (if thirteen then -1 else 0)
	local bar = step % 16
	local calm = intensity < 0.15
	-- basse sur les temps forts
	if bar % 8 == 0 or (boss and bar % 4 == 0) then
		tone(root - 12 + scale[if bar == 8 then 4 else 1], 0.5 + intensity * 0.3)
	end
	-- mélodie : marche aléatoire qui revient à la fondamentale
	local dens = if calm then 0.3 else 0.42 + intensity * 0.3
	if bar == 0 or rng:NextNumber() < dens then
		local deg = rng:NextInteger(1, #scale)
		if bar % 4 == 0 then
			deg = if rng:NextNumber() < 0.6 then 1 else 3
		end
		tone(root + scale[deg] + (if rng:NextNumber() < 0.3 then 12 else 0), 0.26 + intensity * 0.12)
	end
end

return Audio
