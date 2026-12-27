--!strict
-- Écran d'accueil : une cloche fêlée qui balance pendant que l'île se lève de la mer.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local LocalizationService = game:GetService("LocalizationService")

local boot = script.Parent
local fr = LocalizationService.RobloxLocaleId:sub(1, 2) == "fr"
local rgb = Color3.fromRGB
local NIGHT, BRONZE, TEAL = rgb(12, 13, 22), rgb(214, 162, 100), rgb(92, 232, 212)

local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.new(1, 1, 1)
bg.BorderSizePixel = 0
bg.Parent = gui
local g = Instance.new("UIGradient")
g.Rotation = 90
g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, NIGHT), ColorSequenceKeypoint.new(0.62, rgb(30, 36, 58)), ColorSequenceKeypoint.new(1, rgb(96, 62, 66)) })
g.Parent = bg

local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end
local function text(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = bg
	return l
end

-- Cloche en bandes : silhouette seule, balancée autour de son sommet
local pivot = frame(bg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.16), Size = UDim2.fromOffset(2, 2), BackgroundTransparency = 1 })
local bell = frame(pivot, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300), BackgroundTransparency = 1 })
local N = 26
for i = 0, N - 1 do
	local k = i / (N - 1)
	local w = 34 + 62 * math.sin(k * 1.5) ^ 0.7 + 34 * k ^ 7
	frame(bell, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 18 + i * 4), Size = UDim2.fromOffset(w, 5), BackgroundColor3 = BRONZE:Lerp(rgb(96, 66, 46), k * 0.6) })
	if i > 12 then
		-- fêlure lumineuse
		frame(bell, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 14 + math.sin(i * 1.9) * 5, 0.5, 18 + i * 4), Size = UDim2.fromOffset(3 + (i - 12) * 0.35, 5), BackgroundColor3 = TEAL })
	end
end
frame(bell, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(12, 20), BackgroundColor3 = BRONZE })
local ball = frame(bell, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 116), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = BRONZE })
local cr = Instance.new("UICorner")
cr.CornerRadius = UDim.new(1, 0)
cr.Parent = ball

text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0.15, 0), Font = Enum.Font.GrenzeGotisch, Text = "GLASMORNE", TextScaled = true, TextColor3 = rgb(240, 232, 214) })
text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(1, 0, 0.032, 0), Font = Enum.Font.JosefinSans, Text = if fr then "La cloche a sonné une fois de trop" else "The bell has tolled once too often", TextScaled = true, TextColor3 = rgb(170, 164, 172) })
local track = frame(bg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.new(0.3, 0, 0, 3), BackgroundColor3 = rgb(60, 60, 82) })
local fill = frame(track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = TEAL })
local TIPS = if fr
	then {
		"Un éclat blanc annonce un coup que tu peux parer. Un éclat rouge, non.",
		"Trois paliers de Résonance libèrent le Glas.",
		"Chaque repos réveille les morts. Chaque mort attend tes Échos.",
		"Une posture brisée ne dure pas : exécute.",
		"À la Treizième Heure, tout frappe plus fort et rapporte double.",
	}
	else {
		"A white glint warns of a blow you can parry. A red one, you cannot.",
		"Three tiers of Resonance unleash the Toll.",
		"Every rest wakes the dead. Every death awaits your Echoes.",
		"A broken stance does not last: execute.",
		"At the Thirteenth Hour everything hits harder and pays double.",
	}
local tip = text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.82), Size = UDim2.new(0.9, 0, 0.034, 0), Font = Enum.Font.JosefinSans, TextScaled = true, TextColor3 = BRONZE, Text = TIPS[1] })
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local t, shown = 0, 0
local conn: RBXScriptConnection
conn = RunService.RenderStepped:Connect(function(dt: number)
	t += dt
	local a = math.sin(t * 1.5) * 13
	bell.Rotation = a
	ball.Position = UDim2.new(0.5, -math.sin(t * 1.5 - 0.5) * 16, 0.5, 116)
	local p = boot:GetAttribute("Progress")
	local want = if type(p) == "number" then math.max(p, math.min(0.12, t * 0.02)) else math.min(0.12, t * 0.02)
	shown += (want - shown) * math.min(1, dt * 4)
	fill.Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1)
	tip.Text = TIPS[math.floor(t / 4.5) % #TIPS + 1]
	if boot:GetAttribute("Done") then
		conn:Disconnect()
		local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad)
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, info, { TextTransparency = 1 }):Play()
			elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
				TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
			end
		end
		task.delay(1.2, function()
			gui:Destroy()
		end)
	end
end)
