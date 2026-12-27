--!strict
--!native
-- Squelettes partagés joueurs / ennemis. Une pose est un tableau plat :
--   3 angles (rx, ry, rz) par articulation, puis 3 valeurs de décalage du bassin.
-- Rotation = Ry * Rx * Rz : ry balaie horizontalement (+ = gauche), rx lève vers l'avant, rz écarte.

export type Skeleton = {
	names: { string },
	index: { [string]: number },
	parent: { number },
	pivot: { Vector3 },
	rel: { Vector3 },
	n: number,
	size: number,
	rootH: number,
}
export type Pose = { number }

local function build(rootH: number, list: { { any } }): Skeleton
	local s: Skeleton =
		{ names = {}, index = {}, parent = {}, pivot = {}, rel = {}, n = #list, size = #list * 3 + 3, rootH = rootH }
	for i, j in list do
		s.names[i] = j[1]
		s.index[j[1]] = i
		s.parent[i] = if j[2] == "" then 0 else s.index[j[2]]
		s.pivot[i] = Vector3.new(j[3], j[4], j[5])
		s.rel[i] = if s.parent[i] == 0 then s.pivot[i] else s.pivot[i] - s.pivot[s.parent[i]]
	end
	return s
end

local Skeleton = {}

Skeleton.biped = build(3, {
	{ "P", "", 0, 0, 0 },
	{ "S", "P", 0, 0.35, 0 },
	{ "H", "S", 0, 1.8, 0 },
	{ "AR", "S", 0.98, 1.45, 0 },
	{ "FR", "AR", 1.02, 0.45, 0 },
	{ "HR", "FR", 1.02, -0.52, 0 },
	{ "AL", "S", -0.98, 1.45, 0 },
	{ "FL", "AL", -1.02, 0.45, 0 },
	{ "HL", "FL", -1.02, -0.52, 0 },
	{ "LR", "P", 0.46, -0.2, 0 },
	{ "KR", "LR", 0.46, -1.5, 0 },
	{ "TR", "KR", 0.46, -2.72, 0 },
	{ "LL", "P", -0.46, -0.2, 0 },
	{ "KL", "LL", -0.46, -1.5, 0 },
	{ "TL", "KL", -0.46, -2.72, 0 },
	{ "C", "S", 0, 1.5, 0.45 },
})

Skeleton.beast = build(2.7, {
	{ "P", "", 0, 0, 0.9 },
	{ "S", "P", 0, 0.05, -0.9 },
	{ "N", "S", 0, 0.35, -1.75 },
	{ "H", "N", 0, 1.05, -2.6 },
	{ "J", "H", 0, 0.85, -2.75 },
	{ "T1", "P", 0, 0.35, 1.6 },
	{ "T2", "T1", 0, 0.35, 2.7 },
	{ "AR", "S", 0.55, -0.1, -1.3 },
	{ "FR", "AR", 0.55, -1.35, -1.3 },
	{ "AL", "S", -0.55, -0.1, -1.3 },
	{ "FL", "AL", -0.55, -1.35, -1.3 },
	{ "LR", "P", 0.55, -0.1, 1.3 },
	{ "KR", "LR", 0.55, -1.35, 1.3 },
	{ "LL", "P", -0.55, -0.1, 1.3 },
	{ "KL", "LL", -0.55, -1.35, 1.3 },
})

function Skeleton.newPose(s: Skeleton): Pose
	return table.create(s.size, 0)
end

-- Calcule les CFrames monde de chaque articulation.
function Skeleton.solve(s: Skeleton, root: CFrame, pose: Pose, scale: number, out: { CFrame })
	local rel, parent, n = s.rel, s.parent, s.n
	local o = n * 3
	local ox, oy, oz = pose[o + 1] * scale, pose[o + 2] * scale, pose[o + 3] * scale
	for i = 1, n do
		local k = i * 3
		local r = rel[i]
		local p = parent[i]
		local rot = CFrame.fromOrientation(pose[k - 2], pose[k - 1], pose[k])
		if p == 0 then
			out[i] = root * (CFrame.new(r.X * scale + ox, r.Y * scale + oy, r.Z * scale + oz) * rot)
		else
			out[i] = out[p] * (CFrame.new(r.X * scale, r.Y * scale, r.Z * scale) * rot)
		end
	end
end

-- IK analytique à deux os : amène la main gauche sur la poignée d'une arme à deux mains.
function Skeleton.reach(s: Skeleton, out: { CFrame }, up: number, low: number, hand: number, target: Vector3, scale: number)
	local a = out[up].Position
	local l1 = s.rel[low].Magnitude * scale
	local l2 = s.rel[hand].Magnitude * scale
	local d = target - a
	local dist = math.clamp(d.Magnitude, 0.05, (l1 + l2) * 0.995)
	local dir = if d.Magnitude > 1e-4 then d.Unit else Vector3.new(0, -1, 0)
	local torso = out[s.parent[up]]
	local pole = (torso.RightVector * (if s.rel[up].X < 0 then -0.6 else 0.6) - torso.UpVector + torso.LookVector * -0.4)
	local side = pole - dir * pole:Dot(dir)
	side = if side.Magnitude > 1e-3 then side.Unit else torso.RightVector
	local cosA = math.clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	local elbow = a + (dir * cosA + side * math.sqrt(1 - cosA * cosA)) * l1
	local function limb(from: Vector3, to: Vector3): CFrame
		local y = (from - to).Unit
		local x = torso.RightVector
		x = (x - y * x:Dot(y))
		x = if x.Magnitude > 1e-3 then x.Unit else torso.LookVector
		return CFrame.fromMatrix(from, x, y, x:Cross(y))
	end
	local tip = a + dir * dist
	out[up] = limb(a, elbow)
	out[low] = limb(elbow, tip)
	out[hand] = out[low].Rotation + tip
end

return Skeleton
