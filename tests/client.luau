-- Serveur + client ensemble, sans affichage : on joue réellement une partie accélérée.
local E = require("./engine")
local R = require("@lune/roblox")
local process = require("@lune/process")
local V, CF, K = R.Vector3, R.CFrame, R.Enum
local fails = 0
local function check(name, ok, extra)
	if not ok then
		fails += 1
	end
	print((if ok then "  ok   " else "  FAIL ") .. name .. (if extra ~= nil then "  → " .. tostring(extra) else ""))
end
local want = process.args[1] or "tout"
local function part(n)
	return want == "tout" or want == n
end
E.devices(want == "touch")
local srv, cli = E.context("server"), E.context("client")
-- île allégée : la génération complète est testée ailleurs
-- les voxels sont déjà vérifiés par tests/server.luau : ici on ne garde que l'interface
local TG = srv.load(E.shared.World.TerrainGen)
TG.run = function(_, progress)
	progress(1)
end
srv.load(E.server.Main)
E.run(30)
local plr = E.join(1)
E.run(1)
local RF = E.game:GetService("ReplicatedFirst")
local boot = R.Instance.new("Folder")
boot.Name = "Boot"
boot.Parent = RF
local Height = cli.load(E.shared.World.Height)
-- physique minimale : le Humanoid suit WalkSpeed/Move et colle au sol
local char = plr.Character
local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Humanoid")
hum.FloorMaterial = K.Material.Grass
E.physics = function(dt)
	local cf = root.CFrame
	local d = E.data(hum).move or V.zero
	local p = cf.Position + d * hum.WalkSpeed * dt
	p = V.new(p.X, math.max(Height.at(p.X, p.Z), -20) + 3, p.Z)
	local al = root:FindFirstChildOfClass("AlignOrientation")
	root.CFrame = CF.new(p) * (if al then al.CFrame.Rotation else CF.new())
end
cli.load(E.client.Main)
E.run(3)
local State = cli.load(E.client.Core.State)
local Player = cli.load(E.client.Controllers.Player)
local Input = cli.load(E.client.Controllers.Input)
local Foes = cli.load(E.client.Controllers.Foes)
local Menu = cli.load(E.client.UI.Menu)
local Sessions, Enemies = srv.load(E.server.Services.Sessions), srv.load(E.server.Services.Enemies)
local Layout = srv.load(E.shared.World.Layout)
local s = Sessions.all[plr]
check("client prêt", State.ready and Player.actor ~= nil)
local function errs(where)
	check("aucune erreur : " .. where, #E.errors == 0, #E.errors)
	for i = 1, math.min(3, #E.errors) do
		print("     ", (E.errors[i]:gsub("\n.*", "")), E.errors[i]:match("%[string[^\n]*"))
	end
	table.clear(E.errors)
end
E.run(8)
errs("cinématique et HUD")
local function go(p)
	root.CFrame = CF.new(p)
	State.pos = p
end
local function near(kind)
	local b, bd = nil, 1e9
	for _, e in Enemies.list do
		if e.kind == kind and not e.dead then
			local d = (e.pos - State.pos).Magnitude
			if d < bd then
				b, bd = e, d
			end
		end
	end
	return b
end
s.maxHp, s.hp = 1e6, 1e6
if part("base") then
	-- marche
	E.keys[K.KeyCode.W] = true
	local a = State.pos
	E.run(1.5)
	check("le joueur avance", (State.pos - a).Magnitude > 8, (State.pos - a).Magnitude)
	Input.press("sprint")
	local st = State.stam
	E.run(1)
	check("la course coûte", State.stam < st)
	Input.release("sprint")
	E.keys[K.KeyCode.W] = false
	E.run(0.6)
	-- combat contre un noyé
	local e = near("noye")

	go(e.pos + V.new(0, 3, 6))
	E.run(1.2)
	check("ennemi affiché", Foes.list[e.id] and Foes.list[e.id].actor ~= nil)
	local n = 0
	while not e.dead and n < 40 do
		n += 1
		go(e.pos + V.new(0, 3, 5.5))
		Input.press("light")
		E.run(0.42)
		Input.release("light")
	end
	check("tué au clavier", e.dead, n .. " pressions")
	errs("combat léger")
end
if part("armes") then
	-- toutes les armes : léger ×4, lourd chargé, compétence, course, roulade
	for id in srv.load(E.shared.Defs.Weapons) do
		s.data.weapons[id] = 3
	end
	for _, c in { "c_note", "c_onde", "c_seve", "c_nuee", "c_fervor" } do
		s.data.chants[c] = true
	end
	Sessions.patch(s, "weapons", "chants")
	local dealt = {}
	local wlist = {}
	for id in srv.load(E.shared.Defs.Weapons) do
		table.insert(wlist, id)
	end
	table.sort(wlist)
	for _, id in wlist do
		E.net = 0
		local r = E.game:GetService("ReplicatedStorage").Net.R
		r:FireServer("equip", "weapon", id)
		E.run(0.1)
		local target = near("guetteur") or near("noye")
		target.hp, target.maxHp = 1e7, 1e7
		local h0 = target.hp
		s.fp, s.maxFp = 1000, 1000
		for _, act in { "light", "light", "light", "light", "heavy", "skill", "chant", "toll" } do
			State.stam = 200
			s.hp = s.maxHp
			State.vit.fp = 1000
			if act == "toll" then
				s.res = 300
				State.vit.res = 300
			end
			go(target.pos + V.new(0, 3, 5.5))
			Input.press(act)
			E.run(if act == "heavy" then 0.7 else 0.2)
			Input.release(act)
			E.run(if act == "light" then 0.42 else 1.1)
		end
		dealt[id] = h0 - target.hp
		check("arme " .. id, dealt[id] > 0, math.floor(dealt[id]))
		if dealt[id] <= 0 then
			local f = Foes.list[target.id]
			print("      cible", target.kind, target.id, "distance", (target.pos - State.pos).Magnitude, "affichée", f ~= nil and f.actor ~= nil, "mode", State.mode, "arme", s.data.weapon, State.prof.weapon, "vivant", not State.dead, "hp", s.hp, "envois", E.net)
		end
		Player.press("dodge")
		E.run(0.7)
	end
	errs("toutes les armes")
end
if part("defense") then
	-- défense : parade, garde, esquive contre de vraies attaques
	local g = near("guetteur")
	g.hp, g.maxHp = 1e7, 1e7
	local res = {}
	local hurtFire = nil
	local rr = E.game:GetService("ReplicatedStorage").Net.R
	rr.OnServerEvent:Connect(function(_, name, _, _, _, what)
		if name == "hurt" then
			res[what] = (res[what] or 0) + 1
		end
	end)
	for mode = 1, 4 do
		local t = 0
		while t < 14 do
			t += 1 / 60
			local f = Foes.list[g.id]
			if (g.pos - State.pos).Magnitude > 11 then
				go(g.pos + V.new(0, 3, 6))
			end
			State.stam = 150
			if f and f.atk then
				local left = f.atk.a.wind - f.atk.t
				if mode == 1 and left < 0.12 and not Input.held.guard then
					Input.press("guard")
				elseif mode == 2 and not Input.held.guard then
					Input.press("guard")
				elseif mode == 3 and left < 0.08 and left > 0 then
					Player.press("dodge")
				end
				if mode == 1 and left < -0.3 then
					Input.release("guard")
				end
			else
				Input.release("guard")
			end
			E.step(1 / 60)
		end
		Input.release("guard")
	end
	check("parades", (res.parry or 0) > 0, res.parry)
	check("blocages", (res.block or 0) > 0, res.block)
	check("esquives", (res.perfect or 0) + (res.dodge or 0) > 0, (res.perfect or 0) .. " parfaites, " .. (res.dodge or 0) .. " simples")
	check("coups reçus", (res.hit or 0) > 0, res.hit)
	errs("défense")
end
if part("monture") then
	-- monture
	Player.press("mount")
	E.keys[K.KeyCode.W] = true
	E.run(3)
	check("monture rapide", State.mounted and State.speed > 38, State.speed)
	E.keys[K.KeyCode.W] = false
	Input.press("light")
	E.run(0.8)
	Player.press("mount")
	E.run(0.5)
	check("descend de selle", not State.mounted)
	errs("monture")
end
if part("menus") then
	-- carillon et menus
	local sh = Layout.shrines[2]
	go(V.new(sh.x, Height.at(sh.x, sh.z) + 3, sh.z + 6))
	E.run(0.4)
	check("invite", State.near and State.near.kind == "shrine")
	Input.press("interact")
	E.run(4)
	check("repos ouvre le menu", State.menu ~= nil, State.menu)
	s.data.echoes = 1e6
	s.data.mats = { eclat = 99, lingot = 99, coeurB = 99, larme = 9 }
	s.data.bosses = { morne = true, odrane = true }
	Sessions.patch(s, "mats", "bosses", "echoes")
	for _, p in { "travel", "level", "flask", "bag", "cycle", "stats", "map", "codex", "settings", "forge", "shop" } do
		Menu.page(p)
		E.run(0.2)
	end
	errs("toutes les pages")
	Menu.close()
	E.run(0.3)
	check("se relève", not State.resting and State.menu == nil)
end
if part("boss") or part("boss2") then
	-- boss au complet, côté client compris
	for i, b in Layout.bosses do
		if want ~= "tout" and (i <= 3) ~= (want == "boss") then
			continue
		end
		s.data.bosses = { sepia = true, ignace = true, halvard = true }
		go(V.new(b.x, Height.at(b.x, b.z) + 3, b.z + b.r * 0.55))
		E.run(2)
		local boss
		for _, o in Enemies.list do
			if o.boss == b.id then
				boss = o
			end
		end
		for k = 1, 12 do
			s.hp = 1e6
			if k == 6 then
				boss.hp = boss.maxHp * 0.4
				Enemies.damage(boss, s, 1, 0, false, nil)
			end
			-- toujours vers le centre de l'arène : en sortir 4 s réinitialise le gardien
			local c = V.new(b.x, boss.pos.Y, b.z) - boss.pos
			local dir = if c.Magnitude > 1 then c.Unit else V.new(0, 0, 1)
			go(boss.pos + dir * math.min(boss.def.r + 5 + (k % 3) * 12, c.Magnitude + b.r * 0.6) + V.new(0, 3, 0))
			Input.press("light")
			E.run(2)
			Input.release("light")
		end
		local seen = State.boss ~= nil
		if not seen then
			local f = Foes.list[boss.id]
			print("      ", b.id, boss.id, "état", boss.state, "mort", boss.dead, "distance", (boss.pos - State.pos).Magnitude, "affiché", f ~= nil and f.actor ~= nil, "joueur mort", State.dead, "hp", s.hp, s.maxHp)
		end
		Enemies.damage(boss, s, 1e9, 0, true, nil)
		E.run(5)
		check("boss " .. b.id, seen and boss.dead and State.boss == nil, (if seen then "" else "jamais annoncé ") .. (if boss.dead then "" else "vivant ") .. (if State.boss then "barre restée" else ""))
		errs("boss " .. b.id)
	end
end
if part("mort") then
	-- mort
	s.hp, s.maxHp, s.safeUntil = 1, 300, 0
	Sessions.damage(s, 99, "hit")
	E.run(1)
	check("mort affichée", State.dead)
	E.run(6)
	check("renaissance", not State.dead)
	errs("mort")
end
if part("perf") then
	-- performances : temps CPU d'une image client+serveur au cœur d'un camp
	local c = Layout.camps[2]
	go(V.new(c.x, Height.at(c.x, c.z) + 3, c.z))
	E.run(1)
	local t0 = os.clock()
	E.run(2)
	print(("  info  %.2f ms par image (interprété, serveur + client)"):format((os.clock() - t0) / 120 * 1000))
end
errs("final")
print(if fails == 0 then "CLIENT OK" else "ÉCHEC " .. fails)
process.exit(0)
