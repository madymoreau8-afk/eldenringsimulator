--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Height = require(Shared.World.Height)
local Formula = require(Shared.Combat.Formula)
local Services = script.Parent.Services
local Data = require(Services.Data)
local Sessions = require(Services.Sessions)
local Progress = require(Services.Progress)
local Enemies = require(Services.Enemies)
local Combat = require(Services.Combat)
local World = require(Services.World)

type Session = Sessions.Session
Players.CharacterAutoLoads = false
Net.server()

-- Arrivée / départ ------------------------------------------------------------------------------------------------
local function join(plr: Player)
	local data, canSave = Data.load(plr.UserId)
	if plr.Parent ~= Players then
		if canSave then
			Data.save(plr.UserId, data, true)
		end
		return
	end
	local s: Session = {
		plr = plr, id = plr.UserId, data = data, canSave = canSave, mods = {},
		hp = 1e9, maxHp = 1, fp = 1e9, maxFp = 1, maxStam = 100, res = 0, resT = 0, flasks = data.flaskMax, dead = false, ready = false,
		buffs = {}, buildup = {}, dot = { left = 0, dps = 0 }, acts = {}, lastAct = 0, lastGap = 0, serial = 0,
		model = nil, root = nil, mounted = false, chain = 0, safeUntil = 0, known = {}, hurtKeys = {}, dirty = true, atkTokens = 0, region = "lin", rest = nil,
	};
	(s :: any).lastDrink = 0
	Sessions.recalc(s)
	s.hp, s.fp = s.maxHp, s.maxFp
	Sessions.all[plr] = s
	while not World.ready do
		Net.to(plr, "load", World.progress)
		task.wait(0.2)
		if plr.Parent ~= Players then
			Sessions.all[plr] = nil
			return
		end
	end
	local at = Sessions.shrineCF(data.last)
	Sessions.buildCharacter(s, at)
	pcall(function()
		plr:RequestStreamAroundAsync(at.Position, 6)
	end)
	Net.to(plr, "load", 1)
end

local function welcome(s: Session)
	if s.ready or not s.model then
		return
	end
	s.ready = true
	if s.root then
		s.root.Anchored = false
		s.root:SetNetworkOwner(s.plr)
	end
	s.safeUntil = os.clock() + 4
	Net.to(s.plr, "init", s.data, s.canSave)
	Sessions.vitals(s)
	for _, o in Sessions.all do
		if o ~= s and o.model then
			Net.to(s.plr, "look", Sessions.look(o))
		end
	end
	Sessions.broadcastLook(s)
	Enemies.interest(s)
	for _, e in Enemies.list do
		if e.boss and e.state ~= "idle" and not e.dead then
			Net.to(s.plr, "bossstart", e.boss, e.id)
		end
	end
	if not s.canSave then
		Net.to(s.plr, "toast", { "Sauvegarde inactive : publie la place et autorise l'accès API", "Saving is off: publish the place and allow API access" })
	end
end

local function leave(plr: Player)
	local s = Sessions.all[plr]
	if not s then
		return
	end
	Sessions.all[plr] = nil
	if s.model then
		s.model:Destroy()
	end
	Net.all("bye", s.id)
	if s.canSave then
		Data.save(s.id, s.data, true)
	end
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, p in Players:GetPlayers() do
	task.spawn(join, p)
end

-- Mort : les Échos restent sur place, une seule trace à la fois --------------------------------------------------------
Sessions.onDeath = function(s: Session)
	local d = s.data
	d.deaths += 1
	s.res, s.chain, s.mounted = 0, 0, false
	s.dot = { left = 0, dps = 0 }
	s.buildup = {}
	local p = Sessions.pos(s)
	if p then
		if d.echoes > 0 then
			d.lost = { x = math.floor(p.X), y = math.floor(math.max(Height.at(p.X, p.Z), 0)), z = math.floor(p.Z), n = d.echoes }
			d.echoes = 0
		end
		Net.to(s.plr, "echo", d.echoes, 0)
		Net.to(s.plr, "lost", d.lost)
	end
	Net.to(s.plr, "dead")
	Sessions.broadcastLook(s)
	task.delay(Config.RESPAWN_TIME, function()
		if Sessions.all[s.plr] ~= s then
			return
		end
		s.dead = false
		s.hp, s.fp, s.flasks = s.maxHp, s.maxFp, d.flaskMax
		s.buffs = {}
		s.dirty = true
		Sessions.teleport(s, Sessions.shrineCF(d.last))
		Sessions.broadcastLook(s)
		Net.to(s.plr, "alive")
	end)
end
Progress.onRest = Enemies.resetFor

-- Messages --------------------------------------------------------------------------------------------------------------
local function on(name: string, fn: (Session, ...any) -> ())
	Net.on(name, function(plr: Player, ...: any)
		local s = Sessions.get(plr)
		if s and (s.ready or name == "ready") then
			fn(s, ...)
		end
	end)
end
on("ready", welcome)
on("act", Combat.act)
on("hit", Combat.hit)
on("hurt", Combat.hurt)
on("drink", Combat.drink)
on("rest", Progress.rest)
on("travel", Progress.travel)
on("level", Progress.level)
on("upgrade", Progress.upgrade)
on("flask", Progress.flask)
on("buy", Progress.buy)
on("equip", Progress.equip)
on("chest", Progress.chest)
on("cycle", Progress.cycle)
on("set", Progress.settings)
on("lostget", Progress.lost)
on("trial", World.trial)
on("seen", function(s, k)
	if type(k) == "string" and #k < 24 then
		local n = 0
		for _ in s.data.seen do
			n += 1
		end
		if n < 80 then
			s.data.seen[k] = true
		end
	end
end)
on("mount", function(s, v)
	local want = v == true
	if s.dead or s.mounted == want then
		return
	end
	-- pas de monture dans une arène de boss active
	if want then
		for _, e in Enemies.list do
			local p = Sessions.pos(s)
			if e.boss and e.state ~= "idle" and p and (e.pos - p).Magnitude < 110 and e.boss ~= "vieuxbois" then
				Net.to(s.plr, "toast", { "Brume refuse d'approcher", "Brume refuses to come near" })
				return
			end
		end
	end
	s.mounted = want
	Sessions.broadcastLook(s)
end)
-- Mouvements purement visuels relayés aux autres joueurs
on("emote", function(s, clip)
	if type(clip) == "string" and (clip == "roll" or clip == "backstep" or clip == "drink" or clip == "parry" or clip == "guard" or clip == "unguard" or clip == "rest" or clip == "unrest" or clip == "gesture") then
		for _, o in Sessions.all do
			if o ~= s and o.ready then
				Net.to(o.plr, "emote", s.id, clip)
			end
		end
	end
end)

-- Monde -------------------------------------------------------------------------------------------------------------------
task.spawn(function()
	World.generate(true)
	Enemies.populate()
end)

local acc, snap, slow, save = 0, 0, 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	if not World.ready then
		return
	end
	acc = math.min(acc + dt, 0.25)
	while acc >= Config.TICK do
		acc -= Config.TICK
		Enemies.tick(Config.TICK)
	end
	snap += dt
	if snap >= Config.SNAP_RATE then
		snap = 0
		for _, s in Sessions.all do
			if s.ready then
				Enemies.snapshot(s)
			end
		end
	end
	for _, s in Sessions.all do
		Combat.tick(s, dt)
	end
	slow += dt
	if slow >= 0.25 then
		local step = slow
		slow = 0
		World.tick(step)
		Enemies.slowTick(step)
		local now = os.clock()
		for _, s in Sessions.all do
			if s.ready then
				Enemies.interest(s)
				if s.dirty then
					Sessions.vitals(s)
				end
				s.data.time += step
				local p = Sessions.pos(s)
				if p and not s.dead then
					-- noyade ou chute hors du monde : retour au dernier carillon, sans perte d'Échos
					if p.Y < -7 then
						s.mounted = false
						Sessions.damage(s, math.floor(s.maxHp * 0.15), "sea")
						if not s.dead then
							Sessions.teleport(s, Sessions.shrineCF(s.data.last))
							Sessions.broadcastLook(s)
						end
					elseif p.X * p.X + p.Z * p.Z < 190 * 190 and now > s.safeUntil and not Progress.gateOpen(s) then
						Sessions.teleport(s, Sessions.shrineCF("porte"))
						Net.to(s.plr, "toast", { "Les trois voix gardent la porte", "The three voices hold the gate" })
					end
				end
				-- purge des clés d'impact
				local n = 0
				for _ in s.hurtKeys do
					n += 1
				end
				if n > 160 then
					s.hurtKeys = {}
				end
			end
		end
	end
	save += dt
	if save > 90 then
		save = 0
		for _, s in Sessions.all do
			if s.canSave and s.ready then
				task.spawn(Data.save, s.id, s.data, false)
			end
		end
	end
end)

game:BindToClose(function()
	local left = 0
	for _, s in Sessions.all do
		if s.canSave then
			left += 1
			task.spawn(function()
				Data.save(s.id, s.data, true)
				left -= 1
			end)
		end
	end
	local t = os.clock()
	while left > 0 and os.clock() - t < 25 do
		task.wait(0.1)
	end
end)

local _ = Formula
