-- Exporte l'interface réelle (arbre + propriétés) en JSON pour un aperçu hors Studio.
-- Usage : lune run tests/dump_ui.luau <dossier> <scène…>
local E = require("./engine")
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local net = require("@lune/serde")
local process = require("@lune/process")
local V, CF = R.Vector3, R.CFrame
local out = process.args[1]
local size = R.Vector2.new(1600, 900)
if process.args[2] == "touch" then
	E.devices(true)
	size = R.Vector2.new(1180, 545)
end
E.game:GetService("Workspace").CurrentCamera.ViewportSize = size
E.applyBulk = false
local srv, cli = E.context("server"), E.context("client")
srv.load(E.shared.World.TerrainGen).run = function(_, p)
	p(1)
end
srv.load(E.server.Main)
E.run(30)
local plr = E.join(1)
E.run(1)
local boot = R.Instance.new("Folder")
boot.Name = "Boot"
boot.Parent = E.game:GetService("ReplicatedFirst")
local Height = cli.load(E.shared.World.Height)
local root, hum = plr.Character:FindFirstChild("HumanoidRootPart"), plr.Character:FindFirstChild("Humanoid")
hum.FloorMaterial = R.Enum.Material.Grass
E.physics = function()
	local p = root.CFrame.Position
	root.CFrame = CF.new(p.X, math.max(Height.at(p.X, p.Z), -20) + 3, p.Z)
end
cli.load(E.client.Main)
E.run(12)
local State, Menu, Hud = cli.load(E.client.Core.State), cli.load(E.client.UI.Menu), cli.load(E.client.UI.Hud)
local Sessions, Enemies = srv.load(E.server.Services.Sessions), srv.load(E.server.Services.Enemies)
local Layout, Weapons, Items = srv.load(E.shared.World.Layout), srv.load(E.shared.Defs.Weapons), srv.load(E.shared.Defs.Items)
local s = Sessions.all[plr]

local function c3(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local function u2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function dump(i)
	local o = { c = i.ClassName, n = i.Name, k = {} }
	if i:IsA("GuiObject") then
		o.pos, o.size, o.ap, o.rot = u2(i.Position), u2(i.Size), { i.AnchorPoint.X, i.AnchorPoint.Y }, i.Rotation
		o.bg, o.bt, o.vis, o.z, o.lo, o.clip = c3(i.BackgroundColor3), i.BackgroundTransparency, i.Visible, i.ZIndex, i.LayoutOrder, i.ClipsDescendants
		if i:IsA("TextLabel") or i:IsA("TextButton") then
			o.t, o.ts, o.tc, o.tt = i.Text, i.TextSize, c3(i.TextColor3), i.TextTransparency
			o.font, o.xa, o.ya, o.wrap, o.scaled = i.Font.Name, i.TextXAlignment.Name, i.TextYAlignment.Name, i.TextWrapped, i.TextScaled
		end
	elseif i:IsA("ScreenGui") then
		o.on, o.order = i.Enabled, i.DisplayOrder
	elseif i:IsA("UICorner") then
		o.r = { i.CornerRadius.Scale, i.CornerRadius.Offset }
	elseif i:IsA("UIStroke") then
		o.col, o.th, o.tr, o.mode = c3(i.Color), i.Thickness, i.Transparency, i.ApplyStrokeMode.Name
	elseif i:IsA("UIGradient") then
		o.rot, o.ck, o.tk = i.Rotation, {}, {}
		for _, k in i.Color.Keypoints do
			table.insert(o.ck, { k.Time, c3(k.Value) })
		end
		for _, k in i.Transparency.Keypoints do
			table.insert(o.tk, { k.Time, k.Value })
		end
	elseif i:IsA("UIScale") then
		o.s = i.Scale
	elseif i:IsA("UIPadding") then
		o.p = { i.PaddingLeft.Offset, i.PaddingTop.Offset, i.PaddingRight.Offset, i.PaddingBottom.Offset }
	elseif i:IsA("UIListLayout") then
		o.dir, o.gap, o.ha, o.va = i.FillDirection.Name, i.Padding.Offset, i.HorizontalAlignment.Name, i.VerticalAlignment.Name
	elseif i:IsA("UIGridLayout") then
		o.cell, o.pad = u2(i.CellSize), u2(i.CellPadding)
	end
	for _, k in i:GetChildren() do
		if k:IsA("GuiBase2d") or k:IsA("UIBase") then
			table.insert(o.k, dump(k))
		end
	end
	return o
end
local function save(name)
	local l = {}
	for _, g in plr:FindFirstChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			table.insert(l, dump(g))
		end
	end
	fs.writeFile(out .. "/" .. name .. ".json", net.encode("json", { w = size.X, h = size.Y, g = l }))
	print("écrit", name)
end
local function rich()
	for i, id in { "ancre", "phare", "passeur", "courbelune", "battant", "encre", "hivers" } do
		if Weapons[id] then
			s.data.weapons[id] = i % 5
		end
	end
	local n = 0
	for id in Items.charms do
		n += 1
		s.data.charmsOwned[id] = true
		if n <= 2 then
			table.insert(s.data.charms, id)
		end
	end
	for id in Items.armors do
		s.data.armors[id] = true
	end
	for i, sh in Layout.shrines do
		s.data.shrines[sh.id] = i < 9 or nil
	end
	s.data.codex = { noye = 34, guetteur = 12, odrane = 1 }
	s.data.bosses = { odrane = true }
	s.data.echoes = 18420
	s.data.mats = { eclat = 7, lingot = 2, coeurB = 1, larme = 2 }
	s.data.stats.vig, s.data.stats.dex = 18, 21
	Sessions.patch(s, "weapons", "charms", "charmsOwned", "armors", "shrines", "codex", "bosses", "echoes", "mats", "stats")
	E.run(3)
end
local scenes = {}
function scenes.hud()
	save("hud_debut")
	rich()
	local b = Layout.bosses[1]
	s.data.bosses = {}
	root.CFrame = CF.new(b.x, 40, b.z + b.r * 0.6)
	E.run(3.2)
	s.res, s.hp = 230, s.maxHp * 0.62
	Sessions.vitals(s)
	for _, e in Enemies.list do
		if e.boss == b.id then
			Enemies.damage(e, s, e.maxHp * 0.35, 30, false, nil)
		end
	end
	for _ = 1, 12 do
		State.emit("combo")
	end
	local r = E.game:GetService("ReplicatedStorage").Net.R
	r:FireClient(plr, "loot", "weapon", "courbelune", 1, true)
	r:FireClient(plr, "loot", "mat", "eclat", 3, false)
	E.run(0.5)
	save("hud_boss")
	s.hp, s.safeUntil = 1, 0
	Sessions.damage(s, 9999, "hit")
	E.run(2.2)
	save("hud_mort")
end
scenes.touch = function()
	rich()
	save("touch")
end
for _, p in { "bag", "stats", "map", "codex", "settings", "travel", "level", "forge", "shop" } do
	scenes[p] = function()
		rich()
		if p == "travel" or p == "level" then
			Menu.shrine("Carillon")
			Menu.page(p)
		elseif p == "forge" then
			Menu.npc("brann")
		elseif p == "shop" then
			for id, n in srv.load(E.shared.Defs.Quests).npc do
				if n.role == "shop" then
					Menu.npc(id)
				end
			end
		else
			Menu.toggle("bag")
			Menu.page(p)
		end
		E.run(1)
		save(p)
		Menu.close()
		E.run(0.5)
	end
end
for i = 2, #process.args do
	scenes[process.args[i]]()
end
process.exit(0)
