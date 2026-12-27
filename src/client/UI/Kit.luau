--!strict
-- Petite boîte à outils d'interface : palette, création concise, boutons animés, aperçus 3D.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local P = require(Shared.Rig.Palette)
local Rig = require(Shared.Rig.Rig)
local Models = require(Shared.Rig.Models)
local Skeleton = require(Shared.Anim.Skeleton)
local Loco = require(Shared.Anim.Locomotion)
local Items = require(Shared.Defs.Items)
local Weapons = require(Shared.Defs.Weapons)

local Kit = {}
local rgb = Color3.fromRGB
Kit.TITLE = Enum.Font.GrenzeGotisch
Kit.TEXT = Enum.Font.JosefinSans
Kit.c = {
	night = rgb(15, 16, 26), panel = rgb(24, 26, 40), panel2 = rgb(34, 37, 55), line = rgb(120, 92, 62), bronze = rgb(214, 162, 100), text = rgb(236, 230, 216), dim = rgb(156, 154, 164),
	teal = P.teal, coral = P.coral, hp = rgb(214, 66, 70), fp = rgb(78, 142, 236), st = rgb(226, 176, 84), bad = rgb(238, 96, 84),
}
local c = Kit.c

function Kit.new(class: string, props: { [string]: any }?, kids: { any }?): any
	local i: any = Instance.new(class :: any)
	if i:IsA("GuiObject") then
		i.BorderSizePixel = 0
	end
	if class == "TextLabel" or class == "TextButton" then
		i.BackgroundTransparency = 1
		i.Font = Kit.TEXT
		i.TextColor3 = c.text
		i.TextSize = 18
		i.Text = ""
	elseif class == "ImageLabel" or class == "ScrollingFrame" then
		i.BackgroundTransparency = 1
	end
	if class == "TextButton" then
		i.AutoButtonColor = false
	end
	local parent = nil
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			else
				i[k] = v
			end
		end
	end
	if kids then
		for _, k in kids do
			k.Parent = i
		end
	end
	if parent then
		i.Parent = parent
	end
	return i
end
local new = Kit.new

function Kit.corner(r: number): any
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end
function Kit.stroke(col: Color3?, th: number?, tr: number?): any
	return new("UIStroke", { Color = col or c.line, Thickness = th or 1, Transparency = tr or 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
function Kit.ink(th: number?, tr: number?): any
	return new("UIStroke", { Color = c.night, Thickness = th or 1.5, Transparency = tr or 0.3 })
end
function Kit.grad(a: Color3, b: Color3, rot: number?): any
	return new("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rot or 90 })
end
function Kit.fade(rot: number, ...: number): any
	local k, a = {}, { ... }
	for i = 1, #a, 2 do
		table.insert(k, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return new("UIGradient", { Transparency = NumberSequence.new(k), Rotation = rot })
end
function Kit.pad(l: number, t: number?, r: number?, b: number?): any
	return new("UIPadding", { PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t or l), PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t or l) })
end
function Kit.list(gap: number, horizontal: boolean?): any
	return new("UIListLayout", { Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical })
end

function Kit.tween(i: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(i, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local scales: { UIScale } = {}
function Kit.rescale()
	local v = workspace.CurrentCamera.ViewportSize
	local s = math.clamp(math.min(v.X / 1320, v.Y / 740), 0.52, 1.7)
	for _, u in scales do
		u.Scale = s
	end
end

function Kit.screen(name: string, order: number): ScreenGui
	local g = new("ScreenGui", { Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return g
end
-- Conteneur mis à l'échelle de l'écran, ancré à un coin
function Kit.anchor(gui: Instance, x: number, y: number, w: number, h: number, ox: number?, oy: number?): Frame
	local s = new("UIScale")
	table.insert(scales, s)
	return new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(x, y), Position = UDim2.new(x, ox or 0, y, oy or 0), Size = UDim2.fromOffset(w, h), Parent = gui }, { s })
end

Kit.sound = function(_: string) end

function Kit.button(props: { [string]: any }, onClick: () -> (), accent: Color3?): TextButton
	local b: TextButton = new("TextButton", { BackgroundColor3 = c.panel2, BackgroundTransparency = 0.15, TextSize = 19 })
	for k, v in props do
		(b :: any)[k] = v
	end
	Kit.corner(5).Parent = b
	local st = Kit.stroke(accent or c.line, 1, 0.45)
	st.Parent = b
	local base = b.BackgroundColor3
	local function hover(on: boolean)
		if not b.Active then
			return
		end
		Kit.tween(b, 0.16, { BackgroundColor3 = if on then base:Lerp(accent or c.bronze, 0.32) else base })
		Kit.tween(st, 0.16, { Transparency = if on then 0 else 0.45 })
	end
	b.MouseEnter:Connect(function()
		hover(true)
		Kit.sound("ui")
	end)
	b.MouseLeave:Connect(function()
		hover(false)
	end)
	b.SelectionGained:Connect(function()
		hover(true)
	end)
	b.SelectionLost:Connect(function()
		hover(false)
	end)
	b.Activated:Connect(function()
		if b.Active then
			onClick()
		end
	end)
	return b
end
function Kit.enable(b: TextButton, on: boolean)
	b.Active = on
	b.Selectable = on
	b.TextTransparency = if on then 0 else 0.55
	b.BackgroundTransparency = if on then 0.15 else 0.6
end

-- Aperçu 3D tournant : arme ou silhouette complète -----------------------------------------------------------------
type View = { rig: any, kind: string, t: number, pose: { number }, two: boolean, stance: string }
local views: { View } = {}
function Kit.preview(parent: Instance, kind: string, id: string, weapon: string?): ViewportFrame
	local cam = Instance.new("Camera")
	local vf = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = rgb(150, 150, 176), LightColor = rgb(255, 226, 196), LightDirection = Vector3.new(-1, -1.2, -1), Parent = parent })
	cam.FieldOfView = 34
	cam.Parent = vf
	vf.CurrentCamera = cam
	local rig: any
	local stance, two = "none", false
	if kind == "weapon" then
		rig = Rig.new({}, Skeleton.biped, 1, "View")
		Rig.setWeapon(rig, id)
		local w = rig.weapon
		local len = w.tip + 1.6
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, len * 1.75), Vector3.zero)
	else
		rig = Rig.new(Models.humanoid(if kind == "look" then (id :: any) else Items.armors[id].look), Skeleton.biped, 1, "View", if kind == "look" then id else Items.armors[id].look)
		if weapon then
			Rig.setWeapon(rig, weapon)
			stance = Weapons[weapon].cls
			two = stance == "great" or stance == "scythe" or stance == "spear" or stance == "hammer" or stance == "staff"
		end
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 4.2, 15), Vector3.new(0, 3.1, 0))
	end
	rig.model.Parent = vf
	table.insert(views, { rig = rig, kind = kind, t = 0, pose = Skeleton.newPose(Skeleton.biped), two = two, stance = stance })
	return vf
end
function Kit.clearViews()
	table.clear(views)
end
function Kit.update(dt: number)
	for _, v in views do
		v.t += dt
		local rig = v.rig
		if v.kind == "weapon" then
			local w = rig.weapon
			local mid = (w.tip - 1) / 2
			for k, part in rig.parts do
				-- lame inclinée, tournant sur son axe
				part.CFrame = CFrame.Angles(0, 0, math.rad(-38)) * CFrame.Angles(0, v.t * 0.9, 0) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, 0, mid) * rig.offset[k]
			end
		else
			Loco.biped(v.pose, v.stance, 0, 0, 1, 0, v.t, 0)
			Rig.solve(rig, CFrame.new(0, 3, 0) * CFrame.Angles(0, math.pi + math.sin(v.t * 0.5) * 0.7, 0), v.pose, v.two)
			for k, part in rig.parts do
				part.CFrame = rig.cf[k]
			end
		end
	end
end

function Kit.num(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

return Kit
