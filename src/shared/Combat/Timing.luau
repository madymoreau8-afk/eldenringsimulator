--!strict
--!native
-- Étirement temporel : un même clip sert aux joueurs (nerveux) et aux ennemis (télégraphe lisible).
local Clips = require(script.Parent.Parent.Anim.Clips)

local T = {}

export type Timed = { clip: string, wind: number, rate: number?, at: number? }

local function anchor(a: Timed): number
	local c = Clips.list[a.clip]
	return a.at or (if c.hits[1] then c.hits[1].t0 else c.dur * 0.4)
end
T.anchor = anchor

-- temps réel -> temps du clip
function T.toClip(a: Timed, t: number): number
	local k = anchor(a)
	if t < a.wind then
		return t / a.wind * k
	end
	return k + (t - a.wind) * (a.rate or 1)
end

function T.toReal(a: Timed, c: number): number
	local k = anchor(a)
	if c < k then
		return c / k * a.wind
	end
	return a.wind + (c - k) / (a.rate or 1)
end

function T.duration(a: Timed): number
	return T.toReal(a, Clips.list[a.clip].dur)
end

-- Vitesse d'avance (studs/s) du mouvement scripté d'un clip au temps donné.
function T.moveSpeed(moves: { Clips.Move }, t: number): number
	local v = 0
	for _, m in moves do
		if t >= m.t0 and t < m.t1 then
			local x = (t - m.t0) / (m.t1 - m.t0)
			v += m.d / (m.t1 - m.t0) * (math.pi / 2) * math.sin(math.pi * x)
		end
	end
	return v
end

return T
