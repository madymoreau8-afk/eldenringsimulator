--!strict
-- Progression : quêtes, primes, butin, forge, commerce, équipement, coffres, voyage, cycles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Formula = require(Shared.Combat.Formula)
local Items = require(Shared.Defs.Items)
local Weapons = require(Shared.Defs.Weapons)
local Skills = require(Shared.Defs.Skills)
local Quests = require(Shared.Defs.Quests)
local Regions = require(Shared.Defs.Regions)
local Layout = require(Shared.World.Layout)
local Clock = require(Shared.Clock)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session
local Progress = {}
local rng = Random.new()

-- Réinitialisation des ennemis après un repos (branchée par Main).
Progress.onRest = nil :: ((Session) -> ())?

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < 1e9
end

-- Butin ---------------------------------------------------------------------------------------------
-- kind : mat | weapon | charm | armor | chant
function Progress.give(s: Session, kind: string, id: string, n: number?): boolean
	local d = s.data
	local isNew = true
	if kind == "mat" then
		if d.mats[id] == nil then
			return false
		end
		d.mats[id] += n or 1
		Sessions.patch(s, "mats")
	elseif kind == "weapon" and Weapons[id] then
		if d.weapons[id] then
			-- doublon : converti en matériaux
			return Progress.give(s, "mat", if Weapons[id].rarity >= 4 then "coeurB" else "lingot", if Weapons[id].rarity >= 4 then 1 else 2)
		end
		d.weapons[id] = 0
		Sessions.patch(s, "weapons")
	elseif kind == "charm" and Items.charms[id] then
		if d.charmsOwned[id] then
			return Progress.give(s, "mat", "lingot", 2)
		end
		d.charmsOwned[id] = true
		Sessions.patch(s, "charmsOwned")
	elseif kind == "armor" and Items.armors[id] then
		if d.armors[id] then
			return Progress.give(s, "mat", "lingot", 3)
		end
		d.armors[id] = true
		Sessions.patch(s, "armors")
	elseif kind == "chant" and Skills[id] then
		isNew = not d.chants[id]
		d.chants[id] = true
		Sessions.patch(s, "chants")
	else
		return false
	end
	Net.to(s.plr, "loot", kind, id, n or 1, isNew)
	return true
end

local TIER_MAT: { [string]: { id: string, p: number } } = {
	lin = { id = "eclat", p = 0.34 },
	encre = { id = "eclat", p = 0.55 },
	braise = { id = "lingot", p = 0.34 },
	givre = { id = "lingot", p = 0.42 },
	cite = { id = "lingot", p = 0.6 },
}
local POOL: { [string]: { { string } } } = {
	lin = { { "weapon", "aiguilles" }, { "charm", "coquille" }, { "charm", "corde" }, { "charm", "meche" } },
	encre = { { "weapon", "passeur" }, { "charm", "ecaille" }, { "charm", "partition" }, { "charm", "sou" } },
	braise = { { "weapon", "battant" }, { "charm", "marteau" }, { "charm", "coeur" }, { "charm", "diapason" } },
	givre = { { "weapon", "courbelune" }, { "charm", "epine" }, { "charm", "sablier" }, { "armor", "veilleur" } },
	cite = { { "charm", "masque" }, { "charm", "sablier" }, { "armor", "sonneur" }, { "charm", "coeur" } },
}

function Progress.rollDrop(s: Session, region: string, elite: boolean)
	local luck = if Clock.thirteenth() then 2 else 1
	local m = TIER_MAT[region]
	if rng:NextNumber() < m.p * luck * (if elite then 1.6 else 1) then
		Progress.give(s, "mat", m.id, if elite then 2 else 1)
	end
	-- Pitié : la chance monte à chaque victoire sans pièce rare.
	s.data.pity += 1
	local chance = (0.012 + s.data.pity * 0.0011) * luck
	if rng:NextNumber() < chance then
		s.data.pity = 0
		local pool = {}
		for _, it in POOL[region] do
			local k, id = it[1], it[2]
			local owned = (k == "weapon" and s.data.weapons[id]) or (k == "charm" and s.data.charmsOwned[id]) or (k == "armor" and s.data.armors[id])
			if not owned then
				table.insert(pool, it)
			end
		end
		if #pool > 0 then
			local it = pool[rng:NextInteger(1, #pool)]
			Progress.give(s, it[1], it[2])
		else
			Progress.give(s, "mat", if region == "cite" then "coeurB" else "lingot", 2)
		end
	end
end

-- Quêtes ----------------------------------------------------------------------------------------------
local function questReward(s: Session, q: any)
	if q.echo > 0 then
		Sessions.addEchoes(s, q.echo, nil, true)
	end
	if q.item then
		Progress.give(s, "mat", q.item[1], q.item[2])
	end
end

function Progress.event(s: Session, id: string, n: number?)
	local d = s.data
	local q = Quests.main[d.quest]
	while q do
		local done = false
		if q.id == id then
			d.qn += n or 1
			done = d.qn >= (q.n or 1)
		elseif q.id:sub(1, 5) == "boss:" and d.bosses[q.id:sub(6)] then
			done = true
		end
		if not done then
			break
		end
		d.quest += 1
		d.qn = 0
		Net.to(s.plr, "quest", "done", d.quest - 1)
		questReward(s, q)
		id = "" -- un événement ne valide qu'une étape, mais les boss déjà vaincus s'enchaînent
		q = Quests.main[d.quest]
	end
	local b = Quests.bounty[d.bounty.i]
	if b and b.id == id then
		d.bounty.n += n or 1
		if d.bounty.n >= b.n then
			d.bounties += 1
			local lv = Formula.level(d.stats)
			Net.to(s.plr, "quest", "bounty", d.bounty.i)
			Sessions.addEchoes(s, math.floor(Formula.levelCost(lv) * 0.4 * b.echo), nil, true)
			Progress.give(s, "mat", if lv < 18 then "eclat" elseif lv < 45 then "lingot" else "coeurB", if lv < 45 then 3 else 1)
			d.bounty = { i = d.bounty.i % #Quests.bounty + 1, n = 0 }
		end
	end
	Sessions.patch(s, "quest", "qn", "bounty", "bounties")
end

-- Carillons ----------------------------------------------------------------------------------------------
local function near(s: Session, x: number, z: number, r: number): boolean
	local p = Sessions.pos(s)
	return p ~= nil and (p.X - x) ^ 2 + (p.Z - z) ^ 2 < r * r
end
local function atShrine(s: Session): any
	for _, sh in Layout.shrines do
		if near(s, sh.x, sh.z, 18) then
			return sh
		end
	end
	return nil
end
local function atNpc(s: Session): boolean
	return near(s, 0, 880, 70)
end

function Progress.gateOpen(s: Session): boolean
	for _, b in Layout.gate.need do
		if not s.data.bosses[b] then
			return false
		end
	end
	return true
end

function Progress.rest(s: Session, id: any)
	local sh = atShrine(s)
	if not sh or sh.id ~= id or s.dead then
		return
	end
	local first = not s.data.shrines[id]
	s.data.shrines[id] = true
	s.data.last = id
	s.hp, s.fp, s.flasks = s.maxHp, s.maxFp, s.data.flaskMax
	s.buildup, s.dot = {}, { left = 0, dps = 0 }
	s.chain = 0
	s.dirty = true
	Sessions.patch(s, "shrines", "last")
	Net.to(s.plr, "rested", id, first)
	Progress.event(s, "rest")
	if Progress.onRest then
		Progress.onRest(s)
	end
end

function Progress.travel(s: Session, id: any)
	if type(id) ~= "string" or not s.data.shrines[id] or s.dead then
		return
	end
	if not atShrine(s) then
		return
	end
	s.data.last = id
	s.mounted = false
	Sessions.teleport(s, Sessions.shrineCF(id))
	Sessions.broadcastLook(s)
end

function Progress.level(s: Session, stat: any, count: any)
	if type(stat) ~= "string" or not s.data.stats[stat] or not finite(count) then
		return
	end
	if not (atShrine(s) or atNpc(s)) then
		return
	end
	count = math.clamp(math.floor(count), 1, 10)
	local d = s.data
	local gained = 0
	for _ = 1, count do
		local cost = Formula.levelCost(Formula.level(d.stats))
		if d.echoes < cost or d.stats[stat] >= Config.MAX_LEVEL_STAT then
			break
		end
		d.echoes -= cost
		d.stats[stat] += 1
		gained += 1
	end
	if gained > 0 then
		local oldHp, oldFp = s.maxHp, s.maxFp
		Sessions.recalc(s)
		s.hp += s.maxHp - oldHp
		s.fp += s.maxFp - oldFp
		Net.to(s.plr, "echo", d.echoes, 0)
		Sessions.patch(s, "stats")
		Net.to(s.plr, "levelup", Formula.level(d.stats), stat)
		Progress.event(s, "level")
	end
end

function Progress.upgrade(s: Session, id: any)
	local d = s.data
	local lv = type(id) == "string" and d.weapons[id]
	if not lv or lv >= Config.MAX_UPGRADE or not atNpc(s) then
		return
	end
	local mat, n, echo = Items.upgradeCost(lv)
	if d.mats[mat] < n or d.echoes < echo then
		return
	end
	d.mats[mat] -= n
	d.echoes -= echo
	d.weapons[id] = lv + 1
	Net.to(s.plr, "echo", d.echoes, 0)
	Sessions.patch(s, "weapons", "mats")
	Net.to(s.plr, "forged", id, lv + 1)
	Progress.event(s, "upgrade")
end

function Progress.flask(s: Session, which: any)
	local d = s.data
	if d.mats.larme < 1 or not atShrine(s) then
		return
	end
	if which == "n" and d.flaskMax < 10 then
		d.flaskMax += 1
		s.flasks += 1
	elseif which == "lv" and d.flaskLv < 8 then
		d.flaskLv += 1
	else
		return
	end
	d.mats.larme -= 1
	s.dirty = true
	Sessions.patch(s, "mats", "flaskMax", "flaskLv")
end

function Progress.buy(s: Session, i: any)
	local it = type(i) == "number" and Quests.shop[i]
	if not it or not atNpc(s) then
		return
	end
	local d = s.data
	local owned = (it.kind == "weapon" and d.weapons[it.id]) or (it.kind == "charm" and d.charmsOwned[it.id]) or (it.kind == "armor" and d.armors[it.id]) or (it.kind == "chant" and d.chants[it.id])
	if owned or d.echoes < it.cost then
		return
	end
	d.echoes -= it.cost
	Net.to(s.plr, "echo", d.echoes, 0)
	Progress.give(s, it.kind, it.id, it.n)
end

function Progress.equip(s: Session, kind: any, id: any)
	local d = s.data
	if type(id) ~= "string" or s.dead then
		return
	end
	if kind == "weapon" and d.weapons[id] then
		if id == d.weapon then
			return
		end
		d.alt = d.weapon
		d.weapon = id
		Sessions.patch(s, "weapon", "alt")
	elseif kind == "armor" and d.armors[id] then
		d.armor = id
		Sessions.patch(s, "armor")
	elseif kind == "chant" and d.chants[id] then
		d.chant = id
		Sessions.patch(s, "chant")
	elseif kind == "charm" and d.charmsOwned[id] then
		local at = table.find(d.charms, id)
		if at then
			table.remove(d.charms, at)
		else
			if #d.charms >= d.slots then
				table.remove(d.charms, 1)
			end
			table.insert(d.charms, id)
		end
		Sessions.patch(s, "charms")
	else
		return
	end
	Sessions.recalc(s)
	Sessions.broadcastLook(s)
end

function Progress.chest(s: Session, id: any)
	if type(id) ~= "string" or s.data.chests[id] or s.dead then
		return
	end
	for _, c in Layout.chests do
		if c.id == id then
			if not near(s, c.x, c.z, 16) then
				return
			end
			s.data.chests[id] = true
			Sessions.patch(s, "chests")
			local l: any = c.loot
			Progress.give(s, l[1], l[2], l[3])
			local region = Regions[(require(Shared.World.Height) :: any).region(c.x, c.z)]
			Sessions.addEchoes(s, 90 + region.level * 34)
			Progress.event(s, "chest")
			return
		end
	end
end

-- Victoire sur un boss : récompense personnelle, unique la première fois de chaque cycle.
function Progress.bossKill(s: Session, id: string, def: any)
	local first = not s.data.bosses[id]
	local b = def.boss
	s.data.bosses[id] = true
	Sessions.patch(s, "bosses")
	if first then
		if b.weapon then
			Progress.give(s, "weapon", b.weapon)
		end
		if b.charm then
			Progress.give(s, "charm", b.charm)
		end
		if b.armor then
			Progress.give(s, "armor", b.armor)
		end
		Progress.give(s, "mat", "larme", 1)
		local killed = 0
		for _ in s.data.bosses do
			killed += 1
		end
		local slots = if killed >= 4 then 4 elseif killed >= 2 then 3 else 2
		if slots > s.data.slots then
			s.data.slots = slots
			Sessions.patch(s, "slots")
			Net.to(s.plr, "toast", { "Emplacement de breloque débloqué", "Charm slot unlocked" })
		end
	else
		Progress.give(s, "mat", if b.region == "lin" or b.region == "encre" then "lingot" else "coeurB", if b.region == "lin" then 3 else 1)
	end
	Net.to(s.plr, "bossdown", id, first)
	Progress.event(s, "boss:" .. id)
end

function Progress.cycle(s: Session)
	if not s.data.bosses.morne or not atShrine(s) then
		return
	end
	local d = s.data
	d.cycle += 1
	d.bosses, d.chests = {}, {}
	d.quest, d.qn = 5, 0
	Sessions.patch(s, "cycle", "bosses", "chests", "quest", "qn")
	Net.to(s.plr, "cycle", d.cycle)
	Sessions.teleport(s, Sessions.shrineCF("nef"))
	d.last = "nef"
end

function Progress.settings(s: Session, k: any, v: any)
	if type(k) == "string" and s.data.settings[k] ~= nil and finite(v) then
		s.data.settings[k] = math.clamp(v, 0, 3)
	end
end

function Progress.lost(s: Session)
	local l = s.data.lost
	if l and near(s, l.x, l.z, 16) and not s.dead then
		s.data.lost = nil
		Net.to(s.plr, "lost", nil)
		Sessions.addEchoes(s, l.n, nil, true)
		Net.to(s.plr, "toast", { "Échos retrouvés", "Echoes recovered" })
	end
end

return Progress
