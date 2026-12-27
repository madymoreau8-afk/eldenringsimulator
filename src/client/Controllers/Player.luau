--!strict
--!native
-- Contrôleur du joueur : machine à états, tampon d'actions, frappes, esquive, parade, monture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Clips = require(Shared.Anim.Clips)
local Moves = require(Shared.Combat.Moves)
local Timing = require(Shared.Combat.Timing)
local Formula = require(Shared.Combat.Formula)
local Weapons = require(Shared.Defs.Weapons)
local Skills = require(Shared.Defs.Skills)
local Items = require(Shared.Defs.Items)
local Height = require(Shared.World.Height)
local P = require(Shared.Rig.Palette)
local Core = script.Parent.Parent.Core
local State = require(Core.State)
local Actor = require(Core.Actor)
local Input = require(script.Parent.Input)
local Camera = require(script.Parent.Camera)
local Foes = require(script.Parent.Foes)
local Fx = require(script.Parent.Fx)
local Audio = require(script.Parent.Audio)
local Shots = require(script.Parent.Projectiles)

local C = {}
local V3 = Vector3.new
local actor: Actor.Actor
local mount: Actor.Actor? = nil
local hum: Humanoid
local root: BasePart
local align: AlignOrientation

local mode = "free" -- free | act | dodge | hurt | broken | dead | rest | drink
local modeT, modeEnd = 0, 0
local act: any = nil -- action offensive en cours
local serial = 0
local combo, comboT = 0, 0
local heavyIdx = 0
local stamT, exhausted = 0, false
local buffered: { a: string, t: number }? = nil
local yaw = 0
local dodgeDir, dodgeAt = V3(0, 0, -1), -9
local guardAt, guardUp = -9, -9
local speed = 0
local velDir = V3(0, 0, -1)
local airT, wasAir = 0, false
local stepPhase = 0
local visY: number? = nil
local lockT = 0
local mountYawV = 0
local groundY = 0
local slowT = 0
local iframeUntil = 0

C.actor = nil :: Actor.Actor?

local function angDelta(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end
local function dirOf(y: number): Vector3
	return V3(-math.sin(y), 0, -math.cos(y))
end
local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end
local function weapon(): any
	return Weapons[State.prof.weapon]
end

local function setMode(m: string, dur: number?)
	mode, modeT, modeEnd = m, 0, dur or 1e9
end

local function spend(n: number): boolean
	if State.stam <= 1 then
		State.emit("nostam")
		return false
	end
	State.stam = math.max(0, State.stam - n)
	stamT = os.clock()
	return true
end

-- Direction voulue dans le monde -------------------------------------------------------------------------------
local function wish(): (Vector3, number)
	local m = Input.move()
	if m.Magnitude < 0.05 then
		return Vector3.zero, 0
	end
	local r = CFrame.Angles(0, Camera.yaw, 0)
	local v = r * V3(m.X, 0, -m.Y)
	return v.Unit, math.min(1, m.Magnitude)
end

-- Aide à la visée : cible verrouillée, sinon ennemi proche dans l'axe voulu
local function aim(range: number): any
	if State.lock and State.lock.actor then
		return State.lock
	end
	local w, m = wish()
	local d = if m > 0 then w else dirOf(yaw)
	local best, bs = nil, 1e9
	for _, f in Foes.list do
		if f.actor and not f.dead then
			local to = f.pos - State.pos
			local flat = V3(to.X, 0, to.Z)
			local dist = flat.Magnitude - f.def.r
			if dist < range and dist > -5 then
				local dot = if flat.Magnitude > 0.1 then flat.Unit:Dot(d) else 1
				if dot > 0.15 then
					local s = dist + (1 - dot) * 12
					if s < bs then
						best, bs = f, s
					end
				end
			end
		end
	end
	return best
end

-- Actions offensives -----------------------------------------------------------------------------------------------
local function endAct()
	act = nil
	actor.hold = false
end

local function begin(kind: string, idx: number, extra: any): boolean
	local prof = State.prof
	local w = weapon()
	local name = Moves.clip(prof.weapon, kind, idx, extra)
	if not name then
		return false
	end
	local meta = Clips.list[name]
	local skill = if kind == "skill" then Skills[w.skill] elseif kind == "chant" then Skills[extra] else nil
	if skill and State.vit.fp < skill.fp then
		State.emit("nofp")
		return false
	end
	local cost = if kind == "l" then w.st elseif kind == "h" then w.st * 1.7 elseif kind == "run" or kind == "roll" then w.st * 1.2 elseif kind == "ride" then 10 elseif kind == "toll" or kind == "crit" then 0 else 8
	if cost > 0 and not spend(cost) then
		return false
	end
	serial += 1
	local target = aim(if kind == "l" or kind == "h" then w.reach + 9 else w.reach + 22)
	if skill and skill.proj and not target then
		target = Foes.best(workspace.CurrentCamera, State.pos, 90)
	end
	act = {
		serial = serial, kind = kind, idx = idx, extra = extra, meta = meta, skill = skill, charge = 0, sent = false, hit = {}, target = target, fired = false, aoe = false,
		chargeable = kind == "h", released = kind ~= "h" or not Input.held.heavy, sw = {},
	}
	setMode("act", meta.dur)
	Actor.play(actor, name, 1)
	if target then
		local to = target.pos - State.pos
		act.face = yawOf(to)
	else
		local d, m = wish()
		if m > 0 then
			act.face = yawOf(d)
		end
	end
	if not act.chargeable then
		Net.fire("act", serial, kind, idx, 0, extra)
		act.sent = true
	end
	if kind == "toll" then
		iframeUntil = os.clock() + 1.1
		Fx.burst("cast", Actor.chest(actor), 3)
		Audio.play("cast")
	elseif skill then
		Audio.play("cast", nil, 0.7)
		Fx.burst("cast", Actor.tip(actor))
	elseif kind == "crit" then
		iframeUntil = os.clock() + 0.9
		Camera.kick(10)
	end
	return true
end

local function light()
	if State.mounted then
		return begin("ride", 1)
	end
	-- exécution d'un ennemi brisé
	for _, f in Foes.list do
		if f.actor and not f.dead and f.broken > os.clock() + 0.15 then
			local to = f.pos - State.pos
			if V3(to.X, 0, to.Z).Magnitude < f.def.r + 9.5 and math.abs(to.Y + 3) < 9 then
				yaw = yawOf(to)
				if begin("crit", 1, f.id) then
					act.target = f
					return true
				end
			end
		end
	end
	local now = os.clock()
	if now - dodgeAt < Config.DODGE_TIME + 0.22 then
		return begin("roll", 1)
	end
	if State.sprinting or airT > 0.12 then
		return begin("run", 1)
	end
	combo = if now < comboT then combo % 4 + 1 else 1
	return begin("l", combo)
end

local function heavy()
	if State.mounted then
		return begin("ride", 1)
	end
	heavyIdx = if os.clock() < comboT and heavyIdx == 1 then 2 else 1
	return begin("h", heavyIdx)
end

-- Impact confirmé localement : retour immédiat, le serveur suit
local function impact(f: any, h: number, mv: number, stag: number, dir: Vector3)
	local a = f.actor
	local chest = Actor.chest(a)
	local at = chest + (State.pos - chest).Unit * math.min(f.def.r, 2)
	local heavyHit = mv >= 1.35 or stag >= 2
	Actor.hitFlash(a, P.white, if heavyHit then 0.95 else 0.7)
	a.shake = 1
	a.stop = if heavyHit then 0.11 else 0.06
	actor.stop = if heavyHit then 0.1 else 0.05
	Fx.burst("spark", at, if heavyHit then 1.6 else 1, dir)
	Fx.burst("blood", at, if heavyHit then 1.4 else 0.8, dir)
	Fx.light(at, Color3.fromRGB(255, 214, 160), 14, 2.6, 0.14)
	Fx.shake(if heavyHit then 0.34 else 0.16)
	Camera.kick(if heavyHit then 4 else 1.6)
	Audio.play(if heavyHit then "hitH" else "hit", at)
	Audio.combat(0.7)
	State.emit("combo")
	local _ = h
end

local function strikes()
	local a = act
	local meta = a.meta
	local ct = actor.actT
	local w = weapon()
	local reach = w.reach
	local origin = State.pos - V3(0, 3, 0)
	for i, h in meta.hits do
		if ct >= h.t0 - 0.02 and ct <= h.t1 + 0.04 then
			if not a.sw[i] then
				a.sw[i] = true
				Audio.play(if h.mv >= 1.4 then "swingH" else "swing", State.pos)
				if h.ring then
					local r = Moves.ring(a.kind, reach)
					if a.kind == "toll" then
						Fx.slam(origin, 34, P.teal)
						Fx.burst("bell", State.pos, 2)
						Fx.shake(0.9)
						Audio.play("toll")
					else
						Fx.slam(origin, r, if w.status and w.status.kind == "burn" then P.ember else P.bronze)
					end
				end
			end
			local ids = {}
			local range = if h.ring then Moves.ring(a.kind, reach) else reach * h.rm + 0.8
			if State.mounted then
				range += 4
			end
			for id, f in Foes.list do
				if f.actor and not f.dead and not a.hit[i * 100000 + id] then
					local to = f.pos - origin
					local flat = V3(to.X, 0, to.Z).Magnitude
					if flat < range + f.def.r and to.Y < 8 and to.Y > -8 - f.def.h then
						local off = if flat < f.def.r + 1.2 then 0 else math.abs(angDelta(yaw + math.rad(h.at or 0), yawOf(to)))
						if off < math.rad(h.arc / 2) + f.def.r / math.max(flat, 1) then
							a.hit[i * 100000 + id] = true
							table.insert(ids, id)
							impact(f, i, h.mv * (1 + a.charge * 0.6), h.stag or 1, to.Unit)
							if a.kind == "crit" then
								Fx.burst("crit", Actor.chest(f.actor), 1.4)
								Fx.shake(0.6)
								Camera.kick(9)
								Audio.play("crit")
								slowT = 0.22
							end
						end
					end
				end
			end
			if #ids > 0 then
				Net.fire("hit", a.serial, i, ids)
			end
		end
	end
	local s = a.skill
	if s and s.proj and not a.fired and ct >= s.proj.at then
		a.fired = true
		local pr = s.proj
		local from = if pr.kind == "wave" then State.pos + dirOf(yaw) * 5 else Actor.tip(actor) + V3(0, 0.3, 0)
		local t = a.target
		local base = if t and t.actor and not t.dead then (t.pos + V3(0, t.def.h * 0.45, 0) - from) else (if pr.kind == "wave" then dirOf(yaw) else workspace.CurrentCamera.CFrame.LookVector + V3(0, 0.12, 0))
		if pr.kind == "wave" then
			base = V3(base.X, 0, base.Z)
		end
		if base.Magnitude < 0.5 then
			base = dirOf(yaw)
		end
		Audio.play("note")
		Fx.shake(0.12)
		for i = 1, pr.n do
			local sp = if pr.n > 1 then math.rad(pr.spread) * ((i - 1) / (pr.n - 1) - 0.5) else 0
			Shots.fire({
				kind = pr.kind, pos = from, dir = CFrame.Angles(0, sp, 0) * base.Unit + V3(0, if pr.homing and pr.n > 1 then 0.25 else 0, 0), speed = pr.speed, life = pr.life, r = pr.r, homing = pr.homing, target = t,
				owner = "me", id = 100 + i, pierce = pr.pierce,
				onHit = function(f, id)
					Net.fire("hit", a.serial, id, { f.id })
					impact(f, id, pr.dmg, 1, (f.pos - State.pos).Unit)
				end,
			})
		end
	end
	if s and s.aoe and not a.aoe and ct >= s.aoe.at then
		a.aoe = true
		Fx.slam(origin, s.aoe.r, P.bronze)
		Audio.play("bell")
		local ids = {}
		for id, f in Foes.list do
			if f.actor and not f.dead and V3(f.pos.X - origin.X, 0, f.pos.Z - origin.Z).Magnitude < s.aoe.r + f.def.r then
				table.insert(ids, id)
				impact(f, 200, s.aoe.dmg, 2.6, (f.pos - origin).Unit)
			end
		end
		if #ids > 0 then
			Net.fire("hit", a.serial, 200, ids)
		end
	end
end

-- Défense -------------------------------------------------------------------------------------------------------------
local function interrupt()
	endAct()
	combo = 0
end

local function hurtAnim(big: boolean, from: Vector3)
	interrupt()
	local to = from - State.pos
	if big then
		if V3(to.X, 0, to.Z).Magnitude > 0.2 then
			yaw = yawOf(to)
		end
		setMode("hurt", 1.12)
		Actor.play(actor, "knock", 1.25)
		iframeUntil = os.clock() + 1.35
	else
		setMode("hurt", 0.36)
		Actor.play(actor, "hurt")
	end
end

Foes.onStrike = function(f, atk, _, info): string
	if mode == "dead" or State.resting then
		return "none"
	end
	local now = os.clock()
	local mods = State.mods
	if now < iframeUntil then
		if now - dodgeAt < Config.DODGE_PERFECT and State.lastPerfect ~= atk then
			State.lastPerfect = atk
			Fx.burst("perfect", State.pos)
			Fx.light(State.pos, P.teal, 24, 4, 0.4)
			Audio.play("perfect")
			Camera.kick(7)
			slowT = 0.3
			State.stam = math.min(State.vit.maxStam, State.stam + 22)
			State.emit("perfect", "dodge")
			return "perfect"
		end
		return "dodge"
	end
	local to = info.from - State.pos
	local facing = math.abs(angDelta(yaw, yawOf(to))) < 1.5
	local w = weapon()
	if Input.held.guard and mode == "free" and facing and not State.mounted then
		if now - guardAt < Config.PARRY_WINDOW and not atk.a.noparry and not info.ranged then
			Fx.burst("parry", State.pos + dirOf(yaw) * 2 + V3(0, 0.8, 0))
			Fx.light(State.pos, P.teal, 30, 6, 0.35)
			Fx.shake(0.4)
			Camera.kick(8)
			Audio.play("parry")
			Actor.play(actor, "parry")
			slowT = 0.24
			State.stam = math.min(State.vit.maxStam, State.stam + 30)
			State.emit("perfect", "parry")
			return "parry"
		end
		local cost = (9 + f.def.dmg * info.mv * 0.16) * (1.35 - w.guard)
		State.stam -= cost
		stamT = now
		if State.stam <= 0 then
			State.stam = 0
			interrupt()
			setMode("broken", Config.GUARD_BREAK)
			Actor.play(actor, "broken", 2.4 / Config.GUARD_BREAK)
			Fx.burst("parry", State.pos, 0.8)
			Fx.shake(0.5)
			Audio.play("brk")
			State.emit("guardbreak")
			return "break"
		end
		Actor.play(actor, "blocked", 1, nil, true)
		Fx.burst("spark", State.pos + dirOf(yaw) * 2 + V3(0, 1, 0), 0.9)
		Fx.shake(0.2)
		Audio.play("block")
		return "block"
	end
	local big = info.mv >= 1.45 or (info.stag or 1) >= 2 or f.def.scale > 1.9
	-- hyper-armure : les frappes chargées et lourdes encaissent un coup léger
	local armored = mode == "act" and act and (act.kind == "h" or act.kind == "skill") and not big
	if State.mounted then
		C.setMounted(false)
		big = true
	end
	if not armored then
		hurtAnim(big, info.from)
	end
	actor.stop = 0.07
	Actor.hitFlash(actor, P.coral, 0.9)
	Fx.burst("blood", State.pos + V3(0, 0.6, 0), 1.2, -to)
	Fx.shake(if big then 0.75 else 0.45)
	Audio.play("hurt")
	State.emit("struck", big)
	local _ = mods
	return "hit"
end

local function dodge(): boolean
	if State.mounted then
		return false
	end
	if not spend(Config.DODGE_COST) then
		return false
	end
	local d, m = wish()
	interrupt()
	dodgeAt = os.clock()
	iframeUntil = math.max(iframeUntil, dodgeAt + Config.DODGE_IFRAMES + (State.mods.iframe or 0))
	if m > 0 then
		dodgeDir = d
		yaw = yawOf(d)
		Actor.play(actor, "roll")
		setMode("dodge", 0.44)
		Net.fire("emote", "roll")
	else
		dodgeDir = -dirOf(yaw)
		Actor.play(actor, "backstep")
		setMode("dodge", 0.34)
		Net.fire("emote", "backstep")
	end
	Audio.play("dodge")
	Fx.burst("dust", State.pos - V3(0, 2.8, 0), 0.7, V3(0, 1, 0))
	return true
end

local function jump()
	if hum.FloorMaterial ~= Enum.Material.Air and (State.mounted or spend(6)) then
		hum.JumpHeight = if State.mounted then Config.MOUNT_JUMP_H else Config.JUMP_H
		hum.Jump = true
		Audio.play("jump")
	end
end

function C.setMounted(v: boolean)
	if State.mounted == v then
		return
	end
	State.mounted = v
	Net.fire("mount", v)
	if v then
		mount = Actor.new({ look = { fur = Color3.fromRGB(92, 116, 132), mane = Color3.fromRGB(196, 236, 236), glow = P.teal, core = true, saddle = true }, beast = true, scale = 1.36, name = "Brume", parent = workspace });
		(mount :: any).yaw = yaw
		speed = 0
		Actor.play(actor, "ride", 1)
		Fx.burst("death", State.pos, 1.2)
		Audio.play("bell", nil, 0.6, 2)
	else
		if mount then
			Fx.burst("death", State.pos, 1)
			Actor.destroy(mount)
			mount = nil
		end
		if actor.act == "ride" or actor.act == "rideslash" then
			Actor.stop(actor, 0.2)
		end
	end
	State.emit("mounted", v)
end

function C.rest(on: boolean)
	State.resting = on
	if on then
		interrupt()
		setMode("rest")
		Actor.play(actor, "rest")
		Net.fire("emote", "rest")
	else
		setMode("free")
		Actor.stop(actor, 0.35)
		Net.fire("emote", "unrest")
	end
end

-- Annulation : peut-on déclencher une nouvelle action maintenant ? -------------------------------------------------------
local function canAct(forDodge: boolean): boolean
	if mode == "free" then
		return true
	elseif mode == "act" then
		local m = act.meta
		local ct = actor.actT
		if forDodge then
			-- esquive possible tôt dans l'armement ou dès la fin de la frappe
			local first = m.hits[1]
			return ct >= m.cancel * 0.82 or (first ~= nil and ct < first.t0 * 0.45)
		end
		return ct >= m.cancel
	elseif mode == "dodge" then
		return modeT >= modeEnd - (if forDodge then 0 else 0.1)
	end
	return false
end

local function tryAction(a: string): boolean
	if a == "dodge" then
		return canAct(true) and dodge()
	end
	if not canAct(false) then
		return false
	end
	if a == "light" then
		return light()
	elseif a == "heavy" then
		return heavy()
	elseif a == "skill" and not State.mounted then
		return begin("skill", 1)
	elseif a == "chant" and not State.mounted then
		return begin("chant", 1, State.prof.chant)
	elseif a == "toll" and not State.mounted then
		if State.vit.res >= Config.RES_MAX then
			return begin("toll", 1)
		end
		State.emit("nores")
		return true
	elseif a == "drink" then
		if State.vit.flasks <= 0 or State.vit.hp >= State.vit.maxHp then
			State.emit("noflask")
			return true
		end
		if State.mounted then
			Net.fire("drink")
			Audio.play("drink")
			return true
		end
		interrupt()
		setMode("drink", 0.86)
		Actor.play(actor, "drink", 1, nil, true)
		Net.fire("drink")
		Net.fire("emote", "drink")
		Audio.play("drink")
		return true
	end
	return false
end

local BUFFER = { light = true, heavy = true, dodge = true, skill = true, chant = true, toll = true, drink = true }
function C.press(a: string)
	if not State.ready or State.menu or mode == "dead" or State.resting then
		return
	end
	if BUFFER[a] then
		if not tryAction(a) then
			buffered = { a = a, t = os.clock() }
		else
			buffered = nil
		end
	elseif a == "guard" then
		local now = os.clock()
		-- marteler la garde ne donne pas de parade gratuite
		if now - guardUp > 0.32 then
			guardAt = now
		end
		Net.fire("emote", "guard")
	elseif a == "jump" then
		if mode == "free" or canAct(false) then
			jump()
		end
	elseif a == "mount" then
		if State.mounted or (mode == "free" and airT < 0.2) then
			C.setMounted(not State.mounted)
		end
	elseif a == "lock" then
		if State.lock then
			State.lock = nil
		else
			State.lock = Foes.best(workspace.CurrentCamera, State.pos, 80)
			if State.lock then
				Audio.play("ui")
			else
				Camera.yaw = yaw
			end
		end
	elseif a == "swapWeapon" then
		if mode == "free" and State.prof.alt ~= State.prof.weapon then
			Net.fire("equip", "weapon", State.prof.alt)
			Audio.play("ui")
		end
	elseif a == "swapChant" then
		local owned = {}
		for _, id in { "c_note", "c_onde", "c_seve", "c_nuee", "c_fervor" } do
			if State.prof.chants[id] then
				table.insert(owned, id)
			end
		end
		local i = table.find(owned, State.prof.chant) or 0
		Net.fire("equip", "chant", owned[i % #owned + 1])
		Audio.play("ui")
	end
end
function C.release(a: string)
	if a == "guard" then
		guardUp = os.clock()
		Net.fire("emote", "unguard")
	elseif a == "heavy" and act then
		act.released = true
	end
end

-- Personnage ---------------------------------------------------------------------------------------------------------------
function C.attach(char: Model)
	root = char:WaitForChild("HumanoidRootPart") :: BasePart
	hum = char:WaitForChild("Humanoid") :: Humanoid
	for _, s in { "FallingDown", "Ragdoll", "Swimming", "Climbing", "Seated", "Physics", "Flying", "GettingUp", "PlatformStanding" } do
		hum:SetStateEnabled((Enum.HumanoidStateType :: any)[s], false)
	end
	hum.AutoRotate = false
	local at = Instance.new("Attachment")
	at.Parent = root
	align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = at
	align.MaxTorque = 1e7
	align.Responsiveness = 120
	align.Parent = root
	State.pos = root.CFrame.Position
	groundY = State.pos.Y - 3
	Camera.snap(yaw)
end

function C.refresh()
	local p = State.prof
	State.mods = Formula.mods(p)
	local w = Weapons[p.weapon]
	if actor then
		Actor.destroy(actor)
	end
	actor = Actor.new({ look = Items.armors[p.armor].look, weapon = p.weapon, stance = w.cls, name = "Hero", parent = workspace })
	actor.pos, actor.yaw = State.pos - V3(0, 3, 0), yaw
	C.actor = actor
	if State.mounted then
		Actor.play(actor, "ride", 1)
	elseif State.resting then
		Actor.play(actor, "rest")
	end
end

function C.die()
	interrupt()
	if State.mounted then
		C.setMounted(false)
	end
	State.dead = true
	State.lock = nil
	setMode("dead")
	Actor.play(actor, "death")
	Audio.play("die")
	Audio.play("toll", nil, 0.8, 0.8)
	Camera.kick(12)
	task.delay(1.6, function()
		if State.dead then
			Fx.burst("death", State.pos, 1.6)
			actor.alphaTo = 0
		end
	end)
end
function C.revive()
	State.dead = false
	setMode("free")
	State.stam = State.vit.maxStam
	Actor.stop(actor, 0.01)
	actor.alphaTo = 1
	iframeUntil = os.clock() + 3
	Fx.burst("heal", State.pos)
end
function C.teleport(cf: CFrame)
	if root then
		root.CFrame = cf
		root.AssemblyLinearVelocity = Vector3.zero
		State.pos = cf.Position
		groundY = cf.Position.Y - 3
		visY = nil
		yaw = 0
		Camera.snap(0)
	end
	State.mounted = State.mounted and false
	if mount then
		Actor.destroy(mount)
		mount = nil
		Actor.stop(actor, 0.05)
	end
end

local MOVE_IN_ACT = { drink = true }

function C.update(dt: number)
	if not State.ready or not root or not root.Parent then
		return
	end
	local now = os.clock()
	modeT += dt
	local prof = State.prof
	local vit = State.vit

	-- ralenti cinématique : ne touche que les animations locales, jamais la physique
	if slowT > 0 then
		slowT -= dt
	end
	local adt = if slowT > 0 then dt * 0.35 else dt

	if mode ~= "dead" and vit.hp <= 0 and State.dead then
		setMode("dead")
	end
	if modeT >= modeEnd then
		if mode == "act" then
			comboT = now + 0.4
			endAct()
		end
		if mode ~= "dead" and mode ~= "rest" then
			setMode("free")
		end
	end

	-- tampon : une pression anticipée part dès que possible
	local b = buffered
	if b then
		if now - b.t > 0.42 then
			buffered = nil
		elseif tryAction(b.a) then
			buffered = nil
		end
	end

	local floor = hum.FloorMaterial ~= Enum.Material.Air
	if floor then
		if wasAir and airT > 0.3 then
			Audio.play("land", State.pos, math.min(1.6, airT * 1.4))
			Fx.burst("dust", State.pos - V3(0, 2.8, 0), airT * 1.6, V3(0, 1, 0))
			if airT > 0.8 then
				Fx.shake(0.2)
			end
		end
		airT = 0
	else
		airT += dt
	end
	wasAir = not floor

	-- déplacement ------------------------------------------------------------------------------------------
	local w, mag = wish()
	local guarding = Input.held.guard and mode == "free" and not State.mounted
	local tgt, face = 0, yaw
	local dir = velDir
	local sprint = false
	local slowed = if (vit.buffs.chill or 0) > workspace:GetServerTimeNow() then 0.78 else 1
	if mode == "free" or (mode == "drink" and MOVE_IN_ACT[mode]) then
		if mag > 0 then
			dir = w
			local base
			if State.mounted then
				sprint = Input.held.sprint or State.autoSprint
				base = if sprint then Config.MOUNT_SPRINT else Config.MOUNT
			elseif guarding or mode == "drink" then
				base = Config.GUARD_WALK
			else
				sprint = (Input.held.sprint or State.autoSprint) and State.stam > 1 and not exhausted and mag > 0.5
				base = if sprint then Config.SPRINT else Config.WALK
			end
			tgt = base * mag * slowed
			if State.lock and not sprint and not State.mounted then
				face = yawOf(State.lock.pos - State.pos)
			else
				face = yawOf(w)
			end
		elseif State.lock and not State.mounted then
			face = yawOf(State.lock.pos - State.pos)
		elseif guarding then
			face = Camera.yaw
		end
	elseif mode == "act" then
		local a = act
		local ct = actor.actT
		-- charge maintenue : la pose se fige juste avant la frappe
		if a.chargeable then
			local t0 = a.meta.hits[1].t0 - 0.05
			if not a.released and ct >= t0 - 0.02 then
				actor.hold = true
				a.charge = math.min(1, a.charge + dt / 0.85)
				modeT = 0
				modeEnd = a.meta.dur - ct
				if a.charge >= 1 and not a.full then
					a.full = true
					Fx.burst("glint", Actor.tip(actor), 1)
					Audio.play("glint")
				end
				if math.random() < 0.3 then
					Fx.burst("cast", Actor.tip(actor), 0.2)
				end
				if a.charge >= 1 and actor.actT > 0 and now - (a.fullAt or now) > 0.9 then
					a.released = true
				end
				a.fullAt = if a.full then (a.fullAt or now) else nil
			end
			if a.released and not a.sent and ct >= t0 - 0.1 then
				a.sent = true
				actor.hold = false
				Net.fire("act", a.serial, "h", a.idx, a.charge)
			end
		end
		tgt = Timing.moveSpeed(a.meta.moves, ct)
		dir = dirOf(yaw)
		if a.kind == "ride" then
			tgt = speed
			dir = velDir
			if mag > 0 then
				dir = velDir:Lerp(w, math.min(1, dt * 4)).Unit
			end
		end
		-- suit la cible pendant l'armement
		local t = a.target
		local first = a.meta.hits[1]
		if t and t.actor and not t.dead and (not first or ct < first.t0) then
			a.face = yawOf(t.pos - State.pos)
			-- l'élan s'arrête au contact
			local gap = V3(t.pos.X - State.pos.X, 0, t.pos.Z - State.pos.Z).Magnitude - t.def.r - 2.6
			if gap < 0.4 and a.kind ~= "skill" then
				tgt = math.min(tgt, 0)
			end
		elseif mag > 0 and (not first or ct < first.t0 * 0.8) then
			a.face = yawOf(w)
		end
		if a.face and a.kind ~= "ride" then
			face = a.face
		elseif a.kind == "ride" then
			face = yawOf(dir)
		end
		strikes()
		if act and actor.actT >= a.meta.cancel then
			comboT = now + 0.42
			-- on peut marcher dès que la frappe est finie
			if mag > 0 and not buffered then
				endAct()
				setMode("free")
				if State.mounted then
					Actor.play(actor, "ride", 1)
				else
					Actor.stop(actor, 0.18)
				end
			end
		end
	elseif mode == "dodge" then
		local k = modeT / Config.DODGE_TIME
		tgt = Config.DODGE_DIST / Config.DODGE_TIME * 1.55 * math.max(0, 1 - k) ^ 0.8 * (if actor.act == "backstep" then 0.8 else 1)
		dir = dodgeDir
		face = yaw
	elseif mode == "hurt" then
		if actor.act == "knock" then
			tgt = Timing.moveSpeed(actor.meta and actor.meta.moves or {}, actor.actT)
			dir = dirOf(yaw)
		end
	end

	-- accélération : nerveuse à pied, ample en selle
	if State.mounted then
		speed += (tgt - speed) * (1 - math.exp(-dt * (if tgt > speed then 1.7 else 2.6)))
		if mag > 0 then
			local cur = yawOf(velDir)
			local turn = math.clamp(angDelta(cur, yawOf(dir)), -dt * (4.6 - speed * 0.035), dt * (4.6 - speed * 0.035))
			mountYawV += (turn / math.max(dt, 1e-3) - mountYawV) * math.min(1, dt * 6)
			velDir = dirOf(cur + turn)
		else
			mountYawV *= 0.92
		end
		face = yawOf(velDir)
	else
		local rate = if mode == "free" then (if tgt > speed then 13 else 16) else 40
		speed += (tgt - speed) * (1 - math.exp(-dt * rate))
		velDir = if mode == "free" and speed > 1 and mag > 0 then (velDir:Lerp(dir, 1 - math.exp(-dt * 16))) else dir
		if velDir.Magnitude < 0.05 then
			velDir = dir
		end
	end

	-- on ne traverse pas les ennemis
	local mv = velDir.Unit * speed
	if mode ~= "dodge" then
		for _, f in Foes.list do
			if f.actor and not f.dead then
				local to = V3(State.pos.X - f.pos.X, 0, State.pos.Z - f.pos.Z)
				local d = to.Magnitude
				local r = f.def.r + 1.5
				if d < r and d > 0.05 and math.abs(State.pos.Y - f.pos.Y) < f.def.h + 3 then
					local n = to / d
					local into = -mv:Dot(n)
					if into > 0 then
						mv += n * into
					end
					mv += n * (r - d) * 9
				end
			end
		end
	end
	local v = mv.Magnitude
	hum.WalkSpeed = v
	hum:Move(if v > 0.05 then mv / v else Vector3.zero, false)

	State.sprinting = sprint and speed > 18
	if State.sprinting and not State.mounted then
		State.stam = math.max(0, State.stam - Config.SPRINT_COST * dt)
		stamT = now
		if State.stam <= 0.5 then
			exhausted = true
		end
	end
	if now - stamT > Config.STAM_DELAY or guarding then
		State.stam = math.min(vit.maxStam, State.stam + Config.STAM_REGEN * dt * (if guarding then 0.35 else 1))
	end
	if exhausted and State.stam > vit.maxStam * 0.25 then
		exhausted = false
	end

	-- orientation
	local rateY = if State.mounted then 14 elseif mode == "act" then 22 else 15
	yaw += angDelta(yaw, face) * (1 - math.exp(-dt * rateY))
	align.CFrame = CFrame.Angles(0, yaw, 0)
	State.yaw = yaw
	State.pos = root.CFrame.Position
	-- filet de sécurité : terrain pas encore diffusé, ou coin de géométrie traversé
	local under = Height.at(State.pos.X, State.pos.Z)
	if State.pos.Y < under - 5 then
		State.pos = V3(State.pos.X, under + 3.5, State.pos.Z)
		root.CFrame = CFrame.new(State.pos)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	State.speed = speed
	State.air = airT
	State.mode = mode

	-- visuel ----------------------------------------------------------------------------------------------------
	local feet = State.pos.Y - 3
	-- lissage vertical (marches, voxels) sauf en l'air
	if not visY or math.abs((visY :: number) - feet) > 6 then
		visY = feet
	end
	visY = (visY :: number) + (feet - (visY :: number)) * (if floor then 1 - math.exp(-dt * 22) else 1)
	groundY += (feet - groundY) * math.min(1, dt * 10)
	local base = V3(State.pos.X, visY :: number, State.pos.Z)
	actor.guardOn = guarding
	local va = angDelta(yaw, yawOf(velDir))
	actor.fwd, actor.side = math.cos(va), -math.sin(va)
	local lean = math.clamp(angDelta(actor.yaw, yaw) / math.max(dt, 1e-3) * 0.02, -0.22, 0.22) * math.min(1, speed / 20)
	actor.lean += (lean - actor.lean) * math.min(1, dt * 9)
	actor.yaw = yaw
	actor.air = math.min(1, math.max(0, airT - 0.06) * 6)
	local mt = mount
	if mt then
		mt.pos, mt.yaw = base, yaw
		mt.speed, mt.fwd, mt.side, mt.air = speed, 1, 0, actor.air
		mt.lean += (math.clamp(mountYawV * 0.12, -0.3, 0.3) - mt.lean) * math.min(1, dt * 6)
		-- tangage sur la pente
		local ahead = base + dirOf(yaw) * 5
		local slope = if floor then math.atan2(Height.at(ahead.X, ahead.Z) - Height.at(base.X, base.Z), 5) else root.AssemblyLinearVelocity.Y * 0.008
		mt.pitch += (math.clamp(slope, -0.7, 0.7) - mt.pitch) * math.min(1, dt * 7)
		Actor.update(mt, adt)
		local seat = mt.rig.joints[mt.skel.index.S]
		local bob = (seat.Position.Y - base.Y) - mt.skel.rootH * mt.scale
		actor.pos = base
		actor.height = mt.skel.rootH * mt.scale + bob * 0.8 - 1.5
		actor.lean, actor.pitch = mt.lean, mt.pitch * 0.6
		actor.speed = 0
		if not actor.act then
			Actor.play(actor, "ride", 1)
		end
	else
		actor.pos, actor.height = base, 0
		actor.pitch *= 0.8
		actor.speed = if mode == "dodge" or mode == "hurt" then 0 else speed
	end
	Actor.update(actor, adt)

	-- bruits de pas calés sur la foulée
	if floor and speed > 3 and (mode == "free" or mode == "drink") then
		local ph = (if mt then mt.phase else actor.phase)
		local half = math.floor(ph / math.pi)
		if half ~= stepPhase then
			stepPhase = half
			local wet = State.pos.Y < 3.4
			Audio.play(if wet then "splash" else "step", State.pos, (if wet then 0.25 else 1) * (if State.mounted then 2 elseif sprint then 1.5 else 1))
			if State.sprinting or State.mounted then
				Fx.burst("dust", base + V3(0, 0.2, 0), if State.mounted then 0.9 else 0.4, V3(0, 1, 0))
			end
		end
	end

	-- verrouillage : lâche si trop loin ; molette/stick pour changer
	local l = State.lock
	if l then
		lockT = lockT + dt
		if l.dead or not l.actor or (l.pos - State.pos).Magnitude > 110 then
			State.lock = nil
		elseif math.abs(Input.look.X) > 0.11 and lockT > 0.4 then
			local n = Foes.best(workspace.CurrentCamera, State.pos, 70, Input.look.X)
			if n then
				State.lock = n
				lockT = 0
				Audio.play("ui")
			end
		end
	end
	local _ = prof
end

function C.init()
	State.on("press", C.press)
	State.on("release", C.release)
	State.on("relock", function()
		-- enchaîne automatiquement sur l'ennemi suivant
		task.delay(0.25, function()
			if not State.lock and not State.dead then
				State.lock = Foes.best(workspace.CurrentCamera, State.pos, 42)
			end
		end)
	end)
	Net.on("tp", C.teleport)
	Net.on("healed", function()
		Fx.burst("heal", State.pos)
		Audio.play("heal")
	end)
	Net.on("broke", function(id)
		local f = Foes.list[id]
		if f then
			State.emit("canexec", f)
		end
	end)
end

return C
