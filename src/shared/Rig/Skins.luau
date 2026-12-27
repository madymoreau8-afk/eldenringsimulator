--!nonstrict
-- Habille les squelettes : quels maillages, sur quelle articulation, avec quelle palette.
local P = require(script.Parent.Palette)
local M = Enum.Material
local Skins = {}

local HELM = { hood = "helm_hood", helm = "helm_kettle", bell = "helm_bell", mask = "helm_mask", skull = "helm_skull", crown = "helm_crown", eyes = "helm_watcher", weed = "helm_nurse", founder = "helm_founder", winter = "helm_winter", widow = "helm_widow", antler = "helm_antler" }
local BARE = { hood = true, eyes = false, weed = true, crown = true, bell = true }

export type Use = { j: string, mesh: string, sx: number, s: number, skip: string? }

function Skins.plan(l, beast: boolean): { Use }
	local out: { Use } = {}
	local b = l.bulk or 1
	local function add(j: string, mesh: string, sx: number?, s: number?, skip: string?)
		table.insert(out, { j = j, mesh = "rig_" .. mesh, sx = sx or 1, s = s or 1, skip = skip })
	end
	if beast then
		if l.kind == "bug" then
			add("S", "bug_front"); add("P", "bug_rear"); add("N", "bug_head")
			for _, s in { "R", "L" } do
				local m = if s == "L" then "~" else ""
				add("A" .. s, "bug_leg" .. m); add("L" .. s, "bug_leg" .. m); add("F" .. s, "bug_shin" .. m); add("K" .. s, "bug_shin" .. m)
			end
			return out
		end
		add("P", "beast_rear", b); add("S", "beast_chest", b); add("N", "beast_neck", b); add("J", "beast_jaw"); add("T1", "beast_tail1")
		for _, j in { "AR", "AL", "LR", "LL" } do add(j, "beast_leg", b) end
		for _, j in { "FR", "FL", "KR", "KL" } do add(j, "beast_shin", b) end
		if l.kind == "stag" then
			add("H", "stag_head"); add("S", "stag_moss")
		else
			add("H", "beast_head"); add("T2", "beast_tail2")
		end
		if l.saddle then add("S", "saddle", b) end
		return out
	end
	add("S", "torso", b, 1, if l.core then nil else "core")
	add("P", if (l.skirtLen or 1) > 1.6 then "robe" else "hips", b)
	for _, s in { "R", "L" } do
		local m = if s == "L" then "~" else ""
		add("A" .. s, "arm" .. m, b); add("F" .. s, "hand" .. m, b); add("H" .. s, "fist" .. m, b)
		add("L" .. s, "leg" .. m, b); add("K" .. s, "shin" .. m, b); add("T" .. s, "boot" .. m, b)
		if l.pauldron ~= false then
			local k = if type(l.pauldron) == "number" then l.pauldron else 1
			add("A" .. s, "pauldron" .. m, b * k, k)
		end
	end
	local h = l.helm or l.head
	if HELM[h] then add("H", HELM[h]) end
	if BARE[h] ~= false and h ~= "mask" and h ~= "skull" and h ~= "widow" and h ~= "founder" and h ~= "winter" then add("H", "head") end
	if l.horns then add("H", "horns") end
	if l.plume then add("H", "plume") end
	if l.cape then add("C", "capefull", b) end
	if l.lantern then add("P", "lantern", b) end
	if l.shield then add("FL", "shield") end
	if l.furnace then add("S", "furnace", b) end
	if l.back == "pipes" then add("S", "pipes", b) elseif l.back == "shards" then add("S", "shards", b) end
	return out
end

local WEAPON = {
	guet = { P.steel, P.steel:Lerp(P.teal, 0.4), P.bronze }, ancre = { P.slate, P.teal, P.iron, M.CorrodedMetal }, aiguilles = { P.steel, P.coral, P.bronze }, passeur = { P.steel, P.violet, P.bronze },
	phare = { P.steel, P.teal, P.bronze }, battant = { P.bronze, P.teal, P.bronzeDark }, courbelune = { P.steel:Lerp(P.frost, 0.4), P.frost, P.bronze }, chantre = { P.bronze, P.violet, P.bronze },
	veuve = { P.coral:Lerp(P.steel, 0.65), P.coral, P.bronze }, encre = { P.ink:Lerp(P.violet, 0.25), P.violet, P.bone, M.Glass }, hivers = { P.frost, P.white, P.steel, M.Glacier }, cendrier = { P.ironDark, P.ember, P.iron, M.Basalt },
	morneglas = { P.bronze:Lerp(P.steel, 0.4), P.teal, P.bronze }, crochet = { P.iron, P.teal, P.iron, M.CorrodedMetal }, arbalete = { P.iron, P.coral, P.iron }, griffes = { P.ironDark, P.ember, P.iron },
}

-- slot -> couleur, matière, lueur ?
function Skins.paint(slot: string, l, weapon: string?): (Color3, Enum.Material, boolean)
	if weapon then
		local w = WEAPON[weapon] or WEAPON.guet
		if slot == "blade" then return w[1], w[4] or M.Metal, false
		elseif slot == "glow" then return w[2], M.Neon, true
		elseif slot == "gold" then return w[3], M.Metal, false end
		return P.wood:Lerp(P.night, 0.35), M.Leather, false
	end
	local glow = l.glow or P.teal
	if slot == "eye" or slot == "glow" or slot == "core" then return glow, M.Neon, true end
	local fur = l.fur
	if fur then
		if slot == "fur" then return fur, if l.kind == "bug" then M.Slate else M.Fabric, false
		elseif slot == "mane" then return l.mane or fur:Lerp(P.night, 0.35), M.Fabric, false
		elseif slot == "horns" then return l.horns or P.wood, M.Wood, false
		elseif slot == "bone" then return P.bone, M.Slate, false
		elseif slot == "moss" then return (l.mane or P.moss):Lerp(P.moss, 0.6), M.LeafyGrass, false
		elseif slot == "leather" then return P.wood, M.Leather, false
		elseif slot == "trim" then return P.bronze, M.Metal, false end
		return fur:Lerp(P.night, 0.42), M.Slate, false
	end
	local cloth, metal = l.cloth or P.ink, l.metal or P.iron
	if slot == "cloth" then return cloth, l.cm or M.Fabric, false
	elseif slot == "dark" then return cloth:Lerp(P.night, 0.5), M.Leather, false
	elseif slot == "metal" then return metal, l.mm or M.Metal, false
	elseif slot == "trim" then return l.trim or P.bronze, M.Metal, false
	elseif slot == "skin" then return l.skin or P.bone, l.sm or M.SmoothPlastic, false
	elseif slot == "leather" then return P.wood:Lerp(P.night, 0.3), M.Leather, false
	elseif slot == "cape" then return l.cape or cloth, M.Fabric, false
	elseif slot == "horns" or slot == "bone" then return l.horns or P.bone, M.Slate, false
	elseif slot == "plume" then return l.plume or P.coral, M.Fabric, false
	elseif slot == "veil" then return (l.cape or cloth):Lerp(P.night, 0.2), M.Fabric, false end
	return metal, M.Metal, false
end

local PROP = { stone = M.Slate, moss = M.Grass, leafA = M.LeafyGrass, leafB = M.LeafyGrass }
function Skins.prop(slot: string, c1: Color3?, c2: Color3?): (Color3, Enum.Material)
	local hex, mat = slot:match("^(%x%x%x%x%x%x)|(%a+)$")
	if hex then return Color3.fromHex(hex), (M :: any)[mat] end
	if slot == "stone" or slot == "leafA" then return c1 or P.slate, PROP[slot] end
	if slot == "leafB" then return c2 or c1 or P.moss, PROP[slot] end
	if slot == "moss" then return c2 or P.moss, PROP[slot] end
	return (c1 or P.slate):Lerp(P.night, 0.4), M.Slate
end

function Skins.weapons(): { string }
	local t = {}
	for id in WEAPON do table.insert(t, id) end
	table.sort(t)
	return t
end
return Skins
