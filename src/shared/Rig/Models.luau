--!nonstrict
-- Modèles 100 % procéduraux : corps, armures, bêtes et armes, décrits en listes de pièces.
local P = require(script.Parent.Palette)

export type Piece = {
	j: string, s: Vector3, o: CFrame, c: Color3, m: Enum.Material, sh: string, t: number, tag: string?,
}
export type Look = { [string]: any }
export type WeaponModel = { pieces: { Piece }, base: number, tip: number, grip: number?, glow: Color3?, dual: boolean? }

local M = Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

local Models = {}

local function piece(list: { Piece }, j: string, s: Vector3, o: CFrame, c: Color3, m: Enum.Material?, sh: string?, t: number?, tag: string?)
	table.insert(list, { j = j, s = s, o = o, c = c, m = m or M.SmoothPlastic, sh = sh or "Block", t = t or 0, tag = tag })
end

-- Humanoïde -------------------------------------------------------------------------------------
function Models.humanoid(l: Look): { Piece }
	local out: { Piece } = {}
	local cloth: Color3 = l.cloth or P.ink
	local metal: Color3 = l.metal or P.iron
	local trim: Color3 = l.trim or P.bronze
	local skin: Color3 = l.skin or P.bone
	local glow: Color3 = l.glow or P.teal
	local mm: Enum.Material = l.mm or M.Metal
	local cm: Enum.Material = l.cm or M.Fabric
	local b: number = l.bulk or 1
	local function add(j: string, s: Vector3, o: CFrame, c: Color3, m: Enum.Material?, sh: string?, t: number?, tag: string?)
		piece(out, j, s, o, c, m, sh, t, tag)
	end

	-- Bassin, jupe
	add("P", V(1.12 * b, 0.55, 0.72 * b), CF(0, -0.02, 0), cloth, cm)
	add("P", V(1.2 * b, 0.18, 0.8 * b), CF(0, 0.22, 0), trim, M.Leather)
	add("P", V(0.3, 0.3, 0.12), CF(0, 0.22, -0.42 * b), trim, mm)
	if l.skirt ~= false then
		local len = l.skirtLen or 1.05
		for i = -1, 1, 2 do
			add("P", V(0.5 * b, len, 0.1), CF(i * 0.32 * b, -0.2 - len / 2, -0.38 * b) * A(rad(-7), 0, rad(i * 5)), cloth, cm)
			add("P", V(0.5 * b, len * 1.08, 0.1), CF(i * 0.32 * b, -0.2 - len / 2, 0.38 * b) * A(rad(8), 0, rad(i * 5)), cloth, cm)
			add("P", V(0.1, len * 0.8, 0.6 * b), CF(i * 0.62 * b, -0.14 - len * 0.4, 0) * A(0, 0, rad(i * 12)), metal, mm)
		end
	end
	-- Torse
	add("S", V(1.08 * b, 0.62, 0.66 * b), CF(0, 0.24, 0), cloth, cm)
	add("S", V(1.5 * b, 0.86, 0.88 * b), CF(0, 0.92, 0), metal, mm)
	add("S", V(1.16 * b, 0.6, 0.18), CF(0, 0.94, -0.47 * b) * A(rad(-6), 0, 0), metal:Lerp(P.white, 0.12), mm)
	add("S", V(0.14, 0.92, 0.12), CF(0, 0.86, -0.56 * b), trim, mm)
	add("S", V(1.2 * b, 0.26, 0.84 * b), CF(0, 1.42, 0.02), cloth:Lerp(P.white, 0.08), cm)
	if l.core then
		add("S", V(0.26, 0.26, 0.26), CF(0, 1.02, -0.6 * b), glow, M.Neon, "Ball", 0, "glow")
	end
	-- Bras
	for _, side: any in { { "AR", "FR", "HR", 1 }, { "AL", "FL", "HL", -1 } } :: { any } do
		local s = side[4] :: number
		local a, f, h = side[1] :: string, side[2] :: string, side[3] :: string
		add(a, V(0.46 * b, 1.02, 0.5 * b), CF(s * 0.04, -0.46, 0), cloth, cm)
		if l.pauldron ~= false then
			local k = l.pauldron or 1
			add(a, V(0.74, 0.44, 0.84) * k, CF(s * 0.12, 0.08, 0) * A(0, 0, rad(-18 * s)), metal, mm)
			add(a, V(0.62, 0.22, 0.72) * k, CF(s * 0.2, -0.24, 0) * A(0, 0, rad(-10 * s)), trim, mm)
		end
		add(f, V(0.42 * b, 0.86, 0.46 * b), CF(0, -0.42, 0), metal, mm)
		add(f, V(0.48 * b, 0.14, 0.52 * b), CF(0, -0.12, 0), trim, mm)
		add(h, V(0.34, 0.36, 0.4), CF(0, -0.08, 0), l.glove or cloth, M.Leather)
	end
	-- Jambes
	for _, side in { { "LR", "KR", "TR", 1 }, { "LL", "KL", "TL", -1 } } do
		local s = side[4] :: number
		add(side[1] :: string, V(0.58 * b, 1.3, 0.64 * b), CF(s * 0.02, -0.62, 0), cloth, cm)
		add(side[2] :: string, V(0.5 * b, 1.1, 0.54 * b), CF(0, -0.62, 0), metal, mm)
		add(side[2] :: string, V(0.54 * b, 0.32, 0.6 * b), CF(0, -0.02, -0.04), trim, mm)
		add(side[3] :: string, V(0.5 * b, 0.3, 0.94), CF(0, -0.13, -0.18), metal:Lerp(P.night, 0.3), M.Leather)
	end
	-- Tête
	local head = l.head or "hood"
	add("H", V(0.42, 0.34, 0.42), CF(0, 0, 0), cloth, cm)
	if head == "hood" then
		add("H", V(0.74, 0.8, 0.74), CF(0, 0.5, -0.02), P.night, M.Fabric, "Ball")
		add("H", V(0.92, 0.86, 0.5), CF(0, 0.56, 0.2), cloth, cm)
		add("H", V(0.94, 0.2, 0.84), CF(0, 0.98, 0.02) * A(rad(6), 0, 0), cloth, cm)
		for i = -1, 1, 2 do
			add("H", V(0.14, 0.86, 0.66), CF(i * 0.44, 0.52, -0.04) * A(0, rad(i * -10), rad(i * 5)), cloth, cm)
			add("H", V(0.1, 0.07, 0.06), CF(i * 0.14, 0.56, -0.38), glow, M.Neon, "Block", 0, "glow")
		end
	elseif head == "helm" then
		add("H", V(0.84, 0.92, 0.88), CF(0, 0.52, 0), metal, mm)
		add("H", V(0.6, 0.5, 0.34), CF(0, 0.34, -0.4) * A(rad(14), 0, 0), metal:Lerp(P.white, 0.14), mm)
		add("H", V(0.62, 0.08, 0.1), CF(0, 0.62, -0.44), glow, M.Neon, "Block", 0, "glow")
		add("H", V(0.12, 0.42, 1.06), CF(0, 1.04, 0.06), trim, mm)
		if l.plume then
			add("H", V(0.16, 0.7, 1.1), CF(0, 1.36, 0.36) * A(rad(24), 0, 0), l.plume, M.Fabric)
		end
	elseif head == "bell" then
		-- Tête-cloche : silhouette signature des serviteurs de Glasmorne.
		add("H", V(0.7, 0.36, 0.7), CF(0, 1.02, 0), trim, mm)
		add("H", V(0.94, 0.42, 0.94), CF(0, 0.7, 0), trim, mm)
		add("H", V(1.18, 0.34, 1.18), CF(0, 0.36, 0), trim:Lerp(P.night, 0.15), mm)
		add("H", V(1.36, 0.12, 1.36), CF(0, 0.16, 0), trim:Lerp(P.white, 0.18), mm)
		add("H", V(0.22, 0.3, 0.22), CF(0, 1.32, 0), metal, mm)
		add("H", V(0.08, 0.72, 0.06), CF(0.12, 0.6, -0.55) * A(0, 0, rad(14)), glow, M.Neon, "Block", 0, "glow")
		add("H", V(0.06, 0.4, 0.06), CF(-0.08, 0.36, -0.58) * A(0, 0, rad(-28)), glow, M.Neon, "Block", 0, "glow")
	elseif head == "mask" then
		add("H", V(0.72, 0.82, 0.74), CF(0, 0.5, 0.02), cloth, cm, "Block")
		add("H", V(0.62, 0.84, 0.16), CF(0, 0.5, -0.4), skin, M.SmoothPlastic)
		for i = -1, 1, 2 do
			add("H", V(0.16, 0.06, 0.06), CF(i * 0.15, 0.6, -0.49) * A(0, 0, rad(i * 12)), glow, M.Neon, "Block", 0, "glow")
		end
		add("H", V(0.04, 0.5, 0.05), CF(0.1, 0.34, -0.49) * A(0, 0, rad(-10)), P.night)
	elseif head == "skull" then
		add("H", V(0.74, 0.7, 0.8), CF(0, 0.58, 0.02), skin, M.Slate, "Ball")
		add("H", V(0.46, 0.34, 0.46), CF(0, 0.24, -0.1), skin:Lerp(P.night, 0.14), M.Slate)
		for i = -1, 1, 2 do
			add("H", V(0.16, 0.14, 0.1), CF(i * 0.16, 0.56, -0.36), glow, M.Neon, "Block", 0, "glow")
		end
	elseif head == "crown" then
		add("H", V(0.76, 0.86, 0.8), CF(0, 0.52, 0), skin, l.sm or M.Marble)
		add("H", V(0.62, 0.1, 0.1), CF(0, 0.6, -0.42), glow, M.Neon, "Block", 0, "glow")
		for i = -2, 2 do
			local an = rad(i * 26)
			add("H", V(0.12, 1 - math.abs(i) * 0.14, 0.12), CF(math.sin(an) * 0.5, 1.2, -math.cos(an) * 0.3 + 0.12) * A(rad(-8), 0, rad(-i * 12)), trim, mm)
		end
	end
	-- Cornes / ramures / cierges
	if l.horns then
		for i = -1, 1, 2 do
			add("H", V(0.2, 0.7, 0.2), CF(i * 0.52, 0.98, 0) * A(0, 0, rad(-42 * i)), l.horns, M.Slate)
			add("H", V(0.15, 0.66, 0.15), CF(i * 0.9, 1.44, 0) * A(0, 0, rad(-8 * i)), l.horns, M.Slate)
		end
	end
	if l.cape then
		for i = -1, 1 do
			add("C", V(0.56 * b, 2.7 - math.abs(i) * 0.3, 0.08), CF(i * 0.5 * b, -1.3 + math.abs(i) * 0.12, 0.06 + math.abs(i) * -0.05) * A(rad(3), rad(i * -12), rad(i * 4)), l.cape, cm)
		end
		add("S", V(1.44 * b, 0.22, 0.3), CF(0, 1.5, 0.42 * b), trim, mm)
	end
	if l.lantern then
		add("P", V(0.36, 0.5, 0.36), CF(-0.78 * b, -0.36, 0.1), glow, M.Neon, "Block", 0.1, "glow")
		add("P", V(0.44, 0.1, 0.44), CF(-0.78 * b, -0.06, 0.1), trim, mm)
		add("P", V(0.44, 0.1, 0.44), CF(-0.78 * b, -0.64, 0.1), trim, mm)
	end
	if l.shield then
		add("FL", V(0.16, 1.7, 1.25), CF(-0.34, -0.5, 0), l.shield, mm)
		add("FL", V(0.22, 1.3, 0.16), CF(-0.38, -0.5, 0), trim, mm)
		add("FL", V(0.3, 0.42, 0.42), CF(-0.44, -0.5, 0), trim, mm, "Ball")
	end
	if l.back == "pipes" then
		for i = -1, 1 do
			add("S", V(1.9 + (1 - math.abs(i)) * 0.9, 0.3, 0.3), CF(i * 0.42 * b, 1.6 + (1 - math.abs(i)) * 0.4, 0.62 * b) * A(0, 0, rad(90 - i * 10)), P.ironDark, M.Metal, "Cyl")
			add("S", V(0.16, 0.26, 0.26), CF(i * 0.58 * b, 2.5 + (1 - math.abs(i)) * 0.8, 0.62 * b) * A(0, 0, rad(90)), glow, M.Neon, "Cyl", 0, "glow")
		end
	elseif l.back == "shards" then
		for i = -2, 2 do
			add("S", V(0.22, 1.9 - math.abs(i) * 0.3, 0.16), CF(i * 0.36, 1.7 - math.abs(i) * 0.12, 0.6) * A(rad(20), 0, rad(-i * 22)), glow, M.Glass, "Block", 0.25)
		end
	elseif l.back == "roots" then
		for i = -2, 2 do
			add("S", V(0.18, 1.6, 0.18), CF(i * 0.36, 1.3, 0.55) * A(rad(34), 0, rad(-i * 26)), P.wood, M.Wood)
		end
	end
	return out
end

-- Bêtes ------------------------------------------------------------------------------------------
function Models.beast(l: Look): { Piece }
	local out: { Piece } = {}
	local fur: Color3 = l.fur or P.slate
	local dark = fur:Lerp(P.night, 0.35)
	local glow: Color3 = l.glow or P.teal
	local fm: Enum.Material = l.fm or M.Fabric
	local b = l.bulk or 1
	local t = l.t or 0
	local function add(j: string, s: Vector3, o: CFrame, c: Color3, m: Enum.Material?, sh: string?, tr: number?, tag: string?)
		piece(out, j, s, o, c, m or fm, sh, tr or t, tag)
	end
	if l.kind == "bug" then
		for i = 0, 3 do
			local k = 1 - math.abs(i - 1.4) * 0.12
			add(if i < 2 then "S" else "P", V(1.9 * k, 1.05 * k, 0.86), CF(0, 0.2, if i < 2 then -0.55 + i * 0.75 else -0.85 + (i - 2) * 0.75), fur:Lerp(dark, i * 0.25), M.Slate)
			add(if i < 2 then "S" else "P", V(0.2, 0.1, 0.8), CF(0, 0.2 + 0.56 * k, if i < 2 then -0.55 + i * 0.75 else -0.85 + (i - 2) * 0.75), glow, M.Neon, "Block", 0, "glow")
		end
		add("N", V(1.2, 0.8, 0.8), CF(0, -0.3, -0.2), dark, M.Slate)
		for i = -1, 1, 2 do
			add("N", V(0.1, 0.1, 1), CF(i * 0.36, 0, -0.9) * A(rad(20), rad(-i * 18), 0), dark, M.Slate)
			add("N", V(0.16, 0.16, 0.16), CF(i * 0.36, -0.1, -0.62), glow, M.Neon, "Ball", 0, "glow")
		end
		for _, j in { "AR", "AL", "LR", "LL" } do
			local s = if j:sub(2) == "R" then 1 else -1
			add(j, V(0.26, 1.3, 0.26), CF(s * 0.35, -0.5, 0) * A(0, 0, rad(s * 24)), dark, M.Slate)
		end
		for _, j in { "FR", "FL", "KR", "KL" } do
			local s = if j:sub(2) == "R" then 1 else -1
			add(j, V(0.18, 1.3, 0.18), CF(s * 0.52, -0.62, 0), dark, M.Slate)
		end
		return out
	end
	local stag = l.kind == "stag"
	add("P", V(1.06 * b, 1.18 * b, 1.7), CF(0, 0.1, 0.3), fur)
	add("P", V(0.96 * b, 0.98 * b, 1.9), CF(0, 0.12, -1), dark)
	add("S", V(1.28 * b, 1.44 * b, 1.5), CF(0, 0.12, -0.7), fur)
	add("S", V(1.1 * b, 0.7 * b, 1.2), CF(0, -0.44, -0.7), dark)
	add("S", V(0.9 * b, 0.4, 1.4), CF(0, 0.92 * b, -0.5) * A(rad(6), 0, 0), if l.mane then l.mane else dark)
	add("N", V(0.8 * b, 1.4, 0.86 * b), CF(0, 0.36, -0.42) * A(rad(-46), 0, 0), if l.mane then l.mane else fur)
	add("H", V(0.72, 0.66, 0.8), CF(0, 0.08, -0.1), fur)
	add("H", V(0.44, 0.36, 0.86), CF(0, 0, -0.78), dark)
	add("J", V(0.38, 0.14, 0.8), CF(0, -0.06, -0.54), dark)
	for i = -1, 1, 2 do
		add("H", V(0.12, 0.1, 0.1), CF(i * 0.3, 0.18, -0.5), glow, M.Neon, "Block", 0, "glow")
		add("H", V(0.16, 0.5, 0.24), CF(i * 0.28, 0.56, 0.12) * A(rad(-16), 0, rad(-i * 14)), dark)
	end
	for _, j in { "AR", "AL", "LR", "LL" } do
		add(j, V(0.46 * b, 1.4, 0.62 * b), CF(0, -0.56, 0), fur)
	end
	for _, j in { "FR", "FL", "KR", "KL" } do
		add(j, V(0.3 * b, 1.3, 0.34 * b), CF(0, -0.58, 0), dark)
		add(j, V(0.36 * b, 0.22, 0.5 * b), CF(0, -1.2, -0.08), if stag then P.night else dark)
	end
	if stag then
		add("T1", V(0.3, 0.6, 0.3), CF(0, -0.1, 0.2) * A(rad(20), 0, 0), dark)
		local hc: Color3 = l.horns or P.wood
		for i = -1, 1, 2 do
			add("H", V(0.2, 1.5, 0.2), CF(i * 0.5, 1.1, 0.1) * A(rad(-10), 0, rad(-34 * i)), hc, M.Wood)
			add("H", V(0.17, 1.5, 0.17), CF(i * 1.16, 2.24, 0) * A(rad(10), 0, rad(-20 * i)), hc, M.Wood)
			add("H", V(0.13, 1.1, 0.13), CF(i * 1.0, 1.9, -0.5) * A(rad(-50), 0, rad(-10 * i)), hc, M.Wood)
			add("H", V(0.13, 1, 0.13), CF(i * 1.7, 2.3, 0.1) * A(0, 0, rad(-64 * i)), hc, M.Wood)
			add("H", V(0.12, 0.9, 0.12), CF(i * 1.44, 3.1, 0) * A(rad(-20), 0, rad(4 * i)), hc, M.Wood)
			add("H", V(0.44, 0.44, 0.44), CF(i * 1.7, 2.75, 0.1), glow, M.Neon, "Ball", 0.1, "glow")
			add("H", V(0.3, 0.3, 0.3), CF(i * 1.05, 2.45, -0.9), glow, M.Neon, "Ball", 0.1, "glow")
		end
		for i = 0, 4 do
			add("S", V(0.2, 0.9 + (i % 2) * 0.4, 0.2), CF(((i % 3) - 1) * 0.4, 1.1, -1.2 + i * 0.35) * A(rad(20), 0, rad(((i % 3) - 1) * -20)), hc, M.Wood)
		end
	else
		add("T1", V(0.4, 0.42, 1.2), CF(0, 0, 0.5) * A(rad(24), 0, 0), if l.mane then l.mane else fur)
		add("T2", V(0.5, 0.5, 1.3), CF(0, -0.4, 0.5) * A(rad(34), 0, 0), if l.mane then l.mane else dark)
	end
	if l.saddle then
		add("S", V(1.36 * b, 0.2, 1.1), CF(0, 0.92 * b, -0.1), P.wood, M.Leather, "Block", 0)
		add("S", V(1.42 * b, 0.9, 0.3), CF(0, 0.4, -0.1), P.bronze, M.Leather, "Block", 0)
	end
	if l.spikes then
		for i = 0, 3 do
			add(if i < 2 then "S" else "P", V(0.18, 0.7, 0.18), CF(0, 0.98, -1 + (i % 2) * 0.7) * A(rad(28), 0, 0), l.spikes, M.Glass, "Block", 0.15)
		end
	end
	return out
end

-- Armes ------------------------------------------------------------------------------------------
-- Repère main : poignée à l'origine, lame vers -Z, tranchant selon Y.
local ZCYL = A(0, rad(90), 0)
local W: { [string]: () -> WeaponModel } = {}

local function weapon(tip: number, base: number, glow: Color3?, grip: number?, f: (any) -> ()): WeaponModel
	local list: { Piece } = {}
	f(function(s: Vector3, o: CFrame, c: Color3, m: Enum.Material?, sh: string?, t: number?, tag: string?)
		piece(list, "HR", s, o, c, m or M.Metal, sh, t, tag)
	end)
	return { pieces = list, base = base, tip = tip, grip = grip, glow = glow }
end
local function hilt(add: any, len: number, c: Color3, z: number?)
	add(V(len, 0.2, 0.2), CF(0, 0, z or 0) * ZCYL, c, M.Leather, "Cyl")
end
local function blade(add: any, w: number, th: number, from: number, len: number, c: Color3, m: Enum.Material?, tag: string?)
	add(V(th, w, len), CF(0, 0, -from - len / 2), c, m or M.Metal, "Block", 0, tag)
	add(V(th, w, w * 1.7), CF(0, 0, -from - len - w * 0.85), c, m or M.Metal, "Wedge", 0, tag)
end

W.guet = function()
	return weapon(4.4, 0.7, nil, nil, function(add)
		hilt(add, 0.95, P.wood)
		add(V(0.2, 0.2, 0.2), CF(0, 0, 0.56), P.bronze, M.Metal, "Ball")
		add(V(0.18, 1.1, 0.18), CF(0, 0, -0.5), P.bronze)
		blade(add, 0.36, 0.09, 0.58, 3.1, P.steel)
		add(V(0.11, 0.1, 2.7), CF(0, 0, -1.95), P.iron)
	end)
end
W.ancre = function()
	return weapon(6.4, 1.2, nil, 0.75, function(add)
		hilt(add, 1.9, P.wood, 0.3)
		add(V(0.3, 0.7, 0.7), CF(0, 0, 1.35), P.iron, M.CorrodedMetal, "Ball")
		add(V(0.3, 1.9, 0.3), CF(0, 0, -0.75), P.iron, M.CorrodedMetal)
		blade(add, 0.78, 0.2, 0.9, 4.1, P.slate, M.CorrodedMetal)
		add(V(0.22, 0.24, 3.9), CF(0, 0, -2.9), P.ironDark)
		for i = -1, 1, 2 do
			add(V(0.26, 1.1, 0.34), CF(0, i * 0.86, -4.7) * A(rad(i * 40), 0, 0), P.iron, M.CorrodedMetal)
		end
	end)
end
W.aiguilles = function()
	local w = weapon(2.7, 0.4, P.coral, nil, function(add)
		hilt(add, 0.72, P.ink)
		add(V(0.14, 0.5, 0.14), CF(0, 0, -0.4), P.bronze)
		blade(add, 0.2, 0.08, 0.46, 1.8, P.steel)
		add(V(0.09, 0.05, 1.8), CF(0, 0.06, -1.36), P.coral, M.Neon, "Block", 0, "glow")
	end)
	w.dual = true
	return w
end
W.passeur = function()
	return weapon(5.6, 2.6, P.violet, 0.9, function(add)
		add(V(5.4, 0.2, 0.2), CF(0, 0, -1.7) * ZCYL, P.wood, M.Wood, "Cyl")
		add(V(0.34, 0.5, 0.5), CF(0, 0, -4.3), P.bronze)
		for i = 0, 3 do
			add(V(0.1, 0.92, 0.62 - i * 0.12), CF(0, -0.4 - i * 0.68, -4.4 + i * i * 0.13) * A(rad(-i * 13), 0, 0), P.steel)
		end
		add(V(0.12, 2.4, 0.08), CF(0, -1.3, -4.62) * A(rad(-14), 0, 0), P.violet, M.Neon, "Block", 0, "glow")
	end)
end
W.phare = function()
	return weapon(7, 4.6, P.teal, 1.1, function(add)
		add(V(7, 0.19, 0.19), CF(0, 0, -1.6) * ZCYL, P.wood, M.Wood, "Cyl")
		add(V(0.5, 0.5, 0.5), CF(0, 0, -4.9), P.bronze)
		add(V(0.36, 0.36, 0.36), CF(0, 0, -4.9), P.teal, M.Neon, "Ball", 0, "glow")
		blade(add, 0.44, 0.12, 5.1, 1.2, P.steel)
		add(V(0.12, 0.44, 0.7), CF(0, 0, -5.4) * A(0, 0, rad(180)), P.steel, M.Metal, "Wedge")
	end)
end
W.battant = function()
	return weapon(5.4, 3.2, P.teal, 1, function(add)
		add(V(5.2, 0.24, 0.24), CF(0, 0, -1.6) * ZCYL, P.iron, M.Metal, "Cyl")
		add(V(1.7, 1.7, 1.7), CF(0, 0, -4.7), P.bronze, M.Metal, "Ball")
		add(V(0.3, 1.86, 1.86), CF(0, 0, -4.7) * ZCYL, P.bronzeDark, M.Metal, "Cyl")
		add(V(0.5, 0.8, 0.8), CF(0, 0, -5.55) * ZCYL, P.bronze, M.Metal, "Cyl")
		add(V(0.34, 1.9, 1.9), CF(0, 0, -4.3) * ZCYL, P.teal, M.Neon, "Cyl", 0.2, "glow")
	end)
end
W.courbelune = function()
	return weapon(5, 0.8, P.frost, 0.6, function(add)
		hilt(add, 1.3, P.ink, 0.15)
		add(V(0.44, 0.5, 0.1), CF(0, 0, -0.56), P.bronze)
		for i = 0, 5 do
			add(V(0.08, 0.27, 0.76), CF(0, 0.02 + i * i * 0.028, -1 - i * 0.7) * A(rad(i * 3.4), 0, 0), P.steel:Lerp(P.frost, i / 6))
		end
		add(V(0.08, 0.27, 0.5), CF(0, 0.98, -5.05) * A(rad(22), 0, 0), P.frost, M.Metal, "Wedge")
	end)
end
W.chantre = function()
	return weapon(4, 2.4, P.violet, nil, function(add)
		add(V(5.6, 0.18, 0.18), CF(0, 0, -0.6) * ZCYL, P.wood, M.Wood, "Cyl")
		for i = 0, 7 do
			local an = rad(i * 45)
			add(V(0.14, 0.52, 0.14), CF(0, math.sin(an) * 0.64, -3.9 + math.cos(an) * 0.64) * A(an, 0, 0), P.bronze)
		end
		add(V(0.56, 0.56, 0.56), CF(0, 0, -3.9), P.violet, M.Neon, "Ball", 0, "glow")
	end)
end
W.veuve = function()
	return weapon(6.6, 3.6, P.coral, 1.1, function(add)
		add(V(6.4, 0.2, 0.2), CF(0, 0, -1.4) * ZCYL, P.ink, M.Metal, "Cyl")
		add(V(0.4, 0.6, 0.5), CF(0, 0, -4.3), P.bronze)
		blade(add, 0.7, 0.12, 4.3, 1.5, P.coral:Lerp(P.steel, 0.6))
		add(V(0.14, 0.1, 1.9), CF(0, -0.3, -5.3), P.coral, M.Neon, "Block", 0, "glow")
		add(V(0.12, 0.9, 0.4), CF(0, 0.56, -4.7) * A(rad(-30), 0, 0), P.steel)
	end)
end
W.encre = function()
	return weapon(4.9, 0.7, P.violet, nil, function(add)
		hilt(add, 1, P.ink)
		add(V(0.24, 0.9, 0.3), CF(0, 0, -0.56) * A(rad(20), 0, 0), P.violet:Lerp(P.night, 0.5))
		for i = 0, 6 do
			add(V(0.11, 0.42 - i * 0.03, 0.6), CF(0, math.sin(i * 1.3) * 0.12, -0.95 - i * 0.56) * A(rad(math.cos(i * 1.3) * 14), 0, 0), P.ink, M.Glass)
		end
		add(V(0.13, 0.07, 3.8), CF(0, 0, -2.7), P.violet, M.Neon, "Block", 0, "glow")
	end)
end
W.hivers = function()
	local w = weapon(3.5, 0.5, P.frost, nil, function(add)
		hilt(add, 0.85, P.slate)
		add(V(0.16, 0.7, 0.16), CF(0, 0, -0.46), P.steel)
		blade(add, 0.36, 0.1, 0.5, 2.3, P.frost, M.Glacier)
		add(V(0.12, 0.08, 2.2), CF(0, -0.12, -1.6), P.white, M.Neon, "Block", 0.1, "glow")
	end)
	w.dual = true
	return w
end
W.cendrier = function()
	return weapon(5.8, 3.4, P.ember, 1.1, function(add)
		add(V(5.6, 0.28, 0.28), CF(0, 0, -1.6) * ZCYL, P.ironDark, M.Metal, "Cyl")
		add(V(1.3, 2.5, 1.5), CF(0, 0, -4.9), P.ironDark, M.Basalt)
		add(V(1.4, 0.34, 1.6), CF(0, 0.7, -4.9), P.ember, M.Neon, "Block", 0, "glow")
		add(V(1.4, 0.34, 1.6), CF(0, -0.7, -4.9), P.ember, M.Neon, "Block", 0, "glow")
		add(V(1.42, 0.3, 1.62), CF(0, 0, -4.9), P.iron)
	end)
end
W.morneglas = function()
	return weapon(7, 1.3, P.teal, 0.85, function(add)
		hilt(add, 2, P.night, 0.3)
		add(V(0.6, 0.6, 0.6), CF(0, 0, 1.45), P.teal, M.Neon, "Ball", 0, "glow")
		add(V(0.3, 2.1, 0.36), CF(0, 0, -0.8), P.bronze)
		blade(add, 0.86, 0.18, 0.95, 4.7, P.bronze:Lerp(P.steel, 0.4))
		add(V(0.2, 0.13, 5), CF(0, 0, -3.5), P.teal, M.Neon, "Block", 0, "glow")
		for i = 0, 2 do
			add(V(0.21, 0.4, 0.09), CF(0, 0.12, -2.2 - i * 1.3) * A(rad(30), 0, 0), P.teal, M.Neon, "Block", 0, "glow")
		end
	end)
end
-- Armes d'ennemis
W.crochet = function()
	return weapon(3.4, 0.6, nil, nil, function(add)
		hilt(add, 0.8, P.wood)
		add(V(0.14, 0.24, 2), CF(0, 0, -1.3), P.iron, M.CorrodedMetal)
		add(V(0.14, 0.8, 0.26), CF(0, -0.3, -2.4), P.iron, M.CorrodedMetal)
		add(V(0.12, 0.26, 0.7), CF(0, -0.66, -2.1), P.iron, M.CorrodedMetal)
	end)
end
W.arbalete = function()
	return weapon(2.2, 0.4, P.coral, nil, function(add)
		add(V(0.26, 0.3, 2.2), CF(0, 0, -0.7), P.wood, M.Wood)
		add(V(2.4, 0.14, 0.24), CF(0, 0.06, -1.6), P.iron)
		add(V(0.09, 0.09, 1.9), CF(0, 0.2, -0.9), P.coral, M.Neon, "Block", 0, "glow")
	end)
end
W.griffes = function()
	local w = weapon(2, 0.3, P.ember, nil, function(add)
		for i = -1, 1 do
			add(V(0.1, 0.16, 1.7), CF(i * 0.2, 0, -0.9) * A(rad(4), 0, 0), P.ironDark)
			add(V(0.1, 0.08, 0.7), CF(i * 0.2, 0.02, -1.5), P.ember, M.Neon, "Block", 0, "glow")
		end
	end)
	w.dual = true
	return w
end

local cache: { [string]: WeaponModel } = {}
function Models.weapon(id: string): WeaponModel
	local c = cache[id]
	if not c then
		c = (W[id] or W.guet)()
		cache[id] = c
	end
	return c
end
Models.weaponIds = W

return Models
