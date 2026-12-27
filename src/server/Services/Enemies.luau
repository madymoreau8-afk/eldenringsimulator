--!strict
--!native
-- Simulation des ennemis : données pures côté serveur, aucun modèle. Les clients dessinent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Defs = require(Shared.Defs.Enemies)
local Clips = require(Shared.Anim.Clips)
local Timing = require(Shared.Combat.Timing)
local Formula = require(Shared.Combat.Formula)
local Layout = require(Shared.World.Layout)
local Height = require(Shared.World.Height)
local Clock = require(Shared.Clock)
local Sessions = require(script.Parent.Sessions)
local Progress = require(script.Parent.Progress)

type Session = Sessions.Session
export type Enemy = {
	id: number, kind: string, def: any, pos: Vector3, yaw: number, home: Vector3, camp: any,
	hp: number, maxHp: number, stance: number, stanceT: number, state: string, t: number,
	target: Session?, atk: any, atkT: number, atkSerial: number, atkIndex: number, lastAtk: { any }, tracked: number,
	pause: number, cds: { [string]: number }, strafe: number, strafeT: number, goal: Vector3?,
	dmgBy: { [Session]: number }, build: { [string]: number }, buildN: { [string]: number }, chill: number, dot: { left: number, dps: number, by: Session? },
	p2: boolean, invuln: number, boss: string?, avoid: number, avoidT: number, rayT: number, vel: number, temp: any, elite: boolean, level: number, scaleN: number, emptyT: number, dead: boolean,
}

local Enemies = {}
local list: { [number]: Enemy } = {}
Enemies.list = list
local nextId = 0
local rng = Random.new()
local V3 = Vector3.new
local flat = Vector3.new(1, 0, 1)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = {}
rayParams.IgnoreWater = true
function Enemies.setWorld(insts: { Instance })
	rayParams.FilterDescendantsInstances = insts
end

local function groundY(p: Vector3): number
	local r = workspace:Raycast(p + V3(0, 7, 0), V3(0, -26, 0), rayParams)
	return if r then r.Position.Y else Height.at(p.X, p.Z)
end

local function facing(from: Vector3, to: Vector3): number
	return math.atan2(-(to.X - from.X), -(to.Z - from.Z))
end
local function angDelta(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end
local function look(yaw: number): Vector3
	return V3(-math.sin(yaw), 0, -math.cos(yaw))
end

-- Réplication --------------------------------------------------------------------------------------------
local function pack(e: Enemy): any
	return { id = e.id, kind = e.kind, pos = e.pos, yaw = e.yaw, hp = e.hp, maxHp = e.maxHp, state = e.state, elite = e.elite, p2 = e.p2, boss = e.boss }
end
local function eachKnown(e: Enemy, fn: (Session) -> ())
	for _, s in Sessions.all do
		if s.known[e.id] then
			fn(s)
		end
	end
end
local function cast(e: Enemy, name: string, ...: any)
	for _, s in Sessions.all do
		if s.known[e.id] then
			Net.to(s.plr, name, ...)
		end
	end
end

function Enemies.interest(s: Session)
	local p = Sessions.pos(s)
	if not p then
		return
	end
	local add, rem = {}, {}
	for id, e in list do
		local d = ((e.pos - p) * flat).Magnitude
		local known = s.known[id]
		if not known and d < Config.VIEW_R and not e.dead then
			s.known[id] = true
			table.insert(add, pack(e))
		elseif known and d > Config.VIEW_R + 60 then
			s.known[id] = nil
			table.insert(rem, id)
		end
	end
	if #add > 0 then
		Net.to(s.plr, "es", add)
	end
	if #rem > 0 then
		Net.to(s.plr, "ed", rem)
	end
end

local REC, MAX = 17, 45 -- 45 × 17 = 765 octets : sous la limite des RemoteEvent non fiables
local STATE = { idle = 0, chase = 1, attack = 2, broken = 3, dead = 4, home = 5 }
function Enemies.snapshot(s: Session)
	local p = Sessions.pos(s)
	if not p then
		return
	end
	local ids = {}
	for id in s.known do
		local e = list[id]
		if e and not e.dead then
			table.insert(ids, e)
		end
	end
	for from = 1, #ids, MAX do
		local n = math.min(MAX, #ids - from + 1)
		local b = buffer.create(n * REC)
		for i = 0, n - 1 do
			local e = ids[from + i]
			local o = i * REC
			buffer.writeu16(b, o, e.id % 65536)
			buffer.writef32(b, o + 2, e.pos.X)
			buffer.writef32(b, o + 6, e.pos.Y)
			buffer.writef32(b, o + 10, e.pos.Z)
			buffer.writei16(b, o + 14, math.floor(angDelta(0, e.yaw) / math.pi * 32000))
			buffer.writeu8(b, o + 16, STATE[e.state] or 0)
		end
		Net.fast(s.plr, "sn", workspace:GetServerTimeNow(), b)
	end
end

-- Apparition -----------------------------------------------------------------------------------------------
function Enemies.spawn(kind: string, pos: Vector3, o: any?): Enemy
	local def = Defs[kind]
	assert(def, "ennemi inconnu : " .. tostring(kind))
	nextId = nextId % 65000 + 1
	local opt = o or {}
	local mult = if opt.elite then 2.1 else 1
	local e: Enemy = {
		id = nextId, kind = kind, def = def, pos = V3(pos.X, groundY(pos), pos.Z), yaw = opt.yaw or rng:NextNumber(0, 6.28), home = pos, camp = opt.camp,
		hp = def.hp * mult, maxHp = def.hp * mult, stance = 0, stanceT = 0, state = "idle", t = rng:NextNumber(0, 3),
		target = nil, atk = nil, atkT = 0, atkSerial = 0, atkIndex = 0, lastAtk = {}, tracked = 0,
		pause = rng:NextNumber(0.2, 0.8), cds = {}, strafe = 1, strafeT = 0, goal = nil,
		dmgBy = {}, build = {}, buildN = {}, chill = 0, dot = { left = 0, dps = 0, by = nil },
		p2 = false, invuln = 0, boss = opt.boss, avoid = 0, avoidT = 0, rayT = 0, vel = 0, temp = opt.temp, elite = opt.elite == true, level = 1, scaleN = 1, emptyT = 0, dead = false,
	}
	e.home = e.pos
	list[e.id] = e
	return e
end

function Enemies.remove(e: Enemy, reason: string?)
	list[e.id] = nil
	for _, s in Sessions.all do
		if s.known[e.id] then
			s.known[e.id] = nil
			Net.to(s.plr, "ed", { e.id }, reason)
		end
	end
end

-- Camps ----------------------------------------------------------------------------------------------------
type Camp = { def: any, alive: number, deadT: number, spawned: boolean, i: number }
local camps: { Camp } = {}
Enemies.camps = camps

local function spawnCamp(c: Camp)
	c.spawned = true
	c.alive = 0
	local n = 0
	for _, g in c.def.list do
		n += g[2]
	end
	local i = 0
	-- Un élite par camp, au hasard, une fois sur quatre.
	local eliteAt = if rng:NextNumber() < 0.25 then rng:NextInteger(1, n) else 0
	for _, g in c.def.list do
		for _ = 1, g[2] do
			i += 1
			local a = i / n * 2 * math.pi + rng:NextNumber(-0.3, 0.3)
			local d = c.def.r * rng:NextNumber(0.3, 0.72)
			local x, z = c.def.x + math.cos(a) * d, c.def.z + math.sin(a) * d
			Enemies.spawn(g[1], V3(x, Height.at(x, z) + 1, z), { camp = c, elite = i == eliteAt })
			c.alive += 1
		end
	end
end

function Enemies.populate()
	for i, def in Layout.camps do
		local c: Camp = { def = def, alive = 0, deadT = 0, spawned = false, i = i }
		table.insert(camps, c)
		spawnCamp(c)
	end
	for _, b in Layout.bosses do
		Enemies.spawnBoss(b)
	end
end

function Enemies.spawnBoss(b: any)
	local h = Height.at(b.x, b.z)
	local x, z = b.x, b.z
	if b.id == "morne" then
		z -= 24
	end
	Enemies.spawn(b.id, V3(x, h + 1, z), { boss = b.id, yaw = math.pi })
end

local function playerNear(x: number, z: number, r: number, except: Session?): boolean
	for _, s in Sessions.all do
		if s ~= except then
			local p = Sessions.pos(s)
			if p and (p.X - x) ^ 2 + (p.Z - z) ^ 2 < r * r then
				return true
			end
		end
	end
	return false
end

-- Repos d'un joueur : les camps se repeuplent, sauf sous le nez d'un autre joueur.
function Enemies.resetFor(s: Session)
	for _, c in camps do
		if not playerNear(c.def.x, c.def.z, 170, s) then
			for id, e in list do
				if e.camp == c then
					list[id] = nil
					for _, o in Sessions.all do
						if o.known[id] then
							o.known[id] = nil
							Net.to(o.plr, "ed", { id })
						end
					end
				end
			end
			spawnCamp(c)
		end
	end
end

-- Combat ------------------------------------------------------------------------------------------------------
local function arenaOf(e: Enemy): any
	for _, b in Layout.bosses do
		if b.id == e.boss then
			return b
		end
	end
	return nil
end

local function tokens(s: Session): number
	return s.atkTokens
end
local function endAttack(e: Enemy)
	if e.atk and e.target and not e.boss then
		e.target.atkTokens = math.max(0, e.target.atkTokens - 1)
	end
	e.atk = nil
end

local function setPause(e: Enemy, k: number?)
	local p = e.def.pause
	e.pause = rng:NextNumber(p[1], p[2]) * (k or 1) * (if e.p2 then 0.75 else 1)
end

local function startAttack(e: Enemy, idx: number, chained: boolean?)
	local a = e.def.attacks[idx]
	local t = e.target
	if not t then
		return
	end
	if not chained and not e.boss then
		t.atkTokens += 1
	end
	e.atk, e.atkIndex, e.atkT = a, idx, 0
	e.atkSerial += 1
	e.state = "attack"
	e.cds[a.id or a.clip] = os.clock() + (a.cd or 0) + (if e.boss then 0 else rng:NextNumber(0, 1))
	if a.tele then
		-- téléportation d'encre : réapparaît sur le flanc du joueur
		local p = Sessions.pos(t)
		if p then
			local ang = rng:NextNumber(0, 6.28)
			local np = p + V3(math.cos(ang), 0, math.sin(ang)) * 17
			e.pos = V3(np.X, groundY(np), np.Z)
			e.yaw = facing(e.pos, p)
			cast(e, "tele", e.id, e.pos, e.yaw)
		end
	end
	local rec = { serial = e.atkSerial, a = a, t = os.clock(), pos = e.pos }
	table.insert(e.lastAtk, rec)
	if #e.lastAtk > 4 then
		table.remove(e.lastAtk, 1)
	end
	cast(e, "atk", e.id, e.atkSerial, idx, t.id, rng:NextInteger(1, 1e6))
end

local function choose(e: Enemy, dist: number): number?
	local now = os.clock()
	local sum = 0
	local ok = {}
	for i, a in e.def.attacks do
		local w = a.w or 1
		if (a.p2 and not e.p2) or (a.p1 and e.p2) or (e.cds[a.id or a.clip] or 0) > now then
			continue
		end
		-- les maillons de combo purs (w = 1 avec id) ne démarrent pas seuls s'ils sont une suite
		if dist < a.max and dist >= (a.min or 0) then
			sum += w
			table.insert(ok, { i, w })
		end
	end
	local r = rng:NextNumber(0, sum)
	for _, c in ok do
		r -= c[2]
		if r <= 0 then
			return c[1]
		end
	end
	return nil
end

local function findTarget(e: Enemy): Session?
	local best, bd = nil, 1e9
	local range = e.def.aggro * (if Clock.thirteenth() then 1.35 else 1)
	for _, s in Sessions.all do
		local p = Sessions.pos(s)
		if p and not s.dead and s.ready and os.clock() > s.safeUntil then
			local d = (p - e.pos).Magnitude
			if d < bd and (d < range or (e.dmgBy[s] and d < range * 2.2)) then
				best, bd = s, d
			end
		end
	end
	return best
end

local function alertCamp(e: Enemy, s: Session)
	for _, o in list do
		if o ~= e and o.camp ~= nil and o.camp == e.camp and o.state == "idle" and (o.pos - e.pos).Magnitude < 38 then
			o.target = s
			o.state = "chase"
			o.pause = rng:NextNumber(0.5, 1.6)
		end
	end
end

local function move(e: Enemy, dir: Vector3, speed: number, dt: number)
	if speed <= 0.01 or dir.Magnitude < 0.01 then
		e.vel = 0
		return
	end
	local now = os.clock()
	dir = dir.Unit
	-- contournement léger des obstacles
	if now > e.rayT then
		e.rayT = now + 0.25
		local hit = workspace:Raycast(e.pos + V3(0, 2.6, 0), dir * (e.def.r + 5), rayParams)
		if hit and hit.Normal.Y < 0.5 then
			if now > e.avoidT then
				local l = V3(dir.Z, 0, -dir.X)
				e.avoid = if hit.Normal:Dot(l) > 0 then 1 else -1
			end
			e.avoidT = now + 0.8
		end
	end
	if now < e.avoidT then
		dir = (dir * 0.35 + V3(dir.Z, 0, -dir.X) * e.avoid).Unit
	end
	-- séparation
	local push = Vector3.zero
	for _, o in list do
		if o ~= e and not o.dead then
			local d = (e.pos - o.pos) * flat
			local m = d.Magnitude
			local r = e.def.r + o.def.r + 0.6
			if m < r and m > 0.01 then
				push += d / m * (r - m)
			end
		end
	end
	local np = e.pos + dir * speed * dt + push * math.min(1, dt * 6)
	local y = groundY(np)
	if y < -2.5 or math.abs(y - e.pos.Y) > 5 then
		e.vel = 0
		return -- eau profonde ou falaise
	end
	e.vel = speed
	e.pos = V3(np.X, y, np.Z)
end

local function turn(e: Enemy, want: number, rate: number, dt: number)
	local d = angDelta(e.yaw, want)
	e.yaw += math.clamp(d, -rate * dt, rate * dt)
end

function Enemies.breakStance(e: Enemy, dur: number)
	endAttack(e)
	e.state = "broken"
	e.t = dur
	e.stance = 0
	cast(e, "brk", e.id, dur)
end

local function onDeath(e: Enemy)
	e.dead = true
	endAttack(e)
	e.state = "dead"
	local total = 0
	for _, d in e.dmgBy do
		total += d
	end
	cast(e, "die", e.id)
	local heads = 0
	for s, d in e.dmgBy do
		if Sessions.all[s.plr] ~= s then
			continue
		end
		if d >= e.maxHp * 0.06 then
			heads += 1
			local amount = e.def.echo * (if e.elite then 2.6 else 1)
			Sessions.addEchoes(s, amount, e.pos + V3(0, e.def.h * 0.6, 0))
			s.data.kills += 1
			s.data.codex[e.kind] = (s.data.codex[e.kind] or 0) + 1
			Sessions.patch(s, "kills", "codex")
			Sessions.addRes(s, Config.RES_KILL * (if e.elite then 2 else 1))
			s.chain += 1
			if s.chain % 6 == 0 and s.flasks < s.data.flaskMax then
				s.flasks += 1
				s.dirty = true
				Net.to(s.plr, "refill")
			end
			if e.boss then
				Progress.bossKill(s, e.boss, e.def)
			else
				Progress.rollDrop(s, e.def.region, e.elite)
				Progress.event(s, "kill")
			end
		end
	end
	if e.camp then
		e.camp.alive -= 1
		e.camp.deadT = os.clock()
	end
	if e.temp and e.temp.onDeath then
		e.temp.onDeath(e)
	end
	if e.boss then
		Net.all("bossend", e.boss, true)
		local arena = arenaOf(e)
		task.delay(Config.BOSS_RESPAWN, function()
			while playerNear(arena.x, arena.z, arena.r + 20) do
				task.wait(4)
			end
			Enemies.spawnBoss(arena)
		end)
	end
	task.delay(2.4, function()
		Enemies.remove(e)
	end)
end

function Enemies.damage(e: Enemy, s: Session, amount: number, stance: number, crit: boolean, status: any): boolean
	if e.dead or e.hp <= 0 or os.clock() < e.invuln then
		return false
	end
	local cyc = 1 + s.data.cycle * Config.CYCLE_HP
	local dealt = amount / cyc * (if e.chill > os.clock() then 1.12 else 1)
	e.hp -= dealt
	e.dmgBy[s] = (e.dmgBy[s] or 0) + dealt
	if e.state == "idle" or e.state == "home" then
		if not e.boss then
			e.state = "chase"
			e.target = s
			alertCamp(e, s)
		end
	elseif not e.target then
		e.target = s
	end
	if e.hp <= 0 then
		cast(e, "ehit", e.id, math.floor(amount), crit, 0, 0, s.id)
		onDeath(e)
		return true
	end
	-- posture
	if e.state ~= "broken" then
		e.stance += stance
		e.stanceT = os.clock()
		if e.stance >= e.def.stance then
			Enemies.breakStance(e, if e.boss then 3 else 2.6)
			Net.to(s.plr, "broke", e.id)
		elseif not e.def.heavy and stance > e.def.stance * 0.32 and not (e.atk and e.atkT > e.atk.wind * 0.8) then
			-- les petits ennemis tressaillent
			endAttack(e)
			e.state = "chase"
			e.pause = math.max(e.pause, 0.42)
			cast(e, "flinch", e.id)
		end
	end
	cast(e, "ehit", e.id, math.floor(amount), crit, e.hp / e.maxHp, e.stance / e.def.stance, s.id)
	-- altérations
	if status then
		local kind = status.kind
		local res = (e.def.resist and e.def.resist[kind]) or 0
		local v = (e.build[kind] or 0) + status.amt * (1 - res)
		local cap = (if e.boss then 190 elseif e.def.heavy or e.elite then 140 else 100) * (1.25 ^ (e.buildN[kind] or 0))
		if v >= cap then
			v = 0
			e.buildN[kind] = math.min(6, (e.buildN[kind] or 0) + 1)
			local st = Formula.status[kind]
			local dmg = math.floor(e.maxHp * (if e.boss then st.bossPct else st.pct) + st.flat * (1 + Formula.level(s.data.stats) * 0.03))
			cast(e, "proc", e.id, kind, dmg)
			if kind == "frost" then
				e.chill = os.clock() + 7
			elseif kind == "burn" then
				e.dot = { left = 5, dps = dmg * 0.16, by = s }
			end
			e.build[kind] = 0
			return Enemies.damage(e, s, dmg, 0, false, nil)
		end
		e.build[kind] = v
	end
	return false
end

-- Phase 2 -------------------------------------------------------------------------------------------------------
local function enterP2(e: Enemy)
	e.p2 = true
	endAttack(e)
	e.invuln = os.clock() + 1.9
	e.state = "roar"
	e.t = 1.9
	cast(e, "p2", e.id)
end

-- Boucle d'un ennemi ------------------------------------------------------------------------------------------------
local function think(e: Enemy, dt: number)
	local now = os.clock()
	local def = e.def
	if e.dot.left > 0 then
		e.dot.left -= dt
		e.hp -= e.dot.dps * dt
		if e.hp <= 0 then
			onDeath(e)
			return
		end
	end
	if e.stance > 0 and now - e.stanceT > 5 then
		e.stance = math.max(0, e.stance - def.stance * 0.25 * dt)
	end
	local slow = if e.chill > now then 0.68 else 1
	local haste = if e.p2 then 1.12 else 1

	if e.state == "broken" or e.state == "roar" then
		e.t -= dt
		e.vel = 0
		if e.t <= 0 then
			e.state = "chase"
			setPause(e, 0.5)
		end
		return
	end

	-- Boss : l'arène commande.
	local arena = if e.boss then arenaOf(e) else nil
	if arena then
		local inside = 0
		local nearest: Session?, nd = nil, 1e9
		for _, s in Sessions.all do
			local p = Sessions.pos(s)
			if p and not s.dead and s.ready then
				local d = V3(p.X - arena.x, 0, p.Z - arena.z).Magnitude
				if d < arena.r + 14 then
					inside += 1
					local de = (p - e.pos).Magnitude
					if de < nd then
						nearest, nd = s, de
					end
				end
			end
		end
		if e.state == "idle" then
			if nearest and nd < arena.r * 0.86 then
				e.state = "chase"
				e.target = nearest
				e.pause = 1.6
				Net.all("bossstart", e.boss, e.id)
			end
			e.vel = 0
			return
		end
		if inside == 0 then
			e.emptyT += dt
			if e.emptyT > 4 then
				Net.all("bossend", e.boss, false)
				Enemies.remove(e)
				Enemies.spawnBoss(arena)
			end
			endAttack(e)
			e.vel = 0
			return
		end
		e.emptyT = 0
		if inside > e.scaleN then
			-- renforts : la vie s'adapte sans retirer les dégâts déjà faits
			local ratio = e.hp / e.maxHp
			e.scaleN = inside
			e.maxHp = def.hp * (1 + Config.BOSS_COOP_HP * (inside - 1))
			e.hp = e.maxHp * ratio
		end
		if not e.p2 and e.hp / e.maxHp < def.boss.phase2 then
			enterP2(e)
			return
		end
		if not e.atk and (not e.target or e.target.dead or rng:NextNumber() < dt * 0.12) then
			e.target = nearest
		end
	end

	if e.state == "idle" then
		-- ronde paisible autour du foyer
		local t = findTarget(e)
		if t then
			e.target = t
			e.state = "chase"
			e.pause = rng:NextNumber(0.35, 0.9)
			alertCamp(e, t)
			cast(e, "spot", e.id)
			return
		end
		e.t -= dt
		if e.goal then
			local d = (e.goal - e.pos) * flat
			if d.Magnitude < 1.5 or e.t < -6 then
				e.goal = nil
				e.t = rng:NextNumber(1.5, 5)
				e.vel = 0
			else
				turn(e, facing(e.pos, e.goal), 3, dt)
				move(e, d, def.speed * 0.6, dt)
			end
		elseif e.t <= 0 then
			local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(3, 11)
			e.goal = e.home + V3(math.cos(a) * r, 0, math.sin(a) * r)
			e.t = 0
		end
		return
	end

	if e.state == "home" then
		local d = (e.home - e.pos) * flat
		if d.Magnitude < 3 then
			e.state = "idle"
			e.hp = e.maxHp
			e.dmgBy = {}
			cast(e, "ehp", e.id, 1)
			return
		end
		turn(e, facing(e.pos, e.home), 5, dt)
		move(e, d, def.run, dt)
		return
	end

	local t = e.target
	local tp = t and Sessions.pos(t)
	if not t or t.dead or not tp or Sessions.all[t.plr] ~= t then
		endAttack(e)
		e.target = if e.boss then nil else findTarget(e)
		if not e.target and not e.boss then
			e.state = "home"
		end
		return
	end
	local to = (tp - e.pos) * flat
	local dist = to.Magnitude

	-- Attaque en cours -------------------------------------------------------------------
	if e.state == "attack" and e.atk then
		local a: any = e.atk
		local cn: string = a.clip
		local c = Clips.list[cn]
		e.atkT += dt * slow * haste
		local ct = Timing.toClip(a, e.atkT)
		-- suit la cible pendant l'armement, puis s'engage
		local track = if e.atkT < a.wind * 0.72 then 5.5 elseif e.atkT < a.wind then 1.6 else 0.25
		turn(e, facing(e.pos, tp), track, dt)
		local v = Timing.moveSpeed(c.moves, ct) * def.scale * (if e.atkT < a.wind then 0 else (a.rate or 1))
		if e.atkT < a.wind and Timing.moveSpeed(c.moves, ct) > 0 then
			v = Timing.moveSpeed(c.moves, ct) * def.scale * Timing.anchor(a) / a.wind
		end
		local gap = def.r + 2.4
		if v > 0 and (dist > gap or c.through) then
			-- les bonds visent la cible sans la dépasser
			if c.leap then
				v = math.min(v, math.max(0, dist - gap) * 7)
				v = math.max(v, math.min(60, dist * 1.5))
				if dist < gap + 2 then
					v = 0
				end
			end
			move(e, look(e.yaw), v, dt)
		else
			e.vel = 0
		end
		if e.atkT >= Timing.duration(a) or (a.chain and ct >= c.cancel) then
			local nextIdx: number?
			if a.chain and dist < def.reach * 1.35 and rng:NextNumber() < (if e.boss then 0.82 else 0.55) then
				for i, o in def.attacks do
					if (o.id or o.clip) == a.chain and o ~= a then
						nextIdx = i
					end
				end
			end
			if nextIdx then
				startAttack(e, nextIdx, true)
			elseif e.atkT >= Timing.duration(a) then
				endAttack(e)
				e.state = "chase"
				setPause(e)
			end
		end
		return
	end

	-- Laisse --------------------------------------------------------------------------------
	if not e.boss and not e.temp and ((e.pos - e.home) * flat).Magnitude > 120 then
		e.state = "home"
		e.target = nil
		return
	end

	-- Placement ----------------------------------------------------------------------------
	e.state = "chase"
	e.pause -= dt * haste
	turn(e, facing(e.pos, tp), 6, dt)
	if e.pause <= 0 then
		local free = e.boss ~= nil or tokens(t) < 2
		if free and math.abs(angDelta(e.yaw, facing(e.pos, tp))) < 0.7 then
			local i = choose(e, dist)
			if i then
				startAttack(e, i)
				return
			end
		end
	end
	local ideal = def.reach * (if e.pause > 0 then 1.35 else 0.75)
	if def.attacks[1].proj then
		ideal = 34
	end
	e.strafeT -= dt
	if e.strafeT <= 0 then
		e.strafeT = rng:NextNumber(1, 2.6)
		e.strafe = if rng:NextNumber() < def.strafe then (if rng:NextNumber() < 0.5 then 1 else -1) else 0
	end
	local fwd = to.Unit
	local side = V3(fwd.Z, 0, -fwd.X) * e.strafe
	if dist > ideal + 3 then
		move(e, fwd + side * 0.15, (if dist > ideal + 9 then def.run else (def.speed + def.run) / 2) * slow * haste, dt)
	elseif dist < ideal - 3 and e.pause > 0.2 then
		move(e, -fwd + side, def.speed * 0.8 * slow, dt)
	elseif e.strafe ~= 0 and e.pause > 0 then
		move(e, side, def.speed * 0.8 * slow, dt)
	else
		e.vel = 0
	end
end

function Enemies.tick(dt: number)
	local ps = {}
	for _, s in Sessions.all do
		local p = Sessions.pos(s)
		if p then
			table.insert(ps, p)
		end
	end
	for _, e in list do
		if e.dead then
			continue
		end
		local active = e.state ~= "idle" or e.boss ~= nil
		if not active then
			for _, p in ps do
				if (p - e.pos).Magnitude < Config.ACTIVE_R then
					active = true
					break
				end
			end
		end
		if active then
			think(e, dt)
		end
	end
end

local campT = 0
function Enemies.slowTick(dt: number)
	campT += dt
	if campT < 3 then
		return
	end
	campT = 0
	local now = os.clock()
	for _, c in camps do
		if c.alive <= 0 and now - c.deadT > 260 and not playerNear(c.def.x, c.def.z, 190) then
			spawnCamp(c)
		end
	end
end

Enemies.eachKnown = eachKnown
Enemies.cast = cast
Enemies.pack = pack
return Enemies
