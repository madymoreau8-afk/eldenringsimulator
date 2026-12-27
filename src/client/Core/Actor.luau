--!strict
--!native
-- Marionnette animée : locomotion procédurale + action + garde, fondus instantanés, arrêt sur impact.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Rig = require(Shared.Rig.Rig)
local Models = require(Shared.Rig.Models)
local Skeleton = require(Shared.Anim.Skeleton)
local Loco = require(Shared.Anim.Locomotion)
local Clips = require(Shared.Anim.Clips)
local Clip = require(Shared.Anim.Clip)
local Timing = require(Shared.Combat.Timing)

export type Actor = {
	rig: Rig.Rig, skel: any, scale: number, stance: string, beast: boolean, bug: boolean,
	pose: { number }, from: { number }, blend: number, blendT: number,
	pos: Vector3, yaw: number, lean: number, pitch: number, height: number,
	speed: number, fwd: number, side: number, phase: number, t: number, air: number, guard: number, guardOn: boolean,
	act: string?, meta: Clips.Meta?, actT: number, rate: number, timed: any, hold: boolean, keepLoco: boolean,
	stop: number, shake: number, flash: number, flashC: Color3, twoRest: boolean, alpha: number, alphaTo: number, seat: number,
}

local Actor = {}
local PI, TAU = math.pi, math.pi * 2
local TWO = { great = true, scythe = true, spear = true, hammer = true, staff = true }

function Actor.new(o: { look: any, beast: boolean?, scale: number?, weapon: string?, stance: string?, name: string?, parent: Instance? }): Actor
	local skel = if o.beast then Skeleton.beast else Skeleton.biped
	local scale = o.scale or 1
	local rig = Rig.new(if o.beast then Models.beast(o.look) else Models.humanoid(o.look), skel, scale, o.name or "Actor", o.look)
	if o.weapon then
		Rig.setWeapon(rig, o.weapon)
	end
	rig.model.Parent = o.parent or workspace
	local stance = o.stance or "none"
	return {
		rig = rig, skel = skel, scale = scale, stance = stance, beast = o.beast == true, bug = o.look.kind == "bug",
		pose = Skeleton.newPose(skel), from = Skeleton.newPose(skel), blend = 0, blendT = 0,
		pos = Vector3.zero, yaw = 0, lean = 0, pitch = 0, height = 0,
		speed = 0, fwd = 1, side = 0, phase = math.random() * 6, t = math.random() * 20, air = 0, guard = 0, guardOn = false,
		act = nil, meta = nil, actT = 0, rate = 1, timed = nil, hold = false, keepLoco = false,
		stop = 0, shake = 0, flash = 0, flashC = Color3.new(1, 1, 1), twoRest = TWO[stance] == true, alpha = 1, alphaTo = 1, seat = 0,
	}
end

function Actor.weapon(a: Actor, id: string, stance: string)
	Rig.setWeapon(a.rig, id)
	a.stance = stance
	a.twoRest = TWO[stance] == true
end

local function snapshot(a: Actor, fade: number)
	table.move(a.pose, 1, #a.pose, 1, a.from)
	a.blend, a.blendT = fade, 0
end

-- timed : attaque ennemie étirée (télégraphe) ; rate : vitesse simple.
function Actor.play(a: Actor, name: string, rate: number?, timed: any, keepLoco: boolean?)
	local m = Clips.list[name]
	if not m then
		return
	end
	snapshot(a, m.fade * (if timed then 1.6 else 1))
	a.act, a.meta, a.actT, a.rate, a.timed = name, m, 0, rate or 1, timed
	a.hold = false
	a.keepLoco = keepLoco == true
end

function Actor.stop(a: Actor, fade: number?)
	if a.act then
		snapshot(a, fade or 0.16)
		a.act, a.meta, a.timed = nil, nil, nil
		Rig.setTrail(a.rig, false)
	end
end

-- Temps courant dans le clip (et non en secondes réelles).
function Actor.clipTime(a: Actor): number
	if a.timed then
		return Timing.toClip(a.timed, a.actT)
	end
	return a.actT
end

function Actor.hitFlash(a: Actor, c: Color3, k: number?)
	a.flash, a.flashC = k or 0.75, c
end

function Actor.update(a: Actor, dt: number, camera: Vector3?)
	if a.stop > 0 then
		a.stop -= dt
		dt *= 0.04
	end
	a.t += dt
	a.blendT += dt
	local pose, n = a.pose, a.skel.n * 3
	local moving = if a.act and not a.keepLoco then a.speed * 0.15 else a.speed
	a.phase = (a.phase + Loco.cadence(moving, a.scale) * dt * (if a.fwd < -0.3 then -1 else 1)) % TAU
	if a.beast then
		Loco.beast(pose, a.phase, moving / math.sqrt(a.scale), a.fwd, a.side, a.t, a.air, a.bug)
	else
		Loco.biped(pose, a.stance, a.phase, moving / math.sqrt(a.scale), a.fwd, a.side, a.t, a.air)
	end
	a.guard += ((if a.guardOn then 1 else 0) - a.guard) * math.min(1, dt * 18)
	if a.guard > 0.02 and not a.beast then
		Clip.apply(Clips.list.guard.clip, a.t, a.guard, pose, n)
	end
	local two = a.twoRest
	local meta = a.meta
	if meta then
		if not a.hold then
			a.actT += dt * a.rate
		end
		local ct = Actor.clipTime(a)
		Clip.apply(meta.clip, ct, 1, pose, n)
		two = meta.two or (two and a.keepLoco == false and false)
		-- traînée de lame pendant (et juste avant) la frappe
		local trail = false
		for _, h in meta.hits do
			if ct > h.t0 - 0.09 and ct < h.t1 + 0.05 then
				trail = true
			end
		end
		Rig.setTrail(a.rig, trail)
		if ct >= meta.dur and not meta.clip.loop and a.act ~= "death" and a.act ~= "q_death" then
			Actor.stop(a, 0.2)
		end
	end
	if a.blendT < a.blend then
		local k = a.blendT / a.blend
		k = k * k * (3 - 2 * k)
		local from = a.from
		for i = 1, n do
			local f = from[i]
			pose[i] = f + ((pose[i] - f + PI) % TAU - PI) * k
		end
		for i = n + 1, n + 3 do
			pose[i] = from[i] + (pose[i] - from[i]) * k
		end
	end
	-- racine : position des pieds + inclinaison dans les virages + tremblement d'impact
	local jitter = 0
	if a.shake > 0 then
		a.shake = math.max(0, a.shake - dt * 5)
		jitter = math.sin(a.t * 90) * 0.12 * a.shake * a.scale
	end
	local root = CFrame.new(a.pos.X, a.pos.Y + a.skel.rootH * a.scale + a.height, a.pos.Z) * CFrame.fromOrientation(a.pitch, a.yaw, a.lean) * CFrame.new(jitter, 0, 0)
	Rig.solve(a.rig, root, pose, two)
	Rig.commit(a.rig)
	if a.flash > 0 then
		a.flash = math.max(0, a.flash - dt * 6.5)
		Rig.flash(a.rig, a.flashC, a.flash)
	end
	if a.alpha ~= a.alphaTo then
		local d = a.alphaTo - a.alpha
		a.alpha += math.clamp(d, -dt * 1.6, dt * 2.6)
		if math.abs(a.alphaTo - a.alpha) < 0.02 then
			a.alpha = a.alphaTo
		end
		Rig.setAlpha(a.rig, a.alpha)
	end
	local _ = camera
end

-- Position monde de la pointe de l'arme (pour étincelles et projectiles).
function Actor.tip(a: Actor): Vector3
	local w = a.rig.weapon
	local j = a.rig.joints[a.skel.index[if a.beast then "J" else "HR"]]
	if w then
		return (j * CFrame.new(0, 0, -w.tip * 0.8 * a.scale)).Position
	end
	return j.Position
end
function Actor.chest(a: Actor): Vector3
	return a.rig.joints[a.skel.index.S].Position
end

function Actor.destroy(a: Actor)
	Rig.destroy(a.rig)
end

return Actor
