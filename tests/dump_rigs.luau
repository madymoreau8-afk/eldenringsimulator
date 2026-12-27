-- Planche de contrôle : tenues, bestiaire et images clés d'attaques.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local R = require("@lune/roblox")
local E = require("./engine")
local ctx = E.context("client")
local S = E.shared
local Rig, Models, Skeleton = ctx.load(S.Rig.Rig), ctx.load(S.Rig.Models), ctx.load(S.Anim.Skeleton)
local Clips, Clip, Loco = ctx.load(S.Anim.Clips), ctx.load(S.Anim.Clip), ctx.load(S.Anim.Locomotion)
local Enemies, Items = ctx.load(S.Defs.Enemies), ctx.load(S.Defs.Items)
local parts = {}
local function put(rig, root, clip, t, stance, phase, speed, two)
	local pose = Skeleton.newPose(rig.skel)
	if rig.skel == Skeleton.biped then
		Loco.biped(pose, stance or "sword", phase or 0, speed or 0, 1, 0, 0, 0)
	else
		Loco.beast(pose, phase or 0, speed or 0, 1, 0, 0, 0, false)
	end
	if clip then
		Clip.apply(Clips.list[clip].clip, t, 1, pose, rig.skel.n * 3)
		two = Clips.list[clip].two
	end
	Rig.solve(rig, root, pose, two == true)
	for i, p in rig.parts do
		local cf = table.pack(rig.cf[i]:GetComponents())
		cf.n = nil
		local sh = if p:IsA("WedgePart") then "W" elseif p:FindFirstChildOfClass("SpecialMesh") then "E" elseif p.Shape.Name == "Ball" then "B" elseif p.Shape.Name == "Cylinder" then "C" else "P"
		table.insert(parts, { sh, { p.Size.X, p.Size.Y, p.Size.Z }, cf, { p.Color.R, p.Color.G, p.Color.B }, p.Material.Name, p.Transparency })
	end
end
local CF, V = R.CFrame, R.Vector3
local function face(x, z, h, yaw)
	return CF.new(x, h, z) * CF.Angles(0, math.rad(yaw or 160), 0)
end
local mode = process.args[2]
if mode == "cast" then
	local x = -28
	local weapons = { battant = "guet", veilleur = "ancre", chantre = "chantre", givre = "courbelune", fondeur = "cendrier", sonneur = "morneglas" }
	for id, a in Items.armors do
		local rig = Rig.new(Models.humanoid(a.look), Skeleton.biped, 1, id)
		Rig.setWeapon(rig, weapons[id])
		local cls = ctx.load(S.Defs.Weapons)[weapons[id]].cls
		put(rig, face(x, 0, 3), nil, 0, cls, 0, 0, Rig and rig.weapon.grip ~= nil and cls ~= "sword")
		x += 6
	end
	x = -44
	for _, id in { "noye", "guetteur", "arbaletrier", "loup", "cloporte", "chantre", "lancier", "cendreux", "braisier", "sentinelle", "loupblanc", "clochard", "sonnette" } do
		local d = Enemies[id]
		local sk = Skeleton[d.rig]
		local rig = Rig.new(if d.rig == "biped" then Models.humanoid(d.look) else Models.beast(d.look), sk, d.scale, id)
		if d.weapon then
			Rig.setWeapon(rig, d.weapon)
		end
		put(rig, face(x, -14, sk.rootH * d.scale), nil, 0, d.cls)
		x += 7
	end
	x = -50
	for _, id in { "odrane", "vieuxbois", "sepia", "ignace", "halvard", "morne" } do
		local d = Enemies[id]
		local sk = Skeleton[d.rig]
		local rig = Rig.new(if d.rig == "biped" then Models.humanoid(d.look) else Models.beast(d.look), sk, d.scale, id)
		if d.weapon then
			Rig.setWeapon(rig, d.weapon)
		end
		put(rig, face(x, -36, sk.rootH * d.scale + (d.float or 0), if id == "vieuxbois" then 120 else 165), nil, 0, d.cls)
		x += 20
	end
else
	local row = 0
	for _, set in { { "guet", "sword", "sword_l1" }, { "guet", "sword", "sword_l3" }, { "ancre", "great", "great_h1" }, { "aiguilles", "twin", "twin_l4" }, { "phare", "spear", "spear_h1" }, { "passeur", "scythe", "scythe_h2" }, { "battant", "hammer", "sk_quake" }, { "guet", "sword", "roll" }, { "guet", "sword", "toll" }, { "guet", "sword", "guard" }, { "guet", "sword", "rest" }, { "guet", "sword", "run" } } do
		local c = Clips.list[set[3]]
		for k = 0, 6 do
			local rig = Rig.new(Models.humanoid(Items.armors.battant.look), Skeleton.biped, 1, "x")
			Rig.setWeapon(rig, set[1])
			local col, r = row % 2, row // 2
			local root = face(-46 + k * 7 + col * 50, -r * 13, 3, 115)
			if c then
				put(rig, root, set[3], c.dur * k / 6, set[2])
			else
				put(rig, root, nil, 0, set[2], k * 1.05, 24)
			end
		end
		row += 1
	end
end
local hs, cs = {}, {}
for _ = 1, 4 do
	table.insert(hs, 0)
	table.insert(cs, 0x6a7078)
end
fs.writeFile(process.args[1], serde.encode("json", { n = 2, step = 400, h = hs, c = cs, parts = parts }))
print(#parts)
