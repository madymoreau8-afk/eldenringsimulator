--!strict
-- Toutes les mathématiques de progression au même endroit, partagées serveur/client.
local Config = require(script.Parent.Parent.Config)
local Weapons = require(script.Parent.Parent.Defs.Weapons)
local Items = require(script.Parent.Parent.Defs.Items)
local Skills = require(script.Parent.Parent.Defs.Skills)

local F = {}

F.stats = { "vig", "spr", "endu", "str", "dex", "arc" }
F.statInfo = {
	vig = { name = { "Vigueur", "Vigor" }, desc = { "Vie maximale", "Maximum health" } },
	spr = { name = { "Esprit", "Mind" }, desc = { "Souffle maximal", "Maximum Breath" } },
	endu = { name = { "Endurance", "Endurance" }, desc = { "Endurance maximale", "Maximum stamina" } },
	str = { name = { "Force", "Strength" }, desc = { "Armes lourdes", "Heavy weapons" } },
	dex = { name = { "Dextérité", "Dexterity" }, desc = { "Armes agiles", "Agile weapons" } },
	arc = { name = { "Arcane", "Arcane" }, desc = { "Chants et altérations", "Chants and status effects" } },
}

local function soft(v: number, a: number, b: number, k: number): number
	-- 0 à la base 10, k au premier palier a, 1 au plafond b
	local x = v - 10
	if x <= 0 then
		return 0
	end
	local p, q = a - 10, b - 10
	if x <= p then
		return k * x / p
	end
	return k + (1 - k) * math.min(1, (x - p) / (q - p))
end
F.soft = soft

function F.level(stats: { [string]: number }): number
	local n = 1
	for _, s in F.stats do
		n += stats[s] - 10
	end
	return n
end

function F.levelCost(level: number): number
	return math.floor(70 + 22 * level + 2.2 * level * level)
end

function F.mods(profile: any): { [string]: number }
	local m = { hp = 0, stam = 0, fp = 0, dmg = 0, res = 0, echo = 0, armor = 0, chant = 0, status = 0, stance = 0, iframe = 0, leech = 0, crit = 0 }
	local function add(src: any)
		for k, v in src do
			m[k] = (m[k] or 0) + v
		end
	end
	for _, id in profile.charms do
		local c = Items.charms[id]
		if c then
			add(c.mod)
		end
	end
	local a = Items.armors[profile.armor]
	if a then
		add(a.mod)
		m.armor += a.armor
	end
	return m
end

function F.maxHp(p: any, m: any): number
	return math.floor((320 + 900 * soft(p.stats.vig, 35, 60, 0.68)) * (1 + m.hp))
end
function F.maxFp(p: any, m: any): number
	return math.floor((70 + 190 * soft(p.stats.spr, 35, 60, 0.68)) * (1 + m.fp))
end
function F.maxStam(p: any, m: any): number
	return math.floor((100 + 80 * soft(p.stats.endu, 35, 60, 0.7)) * (1 + m.stam))
end

function F.attack(p: any, id: string, up: number): number
	local w = Weapons[id]
	local b = w.base * (1 + 0.11 * up)
	local s = p.stats
	local k = w.sc[1] * soft(s.str, 35, 60, 0.65) + w.sc[2] * soft(s.dex, 35, 60, 0.65) + w.sc[3] * soft(s.arc, 35, 60, 0.65)
	return b * (1 + 0.95 * k)
end

function F.chantPower(p: any, id: string, up: number): number
	local staff = Weapons[id].cls == "staff"
	return (92 + 210 * soft(p.stats.arc, 35, 60, 0.65)) * (1 + 0.06 * up) * (if staff then 1.5 else 1)
end

function F.tier(res: number): number
	return math.floor(res / Config.RES_TIER)
end

-- Dégâts sortants d'une action. rnd ∈ [-1, 1].
function F.outgoing(p: any, m: any, mv: number, res: number, buff: number, crit: boolean, chant: boolean, rnd: number): number
	local id = p.weapon
	local up = p.weapons[id] or 0
	local base = if chant then F.chantPower(p, id, up) * (1 + m.chant) else F.attack(p, id, up)
	local d = base * mv * (1 + m.dmg) * (1 + F.tier(res) * Config.RES_DMG) * (1 + buff)
	if crit then
		d *= 1.9 + m.crit
	end
	return math.max(1, math.floor(d * (1 + rnd * 0.04)))
end

function F.incoming(base: number, m: any, cycle: number): number
	return math.max(1, math.floor(base * math.max(0.25, 1 - m.armor) * (1 + cycle * Config.CYCLE_DMG)))
end

F.status = {
	-- seuil atteint -> effet
	bleed = { name = { "HÉMORRAGIE", "HEMORRHAGE" }, color = Color3.fromRGB(224, 52, 62), pct = 0.11, flat = 70, bossPct = 0.035 },
	frost = { name = { "GEL", "FROSTBITE" }, color = Color3.fromRGB(150, 214, 250), pct = 0.07, flat = 50, bossPct = 0.022 },
	burn = { name = { "EMBRASEMENT", "IGNITION" }, color = Color3.fromRGB(255, 132, 48), pct = 0.09, flat = 60, bossPct = 0.028 },
}

function F.skill(id: string)
	return Skills[id]
end

return F
