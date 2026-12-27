-- Chaque route doit être praticable à pied, hors de l'eau profonde.
local E = require("./engine")
local ctx = E.context("server")
local Height, Layout = ctx.load(E.shared.World.Height), ctx.load(E.shared.World.Layout)
Height.init()
local bad = 0
for i, path in Height.pathNodes do
	local worst, wet, at = 0, 0, nil
	for k = 1, #path - 1 do
		local a, b = path[k], path[k + 1]
		local d = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
		local prev
		for s = 0, d, 4 do
			local x, z = a.x + (b.x - a.x) * s / d, a.z + (b.z - a.z) * s / d
			local h = Height.at(x, z)
			if prev then
				local g = math.abs(h - prev) / 4
				if g > worst then
					worst, at = g, `{math.floor(x)},{math.floor(z)}`
				end
			end
			if h < -1 then
				wet += 1
			end
			prev = h
		end
	end
	if worst > 1.3 or wet > 2 then
		bad += 1
		print("route", i, "pente", string.format("%.2f", worst), "à", at, "sous l'eau", wet)
	end
end
for _, k in { "shrines", "chests", "camps", "trials", "bosses" } do
	for _, p in Layout[k] do
		local h = Height.at(p.x, p.z)
		if h < 0 then
			bad += 1
			print(k, p.id or `{p.x},{p.z}`, "sous l'eau", h)
		end
	end
end
print(if bad == 0 then "ROUTES OK" else `{bad} problème(s)`)
