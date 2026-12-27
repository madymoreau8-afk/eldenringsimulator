--!strict
-- Commandes tactiles : manche dynamique à gauche, regard à droite, boutons en arc sous le pouce.
local UserInputService = game:GetService("UserInputService")
local Kit = require(script.Parent.Kit)
local Icon = require(script.Parent.Icon)
local State = require(script.Parent.Parent.Core.State)
local Input = require(script.Parent.Parent.Controllers.Input)

local Tch = {}
local new, c = Kit.new, Kit.c
local UD = UDim2.fromOffset

function Tch.init()
	if not State.touch then
		return
	end
	local gui = Kit.screen("Touch", 6)
	local base = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UD(120, 120), BackgroundColor3 = c.night, BackgroundTransparency = 0.6, Visible = false, Parent = gui }, { Kit.corner(60), Kit.stroke(c.bronze, 2, 0.4) })
	local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UD(54, 54), BackgroundColor3 = c.bronze, BackgroundTransparency = 0.25, Parent = base }, { Kit.corner(27) })
	local moveT: any, lookT: any, from, last = nil, nil, Vector2.zero, Vector2.zero
	UserInputService.TouchStarted:Connect(function(i, gp)
		if gp or State.menu then
			return
		end
		local p = Vector2.new(i.Position.X, i.Position.Y)
		if p.X < workspace.CurrentCamera.ViewportSize.X * 0.42 and not moveT then
			moveT, from = i, p
			base.Position = UD(p.X, p.Y + 36)
			base.Visible = true
		elseif not lookT then
			lookT, last = i, p
		end
	end)
	UserInputService.TouchMoved:Connect(function(i)
		local p = Vector2.new(i.Position.X, i.Position.Y)
		if i == moveT then
			local d = (p - from) / 56
			local m = if d.Magnitude > 1 then d.Unit else d
			Input.touchMove = Vector2.new(m.X, -m.Y)
			knob.Position = UDim2.new(0.5, m.X * 44, 0.5, m.Y * 44)
			-- pousser à fond déclenche la course
			State.autoSprint = d.Magnitude > 1.55
		elseif i == lookT then
			Input.touchLook += p - last
			last = p
		end
	end)
	UserInputService.TouchEnded:Connect(function(i)
		if i == moveT then
			moveT = nil
			Input.touchMove = Vector2.zero
			State.autoSprint = false
			base.Visible = false
		elseif i == lookT then
			lookT = nil
		end
	end)
	local pad = Kit.anchor(gui, 1, 1, 420, 380, -14, -90)
	local function btn(a: string, x: number, y: number, s: number, icon: string, col: Color3?)
		local b: TextButton = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UD(x, y), Size = UD(s, s), BackgroundColor3 = c.night, BackgroundTransparency = 0.45, Parent = pad }, { Kit.corner(s), Kit.stroke(col or c.bronze, 2, 0.3) })
		Icon.new(icon, s * 0.52, col or c.text, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = b })
		b.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				b.BackgroundTransparency = 0.1
				Input.press(a)
			end
		end)
		b.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				b.BackgroundTransparency = 0.45
				Input.release(a)
			end
		end)
		return b
	end
	btn("light", 340, 300, 106, "sword", c.coral)
	btn("dodge", 226, 338, 76, "dodge")
	btn("heavy", 252, 238, 76, "hammer")
	btn("guard", 340, 190, 76, "shield", c.teal)
	btn("skill", 160, 268, 62, "dash", c.teal)
	btn("chant", 176, 190, 62, "note", c.fp)
	btn("jump", 130, 346, 56, "jump")
	btn("lock", 250, 150, 56, "lock")
	btn("drink", 390, 112, 56, "flask", c.coral)
	btn("mount", 320, 100, 52, "hoof")
	btn("toll", 390, 40, 56, "chime", c.teal)
	local use = btn("interact", 60, 250, 74, "act", c.teal)
	local top = Kit.anchor(gui, 0, 0, 200, 60, 16, 56)
	for i, m in { { "bag", "bag" }, { "map", "map" } } do
		local b: TextButton = new("TextButton", { Position = UD((i - 1) * 62, 0), Size = UD(54, 54), BackgroundColor3 = c.night, BackgroundTransparency = 0.45, Parent = top }, { Kit.corner(10), Kit.stroke(c.bronze, 1, 0.4) })
		Icon.new(m[2], 30, c.text, { Position = UD(12, 12), Parent = b })
		b.Activated:Connect(function()
			Input.press(m[1])
			Input.release(m[1])
		end)
	end
	Tch.update = function()
		use.Visible = State.near ~= nil
		gui.Enabled = State.menu == nil and State.ready
	end
end
Tch.update = function() end

return Tch
