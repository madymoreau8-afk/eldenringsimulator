-- Exporte le monde (relief + pièces) en JSON pour l'aperçu Three.js.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local E = require("./engine")
local out = process.args[1]
local ctx = E.context("server")
local S = E.shared
local Height = ctx.load(S.World.Height)
local Build = ctx.load(S.World.Build)
local TG = ctx.load(S.World.TerrainGen)
local t0 = os.clock()
Height.init()
local root = E.workspace
Build.all(root, 900)
print("build", os.clock() - t0)
local parts = {}
local function shape(p)
	if p:IsA("WedgePart") then
		return "W"
	end
	if p:FindFirstChildOfClass("SpecialMesh") then
		return "E"
	end
	local s = p.Shape.Name
	return if s == "Ball" then "B" elseif s == "Cylinder" then "C" else "P"
end
local per = {}
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") and not p:IsA("Terrain") then
		local cf = table.pack(p.CFrame:GetComponents())
		for i = 1, 12 do
			cf[i] = math.round(cf[i] * 1000) / 1000
		end
		cf.n = nil
		local s = p.Size
		table.insert(parts, { shape(p), { s.X, s.Y, s.Z }, cf, { p.Color.R, p.Color.G, p.Color.B }, p.Material.Name, p.Transparency })
		local top = p
		while top.Parent ~= root do
			top = top.Parent
		end
		per[top.Name:gsub("[_%d].*", "")] = (per[top.Name:gsub("[_%d].*", "")] or 0) + 1
	end
end
print("pièces", #parts)
for k, v in per do
	print("  ", k, v)
end
local N, step = 440, 5.6
local hs, cs = {}, {}
t0 = os.clock()
for i = 0, N - 1 do
	for j = 0, N - 1 do
		local x, z = (i - N / 2) * step, (j - N / 2) * step
		local h, road = Height.sample(x, z)
		local hx, hz = Height.at(x + 4, z), Height.at(x, z + 4)
		local slope = math.sqrt((hx - h) ^ 2 + (hz - h) ^ 2) / 4
		table.insert(hs, math.round(h * 100) / 100)
		local c = TG.colors[TG.material(x, z, h, slope, road)]
		table.insert(cs, math.floor(c.R * 255) * 65536 + math.floor(c.G * 255) * 256 + math.floor(c.B * 255))
	end
end
print("relief", os.clock() - t0)
fs.writeFile(out, serde.encode("json", { n = N, step = step, h = hs, c = cs, parts = parts }))
