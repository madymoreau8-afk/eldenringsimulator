--!strict
-- Autres joueurs : même marionnette, pilotée par leur corps physique répliqué.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Weapons = require(Shared.Defs.Weapons)
local Items = require(Shared.Defs.Items)
local Skills = require(Shared.Defs.Skills)
local P = require(Shared.Rig.Palette)
local Core = script.Parent.Parent.Core
local State = require(Core.State)
local Actor = require(Core.Actor)
local Fx = require(script.Parent.Fx)
local Audio = require(script.Parent.Audio)
local Shots = require(script.Parent.Projectiles)

local O = {}
type Other = { id: number, look: any, actor: Actor.Actor?, mount: Actor.Actor?, last: Vector3, tag: BillboardGui? }
local list: { [number]: Other } = {}
State.others = list
local me = Players.LocalPlayer

local function drop(o: Other)
	if o.actor then
		Actor.destroy(o.actor)
		o.actor = nil
	end
	if o.mount then
		Actor.destroy(o.mount)
		o.mount = nil
	end
	if o.tag then
		o.tag:Destroy()
		o.tag = nil
	end
end

local function rootOf(id: number): BasePart?
	local p = Players:GetPlayerByUserId(id)
	local c = p and p.Character
	return if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function build(o: Other)
	local l = o.look
	local armor = Items.armors[l.armor] or Items.armors.battant
	local a = Actor.new({ look = armor.look, weapon = l.weapon, stance = Weapons[l.weapon].cls, name = "Ally" })
	o.actor = a
	if l.mounted then
		o.mount = Actor.new({ look = { fur = Color3.fromRGB(92, 116, 132), mane = Color3.fromRGB(196, 236, 236), glow = P.teal, core = true, saddle = true }, beast = true, scale = 1.36, name = "Brume" })
		Actor.play(a, "ride", 1)
	end
	if l.dead then
		Actor.play(a, "death")
	end
	local plr = Players:GetPlayerByUserId(o.id)
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(200, 26)
	g.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
	g.AlwaysOnTop = true
	g.MaxDistance = 140
	g.Adornee = a.rig.parts[1]
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.JosefinSans
	t.TextSize = 17
	t.TextColor3 = P.teal
	t.TextStrokeTransparency = 0.5
	t.Text = if plr then plr.DisplayName else ""
	t.Parent = g
	g.Parent = me:FindFirstChild("PlayerGui")
	o.tag = g
end

function O.init()
	Net.on("look", function(l: any)
		if l.id == me.UserId then
			return
		end
		local o = list[l.id]
		if not o then
			o = { id = l.id, look = l, actor = nil, mount = nil, last = Vector3.zero, tag = nil }
			list[l.id] = o
		else
			drop(o)
			o.look = l
		end
	end)
	Net.on("bye", function(id: number)
		local o = list[id]
		if o then
			drop(o)
			list[id] = nil
		end
	end)
	Net.on("act", function(id: number, clip: string, chant: string?, kind: string)
		local o = list[id]
		local a = o and o.actor
		if not a then
			return
		end
		Actor.play(a, clip)
		Audio.play("swing", a.pos)
		local s = if chant then Skills[chant] elseif kind == "skill" then Skills[Weapons[o.look.weapon].skill] else nil
		if s and s.proj then
			task.delay(s.proj.at, function()
				if o.actor == a then
					local d = Vector3.new(-math.sin(a.yaw), 0.05, -math.cos(a.yaw))
					for i = 1, s.proj.n do
						local sp = if s.proj.n > 1 then math.rad(s.proj.spread) * ((i - 1) / (s.proj.n - 1) - 0.5) else 0
						Shots.fire({ kind = s.proj.kind, pos = Actor.tip(a), dir = CFrame.Angles(0, sp, 0) * d, speed = s.proj.speed, life = s.proj.life, r = 1, target = nil, owner = "ally", id = i })
					end
				end
			end)
		elseif kind == "toll" then
			task.delay(0.72, function()
				Fx.slam(a.pos, 34, P.teal)
				Audio.play("toll", a.pos)
			end)
		end
	end)
	Net.on("emote", function(id: number, clip: string)
		local o = list[id]
		local a = o and o.actor
		if not a then
			return
		end
		if clip == "guard" then
			a.guardOn = true
		elseif clip == "unguard" then
			a.guardOn = false
		elseif clip == "unrest" then
			Actor.stop(a, 0.3)
		else
			Actor.play(a, clip, 1, nil, clip == "drink")
		end
	end)
end

function O.update(dt: number)
	for id, o in list do
		local r = rootOf(id)
		if not r then
			drop(o)
			continue
		end
		local cf = r.CFrame
		local d = (cf.Position - State.pos).Magnitude
		if d > 320 then
			drop(o)
			continue
		end
		if not o.actor then
			build(o)
			o.last = cf.Position
		end
		local a = o.actor :: Actor.Actor
		local target = cf.Position - Vector3.new(0, 3, 0)
		a.pos = if (target - a.pos).Magnitude > 30 then target else a.pos:Lerp(target, 1 - math.exp(-dt * 18))
		local _, y = cf:ToOrientation()
		a.yaw += ((y - a.yaw + math.pi) % (2 * math.pi) - math.pi) * math.min(1, dt * 14)
		local v = r.AssemblyLinearVelocity
		a.speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if a.speed > 1 then
			local rel = cf:VectorToObjectSpace(v).Unit
			a.fwd, a.side = -rel.Z, rel.X
		end
		a.air = if math.abs(v.Y) > 14 then 1 else 0
		local m = o.mount
		if m then
			m.pos, m.yaw, m.speed = a.pos, a.yaw, a.speed
			Actor.update(m, dt)
			a.height = m.skel.rootH * m.scale - 1.5
			a.speed = 0
			if not a.act then
				Actor.play(a, "ride", 1)
			end
		end
		Actor.update(a, dt)
	end
end

return O
