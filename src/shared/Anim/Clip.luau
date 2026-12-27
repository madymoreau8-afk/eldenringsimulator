--!strict
--!native
-- Compile des clips lisibles (degrés, clés éparses) en pistes numériques rapides.
local Skeleton = require(script.Parent.Skeleton)

export type Track = { slot: number, t: { number }, v: { number }, e: { string } }
export type Clip = { name: string, dur: number, loop: boolean, tracks: { Track }, joints: { number } }

local Clip = {}
local rad = math.rad

local ease: { [string]: (number) -> number } = {
	l = function(x)
		return x
	end,
	s = function(x)
		return x * x * (3 - 2 * x)
	end,
	i = function(x)
		return x * x * x
	end,
	o = function(x)
		local y = 1 - x
		return 1 - y * y * y
	end,
	x = function(x)
		local y = 1 - x
		return 1 - y * y * y * y * y
	end,
	b = function(x)
		local y = x - 1
		return 1 + 2.4 * y * y * y + 1.4 * y * y
	end,
}
Clip.ease = ease

-- keys : { {t, ease, {Joint = {x,y,z}, off = {x,y,z}}}, ... }
function Clip.compile(name: string, skel: Skeleton.Skeleton, dur: number, keys: { any }, loop: boolean?): Clip
	local bySlot: { [number]: Track } = {}
	local tracks: { Track } = {}
	local seen: { [number]: boolean } = {}
	local joints: { number } = {}
	for _, key in keys do
		local t, e, pose = key[1], key[2], key[3]
		assert(ease[e], name .. " : easing inconnu " .. tostring(e))
		for joint, v in pose do
			local base: number
			local isOff = joint == "off"
			if isOff then
				base = skel.n * 3
			else
				local idx = skel.index[joint]
				assert(idx, name .. " : articulation inconnue " .. tostring(joint))
				base = idx * 3 - 3
				if not seen[idx] then
					seen[idx] = true
					table.insert(joints, idx)
				end
			end
			for c = 1, 3 do
				local slot = base + c
				local tr: Track? = bySlot[slot]
				if not tr then
					local new: Track = { slot = slot, t = {}, v = {}, e = {} }
					tr = new
					bySlot[slot] = new
					table.insert(tracks, new)
				end
				assert(tr, "piste absente")
				table.insert(tr.t, t)
				table.insert(tr.v, if isOff then v[c] or 0 else rad(v[c] or 0))
				table.insert(tr.e, e)
			end
		end
	end
	return { name = name, dur = dur, loop = loop == true, tracks = tracks, joints = joints }
end

-- Écrit la pose du clip au temps t par-dessus `pose`, avec un poids w et le chemin angulaire le plus court.
function Clip.apply(clip: Clip, t: number, w: number, pose: { number }, offBase: number)
	if clip.loop then
		t %= clip.dur
	end
	local PI, TAU = math.pi, math.pi * 2
	for _, tr in clip.tracks do
		local ts, vs = tr.t, tr.v
		local n = #ts
		local v: number
		if t <= ts[1] then
			v = vs[1]
		elseif t >= ts[n] then
			v = vs[n]
		else
			local i = 2
			while ts[i] < t do
				i += 1
			end
			local a = (t - ts[i - 1]) / (ts[i] - ts[i - 1])
			v = vs[i - 1] + (vs[i] - vs[i - 1]) * ease[tr.e[i]](a)
		end
		local slot = tr.slot
		local b = pose[slot]
		if w >= 1 then
			pose[slot] = v
		elseif slot > offBase then
			pose[slot] = b + (v - b) * w
		else
			pose[slot] = b + ((v - b + PI) % TAU - PI) * w
		end
	end
end

return Clip
