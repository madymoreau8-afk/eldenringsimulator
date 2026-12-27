--!strict
--!native
-- Marche, course et repos calculés à la volée : aucune transition visible, quelle que soit la vitesse.
local Clips = require(script.Parent.Clips)
local Skeleton = require(script.Parent.Skeleton)
local rad, sin, cos, max, min, abs = math.rad, math.sin, math.cos, math.max, math.min, math.abs

local L = {}
local ix = Skeleton.biped.index
local bx = Skeleton.beast.index

local stancePose: { [string]: { { number } } } = {}
for id, st in Clips.stances do
	local list = {}
	for j, v in st do
		table.insert(list, { ix[j], rad(v[1]), rad(v[2]), rad(v[3]) })
	end
	stancePose[id] = list
end

local function put(p: { number }, j: number, x: number, y: number, z: number)
	local k = j * 3
	p[k - 2], p[k - 1], p[k] = x, y, z
end
local function add(p: { number }, j: number, x: number, y: number, z: number)
	local k = j * 3
	p[k - 2] += x
	p[k - 1] += y
	p[k] += z
end

-- Longueur de foulée -> vitesse de phase (rad/s) pour éviter le patinage.
function L.cadence(speed: number, scale: number): number
	return speed / scale / (1.25 + speed / scale * 0.052)
end

-- fwd / side : direction locale normalisée du déplacement
function L.biped(p: { number }, stance: string, phase: number, speed: number, fwd: number, side: number, t: number, air: number)
	local n = Skeleton.biped.size
	for i = 1, n do
		p[i] = 0
	end
	for _, s in stancePose[stance] or stancePose.none do
		put(p, s[1], s[2], s[3], s[4])
	end
	local breath = sin(t * 1.7)
	local run = min(1, max(0, (speed - 12) / 12))
	local m = min(1, speed / 7)
	local s, c = sin(phase), cos(phase)
	local amp = (0.42 + run * 0.42) * m
	-- jambes : balancier + flexion du genou pendant le retour
	local function leg(hip: number, knee: number, foot: number, sn: number, cs: number, sg: number)
		local lift = max(0, cs)
		local swing = sn * amp
		put(p, hip, swing * fwd + lift * (0.16 + run * 0.34) * m, 0, sg * 0.06 + swing * side * 0.72)
		put(p, knee, -(0.1 + lift * (0.62 + run * 0.95) * m + max(0, -sn) * 0.12 * m), 0, 0)
		put(p, foot, 0.06 + max(0, -sn) * 0.4 * amp - lift * 0.12, 0, -sg * 0.04)
	end
	leg(ix.LR, ix.KR, ix.TR, s, c, 1)
	leg(ix.LL, ix.KL, ix.TL, -s, -c, -1)
	-- bassin
	local o = n - 3
	p[o + 1] = -s * 0.04 * m
	p[o + 2] = -0.05 - abs(s) * (0.1 + run * 0.08) * m + run * 0.05 + breath * 0.012 * (1 - m)
	put(p, ix.P, -run * 0.1 * fwd, s * 0.1 * amp * 2 * fwd, -side * 0.07 * m + s * 0.03 * m)
	put(p, ix.S, -0.05 - (0.05 + run * 0.2) * m * max(fwd, -0.2) + breath * 0.022, -s * 0.2 * amp * 2 * fwd, -side * 0.05 * m)
	put(p, ix.H, 0.04 + run * 0.14 * fwd - breath * 0.012, s * 0.1 * amp * fwd, 0)
	-- bras opposés aux jambes, le gauche plus libre que celui de l'arme
	add(p, ix.AR, -s * amp * (0.45 + run * 0.35) * fwd + breath * 0.015, 0, run * 0.08)
	add(p, ix.AL, s * amp * (0.75 + run * 0.4) * fwd - breath * 0.015, 0, -run * 0.1)
	add(p, ix.FL, run * 0.5, 0, 0)
	add(p, ix.FR, run * 0.2, 0, 0)
	put(p, ix.C, -(0.1 + min(1.15, speed * 0.034)) - sin(t * 5 + phase * 0.5) * (0.03 + 0.05 * m), sin(t * 2.3) * 0.05, 0)
	if air > 0 then
		-- en l'air : jambes groupées, bras ouverts
		local k = air
		add(p, ix.LR, 0.7 * k, 0, 0)
		add(p, ix.KR, -0.9 * k, 0, 0)
		add(p, ix.LL, 0.1 * k, 0, 0)
		add(p, ix.KL, -0.6 * k, 0, 0)
		add(p, ix.AL, -0.3 * k, 0, -0.7 * k)
		add(p, ix.AR, 0.1 * k, 0, 0.5 * k)
		add(p, ix.C, -0.5 * k, 0, 0)
	end
end

function L.beast(p: { number }, phase: number, speed: number, fwd: number, side: number, t: number, air: number, bug: boolean)
	local n = Skeleton.beast.size
	for i = 1, n do
		p[i] = 0
	end
	local m = min(1, speed / 7)
	local run = min(1, max(0, (speed - 14) / 14))
	local breath = sin(t * 1.9)
	local amp = (0.38 + run * 0.46) * m
	local function leg(a: number, b: number, ph: number, front: number)
		local sn, cs = sin(ph), cos(ph)
		local lift = max(0, cs)
		put(p, a, sn * amp * fwd + lift * 0.18 * m, 0, sn * amp * side * 0.6)
		put(p, b, -front * 0.1 - lift * (0.6 + run * 0.7) * m, 0, 0)
	end
	-- trot en diagonale qui glisse vers un galop groupé
	local g = run * 0.9
	leg(bx.AR, bx.FR, phase, 1)
	leg(bx.AL, bx.FL, phase + math.pi * (1 - g) + 0.35 * g, 1)
	leg(bx.LR, bx.KR, phase + math.pi + 0.3 * g, -1)
	leg(bx.LL, bx.KL, phase + math.pi * g + 0.7 * g, -1)
	local s = sin(phase + 0.6)
	p[n - 1] = -abs(sin(phase)) * 0.09 * m + s * 0.24 * run + breath * 0.02
	if bug then
		put(p, bx.N, breath * 0.05, sin(t * 0.9) * 0.14, 0)
		return
	end
	put(p, bx.P, s * 0.12 * run, 0, 0)
	put(p, bx.S, -s * 0.16 * run, 0, 0)
	put(p, bx.N, breath * 0.03 - run * 0.4 - s * 0.1 * run - 0.08 * m, sin(t * 0.7) * 0.12 * (1 - m), 0)
	put(p, bx.H, run * 0.3 + 0.04, sin(t * 0.7 + 0.4) * 0.14 * (1 - m), 0)
	put(p, bx.J, -0.06 - run * 0.2 * abs(s), 0, 0)
	put(p, bx.T1, 0.2 * run - 0.2 * (1 - run), sin(t * 2.4) * 0.18, 0)
	put(p, bx.T2, 0.3 * run - 0.2, sin(t * 2.4 - 0.7) * 0.24, 0)
	if air > 0 then
		add(p, bx.AR, 0.9 * air, 0, 0)
		add(p, bx.AL, 0.8 * air, 0, 0)
		add(p, bx.LR, -0.8 * air, 0, 0)
		add(p, bx.LL, -0.7 * air, 0, 0)
	end
end

return L
