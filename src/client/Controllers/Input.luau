--!strict
-- Clavier/souris, manette et tactile réduits aux mêmes intentions.
local UserInputService = game:GetService("UserInputService")
local Loc = require(game:GetService("ReplicatedStorage").Shared.Loc)
local State = require(script.Parent.Parent.Core.State)

local Input = {}
local K, U = Enum.KeyCode, Enum.UserInputType

-- Actions maintenues lisibles par les autres modules
Input.held = {} :: { [string]: boolean }
Input.look = Vector2.zero -- rotation demandée cette image (radians)
Input.touchMove = Vector2.zero
Input.zoom = 0

local BIND: { [Enum.KeyCode]: string } = {
	[K.Space] = "dodge", [K.LeftShift] = "sprint", [K.V] = "jump", [K.LeftControl] = "jump",
	[K.Q] = "skill", [K.C] = "chant", [K.X] = "swapChant", [K.F] = "heavy", [K.R] = "drink", [K.Tab] = "lock", [K.T] = "swapWeapon",
	[K.E] = "interact", [K.G] = "mount", [K.M] = "map", [K.I] = "bag", [K.B] = "bag", [K.Z] = "toll", [K.Escape] = "back",
	-- manette
	[K.ButtonR1] = "light", [K.ButtonR2] = "heavy", [K.ButtonL1] = "guard", [K.ButtonL2] = "skill", [K.ButtonB] = "dodge", [K.ButtonA] = "jump",
	[K.ButtonX] = "drink", [K.ButtonY] = "interact", [K.ButtonR3] = "lock", [K.ButtonL3] = "sprint", [K.DPadUp] = "chant", [K.DPadDown] = "mount",
	[K.DPadLeft] = "swapChant", [K.DPadRight] = "swapWeapon", [K.ButtonSelect] = "map", [K.ButtonStart] = "bag",
}
local MOUSE: { [Enum.UserInputType]: string } = { [U.MouseButton1] = "light", [U.MouseButton2] = "guard", [U.MouseButton3] = "lock" }

-- Libellés des aides : KeyCode désigne une position physique, on affiche donc la lettre du clavier du joueur (AZERTY compris)
local LABEL: { [string]: { any } } = {
	interact = { K.E, "Y" }, light = { { "Clic", "Click" }, "R1" }, heavy = { K.F, "R2" }, guard = { { "Clic droit", "Right click" }, "L1" }, dodge = { { "Espace", "Space" }, "B" },
	skill = { K.Q, "L2" }, chant = { K.C, "D-Pad +" }, swapChant = { K.X, "D-Pad <" }, drink = { K.R, "X" }, lock = { { "Tab", "Tab" }, "R3" }, mount = { K.G, "D-Pad -" }, map = { K.M, "Select" },
	bag = { K.I, "Start" }, toll = { K.Z, "L1+R1" }, jump = { K.V, "A" }, sprint = { { "Maj", "Shift" }, "L3" }, swapWeapon = { K.T, "D-Pad >" },
}
function Input.label(a: string): string
	local l = LABEL[a]
	if not l or State.touch then
		return ""
	end
	if State.pad then
		return l[2]
	end
	local k = l[1]
	if type(k) == "table" then
		return Loc.t(k)
	end
	local s = UserInputService:GetStringForKeyCode(k)
	return if s ~= "" then s:upper() else k.Name
end
-- « [E] », ou rien sur tactile où le bouton parle de lui-même
function Input.tag(a: string): string
	local l = Input.label(a)
	return if l == "" then "" else "[" .. l .. "]"
end

function Input.press(a: string)
	Input.held[a] = true
	State.emit("press", a)
end
function Input.release(a: string)
	if Input.held[a] then
		Input.held[a] = false
		State.emit("release", a)
	end
end

local stick = Vector2.zero
function Input.move(): Vector2
	if State.menu then
		return Vector2.zero
	end
	local x, y = 0, 0
	if UserInputService:IsKeyDown(K.W) or UserInputService:IsKeyDown(K.Up) then
		y += 1
	end
	if UserInputService:IsKeyDown(K.S) or UserInputService:IsKeyDown(K.Down) then
		y -= 1
	end
	if UserInputService:IsKeyDown(K.D) or UserInputService:IsKeyDown(K.Right) then
		x += 1
	end
	if UserInputService:IsKeyDown(K.A) or UserInputService:IsKeyDown(K.Left) then
		x -= 1
	end
	local v = Vector2.new(x, y)
	if v.Magnitude > 0 then
		return v.Unit
	end
	v = Input.touchMove
	if v.Magnitude > 0.08 then
		return if v.Magnitude > 1 then v.Unit else v
	end
	if stick.Magnitude > 0.18 then
		return if stick.Magnitude > 1 then stick.Unit else stick
	end
	return Vector2.zero
end

local lookStick = Vector2.zero
function Input.update(dt: number)
	local sens = if State.prof then State.prof.settings.sens else 1
	local d = Vector2.zero
	local locked = not State.menu and State.ready and not State.touch
	UserInputService.MouseBehavior = if locked and not State.pad then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not locked
	if locked then
		d += UserInputService:GetMouseDelta() * 0.0042 * sens
	end
	if lookStick.Magnitude > 0.15 then
		local m = lookStick * lookStick.Magnitude
		d += Vector2.new(m.X, -m.Y) * dt * 3.4 * sens
	end
	Input.look = if State.menu then Vector2.zero else d + Input.touchLook * 0.0075 * sens
	Input.touchLook = Vector2.zero
end
Input.touchLook = Vector2.zero

function Input.init()
	State.touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	UserInputService.InputBegan:Connect(function(i: InputObject, gp: boolean)
		local a = BIND[i.KeyCode] or MOUSE[i.UserInputType]
		if i.UserInputType == U.Gamepad1 then
			State.pad = true
		elseif i.UserInputType == U.Keyboard or i.UserInputType == U.MouseButton1 then
			State.pad = false
		end
		if not a then
			return
		end
		-- la souris verrouillée au centre peut toucher l'interface : on ignore « gp » pour elle hors menu
		if gp and (State.menu or i.UserInputType == U.Keyboard) then
			return
		end
		if a == "light" and Input.held.guard and State.pad then
			a = "toll" -- L1 + R1
		end
		Input.press(a)
	end)
	UserInputService.InputEnded:Connect(function(i: InputObject)
		local a = BIND[i.KeyCode] or MOUSE[i.UserInputType]
		if a then
			Input.release(a)
			if a == "light" then
				Input.release("toll")
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(i: InputObject, gp: boolean)
		if i.UserInputType == U.MouseWheel and not gp then
			Input.zoom -= i.Position.Z
		elseif i.KeyCode == K.Thumbstick1 then
			stick = Vector2.new(i.Position.X, i.Position.Y)
			if stick.Magnitude > 0.3 then
				State.pad = true
			end
		elseif i.KeyCode == K.Thumbstick2 then
			lookStick = Vector2.new(i.Position.X, i.Position.Y)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		for a in Input.held do
			Input.release(a)
		end
	end)
end

return Input
