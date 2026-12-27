--!strict
-- Carte gravée : le relief est échantillonné, quantifié en teintes et fusionné en bandes horizontales.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Loc)
local Height = require(Shared.World.Height)
local Layout = require(Shared.World.Layout)
local Config = require(Shared.Config)
local Kit = require(script.Parent.Kit)
local Icon = require(script.Parent.Icon)
local State = require(script.Parent.Parent.Core.State)
local Audio = require(script.Parent.Parent.Controllers.Audio)

local Map = {}
local new, c, t = Kit.new, Kit.c, Loc.t
local R = Config.WORLD_R
local N = 92
local rgb = Color3.fromRGB
local BASE = { lin = rgb(150, 138, 100), encre = rgb(82, 70, 116), braise = rgb(138, 76, 58), givre = rgb(168, 184, 204), cite = rgb(92, 132, 132) }
local tiles: { { y: number, x: number, w: number, c: Color3 } }?

local function compute(): { any }
	local out = {}
	for j = 0, N - 1 do
		local z = -R + (j + 0.5) / N * 2 * R
		local run: any = nil
		for i = 0, N - 1 do
			local x = -R + (i + 0.5) / N * 2 * R
			local h = Height.sample(x, z)
			local col: Color3?
			if h > 0.5 then
				local b = BASE[Height.region(x, z)]
				-- ombrage par pente, bandes d'altitude
				local dx = h - Height.at(x + 14, z + 14)
				local shade = math.floor(math.clamp(dx / 16, -1, 1) * 3 + 0.5) / 3
				local band = math.floor(h / 22) * 0.045
				col = b:Lerp(if shade > 0 then c.night else rgb(255, 246, 226), math.abs(shade) * 0.42 + (if shade <= 0 then band * 0.5 else 0))
			elseif h > -5 then
				col = rgb(58, 104, 114)
			end
			if run and col and run.c == col then
				run.w += 1
			else
				if run then
					table.insert(out, run)
				end
				run = if col then { y = j, x = i, w = 1, c = col } else nil
			end
		end
		if run then
			table.insert(out, run)
		end
	end
	return out
end

local function at(x: number, z: number): UDim2
	return UDim2.fromScale((x + R) / (2 * R), (z + R) / (2 * R))
end

-- travel : carillons cliquables. Retourne une fonction de mise à jour.
function Map.build(parent: Instance, size: number, travel: ((string) -> ())?): (number) -> ()
	if not tiles then
		tiles = compute()
	end
	local f = new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundColor3 = rgb(26, 44, 58), Parent = parent }, { Kit.corner(8), Kit.stroke(c.bronze, 2, 0.2) })
	local k = 1 / N
	for _, r in tiles :: any do
		new("Frame", { Position = UDim2.fromScale(r.x * k, r.y * k), Size = UDim2.new(r.w * k, 1, k, 1), BackgroundColor3 = r.c, Parent = f })
	end
	-- routes : segments continus entre un nœud sur trois
	for _, list in Height.pathNodes do
		local a: any = nil
		for i, nd: any in list do
			if a == nil then
				a = nd
			elseif i % 3 == 0 or i == #list then
				local u, v = (nd.x - a.x) / (2 * R) * size, (nd.z - a.z) / (2 * R) * size
				new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = at((a.x + nd.x) / 2, (a.z + nd.z) / 2), Size = UDim2.fromOffset(math.sqrt(u * u + v * v) + 1.5, 2.4), Rotation = math.deg(math.atan2(v, u)), BackgroundColor3 = rgb(236, 208, 152), BackgroundTransparency = 0.12, Parent = f })
				a = nd
			end
		end
	end
	local p = State.prof
	local function icon(x: number, z: number, name: string, col: Color3, sz: number): Frame
		local disc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = at(x, z), Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = c.night, BackgroundTransparency = 0.22, ZIndex = 3, Parent = f }, { Kit.corner(sz) })
		Icon.new(name, sz * 0.74, col, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = disc })
		return disc
	end
	for _, b in Layout.bosses do
		icon(b.x, b.z, if p.bosses[b.id] then "cross" else "skull", if p.bosses[b.id] then c.dim else c.coral, 30)
	end
	for _, tr in Layout.trials do
		icon(tr.x, tr.z, "swords", if p.trials[tr.id] then c.teal else c.bronze, 25)
	end
	if p.lost then
		icon(p.lost.x, p.lost.z, "echo", c.coral, 27)
	end
	local tip = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(size, 28), Font = Kit.TITLE, TextSize = 26, ZIndex = 5, Parent = f }, { Kit.ink(2, 0) })
	for _, s in Layout.shrines do
		local known = p.shrines[s.id] == true
		if known then
			local b: TextButton = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = at(s.x, s.z), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = c.night, BackgroundTransparency = 0.1, ZIndex = 4, Selectable = travel ~= nil, Parent = f }, { Kit.corner(20), Kit.stroke(c.teal, 1.5, 0.1) })
			Icon.new("chime", 21, c.teal, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = b })
			local function show()
				tip.Text = t(s.name)
				Kit.tween(b, 0.15, { Size = UDim2.fromOffset(38, 38) })
				Audio.play("ui")
			end
			local function hide()
				Kit.tween(b, 0.15, { Size = UDim2.fromOffset(30, 30) })
			end
			b.MouseEnter:Connect(show)
			b.SelectionGained:Connect(show)
			b.MouseLeave:Connect(hide)
			b.SelectionLost:Connect(hide)
			if travel then
				b.Activated:Connect(function()
					travel(s.id)
				end)
			end
		else
			icon(s.x, s.z, "chime", c.dim, 22)
		end
	end
	local meA = icon(0, 0, "me", rgb(255, 255, 255), 27)
	meA.ZIndex = 6
		return function()
		meA.Position = at(State.pos.X, State.pos.Z)
		meA.Rotation = -math.deg(State.yaw)
	end
end

return Map
