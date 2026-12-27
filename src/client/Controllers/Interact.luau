--!strict
-- Tout ce qui se touche : carillons, personnages, coffres, épreuves, Échos perdus.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Loc = require(Shared.Loc)
local Layout = require(Shared.World.Layout)
local Height = require(Shared.World.Height)
local Quests = require(Shared.Defs.Quests)
local P = require(Shared.Rig.Palette)
local Core = script.Parent.Parent.Core
local State = require(Core.State)
local Actor = require(Core.Actor)
local Controllers = script.Parent
local Fx = require(Controllers.Fx)
local Audio = require(Controllers.Audio)
local Input = require(Controllers.Input)
local Player = require(Controllers.Player)
local Hud = require(script.Parent.Parent.UI.Hud)
local Menu = require(script.Parent.Parent.UI.Menu)

local I = {}
local V3, CF = Vector3.new, CFrame.new
local t = Loc.t
type Spot = { kind: string, id: string, x: number, z: number, r: number, text: any, data: any }
local spots: { Spot } = {}
local npcs: { { actor: Actor.Actor, x: number, z: number, yaw: number } } = {}
local near: Spot? = nil
local echo: BasePart, echoL: PointLight
local lids: { [string]: { t: number, dir: number } } = {}
local shown: { [string]: boolean } = {}
local acc = 0

local function chestModel(id: string): Model?
	local island = workspace:FindFirstChild("Island")
	return if island then island:FindFirstChild("Chest_" .. id) :: Model? else nil
end
local function applyLid(id: string, k: number)
	local m = chestModel(id)
	local lid = m and m:FindFirstChild("Lid") :: Model?
	if not lid or not lid.PrimaryPart then
		return
	end
	local base = lid:GetAttribute("Base")
	if typeof(base) ~= "CFrame" then
		base = lid.PrimaryPart.CFrame
		lid:SetAttribute("Base", base)
	end
	lid:PivotTo((base :: CFrame) * CFrame.Angles(math.rad(105) * k, 0, 0))
	local lock = lid:FindFirstChild("Lock") :: BasePart?
	if lock then
		lock.Transparency = if k > 0 then 1 else 0
	end
end

function I.init()
	for _, s in Layout.shrines do
		table.insert(spots, { kind = "shrine", id = s.id, x = s.x, z = s.z, r = 12, text = { "Se reposer", "Rest" }, data = s })
	end
	for _, c in Layout.chests do
		table.insert(spots, { kind = "chest", id = c.id, x = c.x, z = c.z, r = 8, text = { "Ouvrir", "Open" }, data = c })
	end
	for _, tr in Layout.trials do
		table.insert(spots, { kind = "trial", id = tr.id, x = tr.x, z = tr.z, r = 11, text = { "Sonner l'Épreuve", "Ring the Trial" }, data = tr })
	end
	for _, n in Layout.npcs do
		local d = Quests.npc[n.id]
		table.insert(spots, { kind = "npc", id = n.id, x = n.x, z = n.z, r = 9, text = { "Parler à " .. d.name[1], "Talk to " .. d.name[2] }, data = n })
		local a = Actor.new({ look = d.look, name = n.id, weapon = if n.id == "brann" then "battant" elseif n.id == "ysolde" then "chantre" else nil, stance = if n.id == "brann" then "hammer" elseif n.id == "ysolde" then "staff" else "none" })
		a.yaw = math.rad(n.yaw)
		a.pos = V3(n.x, Height.at(n.x, n.z), n.z)
		table.insert(npcs, { actor = a, x = n.x, z = n.z, yaw = a.yaw })
	end
	echo = Fx.ghost(V3(1.3, 1.3, 1.3), Enum.PartType.Ball)
	echo.Color = P.coral
	echoL = Instance.new("PointLight")
	echoL.Color, echoL.Range, echoL.Brightness, echoL.Enabled = P.coral, 22, 3, false
	echoL.Parent = echo
	local em = Instance.new("ParticleEmitter")
	em.Name = "Halo"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(P.coral)
	em.LightEmission = 1
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	em.Lifetime = NumberRange.new(0.8, 1.6)
	em.Speed = NumberRange.new(2, 5)
	em.Acceleration = V3(0, 5, 0)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Rate = 16
	em.Enabled = false
	em.Parent = echo

	State.on("press", function(a)
		if a == "interact" and near and not State.menu and State.ready and not State.dead and (State.mode == "free" or State.resting) then
			I.use(near :: Spot)
		end
	end)
	Net.on("rested", function(id: string, first: boolean)
		for _, s in Layout.shrines do
			if s.id == id then
				local p = V3(s.x, Height.at(s.x, s.z), s.z)
				Fx.ring(p, 3, 44, 1.1, P.teal, 1.6)
				Fx.burst("heal", State.pos, 1.5)
				Fx.light(p + V3(0, 6, 0), P.teal, 50, 5, 1.2)
				Audio.play("bell")
				if first then
					Hud.big(t({ "CARILLON ÉVEILLÉ", "CHIME AWAKENED" }), t(s.name), P.teal, 2.4)
				end
				task.delay(if first then 2.2 else 0.7, function()
					if State.resting and not State.menu then
						Menu.shrine(t(s.name))
					end
				end)
			end
		end
	end)
	Net.on("lost", function(l)
		State.prof.lost = l
	end)
end

function I.use(s: Spot)
	if State.mounted and s.kind ~= "trial" then
		Player.setMounted(false)
	end
	if s.kind == "shrine" then
		Player.rest(true)
		Net.fire("rest", s.id)
	elseif s.kind == "chest" then
		local p = V3(s.x, Height.at(s.x, s.z) + 2, s.z)
		lids[s.id] = { t = 0, dir = 1 }
		Audio.play("forge", p, 0.8, 0.7)
		task.delay(0.35, function()
			Fx.burst("heal", p, 1.4)
			Fx.light(p, P.teal, 26, 5, 0.9)
			Net.fire("chest", s.id)
		end)
	elseif s.kind == "trial" then
		Net.fire("trial", s.id)
	elseif s.kind == "npc" then
		Menu.npc(s.id)
	elseif s.kind == "lost" then
		Net.fire("lostget")
		Fx.burst("death", echo.Position, 1.6)
		Audio.play("level")
	end
end

function I.update(dt: number)
	local pos = State.pos
	acc += dt
	-- PNJ : respirent et te suivent du regard
	for _, n in npcs do
		local d = V3(pos.X - n.x, 0, pos.Z - n.z)
		if d.Magnitude < 150 then
			local want = if d.Magnitude < 16 then math.atan2(-d.X, -d.Z) else n.yaw
			n.actor.yaw += ((want - n.actor.yaw + math.pi) % (2 * math.pi) - math.pi) * math.min(1, dt * 3)
			Actor.update(n.actor, dt)
		end
	end
	for id, l in lids do
		l.t = math.min(1, l.t + dt * 2.2)
		local k = l.t
		applyLid(id, 1 + 2.4 * (k - 1) ^ 3 + 1.4 * (k - 1) ^ 2)
		if l.t >= 1 then
			lids[id] = nil
			shown[id] = true
		end
	end
	local lost = State.prof and State.prof.lost
	if lost then
		echo.Transparency = 0.1
		echo.CFrame = CF(lost.x, lost.y + 3 + math.sin(os.clock() * 2) * 0.4, lost.z)
		echoL.Enabled = true;
		(echo:FindFirstChild("Halo") :: ParticleEmitter).Enabled = true
	elseif echoL.Enabled then
		echo.Transparency = 1
		echoL.Enabled = false;
		(echo:FindFirstChild("Halo") :: ParticleEmitter).Enabled = false
	end
	if acc < 0.1 then
		return
	end
	acc = 0
	local best: Spot?, bd = nil, 1e9
	local prof = State.prof
	for _, s in spots do
		local d = math.sqrt((s.x - pos.X) ^ 2 + (s.z - pos.Z) ^ 2)
		if s.kind == "chest" then
			local open = prof.chests[s.id] == true
			-- synchronise l'état visuel des coffres chargés à l'écran
			if d < 260 and not lids[s.id] and (shown[s.id] or false) ~= open and chestModel(s.id) then
				shown[s.id] = open
				applyLid(s.id, if open then 1 else 0)
			end
			if open then
				continue
			end
		end
		if d < s.r and d < bd then
			best, bd = s, d
		end
	end
	if lost and (V3(lost.x, lost.y + 3, lost.z) - pos).Magnitude < 11 then
		best = { kind = "lost", id = "lost", x = lost.x, z = lost.z, r = 11, text = { "Reprendre tes Échos", "Recover your Echoes" }, data = nil }
	end
	if State.trialOn and best and best.kind == "trial" then
		best = nil
	end
	near = best
	State.near = best
	Hud.prompt(if best and not State.menu and not State.dead and not State.resting then ("[%s]   %s"):format(Input.label("interact"), t(best.text)) else nil)
end

return I
