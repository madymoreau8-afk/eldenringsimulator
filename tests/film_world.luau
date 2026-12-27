-- Exporte l'île (relief, pièces, décors three.js) pour le trailer : tools/trailer.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local E = require("./engine")
local ctx = E.context("server")
local S = E.shared
local Height, Build, TG, Skins = ctx.load(S.World.Height), ctx.load(S.World.Build), ctx.load(S.World.TerrainGen), ctx.load(S.Rig.Skins)
Height.init()
local root = E.workspace
Build.all(root, 900)
local function r3(x)
	return math.round(x * 1000) / 1000
end
local function comps(cf)
	local t = { cf:GetComponents() }
	for i, v in t do
		t[i] = r3(v)
	end
	return t
end
local function col(c)
	return { r3(c.R), r3(c.G), r3(c.B) }
end
local web = serde.decode("json", fs.readFile("tools/assets/web.json"))
local parts, skins, paint = {}, {}, {}
for _, p in root:GetDescendants() do
	if p.Name == "Skin" and p:IsA("Model") then
		local mesh, at, sz = p:GetAttribute("Mesh"), p:GetAttribute("At"), p:GetAttribute("Size")
		local c1, c2 = p:GetAttribute("C1"), p:GetAttribute("C2")
		local slots = {}
		for slot in web.prop[mesh:sub(6)] do
			local c, m = Skins.prop(slot, c1, c2)
			slots[slot] = { col(c), m.Name }
		end
		table.insert(skins, { mesh:sub(6), comps(at), { sz.X, sz.Y, sz.Z }, slots })
	elseif p:IsA("BasePart") and not p:IsA("Terrain") and not p:FindFirstAncestor("Skin") and p.Transparency < 0.98 then
		local sh = if p:IsA("WedgePart") then "W" elseif p:FindFirstChildOfClass("SpecialMesh") then "E" elseif p.Shape.Name == "Ball" then "B" elseif p.Shape.Name == "Cylinder" then "C" else "P"
		table.insert(parts, { sh, { r3(p.Size.X), r3(p.Size.Y), r3(p.Size.Z) }, comps(p.CFrame), col(p.Color), p.Material.Name, r3(p.Transparency) })
	end
end
local N, step = 560, 4.4
local hs, cs, gs = {}, {}, {}
for i = 0, N - 1 do
	for j = 0, N - 1 do
		local x, z = (i - N / 2) * step, (j - N / 2) * step
		local h, road = Height.sample(x, z)
		local hx, hz = Height.at(x + 4, z), Height.at(x, z + 4)
		local slope = math.sqrt((hx - h) ^ 2 + (hz - h) ^ 2) / 4
		table.insert(hs, math.round(h * 100) / 100)
		local mat = TG.material(x, z, h, slope, road)
		local c = TG.colors[mat]
		table.insert(cs, math.floor(c.R * 255) * 65536 + math.floor(c.G * 255) * 256 + math.floor(c.B * 255))
		table.insert(gs, if mat == E.roblox.Enum.Material.Grass or mat == E.roblox.Enum.Material.LeafyGrass then 1 else 0)
	end
end
fs.writeFile(process.args[1], serde.encode("json", { n = N, step = step, h = hs, c = cs, g = gs, parts = parts, skins = skins }))
print("pièces", #parts, "décors", #skins)
