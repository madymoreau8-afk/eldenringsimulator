--!strict
-- Pictogrammes au trait, dessinés avec des Frames sur une grille 24×24 : aucun glyphe manquant, aucune image à charger.
local Icon = {}

type Shape = { number } -- 5 valeurs = trait (x1, y1, x2, y2, épaisseur) ; 3 valeurs = disque (x, y, rayon)
local DEF: { [string]: { Shape } } = {}
local W = 2.1

local function line(o: { Shape }, x1: number, y1: number, x2: number, y2: number, w: number?)
	table.insert(o, { x1, y1, x2, y2, w or W })
end
local function poly(o: { Shape }, p: { number }, closed: boolean?, w: number?)
	for i = 1, #p - 3, 2 do
		line(o, p[i], p[i + 1], p[i + 2], p[i + 3], w)
	end
	if closed then
		line(o, p[#p - 1], p[#p], p[1], p[2], w)
	end
end
local function arc(o: { Shape }, x: number, y: number, r: number, a0: number, a1: number, n: number, w: number?)
	local p = {}
	for i = 0, n do
		local a = math.rad(a0 + (a1 - a0) * i / n)
		table.insert(p, x + math.cos(a) * r)
		table.insert(p, y + math.sin(a) * r)
	end
	poly(o, p, false, w)
end
local function dot(o: { Shape }, x: number, y: number, r: number)
	table.insert(o, { x, y, r })
end
local function def(name: string, f: ({ Shape }) -> ())
	local o = {}
	f(o)
	DEF[name] = o
end

-- Repères
def("echo", function(o)
	poly(o, { 12, 2.5, 20, 12, 12, 21.5, 4, 12 }, true, 1.9)
	line(o, 12, 9.4, 12, 14.6, 5)
end)
def("chime", function(o)
	poly(o, { 5, 17, 7.5, 14.5, 8.2, 8.5, 12, 5, 15.8, 8.5, 16.5, 14.5, 19, 17 }, true)
	dot(o, 12, 20, 1.9)
	line(o, 12, 2.6, 12, 5)
end)
def("skull", function(o)
	arc(o, 12, 10, 7, 150, 390, 9)
	poly(o, { 6, 13.5, 8, 16.5, 8, 20, 16, 20, 16, 16.5, 18, 13.5 })
	dot(o, 9.2, 11, 1.8)
	dot(o, 14.8, 11, 1.8)
	line(o, 12, 17.5, 12, 20, 1.5)
end)
def("cross", function(o)
	line(o, 6, 6, 18, 18, 2.6)
	line(o, 18, 6, 6, 18, 2.6)
end)
def("swords", function(o)
	for _, s in { 1, -1 } do
		line(o, 12 + 8 * s, 4, 12 - 6 * s, 18)
		line(o, 12 - 7.5 * s, 13.5, 12 - 2 * s, 19.5)
		line(o, 12 - 6 * s, 18, 12 - 8 * s, 20.5, 2.6)
	end
end)
def("me", function(o)
	poly(o, { 12, 3, 19, 20, 12, 16, 5, 20 }, true, 2.6)
	line(o, 12, 8, 12, 14, 5)
end)
-- Statistiques et actions
def("heart", function(o)
	poly(o, { 12, 20, 4.2, 12, 4, 8, 7, 5, 10, 5.6, 12, 8.4, 14, 5.6, 17, 5, 20, 8, 19.8, 12 }, true)
end)
def("breath", function(o)
	poly(o, { 12, 3, 17.4, 11, 17, 16, 12, 20.4, 7, 16, 6.6, 11 }, true)
	dot(o, 12, 15, 2)
end)
def("wing", function(o)
	poly(o, { 5, 12, 12, 5, 19, 12 })
	poly(o, { 5, 19, 12, 12, 19, 19 })
end)
def("hammer", function(o)
	line(o, 12, 9, 12, 21.5, 2.6)
	line(o, 7, 6.5, 17, 6.5, 6)
end)
def("sword", function(o)
	line(o, 19.5, 4, 9.5, 14.5, 2.8)
	line(o, 5.6, 12, 12, 18.4)
	line(o, 8.4, 15.6, 4.4, 19.8, 2.6)
end)
def("note", function(o)
	line(o, 14.5, 4, 14.5, 17)
	poly(o, { 14.5, 4, 19, 7, 19.4, 11 })
	dot(o, 11, 17.6, 3.7)
end)
def("flask", function(o)
	poly(o, { 9.6, 4, 9.6, 9, 5.6, 14, 6.6, 19, 10, 21, 14, 21, 17.4, 19, 18.4, 14, 14.4, 9, 14.4, 4 })
	line(o, 8.4, 3.4, 15.6, 3.4, 2.6)
	line(o, 9, 16.4, 15, 16.4, 5)
end)
def("dodge", function(o)
	line(o, 8, 12, 19, 12, 2.6)
	poly(o, { 13.5, 6, 19.6, 12, 13.5, 18 }, false, 2.6)
	line(o, 3.6, 7.6, 9, 7.6)
	line(o, 3.6, 16.4, 9, 16.4)
end)
def("shield", function(o)
	poly(o, { 5, 5.6, 12, 3, 19, 5.6, 18, 14, 12, 21, 6, 14 }, true)
	line(o, 12, 7, 12, 15.6)
end)
def("jump", function(o)
	line(o, 12, 5, 12, 16, 2.6)
	poly(o, { 6, 10, 12, 4, 18, 10 }, false, 2.6)
	line(o, 6, 20.4, 18, 20.4)
end)
def("lock", function(o)
	arc(o, 12, 12, 6.4, 0, 360, 12)
	dot(o, 12, 12, 1.9)
	line(o, 12, 2, 12, 5.6)
	line(o, 12, 18.4, 12, 22)
	line(o, 2, 12, 5.6, 12)
	line(o, 18.4, 12, 22, 12)
end)
def("hoof", function(o)
	arc(o, 12, 10.6, 7, 130, 410, 10, 3.4)
	line(o, 5.4, 19.4, 9, 19.4)
	line(o, 15, 19.4, 18.6, 19.4)
end)
def("act", function(o)
	line(o, 12, 4, 12, 14, 3.4)
	dot(o, 12, 19.4, 2.1)
end)
def("bag", function(o)
	for i = 0, 2 do
		line(o, 5, 6.5 + i * 5.5, 19, 6.5 + i * 5.5, 2.4)
	end
end)
def("map", function(o)
	poly(o, { 4, 6.5, 9.4, 4.5, 14.6, 6.5, 20, 4.5, 20, 17.5, 14.6, 19.5, 9.4, 17.5, 4, 19.5 }, true)
	line(o, 9.4, 4.5, 9.4, 17.5, 1.5)
	line(o, 14.6, 6.5, 14.6, 19.5, 1.5)
end)
def("charm", function(o)
	arc(o, 12, 13.6, 6.4, 0, 360, 12)
	poly(o, { 8, 8.4, 12, 2.6, 16, 8.4 }, false, 1.7)
	dot(o, 12, 13.6, 2.4)
end)
-- Compétences et chants
def("dash", function(o)
	poly(o, { 4, 5, 11, 12, 4, 19 }, false, 2.6)
	poly(o, { 12, 5, 19, 12, 12, 19 }, false, 2.6)
end)
def("flurry", function(o)
	for i = -1, 1 do
		line(o, 4 + math.abs(i) * 3, 12 + i * 6, 17 + math.abs(i) * -2, 12 + i * 6)
		dot(o, 19 - math.abs(i) * 2, 12 + i * 6, 1.8)
	end
end)
def("wave", function(o)
	for i = 0, 2 do
		poly(o, { 3, 8 + i * 5, 7.5, 5 + i * 5, 12, 8 + i * 5, 16.5, 5 + i * 5, 21, 8 + i * 5 })
	end
end)
def("lance", function(o)
	line(o, 4, 20, 16, 8, 2.4)
	poly(o, { 12.4, 5.6, 20.4, 3.6, 18.4, 11.6 }, true, 2.4)
end)
def("spin", function(o)
	arc(o, 12, 12, 8, -60, 220, 11, 2.6)
	poly(o, { 10.6, 1.8, 16.4, 5.2, 12.8, 10.4 }, false, 2.4)
end)
def("iai", function(o)
	line(o, 3.4, 20.6, 20.6, 3.4, 2.8)
	line(o, 5, 11, 11, 5, 1.5)
	line(o, 13, 19, 19, 13, 1.5)
end)
def("quake", function(o)
	for i = 0, 7 do
		local a = math.rad(i * 45)
		line(o, 12 + math.cos(a) * 4.4, 12 + math.sin(a) * 4.4, 12 + math.cos(a) * 9.6, 12 + math.sin(a) * 9.6, if i % 2 == 0 then 2.8 else 1.8)
	end
	dot(o, 12, 12, 2.2)
end)
def("orbs", function(o)
	for i = 0, 4 do
		local a = math.rad(-90 + i * 72)
		dot(o, 12 + math.cos(a) * 7.4, 12 + math.sin(a) * 7.4, 2.7)
	end
end)
def("ink", function(o)
	poly(o, { 3.4, 16, 6.4, 8.4, 9.6, 8, 11, 14.6, 14, 15, 16.4, 7, 20.6, 5 }, false, 2.6)
	dot(o, 18, 18, 2)
	dot(o, 13, 20, 1.3)
end)
def("rings", function(o)
	arc(o, 12, 12, 9, 0, 360, 14, 1.7)
	arc(o, 12, 12, 5, 0, 360, 10)
	dot(o, 12, 12, 1.7)
end)
def("heal", function(o)
	line(o, 12, 4, 12, 20, 4.4)
	line(o, 4, 12, 20, 12, 4.4)
end)
def("swarm", function(o)
	for _, p in { { 6, 8 }, { 16, 7 }, { 11, 18 } } do
		dot(o, p[1], p[2], 2.6)
		line(o, p[1] + 1.8, p[2], p[1] + 1.8, p[2] - 5.4, 1.6)
	end
end)
def("rise", function(o)
	for i = 0, 3 do
		line(o, 5 + i * 4.7, 20, 5 + i * 4.7, 16 - i * 3.8, 2.8)
	end
end)

local ROUND = UDim.new(0.5, 0)
local function fill(f: Frame, name: string, color: Color3)
	for _, s in DEF[name] or DEF.echo do
		local p = Instance.new("Frame")
		p.BorderSizePixel = 0
		p.BackgroundColor3 = color
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		if #s == 3 then
			p.Position = UDim2.fromScale(s[1] / 24, s[2] / 24)
			p.Size = UDim2.fromScale(s[3] / 12, s[3] / 12)
		else
			local dx, dy = s[3] - s[1], s[4] - s[2]
			p.Position = UDim2.fromScale((s[1] + s[3]) / 48, (s[2] + s[4]) / 48)
			p.Size = UDim2.fromScale((math.sqrt(dx * dx + dy * dy) + s[5] * 0.7) / 24, s[5] / 24)
			p.Rotation = math.deg(math.atan2(dy, dx))
		end
		local c = Instance.new("UICorner")
		c.CornerRadius = ROUND
		c.Parent = p
		p.Parent = f
	end
end

function Icon.new(name: string, size: number, color: Color3, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(size, size)
	if props then
		for k, v in props do
			if k ~= "Parent" then
				(f :: any)[k] = v
			end
		end
	end
	fill(f, name, color)
	f.Name = name
	if props and props.Parent then
		f.Parent = props.Parent
	end
	return f
end
function Icon.set(f: Frame, name: string, color: Color3)
	if f.Name == name then
		return
	end
	f:ClearAllChildren()
	f.Name = name
	fill(f, name, color)
end
function Icon.fade(f: Frame, t: number)
	for _, p in f:GetChildren() do
		(p :: Frame).BackgroundTransparency = t
	end
end
Icon.has = function(name: string): boolean
	return DEF[name] ~= nil
end

return Icon
