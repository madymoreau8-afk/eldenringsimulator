--!strict
-- État vivant de chaque joueur : vitalité, résonance, bonus, personnage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Formula = require(Shared.Combat.Formula)
local Layout = require(Shared.World.Layout)
local Height = require(Shared.World.Height)
local Clock = require(Shared.Clock)

export type Session = {
	plr: Player, id: number, data: any, canSave: boolean, mods: { [string]: number },
	hp: number, maxHp: number, fp: number, maxFp: number, maxStam: number,
	res: number, resT: number, flasks: number, dead: boolean, ready: boolean,
	buffs: { [string]: number }, buildup: { [string]: number }, dot: { left: number, dps: number },
	acts: { [number]: any }, lastAct: number, lastGap: number, serial: number,
	model: Model?, root: BasePart?, mounted: boolean, chain: number, safeUntil: number,
	known: { [number]: boolean }, hurtKeys: { [string]: boolean }, dirty: boolean, atkTokens: number, region: string, rest: string?,
}

local Sessions = {}
local all: { [Player]: Session } = {}
Sessions.all = all

function Sessions.get(plr: Player): Session?
	return all[plr]
end

function Sessions.pos(s: Session): Vector3?
	local r = s.root
	return if r then r.CFrame.Position else nil
end

function Sessions.recalc(s: Session)
	s.mods = Formula.mods(s.data)
	s.maxHp = Formula.maxHp(s.data, s.mods)
	s.maxFp = Formula.maxFp(s.data, s.mods)
	s.maxStam = Formula.maxStam(s.data, s.mods)
	s.hp = math.min(s.hp, s.maxHp)
	s.fp = math.min(s.fp, s.maxFp)
	s.dirty = true
end

function Sessions.vitals(s: Session)
	Net.to(s.plr, "vit", {
		hp = math.ceil(s.hp), maxHp = s.maxHp, fp = math.floor(s.fp), maxFp = s.maxFp, maxStam = s.maxStam,
		res = math.floor(s.res), flasks = s.flasks, buffs = s.buffs, build = s.buildup,
	})
	s.dirty = false
end

-- Envoie seulement les champs de profil modifiés.
function Sessions.patch(s: Session, ...: string)
	local p = {}
	for _, k in { ... } do
		p[k] = s.data[k]
	end
	Net.to(s.plr, "prof", p)
end

function Sessions.look(s: Session): any
	return { id = s.id, weapon = s.data.weapon, armor = s.data.armor, mounted = s.mounted, dead = s.dead }
end
function Sessions.broadcastLook(s: Session)
	Net.all("look", Sessions.look(s))
end

function Sessions.shrineCF(id: string): CFrame
	for _, sh in Layout.shrines do
		if sh.id == id then
			local x, z = sh.x, sh.z + 9
			return CFrame.new(x, Height.at(x, z) + 4.2, z)
		end
	end
	return CFrame.new(Layout.spawn + Vector3.new(0, Height.at(Layout.spawn.X, Layout.spawn.Z) + 4, 0))
end

local function box(name: string, size: Vector3, collide: boolean, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.CanCollide = collide
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Corps physique invisible : le visuel est entièrement animé par les clients.
function Sessions.buildCharacter(s: Session, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = s.plr.Name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = box("HumanoidRootPart", Vector3.new(2, 2, 1.4), true, m)
	local torso = box("UpperTorso", Vector3.new(1.8, 2.2, 1.4), true, m)
	local head = box("Head", Vector3.new(1, 1, 1), false, m)
	root.CFrame = cf
	torso.CFrame = cf * CFrame.new(0, 0.9, 0)
	head.CFrame = cf * CFrame.new(0, 2.3, 0)
	for _, p in { torso, head } do
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = root, p
		w.Parent = p
	end
	root.CustomPhysicalProperties = PhysicalProperties.new(2, 0, 0, 100, 100)
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R15
	h.RequiresNeck = false
	h.BreakJointsOnDeath = false
	h.AutoRotate = false
	h.AutoJumpEnabled = false
	h.HipHeight = 2
	h.WalkSpeed = Config.WALK
	h.UseJumpPower = false
	h.JumpHeight = Config.JUMP_H
	h.MaxSlopeAngle = 62
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.Parent = m
	m.PrimaryPart = root
	-- ancré tant que le terrain n'est pas arrivé chez le joueur : sinon il traverserait le sol
	root.Anchored = not s.ready
	m:SetAttribute("Owner", s.id)
	m.Parent = workspace
	s.model, s.root = m, root
	s.plr.Character = m
	return m
end

function Sessions.teleport(s: Session, cf: CFrame)
	s.safeUntil = os.clock() + 2.5
	pcall(function()
		s.plr:RequestStreamAroundAsync(cf.Position, 4)
	end)
	if s.model then
		s.model:PivotTo(cf)
	end
	Net.to(s.plr, "tp", cf)
end

function Sessions.heal(s: Session, amount: number)
	if s.dead or amount <= 0 then
		return
	end
	s.hp = math.min(s.maxHp, s.hp + amount)
	s.dirty = true
end

function Sessions.addRes(s: Session, n: number)
	local before = Formula.tier(s.res)
	s.res = math.clamp(s.res + n * (if n > 0 then 1 + s.mods.res else 1), 0, Config.RES_MAX)
	s.resT = os.clock()
	s.dirty = true
	local after = Formula.tier(s.res)
	if after > before then
		s.data.bestRes = math.max(s.data.bestRes, after)
		Net.to(s.plr, "tier", after)
	end
end

function Sessions.addEchoes(s: Session, base: number, pos: Vector3?, raw: boolean?): number
	local n = base
	if not raw then
		n *= (1 + s.mods.echo) * (1 + Formula.tier(s.res) * Config.RES_ECHO) * (1 + s.data.cycle * Config.CYCLE_ECHO)
		if Clock.thirteenth() then
			n *= 2
		end
	end
	n = math.floor(n)
	s.data.echoes += n
	Net.to(s.plr, "echo", s.data.echoes, n, pos)
	return n
end

Sessions.onDeath = nil :: ((Session) -> ())?

-- Point d'entrée unique des dégâts subis par un joueur.
function Sessions.damage(s: Session, amount: number, kind: string)
	if s.dead or os.clock() < s.safeUntil then
		return
	end
	s.hp -= amount
	s.dirty = true
	if s.hp <= 0 then
		s.hp = 0
		s.dead = true
		if Sessions.onDeath then
			Sessions.onDeath(s)
		end
	end
	Net.to(s.plr, "hurt", amount, kind)
end

function Sessions.addStatus(s: Session, kind: string, amt: number)
	if s.dead then
		return
	end
	local v = (s.buildup[kind] or 0) + amt
	if v >= 100 then
		v = 0
		Net.to(s.plr, "status", kind)
		if kind == "bleed" then
			Sessions.damage(s, math.floor(s.maxHp * 0.16), kind)
		elseif kind == "frost" then
			s.buffs.chill = workspace:GetServerTimeNow() + 8
			Sessions.damage(s, math.floor(s.maxHp * 0.1), kind)
		else
			s.dot = { left = 5, dps = s.maxHp * 0.036 }
		end
	end
	s.buildup[kind] = v
	s.dirty = true
end

return Sessions
