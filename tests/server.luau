-- Simulation serveur sans affichage : arrivée, combat, IA, boss, mort, sauvegarde.
local E = require("./engine")
local R = require("@lune/roblox")
local V = R.Vector3
local heard = {}
local Net = { }
local srv = E.context("server")
local net = srv.load(E.shared.Net)
local fails = 0
local function check(name, ok, extra)
	if not ok then
		fails += 1
	end
	print((if ok then "  ok   " else "  FAIL ") .. name .. (if extra ~= nil then "  → " .. tostring(extra) else ""))
end
srv.load(E.server.Main)
local RS = E.game:GetService("ReplicatedStorage")
local f = RS:FindFirstChild("Net")
local function listen(ch)
	ch.OnClientEvent:Connect(function(name, ...)
		heard[name] = heard[name] or {}
		table.insert(heard[name], { ... })
	end)
end
listen(f.R)
listen(f.U)
local fire = function(...)
	f.R:FireServer(...)
end
local t0 = os.clock()
E.run(40)
local World = srv.load(E.server.Services.World)
check("île générée", World.ready, string.format("%.1f s réelles, %d voxels", os.clock() - t0, E.voxels))
local plr = E.join(1)
E.run(1)
local Sessions = srv.load(E.server.Services.Sessions)
local Enemies = srv.load(E.server.Services.Enemies)
local s = Sessions.all[plr]
check("personnage créé", s and s.root ~= nil)
for _, w in E.warnings do
	print("W", w)
end
fire("ready")
E.run(5)
check("profil reçu", heard.init ~= nil)
check("ennemis visibles", heard.es ~= nil, heard.es and #heard.es[1][1])
local n = 0
for _ in Enemies.list do
	n += 1
end
check("ennemis simulés", n > 80, n)
check("instantanés", heard.sn ~= nil, heard.sn and #heard.sn)

local function goto_(p)
	s.root.CFrame = R.CFrame.new(p)
end
local function nearest(kind)
	local best, bd = nil, 1e9
	for _, e in Enemies.list do
		if (not kind or e.kind == kind) and not e.dead then
			local d = (e.pos - s.root.CFrame.Position).Magnitude
			if d < bd then
				best, bd = e, d
			end
		end
	end
	return best, bd
end
-- L'ennemi vient au contact et attaque
local e = nearest("noye")
goto_(e.pos + V.new(0, 3, 14))
heard.atk = nil
E.run(8)
check("l'ennemi attaque", heard.atk ~= nil, heard.atk and #heard.atk)
check("il s'est approché", (e.pos - s.root.CFrame.Position).Magnitude < 14, (e.pos - s.root.CFrame.Position).Magnitude)
-- Coup reçu
local a = heard.atk[#heard.atk]
s.safeUntil = 0
local ser0
Enemies.list[a[1]].lastAtk = {}
heard.atk = nil
repeat
	E.step(1 / 60)
until heard.atk
a = heard.atk[1]
ser0 = a[2]
E.run(1.2)
local hp = s.hp
fire("hurt", a[1], ser0, 1, "hit")
check("dégâts reçus", s.hp < hp, hp - s.hp)
fire("hurt", a[1], ser0, 1, "hit")
local hp2 = s.hp
check("pas de double coup", hp2 == s.hp)
-- Le joueur frappe jusqu'à la mort
local serial, tries = 0, 0
s.hp = 1e6
s.maxHp = 1e6
while not e.dead and tries < 60 do
	tries += 1
	serial += 1
	goto_(e.pos + V.new(0, 3, 5))
	fire("act", serial, "l", (tries - 1) % 4 + 1, 0)
	E.run(0.3)
	fire("hit", serial, 1, { e.id })
	E.run(0.5)
end
check("ennemi vaincu", e.dead, tries .. " coups")
check("échos gagnés", s.data.echoes > 0, s.data.echoes)
check("codex", s.data.codex.noye == 1)
-- Triche : frappe à distance
local far = nearest("sentinelle")
serial += 1
fire("act", serial, "l", 1, 0)
E.run(0.3)
local h0 = far.hp
fire("hit", serial, 1, { far.id })
check("coup hors de portée refusé", far.hp == h0)
-- Repos
local Layout = srv.load(E.shared.World.Layout)
local Height = srv.load(E.shared.World.Height)
goto_(V.new(Layout.shrines[1].x, Height.at(Layout.shrines[1].x, Layout.shrines[1].z) + 3, Layout.shrines[1].z + 6))
fire("rest", Layout.shrines[1].id)
check("repos", heard.rested ~= nil)
s.data.echoes = 1e6
local lv = s.data.stats.vig
fire("level", "vig", 3)
check("niveau", s.data.stats.vig == lv + 3)
s.data.mats.eclat = 99
fire("upgrade", "guet")
check("forge", s.data.weapons.guet == 1)
fire("buy", 5)
fire("equip", "charm", "coquille")
-- Chaque boss : combat réel, phase 2, victoire, réapparition
for _, b in Layout.bosses do
	s.maxHp, s.hp = 1e9, 1e9
	s.data.bosses.sepia, s.data.bosses.ignace, s.data.bosses.halvard = true, true, true
	goto_(V.new(b.x, Height.at(b.x, b.z) + 3, b.z + b.r * 0.5))
	E.run(1)
	local boss
	for _, o in Enemies.list do
		if o.boss == b.id then
			boss = o
		end
	end
	heard.atk, heard.p2, heard.bossdown = nil, nil, nil
	s.data.bosses[b.id] = nil
	E.run(12)
	local kinds = {}
	for _, at in heard.atk or {} do
		if at[1] == boss.id then
			kinds[at[3]] = true
		end
	end
	local k1 = 0
	for _ in kinds do
		k1 += 1
	end
	s.data.stats.str, s.data.stats.dex = 60, 60
	local guard = 0
	while not boss.dead and guard < 900 do
		guard += 1
		serial += 1
		goto_(boss.pos + V.new(0, 3, boss.def.r + 4))
		fire("act", serial, "l", (guard - 1) % 4 + 1, 0)
		E.run(0.2)
		fire("hit", serial, 1, { boss.id })
		E.run(0.25)
	end
	check("boss " .. b.id, boss.dead and heard.p2 ~= nil and heard.bossdown ~= nil and k1 >= 2, `{k1} attaques différentes, {guard} coups`)
	goto_(V.new(0, 20, 868))
	E.run(3)
end
E.run(125)
local back = 0
for _, o in Enemies.list do
	if o.boss then
		back += 1
	end
end
check("boss réapparus", back == #Layout.bosses, back)
-- Mort et récupération
s.hp, s.maxHp = 1, 100
s.data.echoes = 777
s.safeUntil = 0
goto_(V.new(0, 20, 800))
Sessions.damage(s, 50, "hit")
check("mort", s.dead and s.data.echoes == 0 and s.data.lost.n == 777)
E.run(6)
check("retour au carillon", not s.dead and s.hp > 1)
goto_(V.new(s.data.lost.x, 20, s.data.lost.z))
E.run(0.5)
fire("lostget")
check("échos repris", s.data.echoes == 777 and s.data.lost == nil)
-- Épreuve
local tr = Layout.trials[1]
s.maxHp, s.hp = 1e9, 1e9
goto_(V.new(tr.x, Height.at(tr.x, tr.z) + 3, tr.z))
fire("trial", tr.id)
for _ = 1, 400 do
	E.run(0.45)
	for _, o in Enemies.list do
		if o.temp and not o.dead then
			Enemies.damage(o, s, 1e6, 0, false, nil)
		end
	end
	if s.data.trials[tr.id] then
		break
	end
end
check("épreuve gagnée", s.data.trials[tr.id] ~= nil, s.data.trials[tr.id])
-- Sauvegarde
E.game:GetService("Players").PlayerRemoving:Fire(plr)
E.run(1)
local saved = E.stores.glasmorne_v1 and E.stores.glasmorne_v1.p1
check("sauvegarde", saved and saved.data.stats.str == 60 and saved.lock == nil)
print("erreurs moteur :", #E.errors, "avertissements :", #E.warnings)
for i = 1, math.min(8, #E.errors) do
	print(E.errors[i])
end
for i = 1, math.min(5, #E.warnings) do
	print("W", E.warnings[i])
end
print(if fails == 0 and #E.errors == 0 then "SERVEUR OK" else "ÉCHEC " .. fails)
require("@lune/process").exit(0)
