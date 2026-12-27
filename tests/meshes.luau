-- Maillages three.js : tous se chargent, toutes les tenues / ennemis / armes / décors en ont un, et le repli fonctionne.
local E = require("./engine")
local S = E.shared
local ctx = E.context("client")
local Mesh, Skins, Rig, Models, Skel = ctx.load(S.Rig.Mesh), ctx.load(S.Rig.Skins), ctx.load(S.Rig.Rig), ctx.load(S.Rig.Models), ctx.load(S.Anim.Skeleton)
local Enemies, Items, Quests, Build = ctx.load(S.Defs.Enemies), ctx.load(S.Defs.Items), ctx.load(S.Defs.Quests), ctx.load(S.World.Build)
local before = #Rig.new(Models.humanoid(Items.armors.battant.look), Skel.biped, 1, "x", Items.armors.battant.look).parts
local Skinner = ctx.load(E.client.Controllers.Skinner)
local f = E.roblox.Instance.new("Folder")
f.Parent = E.workspace
Build.all(f, 120)
E.spawn(Skinner.init)
E.run(3)
assert(not Mesh.failed, Mesh.failed)
local n, most = 0, 0
local function rig(id, look, beast, weapon)
	for _, u in Skins.plan(look, beast) do
		assert(Mesh.get(u.mesh), id .. " : maillage absent " .. u.mesh)
		assert((if beast then Skel.beast else Skel.biped).index[u.j], id .. " articulation " .. u.j)
	end
	local r = Rig.new(if beast then Models.beast(look) else Models.humanoid(look), if beast then Skel.beast else Skel.biped, 1, id, look)
	if weapon then
		assert(Mesh.get("weapon_" .. weapon), "arme " .. weapon)
		Rig.setWeapon(r, weapon)
		local c = #r.parts
		Rig.setWeapon(r, "guet"); Rig.setWeapon(r, weapon)
		assert(#r.parts == c and #r.offset == c and #r.trans == c, "fuite de pièces " .. id)
		assert(#r.trails > 0, "traînée")
	end
	for _, p in r.parts do assert(p:IsA("MeshPart"), id .. " mélange pièces et maillages") end
	most = math.max(most, #r.parts)
	n += 1
end
for id, d in Enemies do rig(id, d.look, d.rig == "beast", d.weapon) end
for id, a in Items.armors do rig(id, a.look, false, "guet") end
for id, d in Quests.npc do rig(id, d.look, false) end
for id in ctx.load(S.Defs.Weapons) do rig(id, Items.armors.battant.look, false, id) end
E.run(4)
local decor = E.workspace:FindFirstChild("Decor")
local skins = 0
for _, m in f:GetDescendants() do
	if m.Name == "Skin" then
		skins += 1
		assert(Mesh.get(m:GetAttribute("Mesh")), "décor " .. m:GetAttribute("Mesh"))
	end
end
assert(skins > 100 and #decor:GetChildren() >= skins, "décor non habillé " .. #decor:GetChildren() .. "/" .. skins)
print(string.format("MAILLAGES OK : %d EditableMesh, %d triangles, %d silhouettes, %d pièces max (avant : %d), %d décors", E.meshes, E.tris, n, most, before, skins))
