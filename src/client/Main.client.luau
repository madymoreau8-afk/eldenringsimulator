--!nonstrict
-- Point d'entrée client : initialise les modules, attend l'île, puis orchestre une seule boucle d'image.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local LocalizationService = game:GetService("LocalizationService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Loc = require(Shared.Loc)
local Height = require(Shared.World.Height)

local Regions = require(Shared.Defs.Regions)
Loc.set(LocalizationService.RobloxLocaleId)

local State = require(script.Parent.Core.State)
local C = script.Parent.Controllers
local Audio = require(C.Audio)
local Fx = require(C.Fx)
local Input = require(C.Input)
local Camera = require(C.Camera)
local Foes = require(C.Foes)
local Shots = require(C.Projectiles)
local Player = require(C.Player)
local Others = require(C.Others)
local Ambience = require(C.Ambience)
local Skinner = require(C.Skinner)
local Kit = require(script.Parent.UI.Kit)
local Hud = require(script.Parent.UI.Hud)
local Menu = require(script.Parent.UI.Menu)
local Touch = require(script.Parent.UI.Touch)
local Interact = require(C.Interact)

local me = Players.LocalPlayer
local progress = 0
local boot = ReplicatedFirst:WaitForChild("Boot")

task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			StarterGui:SetCore("ResetButtonCallback", false)
		end)
		if ok then
			break
		end
		task.wait(1)
	end
end)

Height.init()
Audio.init()
Fx.init()
Input.init()
Hud.init()
Menu.init()
Touch.init()
Foes.init()
Others.init()
Player.init()
Ambience.init()
Interact.init()
Kit.sound = Audio.play
Kit.rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(Kit.rescale)

-- Messages d'état ---------------------------------------------------------------------------------------------------
Net.on("load", function(p: number)
	progress = p
	boot:SetAttribute("Progress", p)
end)
Net.on("vit", function(v)
	State.vit = v
end)
local function lang()
	local l = State.prof.settings.lang
	Loc.lang = if l == 1 then 1 elseif l == 2 then 2 else (if LocalizationService.RobloxLocaleId:sub(1, 2) == "fr" then 1 else 2)
	State.emit("prof")
end
State.on("lang", lang)
Net.on("init", function(prof)
	State.prof = prof
	State.stam = State.vit.maxStam
	Player.refresh()
	lang()
	Audio.volumes()
	State.ready = true
	State.emit("init")
	State.emit("prof")
	boot:SetAttribute("Done", true)
	local r = Regions[Height.region(State.pos.X, State.pos.Z)]
	State.region = Height.region(State.pos.X, State.pos.Z)
	-- arrivée : la caméra descend de la grande cloche vers le joueur
	Hud.cinema(true)
	Hud.black(false, 1.4)
	local p = State.pos
	local eye = p + Vector3.new(0, 26, 58)
	Camera.shot(CFrame.lookAt(p + Vector3.new(-70, 120, 150), Vector3.new(0, 190, 0)), CFrame.lookAt(eye, p + Vector3.new(0, 14, -80)), 5.5)
	Audio.play("toll")
	task.delay(5.4, function()
		Camera.endShot()
		Hud.cinema(false)
		Hud.banner(Loc.t(r.name), Loc.t(r.sub), r.accent, 4)
		if not prof.seen.intro then
			Net.fire("seen", "intro")
			local tips = {
				{ { "Ne fuis pas les coups : esquive au dernier instant pour gagner de la Résonance", "Don't run from blows: dodge at the last instant to gain Resonance" }, "dodge" },
				{ { "Lève ta garde juste avant l'éclat blanc pour parer", "Raise your guard right before the white glint to parry" }, "guard" },
				{ { "Appelle Brume, ta monture", "Call Brume, your mount" }, "mount" },
			}
			for i, tip in tips do
				task.delay(4 + (i - 1) * 6, function()
					if State.menu then
						return
					end
					Hud.toast(Loc.t(tip[1]) .. "   " .. Input.tag(tip[2] :: string))
				end)
			end
		end
	end)
end)
Net.on("prof", function(patch: { [string]: any })
	if not State.prof then
		return
	end
	local look = false
	for k, v in patch do
		if (k == "weapon" and v ~= State.prof.weapon) or (k == "armor" and v ~= State.prof.armor) or k == "charms" then
			look = true
		end
		State.prof[k] = v
	end
	if look then
		Player.refresh()
	end
	State.emit("prof")
end)
Net.on("dead", function()
	Player.die()
	State.emit("died")
	Shots.clear()
end)
Net.on("alive", function()
	Player.revive()
	State.emit("alive")
end)
Net.on("hurt", function(dmg: number, kind: string)
	if kind ~= "burn" and dmg > 0 and Player.actor then
		Fx.number(State.pos + Vector3.new(0, 2.4, 0), "-" .. dmg, Kit.c.bad, 0.9)
	end
end)
-- Combats de gardien en cours. L'annonce attend que le gardien soit réellement à l'écran, et la barre suit la distance.
local fights: { [string]: number } = {}
Net.on("bossstart", function(id: string, eid: number)
	fights[id] = eid
end)
local function endFight()
	State.boss = nil
	Audio.combat(0)
	State.emit("bossover")
end
Net.on("bossend", function(id: string)
	fights[id] = nil
	if State.boss and State.boss.id == id then
		endFight()
	end
end)
local function watchFights()
	local cur = State.boss
	if cur then
		local f = Foes.list[cur.eid]
		if not f or (f.pos - State.pos).Magnitude > 190 then
			endFight()
		end
		return
	end
	if State.dead then
		return
	end
	for id, eid in fights do
		local f = Foes.list[eid]
		if f and f.actor and (f.pos - State.pos).Magnitude < 130 then
			State.boss = { id = id, eid = eid }
			State.emit("bossintro", id, eid)
			Audio.combat(1)
			Audio.play("toll")
			Fx.shake(0.5)
			State.lock = State.lock or f
			return
		end
	end
end
Net.on("trial", function(kind: string, ...: any)
	State.trialOn = kind == "start" or kind == "wave"
	Hud.onTrial(kind, ...)
end)
State.on("thirteenth", function()
	Hud.banner(Loc.t({ "La Treizième Heure", "The Thirteenth Hour" }), Loc.t({ "Tout frappe plus fort. Tout rapporte double.", "Everything hits harder. Everything pays double." }), Kit.c.teal, 5)
end)

Net.client()

-- Attente de l'île et du corps -----------------------------------------------------------------------------------------------
local function attach(char: Model)
	Player.attach(char)
end
if me.Character then
	attach(me.Character)
end
me.CharacterAdded:Connect(attach)
task.spawn(function()
	Skinner.init() -- pendant que le serveur bâtit l'île
	while progress < 1 or not me.Character do
		task.wait(0.1)
	end
	workspace:WaitForChild("Island", 20)
	Camera.setWorld()
	Ambience.scan()
	-- laisse le sol se charger sous les pieds avant de rendre la main
	pcall(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
	end)
	Net.fire("ready")
end)

-- Boucle d'image -----------------------------------------------------------------------------------------------------------------
local cam = workspace.CurrentCamera
RunService:BindToRenderStep("Glasmorne", Enum.RenderPriority.Camera.Value, function(dt: number)
	dt = math.min(dt, 0.1)
	cam = workspace.CurrentCamera
	Input.update(dt)
	if State.ready then
		Player.update(dt)
		Foes.update(dt, cam)
		Shots.update(dt, Foes.list)
		Others.update(dt)
		watchFights()
		Camera.update(dt, cam)
		Interact.update(dt)
		Hud.update(dt, cam)
		Menu.update(dt)
		Touch.update()
	end
	Fx.update(dt)
	Ambience.update(dt, cam)
	Audio.update(dt)
	Kit.update(dt)
end)

