--!strict
-- Horloge du monde, dérivée du temps serveur : identique partout sans aucun message réseau.
local Config = require(script.Parent.Config)
local Clock = {}

function Clock.phase(): number
	return (workspace:GetServerTimeNow() % Config.DAY_LENGTH) / Config.DAY_LENGTH
end
-- La journée s'étire, la nuit passe plus vite.
function Clock.hour(): number
	local p = Clock.phase()
	if p < 0.68 then
		return 6 + p / 0.68 * 13
	end
	return (19 + (p - 0.68) / 0.32 * 11) % 24
end
-- La Treizième Heure sonne au cœur de la nuit.
local START = 0.68 + 0.32 * (5 / 11)
function Clock.thirteenth(): (boolean, number)
	local dt = (Clock.phase() - START) * Config.DAY_LENGTH
	return dt >= 0 and dt < Config.THIRTEENTH_LENGTH, Config.THIRTEENTH_LENGTH - dt
end

return Clock
