--!strict
--!native
-- Rig visuel client : pièces ancrées, placées en un seul BulkMoveTo par entité.
local Skeleton = require(script.Parent.Parent.Anim.Skeleton)
local Models = require(script.Parent.Models)
local Mesh = require(script.Parent.Mesh) :: any
local Skins = require(script.Parent.Skins) :: any

export type Rig = {
	model: Model,
	skel: Skeleton.Skeleton,
	scale: number,
	parts: { BasePart },
	joint: { number },
	offset: { CFrame },
	cf: { CFrame },
	joints: { CFrame },
	glow: { BasePart },
	weaponParts: { BasePart },
	base: { Color3 },
	trails: { Trail },
	trailAt: { { Attachment } },
	weapon: Models.WeaponModel?,
	alpha: number,
	trans: { number },
}

local Rig = {}
local P0 = PhysicalProperties.new(0.1, 0, 0)

local function makePart(p: Models.Piece, scale: number, parent: Instance): BasePart
	local part: any
	if p.sh == "Wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
		if p.sh == "Ball" then
			part.Shape = Enum.PartType.Ball
		elseif p.sh == "Cyl" then
			part.Shape = Enum.PartType.Cylinder
		end
	end
	local s = p.s
	-- Une Part "Ball" est toujours sphérique : on passe par un SpecialMesh pour les ellipsoïdes.
	if p.sh == "Ball" and not (s.X == s.Y and s.Y == s.Z) then
		part.Shape = Enum.PartType.Block
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Size = s * scale
	part.Color = p.c
	part.Material = p.m
	part.Transparency = p.t
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CustomPhysicalProperties = P0
	part.CastShadow = p.m ~= Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Name = p.tag or p.j
	part.Parent = parent
	return part
end

local function addPieces(rig: Rig, pieces: { Models.Piece }, weapon: boolean, mirrorTo: string?)
	for _, p in pieces do
		local j = rig.skel.index[mirrorTo or p.j]
		if j then
			local part = makePart(p, rig.scale, rig.model)
			table.insert(rig.parts, part)
			table.insert(rig.joint, j)
			table.insert(rig.offset, p.o.Rotation + p.o.Position * rig.scale)
			table.insert(rig.cf, CFrame.identity)
			table.insert(rig.base, p.c)
			table.insert(rig.trans, p.t)
			if p.tag == "glow" then
				table.insert(rig.glow, part)
			end
			if weapon then
				table.insert(rig.weaponParts, part)
			end
		end
	end
end

-- Maillages three.js : même contrat que addPieces. Renvoie false si l'un d'eux n'est pas chargé.
local function addMeshes(rig: Rig, uses: { any }, look: any, weapon: string?): boolean
	for _, u in uses do
		if not Mesh.get(u.mesh) then
			return false
		end
	end
	for _, u in uses do
		local j = rig.skel.index[u.j]
		for _, e in if j then Mesh.get(u.mesh) else {} do
			if e.slot == u.skip then
				continue
			end
			local color, mat, glows = Skins.paint(e.slot, look, weapon)
			local part = e.part:Clone()
			local k = Vector3.new(u.sx, u.s, u.s) * rig.scale
			part.Size = e.size * k
			part.Color, part.Material = color, mat
			part.CastShadow = not glows
			part.Parent = rig.model
			table.insert(rig.parts, part)
			table.insert(rig.joint, j)
			table.insert(rig.offset, CFrame.new(e.center * k))
			table.insert(rig.cf, CFrame.identity)
			table.insert(rig.base, color)
			table.insert(rig.trans, 0)
			if glows then
				table.insert(rig.glow, part)
			end
			if weapon then
				table.insert(rig.weaponParts, part)
			end
		end
	end
	return true
end

function Rig.new(pieces: { Models.Piece }, skel: Skeleton.Skeleton, scale: number, name: string, look: any?): Rig
	local model = Instance.new("Model")
	model.Name = name
	local rig: Rig = {
		model = model, skel = skel, scale = scale, parts = {}, joint = {}, offset = {}, cf = {},
		joints = table.create(skel.n, CFrame.identity), glow = {}, weaponParts = {}, base = {}, trails = {}, trailAt = {},
		weapon = nil, alpha = 1, trans = {},
	}
	if not (look and addMeshes(rig, Skins.plan(look, skel == Skeleton.beast), look)) then
		addPieces(rig, pieces, false)
	end
	return rig
end

function Rig.clearWeapon(rig: Rig)
	local n = #rig.parts
	local first = n - #rig.weaponParts + 1
	for i = n, first, -1 do
		rig.parts[i]:Destroy()
		rig.parts[i], rig.joint[i], rig.offset[i], rig.cf[i], rig.base[i], rig.trans[i] = nil :: any, nil :: any, nil :: any, nil :: any, nil :: any, nil :: any
	end
	for i = #rig.glow, 1, -1 do
		if rig.glow[i].Parent == nil then
			table.remove(rig.glow, i)
		end
	end
	rig.weaponParts = {}
	rig.trails = {}
	rig.trailAt = {}
	rig.weapon = nil
end

-- L'arme doit toujours être la dernière chose ajoutée au rig (clearWeapon retire la queue des tableaux).
function Rig.setWeapon(rig: Rig, id: string)
	Rig.clearWeapon(rig)
	local w = Models.weapon(id)
	rig.weapon = w
	for _, hand in (if w.dual then { "HR", "HL" } else { "HR" }) :: { string } do
		local start = #rig.parts + 1
		if not addMeshes(rig, { { j = hand, mesh = "weapon_" .. id, sx = 1, s = 1 } }, nil, id) then
			addPieces(rig, w.pieces, true, hand)
		end
		local host = rig.parts[start]
		if host then
			local inv = rig.offset[start]:Inverse()
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.CFrame = inv * CFrame.new(0, 0, -w.base * rig.scale)
			b.CFrame = inv * CFrame.new(0, 0, -w.tip * rig.scale)
			a.Parent, b.Parent = host, host
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a, b
			tr.Lifetime = 0.16
			tr.MinLength = 0.02
			tr.LightEmission = 0.7
			tr.LightInfluence = 0.1
			tr.FaceCamera = false
			local col = w.glow or Color3.fromRGB(214, 230, 240)
			tr.Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.45), col)
			tr.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.42),
				NumberSequenceKeypoint.new(0.5, 0.76),
				NumberSequenceKeypoint.new(1, 1),
			})
			tr.Enabled = false
			tr.Parent = host
			table.insert(rig.trails, tr)
			table.insert(rig.trailAt, { a, b })
		end
	end
end

function Rig.solve(rig: Rig, root: CFrame, pose: { number }, twoHand: boolean)
	local J = rig.joints
	Skeleton.solve(rig.skel, root, pose, rig.scale, J)
	local w = rig.weapon
	if twoHand and w and w.grip then
		local ix = rig.skel.index
		local hr = J[ix.HR]
		Skeleton.reach(rig.skel, J, ix.AL, ix.FL, ix.HL, (hr * CFrame.new(0, 0, (w.grip :: number) * rig.scale)).Position, rig.scale)
	end
	local cf, joint, offset = rig.cf, rig.joint, rig.offset
	for i = 1, #joint do
		cf[i] = J[joint[i]] * offset[i]
	end
end

function Rig.commit(rig: Rig)
	workspace:BulkMoveTo(rig.parts, rig.cf, Enum.BulkMoveMode.FireCFrameChanged)
end

function Rig.setTrail(rig: Rig, on: boolean)
	for _, t in rig.trails do
		if t.Enabled ~= on then
			t.Enabled = on
		end
	end
end

-- Dissolution (mort, apparition). alpha 1 = visible.
function Rig.setAlpha(rig: Rig, alpha: number)
	if math.abs(alpha - rig.alpha) < 0.01 then
		return
	end
	rig.alpha = alpha
	for i, p in rig.parts do
		p.Transparency = 1 - (1 - rig.trans[i]) * alpha
	end
end

function Rig.flash(rig: Rig, color: Color3, k: number)
	for i, p in rig.parts do
		p.Color = if k <= 0 then rig.base[i] else rig.base[i]:Lerp(color, k)
	end
end

function Rig.destroy(rig: Rig)
	rig.model:Destroy()
	table.clear(rig.parts)
	table.clear(rig.cf)
	table.clear(rig.joint)
end

return Rig
