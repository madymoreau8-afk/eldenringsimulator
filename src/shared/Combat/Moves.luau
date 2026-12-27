--!strict
-- Traduit une intention (léger, lourd, course…) en clip, selon la famille d'arme.
local Clips = require(script.Parent.Parent.Anim.Clips)
local Weapons = require(script.Parent.Parent.Defs.Weapons)
local Skills = require(script.Parent.Parent.Defs.Skills)

local Moves = {}

function Moves.clip(weapon: string, kind: string, idx: number, extra: string?): string?
	local w = Weapons[weapon]
	if not w then
		return nil
	end
	local c = w.cls
	local name: string?
	if kind == "l" then
		name = c .. "_l" .. idx
	elseif kind == "h" then
		name = c .. "_h" .. idx
	elseif kind == "run" or kind == "roll" then
		name = c .. "_" .. kind
	elseif kind == "crit" then
		name = if c == "twin" then "twin_h1" else "sk_lance"
	elseif kind == "skill" then
		name = Skills[w.skill].clip
	elseif kind == "chant" then
		local s = extra and Skills[extra]
		name = if s then s.clip else nil
	elseif kind == "toll" then
		name = "toll"
	elseif kind == "ride" then
		name = "rideslash"
	end
	return if name and Clips.list[name] then name else nil
end

-- Rayon de l'onde des frappes circulaires
function Moves.ring(kind: string, reach: number): number
	return if kind == "toll" then 30 else reach * 2.1
end

return Moves
