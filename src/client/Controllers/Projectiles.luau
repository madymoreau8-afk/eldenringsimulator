--!strict
--!native
-- Projectiles simulés localement. Chaque client ne juge que ce qui le concerne : ses tirs, et ce qui le touche.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local P = require(Shared.Rig.Palette)
local Height = require(Shared.World.Height)
local State = require(script.Parent.Parent.Core.State)
local Fx = require(script.Parent.Fx)
local Audio = require(script.Parent.Audio)

local M = {}
type Shot = {
	kind: string, pos: Vector3, vel: Vector3, life: number, r: number, homing: number, target: any, owner: string,
	id: number, hits: { [any]: boolean }, pierce: boolean, part: BasePart, trail: Trail, delay: number, onHit: ((any, number) -> ())?, spin: number,
}
local shots: { Shot } = {}
local pool: { [string]: { { p: BasePart, t: Trail } } } = {}
M.shots = shots

local STYLE: { [string]: { size: Vector3, color: Color3, shape: Enum.PartType?, life: number } } = {
	bolt = { size = Vector3.new(0.18, 0.18, 2.6), color = Color3.fromRGB(255, 214, 170), life = 0.12 },
	note = { size = Vector3.new(1.1, 1.1, 1.1), color = P.violet, shape = Enum.PartType.Ball, life = 0.3 },
	pnote = { size = Vector3.new(1, 1, 1), color = P.teal, shape = Enum.PartType.Ball, life = 0.3 },
	ink = { size = Vector3.new(0.9, 0.5, 2.2), color = Color3.fromRGB(126, 84, 230), life = 0.24 },
	wave = { size = Vector3.new(9, 3.4, 0.7), color = P.teal, life = 0.18 },
	fire = { size = Vector3.new(1.5, 1.5, 1.5), color = P.ember, shape = Enum.PartType.Ball, life = 0.3 },
	ice = { size = Vector3.new(0.6, 0.6, 2.4), color = P.frost, life = 0.2 },
}

local function take(kind: string): { p: BasePart, t: Trail }
	local s = STYLE[kind] or STYLE.note
	local list = pool[kind]
	if not list then
		list = {}
		pool[kind] = list
	end
	local o = table.remove(list)
	if o then
		o.t.Enabled = true
		return o
	end
	local p = Fx.ghost(s.size, s.shape)
	p.Color = s.color
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	local w = math.max(s.size.X, s.size.Y) * 0.45
	a.Position, b.Position = Vector3.new(-w, 0, 0), Vector3.new(w, 0, 0)
	a.Parent, b.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a, b
	t.Color = ColorSequence.new(s.color)
	t.Lifetime = s.life
	t.LightEmission = 1
	t.FaceCamera = true
	t.Transparency = NumberSequence.new(0.25, 1)
	t.WidthScale = NumberSequence.new(1, 0.1)
	t.Parent = p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = s.color, 13, 1.6, false
	l.Parent = p
	return { p = p, t = t }
end

local function free(s: Shot)
	s.part.Transparency = 1
	s.trail.Enabled = false
	s.part.CFrame = CFrame.new(0, -300, 0)
	table.insert(pool[s.kind], { p = s.part, t = s.trail })
end

-- owner : "me" | "ally" | "foe"
function M.fire(o: { kind: string, pos: Vector3, dir: Vector3, speed: number, life: number, r: number, homing: number?, target: any, owner: string, id: number, delay: number?, pierce: boolean?, onHit: ((any, number) -> ())? })
	local kind = if o.kind == "note" and o.owner ~= "foe" then "pnote" else o.kind
	local v = take(kind)
	table.insert(shots, {
		kind = kind, pos = o.pos, vel = o.dir.Unit * o.speed, life = o.life, r = o.r, homing = o.homing or 0, target = o.target, owner = o.owner,
		id = o.id, hits = {}, pierce = o.pierce == true, part = v.p, trail = v.t, delay = o.delay or 0, onHit = o.onHit, spin = 0,
	})
end

function M.update(dt: number, foes: { [number]: any })
	for i = #shots, 1, -1 do
		local s = shots[i]
		if s.delay > 0 then
			s.delay -= dt
			if s.delay <= 0 then
				Audio.play("note", s.pos, 0.6)
			end
			continue
		end
		s.life -= dt
		local tp: Vector3? = nil
		if s.owner == "foe" then
			local tg = s.target
			tp = if tg == "me" then State.pos elseif tg and tg.pos then tg.pos else nil
		elseif s.target and s.target.actor and not s.target.dead then
			tp = s.target.actor.pos + Vector3.new(0, s.target.def.h * 0.5, 0)
		end
		if s.homing > 0 and tp then
			local want = (tp - s.pos)
			if want.Magnitude > 0.1 then
				local sp = s.vel.Magnitude
				local dir = s.vel.Unit:Lerp(want.Unit, math.min(1, s.homing * dt))
				s.vel = (if dir.Magnitude > 0.01 then dir.Unit else want.Unit) * sp
			end
		end
		s.pos += s.vel * dt
		local dead = s.life <= 0
		local g = Height.at(s.pos.X, s.pos.Z)
		if s.kind == "wave" then
			s.pos = Vector3.new(s.pos.X, g + 1.6, s.pos.Z)
		elseif s.pos.Y < g then
			dead = true
			Fx.burst("dust", s.pos, 0.5)
		end
		if s.owner == "foe" then
			if s.target == "me" or (State.pos - s.pos).Magnitude < 12 then
				local d = State.pos - s.pos
				if not s.hits.me and Vector3.new(d.X, d.Y * 0.55, d.Z).Magnitude < s.r + 1.3 then
					s.hits.me = true
					if s.onHit then
						s.onHit("me", s.id)
					end
					dead = true
				end
			end
		elseif s.owner == "me" then
			for id, f in foes do
				if f.actor and not f.dead and not s.hits[id] then
					local c = f.actor.pos + Vector3.new(0, f.def.h * 0.45, 0)
					local d = c - s.pos
					if Vector3.new(d.X, 0, d.Z).Magnitude < s.r + f.def.r and math.abs(d.Y) < f.def.h * 0.6 + s.r then
						s.hits[id] = true
						if s.onHit then
							s.onHit(f, s.id)
						end
						if not s.pierce then
							dead = true
							break
						end
					end
				end
			end
		end
		if dead then
			if s.life > 0 then
				Fx.burst("cast", s.pos, 0.6)
			end
			free(s)
			table.remove(shots, i)
		else
			s.spin += dt * 9
			s.part.Transparency = if s.kind == "wave" then 0.45 else 0.05
			s.part.CFrame = CFrame.lookAt(s.pos, s.pos + s.vel) * CFrame.Angles(0, 0, if s.kind == "wave" then 0 else s.spin)
		end
	end
end

function M.clear()
	for i = #shots, 1, -1 do
		if shots[i].delay <= 0 then
			free(shots[i])
		else
			table.insert(pool[shots[i].kind], { p = shots[i].part, t = shots[i].trail })
		end
		table.remove(shots, i)
	end
end

return M
