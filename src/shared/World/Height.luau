--!strict
--!native
-- Relief analytique et déterministe : le serveur (IA, voxels) et le client (décor, carte) lisent la même fonction.
local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Layout)

local noise = math.noise
local clamp, abs, sqrt, max, min, exp = math.clamp, math.abs, math.sqrt, math.max, math.min, math.exp

local H = {}
local SEED = 71.37

local function fbm(x: number, z: number, oct: number, s: number): number
	local v, a, f = 0, 0.5, 1
	for i = 1, oct do
		v += noise(x * f + s, z * f - s, SEED + i * 7.1) * a
		a *= 0.5
		f *= 2.03
	end
	return v
end
local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
H.fbm = fbm
H.smooth = smooth

-- Poids régionaux : lin, encre, braise, givre (la cité est un plateau posé par-dessus).
local CX = { 0, -780, 780, 0 }
local CZ = { 720, 120, 60, -780 }
function H.weights(x: number, z: number): (number, number, number, number)
	local wx, wz = x + noise(x * 0.004, z * 0.004, 3.3) * 110, z + noise(x * 0.004, z * 0.004, 9.7) * 110
	local w1, w2, w3, w4 = 0, 0, 0, 0
	local function d(i: number): number
		local dx, dz = wx - CX[i], wz - CZ[i]
		return sqrt(dx * dx + dz * dz)
	end
	local d1, d2, d3, d4 = d(1), d(2), d(3), d(4)
	local m = min(d1, d2, d3, d4)
	w1, w2, w3, w4 = exp((m - d1) / 46), exp((m - d2) / 46), exp((m - d3) / 46), exp((m - d4) / 46)
	local s = w1 + w2 + w3 + w4
	return w1 / s, w2 / s, w3 / s, w4 / s
end

function H.region(x: number, z: number): string
	if x * x + z * z < 232 * 232 or (abs(x) < 60 and z > 0 and z < 300) then
		return "cite"
	end
	local a, b, c, d = H.weights(x, z)
	local m = max(a, b, c, d)
	return if m == a then "lin" elseif m == b then "encre" elseif m == c then "braise" else "givre"
end

local function natural(x: number, z: number): number
	local w1, w2, w3, w4 = H.weights(x, z)
	local h = 0
	if w1 > 0.004 then
		local n = fbm(x * 0.0046, z * 0.0046, 4, 1.7)
		local dune = noise(x * 0.017, z * 0.011, 4.4)
		h += w1 * (19 + n * 40 + dune * 3.4)
	end
	if w2 > 0.004 then
		local n = fbm(x * 0.0072, z * 0.0072, 3, 5.1)
		local tuft = noise(x * 0.05, z * 0.05, 6.6)
		h += w2 * (1.6 + n * 13 + tuft * 1.5)
	end
	if w3 > 0.004 then
		-- terrasses basaltiques
		local n = 36 + fbm(x * 0.0055, z * 0.0055, 4, 8.9) * 74
		local step = 9
		local q = n / step
		local f = q - q // 1
		h += w3 * ((q // 1 + smooth(0.3, 0.74, f)) * step + noise(x * 0.06, z * 0.06, 2.2) * 1.4)
	end
	if w4 > 0.004 then
		local ridge = 1 - abs(fbm(x * 0.0042, z * 0.0042, 4, 12.3)) * 2.6
		local climb = smooth(-300, -900, z)
		h += w4 * (34 + climb * 86 + ridge * ridge * (26 + climb * 62) * (if ridge > 0 then 1 else 0))
	end
	-- Rivage
	local r = sqrt(x * x + z * z) + fbm(x * 0.0035, z * 0.0035, 3, 21.4) * 190
	local shore = smooth(Config.WORLD_R - 20, Config.WORLD_R - 210, r)
	return h * shore + (1 - shore) * -34
end
H.natural = natural

-- Routes : échantillons régulièrement espacés, hauteur lissée et pente bornée.
type Node = { x: number, z: number, h: number }
local CELL = 32
local nodes: { [number]: { Node } } = {}
local pads: { { x: number, z: number, r: number, h: number, b: number } } = {}
local ready = false
H.pathNodes = {} :: { { Node } }

local function key(cx: number, cz: number): number
	return (cx + 512) * 1024 + cz + 512
end

local function padAt(x: number, z: number): number?
	for _, p in pads do
		local dx, dz = x - p.x, z - p.z
		if dx * dx + dz * dz <= p.r * p.r then
			return p.h
		end
	end
	return nil
end

function H.init()
	if ready then
		return
	end
	ready = true
	for _, p in Layout.pads do
		local h = p.h
		if not h then
			local s = 0
			for i = 0, 7 do
				local a = i * math.pi / 4
				s += natural(p.x + math.cos(a) * p.r * 0.8, p.z + math.sin(a) * p.r * 0.8)
			end
			h = max(5, (s / 8 + natural(p.x, p.z)) / 2)
		end
		table.insert(pads, { x = p.x, z = p.z, r = p.r, h = h :: number, b = p.blend or 26 })
	end
	for _, poly in Layout.paths do
		local list: { Node } = {}
		-- Catmull-Rom pour des routes souples
		for i = 1, #poly - 1 do
			local p0, p1, p2, p3 = poly[max(1, i - 1)], poly[i], poly[i + 1], poly[min(#poly, i + 2)]
			local len = sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
			local n = math.ceil(len / 6)
			for k = 0, n - 1 do
				local t = k / n
				local t2, t3 = t * t, t * t * t
				local function c(a: number, b: number, cc: number, d: number): number
					return 0.5 * (2 * b + (cc - a) * t + (2 * a - 5 * b + 4 * cc - d) * t2 + (3 * b - a - 3 * cc + d) * t3)
				end
				local x, z = c(p0[1], p1[1], p2[1], p3[1]), c(p0[2], p1[2], p2[2], p3[2])
				table.insert(list, { x = x, z = z, h = 0 })
			end
		end
		local last = poly[#poly]
		table.insert(list, { x = last[1], z = last[2], h = 0 })
		local n = #list
		local raw = table.create(n, 0)
		local fixed: { boolean } = table.create(n, false)
		for i, nd in list do
			local ph = padAt(nd.x, nd.z)
			fixed[i] = ph ~= nil
			raw[i] = ph or max(4.5, natural(nd.x, nd.z))
		end
		for _ = 1, 40 do
			for i = 2, n - 1 do
				if not fixed[i] then
					raw[i] = (raw[i - 1] + raw[i] + raw[i + 1]) / 3
				end
			end
		end
		-- pente max ~ 0.42
		for _ = 1, 60 do
			for i = 2, n do
				local step = sqrt((list[i].x - list[i - 1].x) ^ 2 + (list[i].z - list[i - 1].z) ^ 2) * 0.42
				if not fixed[i] then
					raw[i] = clamp(raw[i], raw[i - 1] - step, raw[i - 1] + step)
				end
			end
			for i = n - 1, 1, -1 do
				local step = sqrt((list[i].x - list[i + 1].x) ^ 2 + (list[i].z - list[i + 1].z) ^ 2) * 0.42
				if not fixed[i] then
					raw[i] = clamp(raw[i], raw[i + 1] - step, raw[i + 1] + step)
				end
			end
		end
		for i, nd in list do
			nd.h = max(4.2, raw[i])
			local k = key(nd.x // CELL, nd.z // CELL)
			local b = nodes[k]
			if not b then
				b = {}
				nodes[k] = b
			end
			table.insert(b, nd)
		end
		table.insert(H.pathNodes, list)
	end
end

local PATH_IN, PATH_OUT = 8, 30
-- hauteur, proximité de route (1 = sur la route)
function H.sample(x: number, z: number): (number, number)
	local h = natural(x, z)
	local cx, cz = x // CELL, z // CELL
	local best, sw, sh = 1e9, 0, 0
	for ix = cx - 1, cx + 1 do
		for iz = cz - 1, cz + 1 do
			local b = nodes[key(ix, iz)]
			if b then
				for _, nd in b do
					local dx, dz = x - nd.x, z - nd.z
					local d2 = dx * dx + dz * dz
					if d2 < best then
						best = d2
					end
					if d2 < 1600 then
						local w = 1 / (d2 + 12)
						w *= w
						sw += w
						sh += w * nd.h
					end
				end
			end
		end
	end
	local road = 0
	if sw > 0 then
		local d = sqrt(best)
		local k = 1 - smooth(PATH_IN, PATH_OUT, d)
		if k > 0 then
			h += (sh / sw - h) * k
		end
		road = 1 - smooth(4.5, 9.5, d + noise(x * 0.09, z * 0.09, 1.1) * 2.5)
	end
	for _, p in pads do
		local dx, dz = x - p.x, z - p.z
		local d2 = dx * dx + dz * dz
		local rr = p.r + p.b
		if d2 < rr * rr then
			local d = sqrt(d2)
			local k = 1 - smooth(p.r, rr, d)
			-- La route garde la main sur la rampe d'accès des grands plateaux.
			if p.r > 100 and road > 0 and d > p.r then
				k *= 1 - (1 - smooth(PATH_IN, PATH_OUT, sqrt(best)))
			end
			h += (p.h - h) * k
		end
	end
	return h, road
end

function H.at(x: number, z: number): number
	return (H.sample(x, z))
end

function H.normal(x: number, z: number): Vector3
	local e = 3
	local dx = H.at(x + e, z) - H.at(x - e, z)
	local dz = H.at(x, z + e) - H.at(x, z - e)
	return Vector3.new(-dx, 2 * e, -dz).Unit
end

return H
