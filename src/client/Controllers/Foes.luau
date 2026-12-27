--!strict
--!native
-- Ennemis côté client : interpolation, télégraphes, et jugement des coups qui VISENT le joueur local.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Loc = require(Shared.Loc)
local Defs = require(Shared.Defs.Enemies)
local Clips = require(Shared.Anim.Clips)
local Timing = require(Shared.Combat.Timing)
local Formula = require(Shared.Combat.Formula)
local Height = require(Shared.World.Height)
local P = require(Shared.Rig.Palette)
local Core = script.Parent.Parent.Core
local State = require(Core.State)
local Actor = require(Core.Actor)
local Fx = require(script.Parent.Fx)
local Audio = require(script.Parent.Audio)
local Shots = require(script.Parent.Projectiles)

export type Foe = {
	id: number, kind: string, def: any, actor: Actor.Actor?, pos: Vector3, yaw: number, hp: number, stance: number, dead: boolean, elite: boolean, p2: boolean, boss: string?,
	buf: { { t: number, p: Vector3, y: number } }, state: number, atk: any, chill: number, seen: number, broken: number, bar: any, deadT: number, vel: number, hpShown: number, barT: number, step: number,
}
local Foes = {}
local list: { [number]: Foe } = {}
Foes.list = list
local me = Players.LocalPlayer
local folder: Folder
local V3 = Vector3.new

-- Le contrôleur du joueur branche ici sa réaction : (foe, atk, numéro, infos) -> résultat
Foes.onStrike = nil :: ((Foe, any, number, any) -> string)?

local function angDelta(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

-- Barres de vie flottantes ----------------------------------------------------------------------------------------
local bars: { any } = {}
local function takeBar(): any
	local b = table.remove(bars)
	if b then
		return b
	end
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.new(5.4, 0, 0.42, 0)
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.MaxDistance = 130
	g.ResetOnSpawn = false
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 16, 26)
	bg.BackgroundTransparency = 0.25
	bg.BorderSizePixel = 0
	bg.Parent = g
	local function fill(c: Color3, y: number, h: number): Frame
		local f = Instance.new("Frame")
		f.Position = UDim2.fromScale(0, y)
		f.Size = UDim2.fromScale(1, h)
		f.BackgroundColor3 = c
		f.BorderSizePixel = 0
		f.Parent = bg
		return f
	end
	local lag = fill(Color3.fromRGB(238, 206, 140), 0, 0.72)
	local hp = fill(Color3.fromRGB(206, 62, 66), 0, 0.72)
	local st = fill(P.teal, 0.78, 0.22)
	return { g = g, hp = hp, lag = lag, st = st }
end
local function freeBar(f: Foe)
	if f.bar then
		f.bar.g.Parent = nil
		table.insert(bars, f.bar)
		f.bar = nil
	end
end

local function build(f: Foe)
	local d = f.def
	local look = d.look
	if f.elite then
		look = table.clone(look)
		look.glow = Color3.fromRGB(255, 214, 120)
		look.trim = Color3.fromRGB(214, 166, 70)
		look.core = true
	end
	local a = Actor.new({
		look = look, beast = d.rig == "beast", scale = d.scale * (if f.elite then 1.14 else 1), weapon = d.weapon, stance = d.cls, name = f.kind, parent = folder,
	})
	a.pos, a.yaw = f.pos, f.yaw
	a.height = d.float or 0
	a.alpha = 0
	f.actor = a
end
local function unbuild(f: Foe)
	if f.actor then
		Actor.destroy(f.actor)
		f.actor = nil
	end
	freeBar(f)
end

-- Messages -------------------------------------------------------------------------------------------------------------
local function remove(id: number)
	local f = list[id]
	if f then
		if State.lock == f then
			State.lock = nil
		end
		unbuild(f)
		list[id] = nil
	end
end

local function targetPos(id: number): (Vector3, any)
	if id == me.UserId then
		return State.pos, "me"
	end
	local o = State.others and State.others[id]
	return if o and o.actor then o.actor.pos + V3(0, 3, 0) else State.pos, o and o.actor
end

function Foes.init()
	folder = Instance.new("Folder")
	folder.Name = "Foes"
	folder.Parent = workspace
	Net.on("es", function(add: { any })
		for _, e in add do
			remove(e.id)
			local def = Defs[e.kind]
			if def then
				list[e.id] = {
					id = e.id, kind = e.kind, def = def, actor = nil, pos = e.pos, yaw = e.yaw, hp = e.hp / e.maxHp, stance = 0, dead = e.state == "dead", elite = e.elite, p2 = e.p2, boss = e.boss,
					buf = {}, state = 0, atk = nil, chill = 0, seen = 0, broken = 0, bar = nil, deadT = 0, vel = 0, hpShown = e.hp / e.maxHp, barT = 0, step = 0,
				}
			end
		end
	end)
	Net.on("ed", function(ids: { number })
		for _, id in ids do
			remove(id)
		end
	end)
	Net.on("sn", function(t: number, b: buffer)
		for o = 0, buffer.len(b) - 17, 17 do
			local f = list[buffer.readu16(b, o)]
			if f then
				local buf = f.buf
				if #buf == 0 or buf[#buf].t < t then
					table.insert(buf, { t = t, p = V3(buffer.readf32(b, o + 2), buffer.readf32(b, o + 6), buffer.readf32(b, o + 10)), y = buffer.readi16(b, o + 14) / 32000 * math.pi })
					f.state = buffer.readu8(b, o + 16)
					if #buf > 8 then
						table.remove(buf, 1)
					end
				end
			end
		end
	end)
	Net.on("tele", function(id: number, pos: Vector3, yaw: number)
		local f = list[id]
		if f then
			Fx.burst("ink", f.pos + V3(0, 3, 0), 1.4)
			table.clear(f.buf)
			f.pos, f.yaw = pos, yaw
			Fx.burst("ink", pos + V3(0, 3, 0), 1.4)
			Audio.play("cast", pos)
		end
	end)
	Net.on("atk", function(id: number, serial: number, idx: number, target: number, seed: number)
		local f = list[id]
		if not f then
			return
		end
		local a = f.def.attacks[idx]
		f.atk = { a = a, serial = serial, t = 0, target = target, seed = seed, meta = Clips.list[a.clip], done = {}, fired = false, glint = false, ringed = false, rings = {} }
		Audio.combat(if f.boss then 1 else 0.5)
		if f.actor then
			Actor.play(f.actor, a.clip, 1, a)
			if a.noparry then
				Fx.burst("danger", Actor.chest(f.actor) + V3(0, 1, 0))
			end
			if f.boss or f.def.heavy then
				Audio.play("growl", f.pos)
			end
		end
	end)
	Net.on("brk", function(id: number, dur: number)
		local f = list[id]
		if f then
			f.atk = nil
			f.broken = os.clock() + dur
			f.stance = 1
			if f.actor then
				Actor.play(f.actor, if f.actor.beast then "q_broken" else "broken", 2.4 / dur)
				Fx.burst("parry", Actor.chest(f.actor), 1.2)
			end
			Audio.play("brk", f.pos)
			Fx.shake(0.3, f.pos)
		end
	end)
	Net.on("critend", function(id: number)
		local f = list[id]
		if f then
			f.broken = 0
			f.stance = 0
			if f.actor and not f.dead then
				Actor.play(f.actor, if f.actor.beast then "q_hurt" else (if f.boss then "hurt" else "knock"))
			end
		end
	end)
	Net.on("flinch", function(id: number)
		local f = list[id]
		if f then
			f.atk = nil
			if f.actor then
				Actor.play(f.actor, if f.actor.beast then "q_hurt" else "hurt")
			end
		end
	end)
	Net.on("parried", function(id: number)
		local f = list[id]
		if f and f.actor then
			f.atk = nil
			Actor.play(f.actor, if f.actor.beast then "q_hurt" else "blocked", 0.6)
		end
	end)
	Net.on("spot", function(id: number)
		local f = list[id]
		if f and f.actor then
			Fx.number(f.pos + V3(0, f.def.h + 1.5, 0), "!", Color3.fromRGB(255, 196, 92), 1.5)
			Audio.play("growl", f.pos)
		end
	end)
	Net.on("ehp", function(id: number, k: number)
		local f = list[id]
		if f then
			f.hp, f.hpShown = k, k
		end
	end)
	Net.on("ehit", function(id: number, dmg: number, crit: boolean, hp: number, stance: number, by: number)
		local f = list[id]
		if not f then
			return
		end
		f.hp, f.stance = hp, stance
		f.barT = os.clock() + 6
		if by == me.UserId then
			State.emit("dealt", f, dmg, crit)
		end
		if f.actor then
			Fx.number(f.pos + V3(0, f.def.h * 0.85, 0), tostring(dmg), if crit then Color3.fromRGB(255, 118, 96) elseif by == me.UserId then P.white else Color3.fromRGB(150, 160, 176), if crit then 1.7 else 1)
			if by ~= me.UserId then
				Actor.hitFlash(f.actor, P.white, 0.6)
				Fx.burst("spark", Actor.chest(f.actor), 0.6)
			end
		end
	end)
	Net.on("proc", function(id: number, kind: string, dmg: number)
		local f = list[id]
		if f and f.actor then
			local st = Formula.status[kind :: any]
			Fx.burst(kind, Actor.chest(f.actor), 1.3)
			Fx.number(f.pos + V3(0, f.def.h + 1, 0), Loc.t(st.name), st.color, 1.2)
			Fx.shake(0.2, f.pos)
			Audio.play("crit", f.pos, 0.7)
			if kind == "frost" then
				f.chill = os.clock() + 7
			end
		end
		local _ = dmg
	end)
	Net.on("p2", function(id: number)
		local f = list[id]
		if f then
			f.p2 = true
			f.atk = nil
			if f.actor then
				Actor.play(f.actor, if f.actor.beast then "q_roar" else "e_roar")
			end
			task.delay(0.7, function()
				local c = Fx.aoeColor(if f.def.region == "braise" then "fire" elseif f.def.region == "encre" then "ink" elseif f.def.region == "givre" then "ice" else "bell")
				Fx.slam(f.pos, 46, c)
				Fx.shake(0.7)
				Audio.play("roar", f.pos)
			end)
			State.emit("p2", f)
		end
	end)
	Net.on("die", function(id: number)
		local f = list[id]
		if not f or f.dead then
			return
		end
		f.dead, f.atk, f.hp = true, nil, 0
		if State.lock == f then
			State.lock = nil
			State.emit("relock")
		end
		if f.actor then
			local a = f.actor
			Actor.play(a, if a.beast then "q_death" else "death")
			Audio.play("die", f.pos)
			if f.boss then
				Fx.shake(0.8)
				Fx.slam(f.pos, 60, P.teal)
			end
			task.delay(0.85, function()
				if f.actor then
					a.alphaTo = 0
					Fx.burst("death", Actor.chest(a), f.def.scale)
				end
			end)
		end
	end)
end

-- Frappe ennemie -----------------------------------------------------------------------------------------------------
local function strike(f: Foe, atk: any, n: number, info: any)
	if atk.done[n] or State.dead then
		return
	end
	if Foes.onStrike then
		local r = Foes.onStrike(f, atk, n, info)
		if r ~= "none" then
			atk.done[n] = true
			Net.fire("hurt", f.id, atk.serial, n, if r == "break" then "break" else r)
		end
	end
end

local function release(f: Foe, atk: any)
	local a = atk.a
	local rng = Random.new(atk.seed)
	local tp, tg = targetPos(atk.target)
	local actor = f.actor :: Actor.Actor
	if a.proj then
		local p = a.proj
		local from = Actor.tip(actor) + V3(0, 0.4, 0)
		local base = tp - from
		if base.Magnitude < 1 then
			base = V3(0, 0, -1)
		end
		Audio.play(if p.kind == "bolt" then "swing" else "cast", f.pos)
		for i = 1, p.n do
			local spread = if p.n > 1 and p.spread > 0 then math.rad(p.spread) * ((i - 1) / (p.n - 1) - 0.5) else rng:NextNumber(-0.06, 0.06)
			local dir = (CFrame.Angles(0, spread, 0) * base.Unit)
			Shots.fire({
				kind = p.kind, pos = from, dir = dir + V3(0, if p.homing then 0.18 else 0, 0), speed = p.speed, life = p.life, r = p.r, homing = p.homing, target = tg, owner = "foe", id = 100 + i, delay = (i - 1) * (p.gap or 0),
				onHit = function(_, id)
					strike(f, atk, id, { mv = p.dmg, from = f.pos, ranged = true })
				end,
			})
		end
	end
	if a.aoe then
		local o = a.aoe
		for i = 1, o.n do
			local r, an = if i == 1 then 0 else o.spread * math.sqrt(rng:NextNumber()), rng:NextNumber(0, 6.283)
			local x, z = tp.X + math.cos(an) * r, tp.Z + math.sin(an) * r
			local pos = V3(x, Height.at(x, z), z)
			task.delay((i - 1) * (o.gap or 0.05), function()
				Fx.disc(pos, o.r, o.delay, Fx.aoeColor(o.kind))
				task.delay(o.delay, function()
					Fx.aoe(o.kind, pos, o.r)
					local d = State.pos - pos
					if V3(d.X, 0, d.Z).Magnitude < o.r + 0.8 and d.Y < 9 then
						strike(f, atk, 200 + i, { mv = o.dmg, from = pos, ranged = true })
					end
				end)
			end)
		end
	end
end

local function attackTick(f: Foe, dt: number)
	local atk = f.atk
	local a = atk.a
	local actor = f.actor :: Actor.Actor
	local meta = atk.meta
	atk.t += dt
	actor.actT = atk.t
	local ct = Timing.toClip(a, atk.t)
	if not atk.glint and atk.t > a.wind - 0.3 and not a.noparry then
		atk.glint = true
		Fx.burst("glint", Actor.tip(actor))
		if atk.target == me.UserId then
			Audio.play("glint", f.pos)
		end
	end
	if not atk.fired and (a.proj or a.aoe) and atk.t >= a.wind then
		atk.fired = true
		release(f, atk)
	end
	local reach = f.def.reach
	for i, h in meta.hits do
		if ct >= h.t0 and ct <= h.t1 + 0.03 then
			if not atk.done["s" .. i] then
				atk.done["s" .. i] = true
				Audio.play(if f.def.scale > 1.4 then "swingH" else "swing", f.pos)
				if (h.ring or a.ring) and not atk.ringed and (h.ring or i == #meta.hits) then
					atk.ringed = true
					local r = a.ring
					if r then
						local c = Fx.aoeColor(if f.def.region == "braise" then "fire" elseif f.def.region == "encre" then "ink" elseif f.def.region == "givre" then "ice" elseif f.def.region == "lin" and f.def.rig == "beast" then "root" else "bell")
						Fx.slam(f.pos + V3(0, 0.2, 0), r, c)
						table.insert(atk.rings, { t = 0, r = r, d = r / 52, pos = f.pos })
					else
						Fx.burst("dust", f.pos, 2, V3(0, 1, 0))
						Fx.shake(0.2, f.pos)
					end
				end
			end
			if not atk.done[i] and not State.dead then
				local to = State.pos - V3(0, 3, 0) - f.pos
				local flat = V3(to.X, 0, to.Z).Magnitude
				local range = reach * h.rm + 1
				if flat < range and math.abs(to.Y) < 6 + f.def.h * 0.5 then
					local want = math.atan2(-to.X, -to.Z)
					local off = math.abs(angDelta(f.yaw + math.rad(h.at or 0), want))
					if off < math.rad(h.arc / 2) + 1.2 / math.max(flat, 1.2) then
						strike(f, atk, i, { mv = h.mv * (a.dmg or 1), stag = h.stag, from = f.pos, ranged = false })
					end
				end
			end
		end
	end
	-- roulade du cloporte, charges : contact continu
	if ct >= meta.dur and #atk.rings == 0 then
		f.atk = nil
	end
end

local function ringTick(f: Foe, dt: number)
	local atk = f.atk
	for i = #atk.rings, 1, -1 do
		local r = atk.rings[i]
		r.t += dt
		local rad = 2 + (r.r - 2) * math.min(1, r.t / r.d)
		local d = State.pos - r.pos
		local flat = V3(d.X, 0, d.Z).Magnitude
		if math.abs(flat - rad) < 2.4 and State.pos.Y - 3 - Height.at(State.pos.X, State.pos.Z) < 2.4 then
			strike(f, atk, 301, { mv = 0.72, stag = 2, from = r.pos, ranged = true, ring = true })
		end
		if r.t >= r.d then
			table.remove(atk.rings, i)
		end
	end
end

local frame = 0
function Foes.update(dt: number, cam: Camera)
	frame += 1
	local now = workspace:GetServerTimeNow() - Config.INTERP
	local clock = os.clock()
	local cp, cl = cam.CFrame.Position, cam.CFrame.LookVector
	local budget = 2
	for id, f in list do
		-- interpolation
		local buf = f.buf
		local n = #buf
		if n >= 2 then
			while #buf > 2 and buf[2].t < now do
				table.remove(buf, 1)
			end
			local a, b = buf[1], buf[2]
			local k = math.clamp((now - a.t) / math.max(b.t - a.t, 1e-3), 0, 1.25)
			local p = a.p + (b.p - a.p) * k
			local v = (p - f.pos)
			f.vel += (math.min(60, V3(v.X, 0, v.Z).Magnitude / math.max(dt, 1e-3)) - f.vel) * math.min(1, dt * 10)
			f.pos = p
			f.yaw = a.y + angDelta(a.y, b.y) * math.min(k, 1)
		elseif n == 1 then
			f.pos, f.yaw = buf[1].p, buf[1].y
			f.vel *= 0.9
		end
		local to = f.pos - cp
		local d = to.Magnitude
		if not f.actor then
			if d < 250 and budget > 0 and not f.dead then
				budget -= 1
				build(f)
			else
				if f.atk then
					f.atk.t += dt
					if f.atk.t > 6 then
						f.atk = nil
					end
				end
				continue
			end
		elseif d > 290 then
			unbuild(f)
			continue
		end
		local a = f.actor :: Actor.Actor
		if f.dead then
			f.deadT += dt
		end
		local rate = (if f.p2 then 1.12 else 1) * (if f.chill > clock then 0.68 else 1)
		if f.atk then
			attackTick(f, dt * rate)
			if f.atk then
				ringTick(f, dt)
			end
			if f.atk and a.act == nil and #f.atk.rings == 0 then
				f.atk = nil
			end
			-- actT est piloté ici : on neutralise l'avance propre de l'acteur
			a.rate = 0
		else
			a.rate = if a.act == "broken" or a.act == "q_broken" then a.rate else 1
		end
		a.pos = f.pos
		-- cap visuel lissé
		a.yaw += angDelta(a.yaw, f.yaw) * math.min(1, dt * 14)
		a.speed = f.vel
		if a.speed > 0.6 and #buf >= 2 then
			local v = buf[2].p - buf[1].p
			if v.Magnitude > 0.05 then
				local ang = angDelta(a.yaw, math.atan2(-v.X, -v.Z))
				a.fwd, a.side = math.cos(ang), -math.sin(ang)
			end
		end
		local meta = a.meta
		a.height = f.def.float or 0
		if meta and meta.air and f.atk then
			-- parabole visuelle des bonds
			local m = meta.moves[1]
			local ct = Actor.clipTime(a)
			if m and ct > m.t0 and ct < m.t1 then
				a.height += math.sin(math.pi * (ct - m.t0) / (m.t1 - m.t0)) * meta.air
			end
		end
		-- Niveau de détail : loin ou hors champ, on anime moins souvent
		local behind = to:Dot(cl) < -12
		local every = if behind then 5 elseif d > 170 then 4 elseif d > 95 then 2 else 1
		f.step += dt
		if (frame + id) % every == 0 then
			Actor.update(a, f.step)
			f.step = 0
		end
		-- barre de vie
		local show = not f.boss and not f.dead and (f.barT > clock or State.lock == f) and d < 130
		if show then
			if not f.bar then
				f.bar = takeBar()
				f.bar.g.Adornee = a.rig.parts[1]
				f.bar.g.Parent = me:FindFirstChild("PlayerGui")
				f.hpShown = f.hp
			end
			f.hpShown += (f.hp - f.hpShown) * math.min(1, dt * 3)
			local b = f.bar
			b.g.StudsOffsetWorldSpace = V3(0, f.def.h * 0.72 + 0.8, 0)
			b.hp.Size = UDim2.fromScale(math.clamp(f.hp, 0, 1), 0.72)
			b.lag.Size = UDim2.fromScale(math.clamp(f.hpShown, 0, 1), 0.72)
			b.st.Size = UDim2.fromScale(math.clamp(if f.broken > clock then 1 else f.stance, 0, 1), 0.22)
			b.st.BackgroundColor3 = if f.broken > clock then Color3.fromRGB(255, 226, 130) else P.teal
		elseif f.bar then
			freeBar(f)
		end
	end
end

-- Cible la plus pertinente devant la caméra
function Foes.best(cam: Camera, from: Vector3, maxd: number, dirBias: number?): Foe?
	local best, bs = nil, 1e9
	local look = cam.CFrame.LookVector
	for _, f in list do
		if f.actor and not f.dead then
			local to = f.pos + V3(0, f.def.h * 0.5, 0) - cam.CFrame.Position
			local d = (f.pos - from).Magnitude
			local dot = to.Unit:Dot(look)
			if d < maxd + f.def.r and dot > 0.35 then
				local s = d * 0.6 + (1 - dot) * 90 - (if f.boss then 30 else 0)
				if dirBias and State.lock then
					-- changement de cible latéral
					local side = to:Dot(cam.CFrame.RightVector)
					if f == State.lock or side * dirBias <= 0 then
						continue
					end
					s = math.abs(side) + d * 0.3
				end
				if s < bs then
					best, bs = f, s
				end
			end
		end
	end
	return best
end

return Foes
