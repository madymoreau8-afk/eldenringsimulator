--!strict
-- Validation des actions et des coups. Le client dit « j'ai touché », le serveur décide si c'est plausible et combien.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Clips = require(Shared.Anim.Clips)
local Moves = require(Shared.Combat.Moves)
local Formula = require(Shared.Combat.Formula)
local Timing = require(Shared.Combat.Timing)
local Weapons = require(Shared.Defs.Weapons)
local Skills = require(Shared.Defs.Skills)
local Clock = require(Shared.Clock)
local Sessions = require(script.Parent.Sessions)
local Enemies = require(script.Parent.Enemies)
local Progress = require(script.Parent.Progress)

type Session = Sessions.Session
local Combat = {}
local rng = Random.new()

local KINDS = { l = 4, h = 2, run = 1, roll = 1, skill = 1, chant = 1, toll = 1, crit = 1, ride = 1 }

local function num(v: any, lo: number, hi: number): number?
	if type(v) ~= "number" or v ~= v then
		return nil
	end
	return math.clamp(v, lo, hi)
end

-- serial : numéro local du coup ; idx : maillon ; charge ∈ [0,1] ; extra : chant ou id d'ennemi
function Combat.act(s: Session, serial: any, kind: any, idx: any, charge: any, extra: any)
	local n = num(serial, 0, 1e9)
	local i = num(idx, 1, 4)
	local ch = num(charge, 0, 1) or 0
	if not n or not i or type(kind) ~= "string" or not KINDS[kind] or i > KINDS[kind] or s.dead then
		return
	end
	i = math.floor(i)
	local now = os.clock()
	if now - s.lastAct < s.lastGap * 0.55 then
		return
	end
	if (kind == "ride") ~= s.mounted then
		return
	end
	local d = s.data
	local chant: any = nil
	if kind == "chant" then
		if type(extra) ~= "string" or not d.chants[extra] then
			return
		end
		chant = Skills[extra]
	end
	local name = Moves.clip(d.weapon, kind, i, if type(extra) == "string" then extra else nil)
	if not name then
		return
	end
	local clip = Clips.list[name]
	local skill: any = if kind == "skill" then Skills[Weapons[d.weapon].skill] else chant
	if skill then
		if s.fp < skill.fp then
			return
		end
		s.fp -= skill.fp
		s.dirty = true
	elseif kind == "toll" then
		if s.res < Config.RES_MAX then
			return
		end
		s.res = 0
		s.safeUntil = math.max(s.safeUntil, now + 1.2)
		s.dirty = true
	end
	local target: any = nil
	if kind == "crit" then
		target = type(extra) == "number" and Enemies.list[extra]
		local p = Sessions.pos(s)
		if not target or target.state ~= "broken" or not p or (target.pos - p).Magnitude > 22 + target.def.r then
			return
		end
		s.safeUntil = math.max(s.safeUntil, now + 0.9)
	end
	s.lastAct, s.lastGap = now, if kind == "l" then clip.cancel else clip.cancel * 0.9
	local rec = {
		kind = kind, clip = clip, name = name, t = now, charge = ch, skill = skill, chant = chant ~= nil, used = {}, count = 0, target = target, weapon = d.weapon,
	}
	s.acts[n] = rec
	s.acts[n - 6] = nil
	for k, a in s.acts do
		if now - a.t > 6 then
			s.acts[k] = nil
		end
	end
	for _, o in Sessions.all do
		if o ~= s and o.ready then
			Net.to(o.plr, "act", s.id, name, if type(extra) == "string" then extra else nil, kind)
		end
	end
	if skill then
		if skill.heal then
			task.delay(0.4, function()
				Sessions.heal(s, s.maxHp * skill.heal * (1 + s.mods.chant * 0.5))
				Net.to(s.plr, "healed")
			end)
		end
		if skill.buff then
			s.buffs[skill.buff] = workspace:GetServerTimeNow() + 40
			s.dirty = true
		end
	end
end

-- hit : numéro de la fenêtre de frappe (1..n), 100+k = projectile k, 200 = onde/aoe
function Combat.hit(s: Session, serial: any, hit: any, ids: any)
	local n = num(serial, 0, 1e9)
	local h = num(hit, 1, 300)
	if not n or not h or type(ids) ~= "table" or s.dead then
		return
	end
	local rec = s.acts[n]
	if not rec or os.clock() - rec.t > rec.clip.dur + 3.6 then
		return
	end
	h = math.floor(h)
	local p = Sessions.pos(s)
	if not p then
		return
	end
	local w = Weapons[rec.weapon]
	local sk = rec.skill
	local mv: number, stag: number, range: number = 0, 1, 0
	if h > 100 and h < 200 then
		local pr = sk and sk.proj
		if not pr or h - 100 > pr.n then
			return
		end
		mv, stag, range = pr.dmg, 0.9, pr.speed * pr.life + 24
	elseif h == 200 then
		if not sk or not sk.aoe then
			return
		end
		mv, stag, range = sk.aoe.dmg, 2.6, sk.aoe.r + 14
	else
		local win = rec.clip.hits[h]
		if not win then
			return
		end
		mv, stag = win.mv, win.stag or 1
		range = w.reach * win.rm + 15 + (if win.ring then Moves.ring(rec.kind, w.reach) else 0)
		if s.mounted then
			range += 14
		end
	end
	local handled = 0
	for _, id in ids do
		handled += 1
		if handled > 14 or type(id) ~= "number" then
			break
		end
		local e = Enemies.list[id]
		local key = h * 100000 + id
		if e and not e.dead and not rec.used[key] and (e.pos - p).Magnitude <= range + e.def.r then
			rec.used[key] = true
			local crit = rec.kind == "crit" and rec.target == e
			local m = mv * (1 + 0.6 * rec.charge)
			if crit then
				m = 2.4
			elseif e.state == "broken" then
				m *= 1.25
			end
			local buff = if (s.buffs.crescendo or 0) > workspace:GetServerTimeNow() then 0.2 else 0
			local dmg = Formula.outgoing(s.data, s.mods, m, s.res, buff, crit, rec.chant or (h > 100 and w.cls == "staff"), rng:NextNumber(-1, 1))
			if rec.kind == "toll" then
				dmg = math.floor(dmg * 1.15 + e.maxHp * (if e.boss then 0.02 else 0.18))
			end
			local st = if w.status and not rec.chant then { kind = w.status.kind, amt = w.status.amt * math.min(1.6, mv) * (1 + s.mods.status) } else nil
			local stance = w.stance * stag * (1 + s.mods.stance) * (1 + 0.5 * rec.charge)
			Enemies.damage(e, s, dmg, stance, crit, st)
			if rec.kind ~= "toll" then
				Sessions.addRes(s, Config.RES_HIT * (if crit then 4 else math.min(1.5, mv)))
			end
			if not sk or sk.leech then
				s.fp = math.min(s.maxFp, s.fp + (if sk then 0 else 1.6 + mv))
			end
			local leech = s.mods.leech + (if sk and sk.leech then sk.leech else 0)
			if leech > 0 then
				Sessions.heal(s, dmg * leech)
			end
			if crit then
				e.state = "chase"
				e.pause = 1.3
				e.invuln = 0
				Enemies.cast(e, "critend", e.id)
				Progress.event(s, "crit")
			end
			s.dirty = true
		end
	end
end

-- Résultat d'une attaque ennemie vue par la victime : hit | block | break | parry | dodge | perfect
function Combat.hurt(s: Session, eid: any, serial: any, hit: any, result: any)
	if type(eid) ~= "number" or type(serial) ~= "number" or type(hit) ~= "number" or type(result) ~= "string" or s.dead then
		return
	end
	local e = Enemies.list[eid]
	local p = Sessions.pos(s)
	if not e or not p or hit ~= hit or hit < 1 or hit > 400 then
		return
	end
	local rec
	for _, r in e.lastAtk do
		if r.serial == serial then
			rec = r
		end
	end
	if not rec then
		return
	end
	local a = rec.a
	local age = os.clock() - rec.t
	if age < a.wind * 0.6 or age > Timing.duration(a) + 5 then
		return
	end
	hit = math.floor(hit)
	local key = eid .. ":" .. serial .. ":" .. hit
	if s.hurtKeys[key] then
		return
	end
	s.hurtKeys[key] = true
	local base = e.def.dmg * (a.dmg or 1) * (if e.elite then 1.25 else 1) * (if e.p2 then 1.1 else 1) * (if Clock.thirteenth() then 1.12 else 1)
	local dist = (e.pos - p).Magnitude
	local ranged = false
	if hit > 100 and hit < 200 then
		if not a.proj then
			return
		end
		base *= a.proj.dmg
		ranged = true
	elseif hit >= 200 and hit < 300 then
		if not a.aoe then
			return
		end
		base *= a.aoe.dmg
		ranged = true
	elseif hit >= 300 then
		if not a.ring then
			return
		end
		base *= 0.72
		if dist > a.ring + 26 then
			return
		end
	else
		local win = Clips.list[a.clip].hits[hit]
		if not win or dist > e.def.reach * win.rm * 1.3 + 22 then
			return
		end
		base *= win.mv
	end
	if ranged and dist > 200 then
		return
	end
	local dmg = Formula.incoming(base, s.mods, s.data.cycle)
	if result == "dodge" or result == "perfect" then
		if result == "perfect" and not s.hurtKeys["p" .. eid .. ":" .. serial] then
			s.hurtKeys["p" .. eid .. ":" .. serial] = true
			Sessions.addRes(s, Config.RES_DODGE)
			s.fp = math.min(s.maxFp, s.fp + 6)
			Progress.event(s, "dodge")
		end
		return
	elseif result == "parry" and not a.noparry and not ranged then
		Sessions.addRes(s, Config.RES_PARRY)
		s.fp = math.min(s.maxFp, s.fp + 8)
		Progress.event(s, "parry")
		local hurt = if e.boss then e.def.stance * 0.24 elseif e.def.heavy then e.def.stance * 0.55 else e.def.stance
		e.stance += hurt * (1 + s.mods.stance)
		e.stanceT = os.clock()
		Enemies.cast(e, "parried", e.id, s.id)
		if e.stance >= e.def.stance and e.state ~= "broken" and not e.dead then
			Enemies.breakStance(e, if e.boss then 3 else 2.8)
			Net.to(s.plr, "broke", e.id)
		end
		return
	elseif result == "parry" then
		result = "block"
	end
	local w = Weapons[s.data.weapon]
	if result == "block" then
		dmg = math.max(1, math.floor(dmg * (1 - w.guard)))
		Sessions.damage(s, dmg, "block")
		return
	end
	Sessions.damage(s, if result == "break" then math.floor(dmg * 0.7) else dmg, if result == "break" then "break" else "hit")
	Sessions.addRes(s, -math.max(25, s.res * 0.34))
	if a.status then
		Sessions.addStatus(s, a.status.kind, a.status.amt)
	end
end

function Combat.drink(s: Session)
	if s.dead or s.flasks <= 0 or os.clock() - (s :: any).lastDrink < 0.7 or s.hp >= s.maxHp then
		return
	end
	(s :: any).lastDrink = os.clock()
	s.flasks -= 1
	s.dirty = true
	task.delay(0.38, function()
		Sessions.heal(s, s.maxHp * (0.42 + 0.05 * s.data.flaskLv))
		Net.to(s.plr, "healed")
	end)
end

-- Régénération, altérations, déclin de la résonance.
function Combat.tick(s: Session, dt: number)
	if s.dead or not s.ready then
		return
	end
	local now = os.clock()
	if s.fp < s.maxFp then
		local before = math.floor(s.fp)
		s.fp = math.min(s.maxFp, s.fp + dt * 1.5)
		if math.floor(s.fp) ~= before then
			s.dirty = true
		end
	end
	if s.res > 0 and now - s.resT > Config.RES_DECAY_DELAY then
		s.res = math.max(0, s.res - Config.RES_DECAY * dt)
		s.dirty = true
	end
	for k, v in s.buildup do
		if v > 0 then
			s.buildup[k] = math.max(0, v - 7 * dt)
			s.dirty = true
		end
	end
	if s.dot.left > 0 then
		s.dot.left -= dt
		s.hp -= s.dot.dps * dt
		s.dirty = true
		if s.hp <= 0 then
			s.hp = 1
			Sessions.damage(s, 2, "burn")
		end
	end
end

return Combat
