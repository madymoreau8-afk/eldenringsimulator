-- Mise en scène du trailer. Tout bouge avec le vrai code du jeu (Actor, Clips, Locomotion) ; tools/trailer ne fait que filmer.
-- Usage : lune run tests/film.luau <sortie.json> [n° de plan]
local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local E = require("./engine")
local R = E.roblox
local V, CF = R.Vector3, R.CFrame
local S, ctx = E.shared, E.context("client")
local Mesh, Skel, Clips, Height = ctx.load(S.Rig.Mesh), ctx.load(S.Anim.Skeleton), ctx.load(S.Anim.Clips), ctx.load(S.World.Height)
local Actor, Timing = ctx.load(E.client.Core.Actor), ctx.load(S.Combat.Timing)
local Enemies, Items, Weapons = ctx.load(S.Defs.Enemies), ctx.load(S.Defs.Items), ctx.load(S.Defs.Weapons)
Height.init()
for _, m in S.Meshes:GetChildren() do
	Mesh.load(m.Name)
	Mesh.load(m.Name .. "~")
end
assert(not Mesh.failed, Mesh.failed)
math.randomseed(13)
local FPS, SUB = 24, 5
local rad, atan2 = math.rad, math.atan2
local function G(x, z, y)
	return V.new(x, Height.at(x, z) + (y or 0), z)
end
local function face(a, b)
	return atan2(-(b.X - a.X), -(b.Z - a.Z))
end
local function sm(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function hex(c)
	return "#" .. c:ToHex()
end
local shots, cur = {}, nil
local function r3(x)
	return math.round(x * 1000) / 1000
end
local function xyz(p)
	return { r3(p.X), r3(p.Y), r3(p.Z) }
end
local function quat(cf)
	local _, _, _, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	local t = a + e + i
	local x, y, z, w
	if t > 0 then
		local s = math.sqrt(t + 1) * 2
		w, x, y, z = s / 4, (h - f) / s, (c - g) / s, (d - b) / s
	elseif a > e and a > i then
		local s = math.sqrt(1 + a - e - i) * 2
		w, x, y, z = (h - f) / s, s / 4, (b + d) / s, (c + g) / s
	elseif e > i then
		local s = math.sqrt(1 + e - a - i) * 2
		w, x, y, z = (c - g) / s, (b + d) / s, s / 4, (f + h) / s
	else
		local s = math.sqrt(1 + i - a - e) * 2
		w, x, y, z = (d - b) / s, (c + g) / s, (f + h) / s, s / 4
	end
	return x, y, z, w
end

-- Acteurs ------------------------------------------------------------------------------------------------------------
-- o = { at, yaw|to, weapon, look, run={{t0,t1,vitesse}}, acts={{t,clip,rate}}, foe, reach, tough }
local function add(o)
	local d = o.kind and Enemies[o.kind]
	local look = o.look or d.look
	local w = o.weapon or (d and d.weapon)
	local a = Actor.new({ look = look, beast = o.beast or (d and d.rig == "beast"), scale = o.scale or (d and d.scale) or 1, weapon = w, stance = o.stance or (d and d.cls) or (w and Weapons[w].cls) or "none", name = o.kind or "hero" })
	a.pos = o.at
	a.t, a.phase = #cur.cast * 1.7, #cur.cast * 2.1
	a.height = o.float or (d and d.float) or 0
	a.yaw = o.yaw or (o.to and face(o.at, o.to)) or 0
	o.a, o.n, o.vel, o.hitDone = a, 1, 0, {}
	o.color = hex(look.glow or R.Color3.fromHex("5ce8d4"))
	o.frames, o.trail = {}, {}
	table.insert(cur.cast, o)
	return o
end
local function hero(o)
	o.look = Items.armors[o.armor or "battant"].look
	o.weapon = o.weapon or "guet"
	return add(o)
end
local function fx(e, p, t, c, k, more)
	local x = { e = e, p = xyz(p), t = r3(t), c = c, k = k }
	for i, v in more or {} do
		x[i] = v
	end
	table.insert(cur.fx, x)
end
local function snd(n, t, k)
	table.insert(cur.snd, { n, r3(t), k or 1 })
end
local HURT = { biped = "hurt", beast = "q_hurt" }
local function step(o, t, dt)
	local a = o.a
	if o.script then
		o.script(o, t, dt)
	end
	local want = 0
	for _, r in o.run or {} do
		if t >= r[1] and t < r[2] then
			want = r[3]
		end
	end
	o.vel += (want - o.vel) * math.min(1, dt * 9)
	a.speed = o.vel
	local act = (o.acts or {})[o.n]
	if act and t >= act[1] then
		o.n += 1
		o.hitDone = {}
		if act[2] == "stop" then
			Actor.stop(a, act[3] or 0.4)
		else
			Actor.play(a, act[2], act[3] or 1)
			if act[2]:find("roar") then
				snd("roar", t + 0.5, a.scale)
			end
		end
	end
	local mv = o.vel
	if a.stop <= 0 and a.meta then
		mv = mv * 0.15 + Timing.moveSpeed(a.meta.moves, Actor.clipTime(a)) * a.rate * a.scale
		local ct = Actor.clipTime(a)
		for i, h in a.meta.hits do
			if ct >= h.t0 - 0.06 and not o.hitDone[-i] then
				o.hitDone[-i] = true
				snd(if a.scale > 1.5 then "whoosh2" else "whoosh", t, a.scale)
			end
			if ct >= (h.t0 + h.t1) / 2 and not o.hitDone[i] then
				o.hitDone[i] = true
				local f = o.foe
				if h.ring then
					local p = G(Actor.tip(a).X, Actor.tip(a).Z)
					fx("ring", if (a.meta.air or 0) > 0 or a.beast then G(a.pos.X, a.pos.Z) else p, t, o.color, a.scale)
					snd("slam", t, a.scale)
					cur.shake[#cur.shake + 1] = { t, 0.9 * a.scale }
				end
				for _, v in (if f then (if f.a then { f } else f) else {}) do
					local dist = (v.a.pos - a.pos).Magnitude
					if dist < (o.reach or 9) * math.max(1, a.scale * 0.9) and not (v.dodge and t >= v.dodge[1] and t <= v.dodge[2]) then
						local mid = Actor.chest(v.a):Lerp(Actor.tip(a), 0.35)
						local parry = v.parry and t >= v.parry[1] and t <= v.parry[2]
						fx("hit", mid, t, if parry then "#fff2c8" else o.color, (if parry then 1.9 else 1) * math.max(1, a.scale * 0.7))
						snd(if parry then "parry" else "hit", t, a.scale)
						a.stop = if parry then 0.16 else 0.075
						v.a.stop = 0.075
						v.a.shake = 1
						cur.shake[#cur.shake + 1] = { t, if parry then 1.1 else 0.55 * a.scale }
						if parry then
							Actor.play(a, "broken", 1)
						elseif not v.tough then
							v.life = (v.life or 3) - 1
							Actor.play(v.a, if v.life <= 0 then (if v.a.beast then "q_death" else "death") else (if v.a.beast then "q_hurt" else "hurt"), 1)
							v.knock = 7
						end
						if not parry then
							v.a.flash, v.a.flashC = 0.4, R.Color3.new(1, 1, 1)
						end
					end
				end
			end
		end
	end
	if a.stop <= 0 then
		local fwd = V.new(-math.sin(a.yaw), 0, -math.cos(a.yaw))
		-- on ne traverse pas l'adversaire
		local f1 = o.foe and (if o.foe.a then o.foe else o.foe[1])
		local close = f1 and mv > 0 and (f1.a.pos - a.pos):Dot(fwd) < 2.3 * (a.scale + f1.a.scale) and (f1.a.pos - a.pos):Dot(fwd) > -2
		if not o.still and not close then
			a.pos += fwd * mv * dt
		end
		if o.knock then
			a.pos -= fwd * o.knock * dt
			o.knock = math.max(0, o.knock - dt * 26)
		end
	end
	if not o.script then
		-- saut des clips « leap »
		a.pos = G(a.pos.X, a.pos.Z)
		local m = a.meta
		if m and m.leap and m.moves[1] then
			local m1 = m.moves[1]
			local u = math.clamp((Actor.clipTime(a) - m1.t0) / (m1.t1 - m1.t0), 0, 1)
			a.height = math.sin(u * math.pi) * (m.air or 5) * a.scale
		end
	end
	Actor.update(a, dt)
	if o.after then
		o.after(o, t, dt)
	end
end

-- cam(t) -> position, cible, fov, roulis
local function shot(name, dur, mood, o)
	cur = { name = name, dur = dur, cast = {}, fx = {}, snd = {}, shake = {}, o = o }
	if process.args[2] and not table.find(process.args[2]:split(","), name) then
		return
	end
	local camf = o.play()
	local nf = math.round(dur * FPS)
	local cams, tr = {}, {}
	for f = 0, nf - 1 do
		local t = f / FPS
		for k = 1, SUB do
			local tt = t + (k - 1) / (FPS * SUB)
			for _, c in cur.cast do
				step(c, tt, 1 / (FPS * SUB))
			end
			for _, c in cur.cast do
				for w, at in c.a.rig.trailAt do
					local key = c.color .. tostring(c) .. w
					if not tr[key] then
						tr[key] = { c = hex(c.a.rig.weapon.glow or R.Color3.new(1, 1, 1)), n = SUB, p = {} }
						table.insert(c.trail, tr[key])
					end
					if c.a.rig.trails[w].Enabled then
						local j = c.a.rig.joints[c.a.skel.index[if w == 2 then "HL" else "HR"]]
						local ww = c.a.rig.weapon
						local b, e = (j * CF.new(0, 0, -ww.base * c.a.scale)).Position, (j * CF.new(0, 0, -ww.tip * c.a.scale)).Position
						tr[key].p[f * SUB + k] = { r3(b.X), r3(b.Y), r3(b.Z), r3(e.X), r3(e.Y), r3(e.Z) }
					else
						tr[key].p[f * SUB + k] = 0
					end
				end
			end
		end
		for _, c in cur.cast do
			local fr = table.create(#c.a.rig.cf * 7)
			for i, cf in c.a.rig.cf do
				local x, y, z, w = quat(cf)
				local p = cf.Position
				local b = (i - 1) * 7
				fr[b + 1], fr[b + 2], fr[b + 3], fr[b + 4], fr[b + 5], fr[b + 6], fr[b + 7] = r3(p.X), r3(p.Y), r3(p.Z), r3(x), r3(y), r3(z), r3(w)
			end
			table.insert(c.frames, fr)
		end
		local p, q, fov, roll = camf(t, t / dur)
		-- caméra portée + secousses d'impact
		local hh = o.hand or 0.12
		p += V.new(math.sin(t * 1.7) + math.sin(t * 2.9) * 0.5, math.sin(t * 2.3 + 1) * 0.7, math.cos(t * 1.9)) * hh
		local sk = 0
		for _, s in cur.shake do
			if t >= s[1] then
				sk += s[2] * math.exp(-(t - s[1]) * 7)
			end
		end
		sk = math.min(sk, 2.2)
		q += V.new(math.sin(t * 71), math.sin(t * 83 + 2), math.cos(t * 67)) * 0.22 * sk
		p = V.new(p.X, math.max(p.Y, Height.at(p.X, p.Z) + 0.8), p.Z)
		table.insert(cams, { r3(p.X), r3(p.Y), r3(p.Z), r3(q.X), r3(q.Y), r3(q.Z), r3(fov or 45), r3((roll or 0) + sk * 0.006 * math.sin(t * 59)) })
	end
	local actors, trails = {}, {}
	for _, c in cur.cast do
		local parts = {}
		for i, p in c.a.rig.parts do
			table.insert(parts, { p.Name, { r3(p.Size.X), r3(p.Size.Y), r3(p.Size.Z) }, { r3(c.a.rig.base[i].R), r3(c.a.rig.base[i].G), r3(c.a.rig.base[i].B) }, p.Material.Name })
		end
		table.insert(actors, { parts = parts, f = c.frames })
		for _, x in c.trail do
			table.insert(trails, x)
		end
	end
	for _, s in o.snd or {} do
		table.insert(cur.snd, s)
	end
	for _, e in o.fx or {} do
		table.insert(cur.fx, e)
	end
	table.insert(shots, { name = name, dur = dur, mood = mood, cam = cams, actors = actors, trails = trails, fx = cur.fx, snd = cur.snd, text = o.text or {}, key = o.key, fi = o.fi, fo = o.fo, t0 = o.t0 or #shots * 9, focusA = o.focus })
	print(name, dur, #actors, #cur.fx)
end

-- Ambiances ----------------------------------------------------------------------------------------------------------
local function mood(b, o)
	local t = table.clone(b)
	for k, v in o or {} do
		t[k] = v
	end
	return t
end
local DAWN = { top = "#34507e", hor = "#d8946e", sunC = "#ffbe84", sunD = { 0.5, 0.16, -0.8 }, fog = 0.0007, glow = 0.45, amb = 1.35, cl = 0.52, pc = "#ffd9a0", pi = 0.5, rimC = "#ffc294", rim = 1.6 }
local DAY = mood(DAWN, { sunD = { -0.7, 0.42, 0.35 }, top = "#4a6a9a", hor = "#d8b496", sunC = "#ffdcae", glow = 0.2 })
local INK = { top = "#191236", hor = "#584284", sunC = "#c49cff", sunD = { -0.5, 0.3, -0.7 }, disc = 0.5, fog = 0.0028, low = 1.2, amb = 2.1, sunI = 2.6, stars = 1.6, pc = "#b48cff", pi = 1.2, ps = 0.09, pv = { 0.5, 0.7, 0.2 }, sea = "#140e28", rimC = "#b48cff", rim = 2.2, exp = 1.25 }
local EMB = { top = "#1c1018", hor = "#a03c1c", sunC = "#ff8440", sunD = { 0.45, 0.13, -0.8 }, fog = 0.0016, amb = 1.5, sunI = 3, pc = "#ff7a28", pi = 3, ps = 0.09, pv = { 3, 4, 1 }, rimC = "#ff7a30", rim = 2.4, exp = 1.2, cl = 0.7 }
local ICE = { top = "#5c7cac", hor = "#bccadc", sunC = "#fff0dc", sunD = { -0.6, 0.35, -0.5 }, fog = 0.0016, amb = 1.5, sunI = 3, pc = "#e8f4ff", pi = 0.7, ps = 0.11, pv = { 9, -5, 4 }, rimC = "#d8f0ff", rim = 1, exp = 0.9 }
local NIGHT = { top = "#0a1626", hor = "#2a5560", sunC = "#9cf0e4", sunD = { -0.3, 0.42, -0.8 }, disc = 0.5, fog = 0.0012, amb = 1.9, sunI = 2.6, stars = 2.5, pc = "#6cf0dc", pi = 1.3, ps = 0.08, pv = { 0.4, 1, 0.2 }, rimC = "#5ce8d4", rim = 2.2, exp = 1.3, cl = 0.45 }
local function T(k, s, a, b, i, o)
	return { k = k, s = s, a = a, b = b, i = i, o = o }
end
local function boss(n, s, d)
	return { T("name", n, 0.35, d - 0.05, 0.25, 0.2), T("sub", s, 0.6, d - 0.05, 0.3, 0.2) }
end
-- orbite autour d'un point
local function orb(c, r, h, a0, a1, look, f0, f1)
	return function(_, k)
		local a = rad(a0 + (a1 - a0) * k)
		return c + V.new(math.sin(a) * r, h, math.cos(a) * r), c + V.new(0, look, 0), f0 + ((f1 or f0) - f0) * k
	end
end

-- 1. La mer --------------------------------------------------------------------------------------------------------------
shot("mer", 6.5, mood(DAWN, { grass = 0, sh = 400, focus = { 0, 60, 500 }, low = 0.7, fog = 0.00062 }), { fi = 1.8, hand = 0.05, text = { T("line", "Elle a sonné treize fois.", 2.2, 5.6, 0.9, 0.7) }, snd = { { "toll", 1.6, 1 }, { "sea", 0, 1 } }, play = function()
	return function(_, k)
		local e = sm(k * 0.9)
		return V.new(330 - 210 * e, 5 + 46 * e * e, 1560 - 420 * e), V.new(-10, 62 + 118 * sm(k * 1.2), 0), 44 - 8 * e
	end
end })
-- 2. La cloche et ses chaînes
shot("cloche", 5, mood(DAWN, { grass = 0, sh = 420, focus = { 0, 200, 0 }, sunD = { 0.75, 0.22, 0.4 }, fog = 0.0008 }), { hand = 0.1, text = { T("line", "Depuis, les morts reprennent leur poste.", 0.9, 4.5, 0.6, 0.5) }, snd = { { "wind", 0, 1 } }, play = function()
	return function(_, k)
		local a = rad(38 + 34 * k)
		return V.new(math.sin(a) * (330 - 60 * k), 196 + 96 * sm(k), math.cos(a) * (330 - 60 * k)), V.new(0, 268 + 26 * k, 0), 50, rad(-4 + 5 * k)
	end
end })
-- 3. L'éveil
shot("eveil", 6, mood(DAWN, { sh = 34, grass = 60, sunD = { 0.35, 0.2, -0.8 }, ray = 1.2 }), { focus = 1, text = { T("line", "Toi, tu te souviens du silence.", 0.8, 3.6, 0.6, 0.5) }, snd = { { "rise", 2.9, 1 }, { "wind", 0, 0.6 } }, play = function()
	local h = hero({ at = G(66, 700), to = G(0, 0), acts = { { 0, "rest" }, { 3, "stop", 0.9 } }, run = { { 4.2, 9, 7 } } })
	return function(t, k)
		local a = rad(158 - 128 * sm(k * 1.02))
		local r = 8.5 + 4.5 * sm(k)
		local p = h.a.pos
		return p + V.new(math.sin(a) * r, 1.8 + 1.8 * sm(k), math.cos(a) * r), p + V.new(0, 2.4 + 1.7 * sm((t - 2.6) / 1.6) + 2.4 * sm((k - 0.6) * 2.5), 0), 40
	end
end })
-- 4. La monture
shot("monture", 5.5, mood(DAWN, { sh = 60, grass = 80, sunD = { -0.75, 0.25, -0.5 } }), { focus = 1, hand = 0.25, snd = { { "gallop", 0, 1 } }, play = function()
	local b0 = V.new(-62, 0, 330)
	local m = add({ look = { fur = R.Color3.fromRGB(92, 116, 132), mane = R.Color3.fromRGB(196, 236, 236), glow = R.Color3.fromHex("5ce8d4"), core = true, saddle = true }, beast = true, scale = 1.36, at = G(-74, 575), to = b0, run = { { 0, 99, 40 } } })
	m.vel = 40
	hero({ at = m.at, to = b0, acts = { { 0, "ride" } }, script = function(o)
		local mt = m.a
		-- même calcul que Controllers/Player
		local seat = mt.rig.joints[mt.skel.index.S]
		o.a.pos = mt.pos
		o.a.height = mt.skel.rootH * mt.scale + ((seat.Position.Y - mt.pos.Y) - mt.skel.rootH * mt.scale) * 0.8 - 1.5
		o.a.yaw = mt.yaw
	end, still = true })
	return function(t, k)
		local f = V.new(-math.sin(m.a.yaw), 0, -math.cos(m.a.yaw))
		local s = V.new(-f.Z, 0, f.X)
		local e = sm(k)
		local p = m.a.pos + f * (18 - 35 * e) - s * (12 - 8 * e)
		return V.new(p.X, Height.at(p.X, p.Z) + 2.8 + 6 * e, p.Z), m.a.pos + V.new(0, 5.4 + 7 * sm(k * 2 - 1), 0) + f * (10 * e), 48 + 8 * e, rad(-3 + 5 * k)
	end
end })
-- 5-7. Trois régions
shot("encre", 3.5, mood(INK, { sh = 60, grass = 70 }), { text = { T("name", "Marais d'Encre", 0.4, 3.4, 0.4, 0.3), T("sub", "Chaque pas y laisse une phrase", 0.7, 3.4, 0.4, 0.3) }, snd = { { "boom", 0, 1 } }, play = function()
	for i = 0, 3 do
		add({ kind = "chantre", at = G(-552 + i * 9, -92 - (i % 2) * 8), to = V.new(-524, 0, 60), run = { { 0, 9, 4 } } })
	end
	return function(_, k)
		return G(-528 - 16 * k, -58 + 4 * k, 2.4 + 1.6 * k), G(-540, -100, 7.5), 48
	end
end })
shot("braise", 3.5, mood(EMB, { sh = 80, grass = 0 }), { text = { T("name", "Friches de Braise", 0.4, 3.4, 0.4, 0.3), T("sub", "La fonte n'a jamais refroidi", 0.7, 3.4, 0.4, 0.3) }, snd = { { "boom", 0, 1 }, { "fire", 0, 1 } }, play = function()
	local b = add({ kind = "braisier", at = G(858, -52), to = V.new(846, 0, 60), run = { { 0, 9, 6 } } })
	add({ kind = "cendreux", at = G(869, -44), to = V.new(856, 0, 60), run = { { 0, 9, 7 } } })
	add({ kind = "cendreux", at = G(846, -42), to = V.new(834, 0, 60), run = { { 0, 9, 7 } } })
	return function(_, k)
		return G(842 + 10 * k, -10 + 6 * k, 2 + 3.5 * k), b.a.pos + V.new(5, 7, 0), 50
	end
end })
shot("givre", 3.5, mood(ICE, { sh = 80, grass = 0 }), { text = { T("name", "Crêtes de Givre", 0.4, 3.4, 0.4, 0.3), T("sub", "Deux hivers, aucun printemps", 0.7, 3.4, 0.4, 0.3) }, snd = { { "boom", 0, 1 }, { "wind", 0, 1.4 } }, play = function()
	local w
	for i = 0, 2 do
		local x = add({ kind = "loupblanc", at = G(-128 + i * 8, -356 - i * 8), to = V.new(-72, 0, -262), run = { { 0, 9, 21 } } })
		w = w or x
	end
	return function(t, k)
		return G(-86 + 3 * k, -306 + 3 * k, 4.4 + 1.5 * k), w.a.pos + V.new(0, 3.4, -5), 48
	end
end })
-- 8. Combat : épée
local P1 = G(-40, 710)
shot("lame", 4.5, mood(DAY, { sh = 34, grass = 60 }), { focus = 1, text = { T("line", "Frappe.", 0.2, 1.7, 0.2, 0.3) }, play = function()
	local n = add({ kind = "noye", at = P1 + V.new(0, 0, -7), to = P1, life = 4 })
	local n2 = add({ kind = "noye", at = P1 + V.new(-9, 0, -11), to = P1, run = { { 0.6, 2.2, 5 } }, life = 1 })
	local h = hero({ at = P1 + V.new(0, 0, 5), to = n.at, foe = { n, n2 }, reach = 8.5, acts = { { 0.15, "sword_run" }, { 0.95, "sword_l2" }, { 1.5, "sword_l3" }, { 2.2, "sword_l4" }, { 3.05, "sk_wave" } } })
	return function(_, k)
		local mid = h.a.pos:Lerp(n.a.pos, 0.45)
		local a = rad(62 + 66 * k)
		local r = 15 - 3 * k
		return mid + V.new(math.sin(a) * r, 5 - 1.4 * k, math.cos(a) * r), mid + V.new(0, 3, 0), 46, rad(2)
	end
end })
-- 9. Esquive, contre
local P2 = G(122, 770)
shot("esquive", 3.5, mood(DAWN, { sh = 34, grass = 60, sunD = { 0.6, 0.24, -0.6 } }), { focus = 1, text = { T("line", "Esquive.", 0.1, 1.5, 0.2, 0.3) }, play = function()
	local l = add({ kind = "loup", scale = 1.25, at = P2 + V.new(0, 0, -14), to = P2, acts = { { 0.05, "q_leap" } }, life = 3 })
	local h
	h = hero({ armor = "veilleur", weapon = "aiguilles", at = P2, to = l.at, reach = 9, dodge = { 0, 1.2 }, acts = { { 0.42, "roll" }, { 1.08, "twin_l3" }, { 1.6, "twin_l4" }, { 2.25, "sk_flurry" } }, run = {} })
	l.foe, h.foe = h, l
	h.after = function(o, t)
		if t > 0.98 and not o.turned then
			o.turned = true
			o.a.yaw = face(o.a.pos, l.a.pos)
		end
	end
	return function(_, k)
		local mid = h.a.pos:Lerp(l.a.pos, 0.4)
		local a = rad(-100 + 60 * k)
		return mid + V.new(math.sin(a) * 13.5, 3.6 + 1 * k, math.cos(a) * 13.5), mid + V.new(0, 2.7, 0), 48, rad(-3 + 4 * k)
	end
end })
-- 10. Parade
local P3 = G(-8, 26)
shot("parade", 3.5, mood(NIGHT, { sh = 34, grass = 0 }), { focus = 1, text = { T("line", "Pare.", 0.1, 1.3, 0.2, 0.3) }, play = function()
	local c = add({ kind = "clochard", at = P3 + V.new(0, 0, -9), to = P3, acts = { { 0, "great_h1", 0.82 } }, life = 9, reach = 13 })
	local h = hero({ at = P3, to = c.at, parry = { 0, 1.6 }, foe = c, reach = 12, acts = { { 0.62, "parry" }, { 1.5, "sword_h1" }, { 2.55, "sk_wave" } } })
	c.foe = h
	return function(t, k)
		local mid = h.a.pos:Lerp(c.a.pos, 0.42)
		local a = rad(58 - 24 * k)
		local r = 15 - 4.5 * sm((t - 0.5) / 0.7)
		return mid + V.new(math.sin(a) * r, 2.2, math.cos(a) * r), mid + V.new(0, 3.9, 0), 46
	end
end })
-- 11-16. Les gardiens
shot("odrane", 3, mood(NIGHT, { sh = 50, grass = 50, top = "#1a1424", hor = "#6a3a48", sunC = "#ff9a88", rimC = "#ff8a78", pc = "#ff9a80" }), { focus = 1, text = boss("Odrane", "Veuve du Phare", 3), snd = { { "boom", 0, 1.2 } }, play = function()
	local p = G(520, 850)
	local b = add({ kind = "odrane", still = true, at = p, yaw = rad(180), acts = { { 0.7, "scythe_l2", 0.8 } } })
	return function(_, k)
		local a = rad(28 - 46 * k)
		return p + V.new(math.sin(a) * (19 - 5 * k), 2 + 2 * k, math.cos(a) * (19 - 5 * k)), b.a.pos + V.new(0, 6.6 + 0.8 * k, 0), 44
	end
end })
shot("vieuxbois", 3, mood(DAWN, { sh = 70, grass = 80, sunD = { -0.4, 0.2, -0.8 }, top = "#24384a", hor = "#8a9a7a", sunC = "#ffe2a0", fog = 0.002, low = 1.2 }), { focus = 1, hand = 0.3, text = boss("Vieux-Bois", "le Cerf Noyé", 3), snd = { { "boom", 0, 1.2 }, { "gallop", 1, 1.2 } }, play = function()
	local p = G(-400, 780)
	local b = add({ kind = "vieuxbois", at = p + V.new(0, 0, -26), yaw = rad(180), acts = { { 0, "q_roar", 1.1 }, { 1.7, "q_charge", 0.9 } } })
	return function(t, k)
		return p + V.new(13 - 4 * k, 4, 6 + 8 * k), b.a.pos + V.new(0, 12 - 3 * k, 0), 50, rad(3)
	end
end })
shot("sepia", 3, mood(INK, { sh = 50, grass = 50 }), { focus = 1, text = boss("Sépia", "Chantre d'Encre", 3), snd = { { "boom", 0, 1.2 } }, play = function()
	local p = G(-900, -40)
	local b = add({ kind = "sepia", still = true, at = p, yaw = rad(172), acts = { { 0.5, "e_cast" }, { 1.9, "sword_l3" } } })
	return function(_, k)
		local a = rad(-34 + 40 * k)
		return p + V.new(math.sin(a) * 15, 3.2 + 3 * k, math.cos(a) * 15), b.a.pos + V.new(0, 7.6, 0), 48 - 5 * k
	end
end })
shot("ignace", 3, mood(EMB, { sh = 60, grass = 0 }), { focus = 1, text = boss("Ignace", "Fondeur Creux", 3), snd = { { "boom", 0, 1.2 }, { "fire", 0, 1 } }, play = function()
	local p = G(910, -50)
	local b = add({ kind = "ignace", still = true, at = p, yaw = rad(188), acts = { { 0.5, "sk_quake", 0.86 } } })
	return function(_, k)
		return p + V.new(-13 + 7 * k, 2.6, 33 - 5 * k), b.a.pos + V.new(0, 9 + b.a.height * 0.5, 0), 50, rad(-3)
	end
end })
shot("halvard", 3, mood(ICE, { sh = 50, grass = 0 }), { focus = 1, text = boss("Halvard", "aux Deux Hivers", 3), snd = { { "boom", 0, 1.2 }, { "wind", 0, 1.4 } }, play = function()
	local p = G(70, -900)
	local b = add({ kind = "halvard", still = true, at = p, yaw = rad(180), acts = { { 0.4, "twin_run", 0.8 }, { 1.4, "twin_l4", 0.8 } } })
	return function(_, k)
		local a = rad(36 - 30 * k)
		return p + V.new(math.sin(a) * 19, 2.6, math.cos(a) * 19), b.a.pos + V.new(0, 5.6, 0), 44
	end
end })
-- 17-22. Rafale
local function duel(name, dur, md, at, kind, foeActs, armor, weapon, acts, cam, off)
	shot(name, dur, md, { focus = 1, play = function()
		local d = off or 11
		local b = add({ kind = kind, at = at + V.new(0, 0, -d), to = at, acts = foeActs, tough = true })
		local h = hero({ armor = armor, weapon = weapon, at = at, to = b.at, acts = acts, foe = b, reach = 15 })
		return function(t, k)
			return cam(h.a.pos:Lerp(b.a.pos, 0.42), t, k)
		end
	end })
end
local function side(a0, a1, r, h, l, f, ro)
	return function(m, _, k)
		local a = rad(a0 + (a1 - a0) * k)
		return m + V.new(math.sin(a) * r, h, math.cos(a) * r), m + V.new(0, l, 0), f, rad(ro or 0)
	end
end
duel("r1", 1, mood(ICE, { sh = 40, grass = 0 }), G(80, -890), "halvard", { { 0, "twin_l3" } }, "givre", "courbelune", { { 0, "curve_l3", 1.1 } }, side(80, 96, 15, 2.4, 4, 46, 4))
duel("r2", 1.5, mood(EMB, { sh = 50, grass = 0 }), G(905, -30), "ignace", { { 0, "hammer_h1", 0.9 } }, "fondeur", "cendrier", { { 0, "sk_quake", 1.5 } }, side(-60, -86, 22, 2.4, 7, 50, -4), 14)
duel("r3", 1, mood(INK, { sh = 40, grass = 40 }), G(-890, -30), "sepia", { { 0, "sword_l2" } }, "chantre", "encre", { { 0, "sk_dash", 1.1 } }, side(110, 84, 15, 2.2, 5, 48, 3))
duel("r4", 1, mood(NIGHT, { sh = 40, grass = 40, top = "#1a1424", hor = "#6a3a48", sunC = "#ff9a88", rimC = "#ff8a78" }), G(525, 860), "odrane", { { 0, "scythe_l1", 0.9 } }, "veilleur", "phare", { { 0, "sk_lance", 1.15 } }, side(-70, -100, 17, 3, 5, 48, -5), 13)
duel("r5", 1.5, mood(DAWN, { sh = 50, grass = 60, top = "#24384a", hor = "#8a9a7a", sunC = "#ffe2a0", fog = 0.002 }), G(-400, 800), "vieuxbois", { { 0, "q_sweep" } }, "battant", "passeur", { { 0, "sk_spin", 1 } }, side(60, 100, 23, 3, 7, 50, 4), 15)
-- 23. Morne
shot("silence", 5.5, mood(NIGHT, { sh = 90, grass = 0 }), { focus = 1, hand = 0.05, fi = 0.5, text = { T("line", "« Chut… Écoute. Elle va sonner. »", 1.6, 4.9, 0.7, 0.4) }, snd = { { "drone", 0, 1 }, { "steps", 0, 1 } }, play = function()
	local c = G(0, 0)
	add({ kind = "morne", at = c + V.new(0, 0, -14), yaw = rad(180) })
	hero({ at = c + V.new(0, 0, 40), to = c, run = { { 0, 9, 6 } } })
	return function(_, k)
		local e = sm(k)
		return c + V.new(-6 + 9 * e, 3 + 7 * e, 58 - 3 * e), c + V.new(0, 9 + 118 * sm(k * 1.5 - 0.4), -14 + 16 * e), 48 + 14 * sm(k * 1.5 - 0.4)
	end
end })
shot("morne", 3, mood(NIGHT, { sh = 40, grass = 0 }), { focus = 1, text = boss("Morne", "Premier Sonneur", 3), snd = { { "boom", 0, 1.5 } }, play = function()
	local c = G(0, 0)
	local b = add({ kind = "morne", at = c, yaw = rad(180), acts = { { 0.3, "e_roar", 1 } } })
	return function(_, k)
		local a = rad(-26 + 34 * k)
		return c + V.new(math.sin(a) * (17 - 4 * k), 2 + 2 * k, math.cos(a) * (17 - 4 * k)), b.a.pos + V.new(0, 8, 0), 46
	end
end })
-- 24. Le choc
shot("choc", 2.5, mood(NIGHT, { sh = 50, grass = 0 }), { focus = 1, play = function()
	local c = G(0, 6)
	local b = add({ kind = "morne", at = c + V.new(0, 0, -13), to = c, acts = { { 0, "great_l2", 0.95 }, { 1.35, "e_leap", 0.86 } }, reach = 16 })
	local h = hero({ armor = "battant", weapon = "morneglas", at = c + V.new(0, 0, 3), to = b.at, parry = { 1.8, 9 }, dodge = { 0, 1.4 }, foe = b, reach = 16, acts = { { 0.25, "backstep" }, { 0.85, "great_l1", 1.1 }, { 2.05, "parry", 0.6 } } })
	b.tough, b.foe = true, h
	h.script = function(o, t)
		if t < 0.25 then
			o.a.pos = G(o.a.pos.X, o.a.pos.Z)
		end
	end
	return function(t, k)
		local m = h.a.pos:Lerp(b.a.pos, 0.4)
		local a = rad(96 - 60 * sm(k * 1.1))
		return m + V.new(math.sin(a) * (21 - 6 * k), 2.6, math.cos(a) * (21 - 6 * k)), m + V.new(0, 5.5 + b.a.height * 0.35, 0), 48, rad(-3)
	end
end, fx = {} })
-- 25. Titre
shot("titre", 7.5, mood(NIGHT, { grass = 0, sh = 420, focus = { 0, 150, 0 }, fog = 0.0007 }), { hand = 0.05, fo = 1.4, text = { T("title", "Glasmorne", 0.5, 7.3, 1, 0.5), T("tag", "Une cloche. Six gardiens. Toi.", 1.7, 7.2, 0.9, 0.5), T("fine", "Modèles et animations du jeu, filmés avec three.js", 2.6, 7.1, 0.8, 0.5) }, fx = { { e = "white", p = { 0, 0, 0 }, t = 0, k = 1, r = 2.6 } }, snd = { { "toll", 0, 1.6 } }, play = function()
	return function(_, k)
		local a = rad(8 - 14 * k)
		local r = 520 + 130 * k
		return V.new(math.sin(a) * r, 128 + 26 * k, math.cos(a) * r), V.new(0, 214, 0), 46
	end
end })
fs.writeFile(process.args[1], serde.encode("json", { fps = FPS, shots = shots }))
local d = 0
for _, s in shots do
	d += s.dur
end
print("durée", d)
