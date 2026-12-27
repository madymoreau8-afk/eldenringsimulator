--!strict
-- Caméra à l'épaule : orbite amortie, verrouillage cinématique, collisions douces, secousses au bruit.
local State = require(script.Parent.Parent.Core.State)
local Input = require(script.Parent.Input)
local Fx = require(script.Parent.Fx)

local C = {}
C.yaw, C.pitch, C.dist = 0, -0.2, 13
local wanted = 13
local focus = Vector3.zero
local curDist = 13
local fov, fovKick = 70, 0
local t = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {}
params.IgnoreWater = true
local cine: { from: CFrame, to: CFrame, t: number, d: number }? = nil
local clamp, min, exp = math.clamp, math.min, math.exp

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function C.setWorld()
	local island = workspace:FindFirstChild("Island")
	params.FilterDescendantsInstances = if island then { workspace.Terrain :: Instance, island } else { workspace.Terrain :: Instance }
end
function C.kick(v: number)
	fovKick = math.max(fovKick, v)
end
function C.snap(yaw: number)
	C.yaw, C.pitch = yaw, -0.16
	focus = State.pos + Vector3.new(0, 2.6, 0)
end
-- Plan cinématique : de from à to pendant d secondes
function C.shot(from: CFrame, to: CFrame, d: number)
	cine = { from = from, to = to, t = 0, d = d }
end
function C.endShot()
	cine = nil
end
C.params = params

function C.update(dt: number, cam: Camera)
	t += dt
	cam.CameraType = Enum.CameraType.Scriptable
	local c = cine
	if c then
		c.t += dt
		local k = min(1, c.t / c.d)
		local e = k * k * (3 - 2 * k)
		cam.CFrame = c.from:Lerp(c.to, e)
		cam.FieldOfView = 58
		if k >= 1 then
			cine = nil
		end
		return
	end
	local look = Input.look
	local lock = State.lock
	local shoulder = 1.5
	if lock and lock.actor then
		local a = lock.actor
		local to = a.pos + Vector3.new(0, lock.def.h * 0.5, 0) - State.pos
		local flat = Vector3.new(to.X, 0, to.Z)
		local d = flat.Magnitude
		if d > 0.5 then
			local wy = math.atan2(-to.X, -to.Z)
			local wp = clamp(-0.2 + math.atan2(to.Y, d) * 0.55 - (if d < 14 then (14 - d) * 0.008 else 0), -0.6, 0.35)
			local s = 1 - exp(-dt * 7)
			C.yaw += wrap(wy - C.yaw) * s
			C.pitch += (wp - C.pitch) * s
		end
		shoulder = 0.6
	else
		C.yaw -= look.X
		C.pitch = clamp(C.pitch - look.Y, -1.25, 0.9)
	end
	wanted = clamp(wanted + Input.zoom * 1.6, 8, 24)
	Input.zoom = 0
	local dist = wanted + (if State.mounted then 6 else 0) + (if lock then min(9, lock.def.h * 0.55) else 0)
	if State.resting then
		dist = 10
	end
	-- point visé : suit vite en horizontal, plus mollement en vertical
	local target = State.pos + Vector3.new(0, if State.mounted then 5.6 else 2.4, 0)
	if (target - focus).Magnitude > 60 then
		focus = target
	end
	local sh, sv = 1 - exp(-dt * 16), 1 - exp(-dt * 9)
	focus = Vector3.new(focus.X + (target.X - focus.X) * sh, focus.Y + (target.Y - focus.Y) * sv, focus.Z + (target.Z - focus.Z) * sh)
	local rot = CFrame.fromOrientation(C.pitch, C.yaw, 0)
	local pivot = focus + rot.RightVector * shoulder
	local back = -rot.LookVector * dist
	local hit = workspace:Spherecast(pivot, 0.55, back, params)
	local free = if hit then math.max(1.6, hit.Distance - 0.2) else dist
	-- se rapproche d'un coup, s'éloigne en douceur
	curDist = if free < curDist then curDist + (free - curDist) * (1 - exp(-dt * 26)) else curDist + (free - curDist) * (1 - exp(-dt * 5))
	local pos = pivot - rot.LookVector * curDist
	-- secousses
	local k = Fx.trauma * Fx.trauma * (if State.prof then State.prof.settings.shake else 1)
	local n = t * 22
	local sx, sy, sz = math.noise(n, 1.3) * k, math.noise(n, 7.7) * k, math.noise(n, 13.1) * k
	fovKick = math.max(0, fovKick - dt * 22)
	local want = 70 + (if State.sprinting then 6 else 0) + (if State.mounted then 7 else 0) - (if lock then 3 else 0)
	fov += (want - fov) * (1 - exp(-dt * 5))
	cam.FieldOfView = fov - fovKick
	cam.CFrame = CFrame.new(pos + Vector3.new(sx, sy, 0) * 1.4) * rot * CFrame.Angles(sx * 0.07, sy * 0.07, sz * 0.09)
end

return C
