--!strict
-- Affichage de jeu : sobre au repos, expressif à l'impact.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Loc = require(Shared.Loc)
local Regions = require(Shared.Defs.Regions)
local Enemies = require(Shared.Defs.Enemies)
local Weapons = require(Shared.Defs.Weapons)
local Skills = require(Shared.Defs.Skills)
local Items = require(Shared.Defs.Items)
local Quests = require(Shared.Defs.Quests)
local Layout = require(Shared.World.Layout)
local Formula = require(Shared.Combat.Formula)
local Clock = require(Shared.Clock)
local Kit = require(script.Parent.Kit)
local Icon = require(script.Parent.Icon)
local State = require(script.Parent.Parent.Core.State)
local Controllers = script.Parent.Parent.Controllers
local Input = require(Controllers.Input)
local Camera = require(Controllers.Camera)
local Audio = require(Controllers.Audio)
local Foes = require(Controllers.Foes)

local H = {}
H.onTrial = nil :: any
local new, c, t = Kit.new, Kit.c, Loc.t
local rgb = Color3.fromRGB
local UD = UDim2.fromOffset
local gui: ScreenGui, over: ScreenGui, top: ScreenGui
local ui: any = {}
local shown = { hp = 1, lagHp = 1, fp = 1, st = 1, echo = 0, res = 0, boss = 1, bossLag = 1 }
local combo, comboT = 0, 0
local bossF: any = nil

local function bar(parent: Instance, y: number, h: number, col: Color3, col2: Color3): any
	local f = new("Frame", { Position = UD(74, y), Size = UD(300, h), BackgroundColor3 = c.night, BackgroundTransparency = 0.25, Parent = parent }, { Kit.corner(3), Kit.stroke(c.line, 1, 0.3) })
	local lag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(244, 214, 150), Parent = f }, { Kit.corner(3) })
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = f }, { Kit.corner(3), Kit.grad(col, col2, 90) })
	return { f = f, fill = fill, lag = lag }
end

local function slot(parent: Instance, x: number, w: number): any
	local f = new("Frame", { Position = UD(x, 78), Size = UD(w, 44), BackgroundColor3 = c.night, BackgroundTransparency = 0.35, Parent = parent }, { Kit.corner(6), Kit.stroke(c.line, 1, 0.4) })
	local icon = Icon.new("flask", 28, c.coral, { Position = UD(8, 8), Parent = f })
	local txt = new("TextLabel", { Position = UD(42, 0), Size = UDim2.new(1, -46, 0.56, 0), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	local key = new("TextLabel", { Position = UDim2.new(0, 42, 0.52, 0), Size = UDim2.new(1, -46, 0.42, 0), TextSize = 12, TextColor3 = c.dim, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	return { f = f, icon = icon, txt = txt, key = key }
end

-- Vignettes de bord -------------------------------------------------------------------------------------------------
local function vignette(col: Color3, z: number): { Frame }
	local out = {}
	for i, d in { { 0, 0, 1, 0.34, 90 }, { 0, 0.66, 1, 0.34, 270 }, { 0, 0, 0.24, 1, 0 }, { 0.76, 0, 0.24, 1, 180 } } do
		out[i] = new("Frame", { Position = UDim2.fromScale(d[1], d[2]), Size = UDim2.fromScale(d[3], d[4]), BackgroundColor3 = col, BackgroundTransparency = 1, ZIndex = z, Parent = over }, { Kit.fade(d[5], 0, 0, 1, 1) })
	end
	return out
end

function H.init()
	gui = Kit.screen("Hud", 5)
	over = Kit.screen("Overlay", 4)
	top = Kit.screen("Toast", 30)
	ui.gui = gui

	-- Vitalité
	local v = Kit.anchor(gui, 0, 1, 480, 150, 26, -20)
	ui.vit = v
	ui.hp = bar(v, 6, 17, rgb(236, 92, 88), rgb(166, 36, 52))
	ui.fp = bar(v, 28, 12, rgb(112, 178, 255), rgb(46, 92, 196))
	ui.st = bar(v, 45, 12, rgb(246, 206, 118), rgb(190, 130, 48))
	-- Résonance : cloche à trois paliers
	local r = new("Frame", { Position = UD(0, 0), Size = UD(62, 62), BackgroundColor3 = c.night, BackgroundTransparency = 0.2, Parent = v }, { Kit.corner(31), Kit.stroke(c.line, 2, 0.1) })
	ui.resFill = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.fromScale(1, 1), BackgroundColor3 = c.teal, BackgroundTransparency = 0.45, Parent = r }, { Kit.corner(31) })
	ui.resGrad = Kit.fade(270, 0, 0, 0.5, 0, 0.501, 1, 1, 1)
	ui.resGrad.Parent = ui.resFill
	ui.resTxt = new("TextLabel", { Size = UDim2.fromScale(1, 1), Font = Kit.TITLE, TextSize = 34, Text = "—", Parent = r }, { Kit.ink(2, 0.2) })
	ui.resRing = r
	ui.resHint = new("TextLabel", { Position = UD(-10, 60), Size = UD(84, 16), TextSize = 13, TextColor3 = c.teal, Parent = v }, { Kit.ink() })

	ui.flask = slot(v, 74, 84)
	ui.skill = slot(v, 164, 146)
	ui.chant = slot(v, 316, 152)
	ui.flask.txt.TextSize = 22
	ui.flask.txt.Font = Kit.TITLE
	ui.build = new("Frame", { Position = UD(74, -20), Size = UD(300, 20), BackgroundTransparency = 1, Parent = v }, { Kit.list(4, true) })
	ui.bld = {}
	for k, st in Formula.status :: any do
		local f = new("Frame", { Size = UD(74, 7), BackgroundColor3 = c.night, BackgroundTransparency = 0.3, Visible = false, Parent = ui.build }, { Kit.corner(3) })
		ui.bld[k] = { f = f, b = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = st.color, Parent = f }, { Kit.corner(3) }) }
	end

	-- Échos
	local e = Kit.anchor(gui, 1, 1, 260, 60, -26, -22)
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = c.night, BackgroundTransparency = 0.35, Parent = e }, { Kit.fade(0, 0, 1, 0.6, 0.25, 1, 0) })
	ui.echo = new("TextLabel", { Position = UD(0, 4), Size = UDim2.new(1, -52, 1, -8), Font = Kit.TITLE, TextSize = 38, TextXAlignment = Enum.TextXAlignment.Right, Text = "0", Parent = e }, { Kit.ink() })
	Icon.new("echo", 32, c.teal, { Position = UDim2.new(1, -42, 0, 13), Parent = e })
	ui.gain = new("TextLabel", { Position = UD(0, -26), Size = UDim2.new(1, -52, 0, 26), Font = Kit.TITLE, TextSize = 24, TextColor3 = c.teal, TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 1, Parent = e }, { Kit.ink(1.5, 1) })

	-- Boussole
	local cp = Kit.anchor(gui, 0.5, 0, 520, 40, 0, 14)
	ui.compass = cp
	cp.ClipsDescendants = true
	new("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = c.bronze, Parent = cp }, { Kit.fade(0, 0, 1, 0.5, 0.2, 1, 1) })
	new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UD(2, 9), BackgroundColor3 = c.teal, Parent = cp })
	ui.marks = {}
	local function mark(text: string, size: number, col: Color3): TextLabel
		return new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UD(60, 30), Text = text, TextSize = size, TextColor3 = col, Font = Kit.TITLE, Parent = cp }, { Kit.ink() })
	end
	for i, d in { "N", "·", "E", "·", "S", "·", "O", "·" } do
		local txt = if d == "O" and Loc.lang == 2 then "W" else d
		table.insert(ui.marks, { l = mark(txt, if d == "·" then 20 else 26, c.text), a = -(i - 1) * math.pi / 4 })
	end
	local function pin(name: string, col: Color3): Frame
		return Icon.new(name, 24, col, { AnchorPoint = Vector2.new(0.5, 0.5), Parent = cp })
	end
	ui.questMark = pin("chime", c.teal)
	ui.lostMark = pin("echo", c.coral)

	-- Quête
	local q = Kit.anchor(gui, 1, 0, 340, 90, -26, 62)
	ui.quest = new("TextLabel", { Size = UD(340, 24), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Parent = q }, { Kit.ink() })
	ui.bounty = new("TextLabel", { Position = UD(0, 26), Size = UD(340, 20), TextSize = 16, TextColor3 = rgb(206, 200, 192), TextXAlignment = Enum.TextXAlignment.Right, Parent = q }, { Kit.ink(1, 0.4) })
	ui.event = new("TextLabel", { Position = UD(0, 48), Size = UD(340, 22), TextSize = 17, TextColor3 = c.teal, TextXAlignment = Enum.TextXAlignment.Right, Parent = q }, { Kit.ink() })

	-- Boss
	local b = Kit.anchor(gui, 0.5, 0, 680, 60, 0, 60)
	ui.boss = b
	b.Visible = false
	ui.bossName = new("TextLabel", { Size = UDim2.new(1, 0, 0, 34), Font = Kit.TITLE, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Left, Parent = b }, { Kit.ink(2, 0.2) })
	ui.bossDmg = new("TextLabel", { Size = UDim2.new(1, 0, 0, 34), Font = Kit.TITLE, TextSize = 26, TextColor3 = c.bronze, TextXAlignment = Enum.TextXAlignment.Right, Parent = b }, { Kit.ink(2, 0.2) })
	local bb = new("Frame", { Position = UD(0, 36), Size = UDim2.new(1, 0, 0, 13), BackgroundColor3 = c.night, BackgroundTransparency = 0.2, Parent = b }, { Kit.corner(3), Kit.stroke(c.bronze, 1, 0.2) })
	ui.bossLag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(244, 214, 150), Parent = bb }, { Kit.corner(3) })
	ui.bossHp = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bb }, { Kit.corner(3), Kit.grad(rgb(232, 84, 80), rgb(138, 26, 46), 90) })
	ui.bossSt = new("Frame", { Position = UD(0, 52), Size = UDim2.new(0, 0, 0, 4), BackgroundColor3 = c.teal, Parent = b }, { Kit.corner(2) })

	-- Centre
	local m = Kit.anchor(gui, 0.5, 1, 600, 40, 0, -64)
	ui.prompt = new("TextLabel", { Size = UDim2.fromScale(1, 1), TextSize = 21, TextTransparency = 1, Parent = m }, { Kit.ink(1.6, 1) })
	local ban = Kit.anchor(gui, 0.5, 0, 900, 160, 0, 150)
	ui.ban = new("TextLabel", { Size = UD(900, 84), Font = Kit.TITLE, TextSize = 74, TextTransparency = 1, Parent = ban }, { Kit.ink(2, 1) })
	ui.banLine = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UD(0, 1), BackgroundColor3 = c.bronze, Parent = ban })
	ui.banSub = new("TextLabel", { Position = UD(0, 94), Size = UD(900, 30), TextSize = 22, TextColor3 = c.text, TextTransparency = 1, Parent = ban }, { Kit.ink(1.5, 1) })
	local cb = Kit.anchor(gui, 1, 0.5, 260, 120, -46, 40)
	ui.combo = new("TextLabel", { Size = UD(260, 74), Font = Kit.TITLE, TextSize = 68, TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 1, Parent = cb }, { Kit.ink(2, 1) })
	ui.comboSub = new("TextLabel", { Position = UD(0, 68), Size = UD(260, 24), TextSize = 18, TextColor3 = c.teal, TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 1, Parent = cb }, { Kit.ink(1.5, 1) })
	local feed = Kit.anchor(top, 1, 1, 320, 300, -26, -96)
	ui.feed = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = feed }, {
		new("UIListLayout", { Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local toast = Kit.anchor(top, 0.5, 0, 900, 40, 0, 292)
	ui.toast = new("TextLabel", { Size = UDim2.fromScale(1, 1), TextSize = 22, TextColor3 = c.bronze, TextTransparency = 1, Parent = toast }, { Kit.ink(1.6, 1) })

	-- Repère de verrouillage
	ui.ret = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UD(12, 12), Rotation = 45, BackgroundTransparency = 0.2, BackgroundColor3 = c.teal, Visible = false, Parent = gui }, { Kit.stroke(c.night, 2, 0.2) })

	ui.red = vignette(rgb(170, 24, 40), 1)
	ui.dark = vignette(rgb(8, 8, 16), 1)
	ui.tealV = vignette(rgb(40, 170, 160), 1)
	for _, f in ui.dark do
		f.BackgroundTransparency = 0.55
	end
	-- Bandes de cinéma
	ui.bars = {
		new("Frame", { Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(), ZIndex = 5, Parent = over }),
		new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(), ZIndex = 5, Parent = over }),
	}
	-- Grand message (mort, victoire)
	ui.bigBg = new("Frame", { Position = UDim2.fromScale(0, 0.36), Size = UDim2.fromScale(1, 0.28), BackgroundColor3 = c.night, BackgroundTransparency = 1, ZIndex = 8, Parent = over }, { Kit.fade(90, 0, 1, 0.3, 0, 0.7, 0, 1, 1) })
	local big = Kit.anchor(over, 0.5, 0.5, 1200, 200)
	big.ZIndex = 9
	ui.big = new("TextLabel", { Size = UDim2.new(1, 0, 0, 130), Font = Kit.TITLE, TextSize = 116, TextTransparency = 1, ZIndex = 9, Parent = big })
	ui.bigSub = new("TextLabel", { Position = UD(0, 128), Size = UDim2.new(1, 0, 0, 30), TextSize = 22, TextColor3 = c.dim, TextTransparency = 1, ZIndex = 9, Parent = big })
	ui.black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, ZIndex = 20, Parent = over })

	H.bind()
end

-- Messages animés ----------------------------------------------------------------------------------------------------
local banT = 0
function H.banner(title: string, sub: string, col: Color3?, hold: number?)
	banT += 1
	local id = banT
	ui.ban.Text, ui.banSub.Text = title, sub
	ui.ban.TextColor3 = col or c.text
	ui.ban.TextTransparency, ui.banSub.TextTransparency = 1, 1
	ui.banLine.Size = UD(0, 1)
	ui.ban.Position = UD(0, 14)
	Kit.tween(ui.ban, 1.1, { TextTransparency = 0, Position = UD(0, 0) })
	Kit.tween(ui.ban.UIStroke, 1.1, { Transparency = 0.3 })
	Kit.tween(ui.banLine, 1.4, { Size = UD(460, 1), BackgroundTransparency = 0 })
	Kit.tween(ui.banSub, 1.6, { TextTransparency = 0 })
	Kit.tween(ui.banSub.UIStroke, 1.6, { Transparency = 0.4 })
	task.delay(hold or 3.4, function()
		if banT == id then
			for _, i in { ui.ban, ui.banSub } do
				Kit.tween(i, 1, { TextTransparency = 1 })
				Kit.tween(i.UIStroke, 1, { Transparency = 1 })
			end
			Kit.tween(ui.banLine, 1, { Size = UD(0, 1), BackgroundTransparency = 1 })
		end
	end)
end
local bigT = 0
function H.big(title: string, sub: string, col: Color3, hold: number)
	bigT += 1
	local id = bigT
	ui.big.Text, ui.bigSub.Text, ui.big.TextColor3 = title, sub, col
	ui.big.TextSize = 96
	Kit.tween(ui.big, hold + 1, { TextSize = 122 }, Enum.EasingStyle.Quad)
	Kit.tween(ui.big, 0.8, { TextTransparency = 0 })
	Kit.tween(ui.bigSub, 1.4, { TextTransparency = 0 })
	Kit.tween(ui.bigBg, 0.8, { BackgroundTransparency = 0.18 })
	task.delay(hold, function()
		if bigT == id then
			Kit.tween(ui.big, 0.9, { TextTransparency = 1 })
			Kit.tween(ui.bigSub, 0.9, { TextTransparency = 1 })
			Kit.tween(ui.bigBg, 0.9, { BackgroundTransparency = 1 })
		end
	end)
end
local toastT = 0
function H.toast(text: string, col: Color3?)
	toastT += 1
	local id = toastT
	ui.toast.Text = text
	-- menu ouvert : le message monte au-dessus de la fenêtre
	ui.toast.Parent.Position = UDim2.new(0.5, 0, 0, if State.menu then 8 else 292)
	ui.toast.TextColor3 = col or c.bronze
	Kit.tween(ui.toast, 0.2, { TextTransparency = 0 })
	Kit.tween(ui.toast.UIStroke, 0.2, { Transparency = 0.3 })
	task.delay(2.4, function()
		if toastT == id then
			Kit.tween(ui.toast, 0.6, { TextTransparency = 1 })
			Kit.tween(ui.toast.UIStroke, 0.6, { Transparency = 1 })
		end
	end)
end
local lastPrompt = ""
function H.prompt(text: string?)
	local s = text or ""
	if s == lastPrompt then
		return
	end
	lastPrompt = s
	if s ~= "" then
		ui.prompt.Text = s
	end
	Kit.tween(ui.prompt, 0.18, { TextTransparency = if s == "" then 1 else 0 })
	Kit.tween(ui.prompt.UIStroke, 0.18, { Transparency = if s == "" then 1 else 0.25 })
end
function H.black(on: boolean, t0: number)
	Kit.tween(ui.black, t0, { BackgroundTransparency = if on then 0 else 1 }, Enum.EasingStyle.Quad)
end
local cinema = false
function H.cinema(on: boolean)
	cinema = on
	for _, f in ui.bars do
		Kit.tween(f, 0.7, { Size = UDim2.fromScale(1, if on then 0.1 else 0) })
	end
end

local function pulse(list: { Frame }, peak: number, dur: number)
	for _, f in list do
		f.BackgroundTransparency = peak
		Kit.tween(f, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end
end

local KIND = { weapon = Weapons, charm = Items.charms, armor = Items.armors, mat = Items.mats, chant = Skills }
function H.itemInfo(kind: string, id: string): (string, Color3, number)
	local d = (KIND :: any)[kind][id]
	local rar = d.rarity or 3
	return t(d.name), Items.rarity[rar].color, rar
end
local order = 0
local function loot(kind: string, id: string, n: number, isNew: boolean)
	local name, col, rar = H.itemInfo(kind, id)
	order += 1
	local big = kind ~= "mat"
	local f = new("Frame", { Size = UD(300, if big then 52 else 34), BackgroundColor3 = c.night, BackgroundTransparency = 0.2, LayoutOrder = order, Parent = ui.feed }, { Kit.corner(6), Kit.stroke(col, if big then 2 else 1, 0.2) })
	local g = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = col, BackgroundTransparency = if big then 0.55 else 0.85, Parent = f }, { Kit.corner(6), Kit.fade(0, 0, 0, 0.8, 1, 1, 1) })
	new("TextLabel", { Position = UD(14, 0), Size = UDim2.new(1, -20, if big then 0.62 else 1, 0), Text = name .. (if n > 1 then "  ×" .. n else ""), TextSize = if big then 22 else 18, Font = if big then Kit.TITLE else Kit.TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	if big then
		new("TextLabel", { Position = UDim2.new(0, 14, 0.58, 0), Size = UDim2.new(1, -20, 0.36, 0), Text = t(Items.rarity[rar].name) .. (if isNew then "" else "  ·  " .. t({ "doublon", "duplicate" })), TextSize = 14, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		Audio.play("level", nil, 0.6 + rar * 0.08, 0.9 + rar * 0.1)
		if rar >= 3 then
			pulse(ui.tealV, 0.35, 0.9)
		end
	else
		Audio.play("loot", nil, 0.6)
	end
	local s = new("UIScale", { Scale = 0.6, Parent = f })
	Kit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	Kit.tween(g, 1.2, { BackgroundTransparency = if big then 0.8 else 0.95 })
	task.delay(if big then 5 else 3, function()
		Kit.tween(s, 0.25, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.26)
		f:Destroy()
	end)
end

local ROMAN = { "I", "II", "III" }
local function keyed(a: string, fp: number): string
	local l = Input.label(a)
	return if l == "" then tostring(fp) else l .. "  ·  " .. fp
end
function H.refreshSlots()
	local p = State.prof
	if not p then
		return
	end
	local sk = Skills[Weapons[p.weapon].skill]
	Icon.set(ui.skill.icon, sk.icon, c.teal)
	ui.skill.txt.Text = t(sk.name)
	ui.skill.key.Text = keyed("skill", sk.fp)
	local ch = Skills[p.chant]
	Icon.set(ui.chant.icon, ch.icon, c.teal)
	ui.chant.txt.Text = t(ch.name)
	ui.chant.key.Text = keyed("chant", ch.fp)
	ui.flask.key.Text = Input.label("drink")
	local q = Quests.main[p.quest]
	ui.quest.Text = if q then t(q.t) .. (if q.n then ("  %d/%d"):format(p.qn, q.n) else "") else ""
	local b = Quests.bounty[p.bounty.i]
	ui.bounty.Text = if b then ("%s  %d/%d"):format(t(b.t), p.bounty.n, b.n) else ""
end

-- Cible de la quête en cours, pour la boussole
function H.questTarget(): Vector3?
	local p = State.prof
	local q = p and Quests.main[p.quest]
	if not q then
		return nil
	end
	local id = q.id
	if id:sub(1, 5) == "boss:" then
		for _, b in Layout.bosses do
			if b.id == id:sub(6) then
				return Vector3.new(b.x, 0, b.z)
			end
		end
	elseif id == "rest" or id == "cycle" then
		return Vector3.new(0, 0, 880)
	elseif id == "kill" then
		return Vector3.new(30, 0, 740)
	elseif id == "level" then
		return Vector3.new(-9, 0, 868)
	elseif id == "upgrade" then
		return Vector3.new(24, 0, 884)
	end
	return nil
end

function H.bind()
	State.on("struck", function(big)
		pulse(ui.red, if big then 0.05 else 0.25, 0.55)
		combo = 0
	end)
	State.on("combo", function()
		combo += 1
		comboT = os.clock()
		if combo >= 3 then
			ui.combo.Text = "×" .. combo
			ui.combo.TextSize = 84
			ui.combo.TextTransparency = 0
			ui.combo.UIStroke.Transparency = 0.2
			ui.comboSub.Text = t(if combo >= 30 then { "GLAS PARFAIT", "PERFECT TOLL" } elseif combo >= 18 then { "FRACASSANT", "SHATTERING" } elseif combo >= 9 then { "RÉSONANT", "RESONANT" } else { "enchaînement", "chain" })
			ui.comboSub.TextTransparency = 0
			ui.comboSub.UIStroke.Transparency = 0.3
			ui.combo.TextColor3 = if combo >= 30 then c.coral elseif combo >= 18 then c.bronze elseif combo >= 9 then c.teal else c.text
			Kit.tween(ui.combo, 0.25, { TextSize = 66 }, Enum.EasingStyle.Back)
		end
	end)
	State.on("perfect", function(kind)
		pulse(ui.tealV, 0.2, 0.6)
		H.toast(t(if kind == "parry" then { "PARADE PARFAITE", "PERFECT PARRY" } else { "ESQUIVE PARFAITE", "PERFECT DODGE" }), c.teal)
	end)
	State.on("canexec", function()
		H.toast(t({ "POSTURE BRISÉE — exécute-le", "STANCE BROKEN — execute" }) .. "  " .. Input.tag("light"), rgb(255, 226, 130))
	end)
	State.on("guardbreak", function()
		H.toast(t({ "GARDE BRISÉE", "GUARD BROKEN" }), c.bad)
	end)
	State.on("nostam", function()
		ui.st.f.UIStroke.Color = c.bad
		Kit.tween(ui.st.f.UIStroke, 0.5, { Color = c.line })
	end)
	State.on("nofp", function()
		ui.fp.f.UIStroke.Color = c.bad
		Kit.tween(ui.fp.f.UIStroke, 0.5, { Color = c.line })
		Audio.play("uiBack")
	end)
	State.on("nores", function()
		H.toast(t({ "Le Glas exige une Résonance III", "The Toll requires Resonance III" }), c.dim)
	end)
	State.on("noflask", function()
		Audio.play("uiBack")
	end)
	State.on("prof", H.refreshSlots)
	Net.on("toast", function(txt)
		H.toast(t(txt))
	end)
	Net.on("tier", function(n: number)
		H.toast(t({ "RÉSONANCE ", "RESONANCE " }) .. ROMAN[n] .. (if n == 3 then "  —  " .. t({ "le Glas est prêt", "the Toll is ready" }) .. "  " .. Input.tag("toll") else ""), c.teal)
		Audio.play("perfect", nil, 0.8, 0.8 + n * 0.2)
		pulse(ui.tealV, 0.3, 0.8)
	end)
	Net.on("loot", loot)
	Net.on("refill", function()
		H.toast(t({ "Une fiole se remplit", "A flask refills" }), c.coral)
		Audio.play("heal", nil, 0.6)
	end)
	Net.on("status", function(kind)
		local st = Formula.status[kind :: any]
		H.toast(t(st.name), st.color)
		Audio.play("crit", nil, 0.7)
	end)
	Net.on("echo", function(total: number, gain: number)
		State.prof.echoes = total
		if gain > 0 then
			ui.gain.Text = "+" .. Kit.num(gain)
			ui.gain.TextTransparency, ui.gain.UIStroke.Transparency = 0, 0.3
			ui.gain.Position = UD(0, -14)
			Kit.tween(ui.gain, 0.3, { Position = UD(0, -28) }, Enum.EasingStyle.Back)
			Kit.tween(ui.gain, 1.8, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Kit.tween(ui.gain.UIStroke, 1.8, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Audio.play("echo")
		end
		State.emit("prof")
	end)
	Net.on("quest", function(kind: string, i: number)
		local q = if kind == "done" then Quests.main[i] else Quests.bounty[i]
		if q then
			H.toast(t(q.t) .. "  —  " .. t({ "accompli", "done" }), c.teal)
			Audio.play("level", nil, 0.7)
		end
	end)
	State.on("died", function()
		comboT = -9
		H.big(t({ "Le Glas sonne", "The Bell Tolls" }), t({ "Tes Échos t'attendent là où tu es tombé", "Your Echoes wait where you fell" }), rgb(196, 58, 62), 4)
		task.delay(3.9, function()
			H.black(true, 0.9)
		end)
	end)
	State.on("alive", function()
		H.black(false, 1.2)
	end)
	Net.on("bossdown", function(_, first: boolean)
		task.delay(1.2, function()
			H.big(t({ "Silence rendu", "Silence Restored" }), t(if first then { "Une voix de moins", "One voice fewer" } else { "Encore une fois", "Once again" }), rgb(236, 206, 140), 4.2)
			Audio.play("toll")
			Audio.play("level")
		end)
	end)
	H.onTrial = function(kind: string, _: any, a: any, b: any, first: any)
		if kind == "start" then
			H.banner(t({ "Épreuve du Glas", "Trial of the Toll" }), t({ "Reste dans le cercle", "Stay inside the circle" }), c.coral, 2)
			Audio.play("toll")
		elseif kind == "wave" then
			H.toast(t({ "Vague ", "Wave " }) .. a .. " / " .. b, c.coral)
			Audio.play("bell")
		elseif kind == "win" then
			H.big(t({ "Épreuve vaincue", "Trial Overcome" }), ("%.1f s   ·   %s %.1f s"):format(a, t({ "record", "best" }), b), c.coral, 3)
			Audio.play("level")
		else
			H.toast(t({ "Épreuve abandonnée", "Trial abandoned" }), c.dim)
		end
		local _ = first
	end
	Net.on("levelup", function(lv: number)
		H.toast(t({ "Niveau ", "Level " }) .. lv, c.teal)
		Audio.play("level")
		pulse(ui.tealV, 0.2, 1)
	end)
	Net.on("cycle", function(n: number)
		H.big(t({ "Cycle ", "Cycle " }) .. n + 1, t({ "La cloche recommence. Eux aussi.", "The bell begins again. So do they." }), c.teal, 4)
		Audio.play("toll")
	end)
	State.on("region", function(id: string)
		local r = Regions[id]
		H.banner(t(r.name), t(r.sub), r.accent)
		Audio.play("bell", nil, 0.7, 2 ^ (r.root / 12))
	end)
	State.on("bossintro", function(id: string, eid: number)
		local d: any = Enemies[id]
		bossF = eid
		shown.boss, shown.bossLag = 0, 0
		ui.bossName.Text = t(d.boss.title)
		ui.boss.Visible = true
		if d.boss.line then
			H.banner(t(d.boss.title), t(d.boss.line), Regions[d.boss.region].accent, 3.2)
		end
	end)
	State.on("bossover", function()
		bossF = nil
		task.delay(1, function()
			if not bossF then
				ui.boss.Visible = false
			end
		end)
	end)
	State.on("p2", function(f)
		if f.boss then
			local n = f.def.boss.p2Name
			if n then
				ui.bossName.Text = t(n)
				H.banner(t(n), "", c.teal, 2.4)
			end
		end
	end)
	local acc, accT = 0, 0
	State.on("dealt", function(f, dmg)
		if f.boss then
			local now = os.clock()
			acc = if now - accT < 1.6 then acc + dmg else dmg
			accT = now
			ui.bossDmg.Text = Kit.num(acc)
			ui.bossDmg.TextTransparency = 0
			Kit.tween(ui.bossDmg, 1.8, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function place(l: GuiObject, rel: number)
	local a = wrap(rel)
	l.Visible = math.abs(a) < 1.05
	l.Position = UDim2.fromScale(0.5 - a * 0.46, 0.45)
	if l:IsA("TextLabel") then
		l.TextTransparency = math.clamp((math.abs(a) - 0.6) / 0.45, 0, 1)
	end
end

local slowT = 0
function H.update(dt: number, cam: Camera)
	local v, p = State.vit, State.prof
	if not p then
		return
	end
	gui.Enabled = not cinema and State.menu == nil
	local k = 1 - math.exp(-dt * 14)
	local kl = 1 - math.exp(-dt * 3)
	-- longueur des barres proportionnelle aux statistiques
	local function width(m: number, base: number, full: number): number
		return math.clamp(190 + (m - base) / (full - base) * 210, 170, 420)
	end
	shown.hp += (v.hp / v.maxHp - shown.hp) * k
	shown.lagHp = if shown.hp > shown.lagHp then shown.hp else shown.lagHp + (shown.hp - shown.lagHp) * kl
	shown.fp += (v.fp / v.maxFp - shown.fp) * k
	shown.st += (State.stam / v.maxStam - shown.st) * (1 - math.exp(-dt * 24))
	ui.hp.f.Size = UD(width(v.maxHp, 320, 1220), 17)
	ui.fp.f.Size = UD(width(v.maxFp, 70, 260), 12)
	ui.st.f.Size = UD(width(v.maxStam, 100, 180), 12)
	ui.hp.fill.Size = UDim2.fromScale(math.clamp(shown.hp, 0, 1), 1)
	ui.hp.lag.Size = UDim2.fromScale(math.clamp(shown.lagHp, 0, 1), 1)
	ui.fp.fill.Size = UDim2.fromScale(math.clamp(shown.fp, 0, 1), 1)
	ui.fp.lag.Visible = false
	ui.st.fill.Size = UDim2.fromScale(math.clamp(shown.st, 0, 1), 1)
	ui.st.lag.Visible = false
	-- résonance
	shown.res += (v.res - shown.res) * k
	local tier = math.floor(v.res / Config.RES_TIER)
	local frac = if tier >= 3 then 1 else (shown.res % Config.RES_TIER) / Config.RES_TIER
	local e = math.clamp(frac, 0.002, 0.996)
	ui.resGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(e, 0), NumberSequenceKeypoint.new(math.min(0.999, e + 0.002), 1), NumberSequenceKeypoint.new(1, 1) })
	ui.resTxt.Text = if tier > 0 then ROMAN[math.min(3, tier)] else "·"
	local glow = if tier >= 3 then 0.5 + 0.5 * math.sin(os.clock() * 6) else 0
	ui.resRing.UIStroke.Color = c.line:Lerp(c.teal, math.max(glow, tier * 0.25))
	ui.resHint.Text = if tier >= 3 then Input.tag("toll") else ""
	ui.flask.txt.Text = tostring(v.flasks)
	for id, b in ui.bld do
		local x = (v.build and v.build[id]) or 0
		b.f.Visible = x > 1
		b.b.Size = UDim2.fromScale(math.clamp(x / 100, 0, 1), 1)
	end
	-- échos : compteur qui roule
	shown.echo += (p.echoes - shown.echo) * (1 - math.exp(-dt * 8))
	if math.abs(p.echoes - shown.echo) < 1 then
		shown.echo = p.echoes
	end
	ui.echo.Text = Kit.num(shown.echo + 0.5)
	-- boussole
	for _, m in ui.marks do
		place(m.l, m.a - Camera.yaw)
	end
	local qt = H.questTarget()
	if qt then
		local d = qt - State.pos
		place(ui.questMark, math.atan2(-d.X, -d.Z) - Camera.yaw)
	else
		ui.questMark.Visible = false
	end
	local lost = p.lost
	if lost then
		place(ui.lostMark, math.atan2(-(lost.x - State.pos.X), -(lost.z - State.pos.Z)) - Camera.yaw)
	else
		ui.lostMark.Visible = false
	end
	-- une lettre cachée par un repère s'efface
	for _, m in ui.marks do
		local x = m.l.Position.X.Scale
		if (ui.questMark.Visible and math.abs(x - ui.questMark.Position.X.Scale) < 0.05) or (ui.lostMark.Visible and math.abs(x - ui.lostMark.Position.X.Scale) < 0.05) then
			m.l.Visible = false
		end
	end
	-- combo
	if combo > 0 and os.clock() - comboT > 3 then
		combo = 0
		for _, l in { ui.combo, ui.comboSub } do
			Kit.tween(l, 0.4, { TextTransparency = 1 })
			Kit.tween(l.UIStroke, 0.4, { Transparency = 1 })
		end
	end
	-- boss
	if bossF then
		local f = Foes.list[bossF]
		if f then
			shown.boss += (f.hp - shown.boss) * (1 - math.exp(-dt * (if shown.boss < f.hp then 2.4 else 14)))
			shown.bossLag = if shown.boss > shown.bossLag then shown.boss else shown.bossLag + (shown.boss - shown.bossLag) * (1 - math.exp(-dt * 1.8))
			ui.bossHp.Size = UDim2.fromScale(math.clamp(shown.boss, 0, 1), 1)
			ui.bossLag.Size = UDim2.fromScale(math.clamp(shown.bossLag, 0, 1), 1)
			ui.bossSt.Size = UDim2.new(math.clamp(if f.broken > os.clock() then 1 else f.stance, 0, 1), 0, 0, 4)
			ui.bossSt.BackgroundColor3 = if f.broken > os.clock() then rgb(255, 226, 130) else c.teal
		end
	end
	-- repère de cible
	local l = State.lock
	if l and l.actor then
		local at = l.pos + Vector3.new(0, l.def.h * 0.55 + (l.def.float or 0), 0)
		local sp, on = cam:WorldToViewportPoint(at)
		ui.ret.Visible = on
		ui.ret.Position = UD(sp.X, sp.Y)
		ui.ret.Rotation = 45 + math.sin(os.clock() * 3) * 6
	else
		ui.ret.Visible = false
	end
	-- vie basse : battement rouge
	if shown.hp < 0.28 and not State.dead then
		local beat = 0.72 + 0.16 * math.sin(os.clock() * 6)
		for _, f in ui.red do
			if f.BackgroundTransparency > beat then
				f.BackgroundTransparency = beat
			end
		end
	end
	slowT += dt
	if slowT > 0.5 then
		slowT = 0
		local on, left = Clock.thirteenth()
		ui.event.Text = if on then ("%s  %d s  —  %s"):format(t({ "Treizième Heure", "Thirteenth Hour" }), left, t({ "butin ×2", "loot ×2" })) else ""
	end
end

return H
