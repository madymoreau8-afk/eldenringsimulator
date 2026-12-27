--!nonstrict
-- Menus : sac, statut, carte, réglages, carillon, forge, échoppe, dialogue. Une seule fenêtre, des pages.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Loc = require(Shared.Loc)
local Weapons = require(Shared.Defs.Weapons)
local Skills = require(Shared.Defs.Skills)
local Items = require(Shared.Defs.Items)
local Quests = require(Shared.Defs.Quests)
local Enemies = require(Shared.Defs.Enemies)
local Layout = require(Shared.World.Layout)
local Formula = require(Shared.Combat.Formula)
local Kit = require(script.Parent.Kit)
local Icon = require(script.Parent.Icon)
local Map = require(script.Parent.Map)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.Parent.Core.State)
local Controllers = script.Parent.Parent.Controllers
local Audio = require(Controllers.Audio)
local Player = require(Controllers.Player)
local Input = require(Controllers.Input)

local M = {}
local new, c, t = Kit.new, Kit.c, Loc.t
local UD = UDim2.fromOffset
local gui: ScreenGui
local blur: BlurEffect
local holder: Frame, body: Frame?
local titleL: TextLabel, tabsF: Frame
local tick: ((number) -> ())?
local current: { page: string, arg: any } = { page = "", arg = nil }
local W, HH = 1080, 620
local AFF: any = { { "Force", "Str" }, { "Dextérité", "Dex" }, { "Arcane", "Arc" } }
local STAT_ICON: any = { vig = "heart", spr = "breath", endu = "wing", str = "hammer", dex = "sword", arc = "note" }

local pages: { [string]: (Frame, any) -> () } = {}
local TABS: any = {
	{ "bag", { "Équipement", "Equipment" } }, { "stats", { "Statut", "Status" } }, { "map", { "Carte", "Map" } }, { "codex", { "Codex", "Codex" } }, { "settings", { "Réglages", "Settings" } },
}
local SHRINE: any = {
	{ "travel", { "Voyager", "Travel" } }, { "level", { "Niveau", "Level up" } }, { "flask", { "Fioles", "Flasks" } }, { "bag", { "Équipement", "Equipment" } }, { "cycle", { "Cycle", "Cycle" } },
}
local tabset: any = TABS

local function label(parent: Instance, x: number, y: number, w: number, h: number, text: string, size: number, col: Color3?, font: Enum.Font?, right: boolean?): TextLabel
	return new("TextLabel", { Position = UD(x, y), Size = UD(w, h), Text = text, TextSize = size, TextColor3 = col or c.text, Font = font or Kit.TEXT, TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Parent = parent })
end
local function panel(parent: Instance, x: number, y: number, w: number, h: number): Frame
	return new("Frame", { Position = UD(x, y), Size = UD(w, h), BackgroundColor3 = c.panel, BackgroundTransparency = 0.12, Parent = parent }, { Kit.corner(8), Kit.stroke(c.line, 1, 0.5) })
end
local function scroll(parent: Instance, x: number, y: number, w: number, h: number): ScrollingFrame
	return new("ScrollingFrame", { Position = UD(x, y), Size = UD(w, h), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = c.bronze, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = parent })
end

local function render()
	if body then
		Kit.clearViews()
		body:Destroy()
	end
	tick = nil
	local b = new("Frame", { Position = UD(0, 96), Size = UD(W, HH - 96), BackgroundTransparency = 1, Parent = holder })
	body = b
	for _, ch in tabsF:GetChildren() do
		if ch:IsA("TextButton") then
			local on = ch.Name == current.page
			ch.TextColor3 = if on then c.teal else c.text;
			(ch:FindFirstChild("Line") :: Frame).BackgroundTransparency = if on then 0 else 1
		end
	end
	pages[current.page](b, current.arg)
	if State.pad then
		GuiService.SelectedObject = b:FindFirstChildWhichIsA("TextButton", true)
	end
end

function M.page(id: string, arg: any)
	current = { page = id, arg = arg }
	render()
	Audio.play("ui")
end

local function setTabs(set: any)
	tabset = set
	for _, ch in tabsF:GetChildren() do
		if ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	for i, tb in set do
		if tb[1] == "cycle" and not State.prof.bosses.morne then
			continue
		end
		local b = new("TextButton", { Name = tb[1], LayoutOrder = i, Size = UD(128, 40), Text = t(tb[2]), TextSize = 21, Font = Kit.TITLE, Parent = tabsF }, { new("Frame", { Name = "Line", Position = UDim2.new(0.15, 0, 1, -3), Size = UDim2.new(0.7, 0, 0, 2), BackgroundColor3 = c.teal, BackgroundTransparency = 1 }) })
		b.Activated:Connect(function()
			M.page(tb[1])
		end)
		b.MouseEnter:Connect(function()
			Audio.play("ui")
		end)
	end
end

function M.open(id: string, title: string, set: any?, arg: any)
	if State.dead or not State.ready then
		return
	end
	local fresh = State.menu == nil
	State.menu = id
	titleL.Text = title
	setTabs(set or {})
	gui.Enabled = true
	if fresh then
		holder.Position = UDim2.new(0.5, 0, 0.5, 26)
		Kit.tween(holder, 0.35, { Position = UDim2.fromScale(0.5, 0.5) })
		Kit.tween(blur, 0.3, { Size = 18 })
	end
	M.page(id, arg)
end
function M.close()
	if not State.menu then
		return
	end
	State.menu = nil
	Kit.clearViews()
	gui.Enabled = false
	GuiService.SelectedObject = nil
	Kit.tween(blur, 0.25, { Size = 0 })
	if State.resting then
		Player.rest(false)
	end
	Audio.play("uiBack")
end
function M.toggle(id: string)
	if State.menu then
		M.close()
	else
		M.open(id, "Glasmorne", TABS)
	end
end
function M.shrine(name: string)
	M.open("travel", name, SHRINE)
end

-- Sac --------------------------------------------------------------------------------------------------------------------
local bagTab, bagSel = "weapon", nil :: string?
local BAG: any = {
	{ "weapon", { "Armes", "Weapons" }, Weapons, "weapons" }, { "charm", { "Breloques", "Charms" }, Items.charms, "charmsOwned" },
	{ "armor", { "Tenues", "Outfits" }, Items.armors, "armors" }, { "chant", { "Chants", "Chants" }, Skills, "chants" },
}
local function sorted(owned: any, defs: any): { string }
	local l = {}
	for id, v in owned do
		if v and defs[id] then
			table.insert(l, id)
		end
	end
	table.sort(l, function(a, b)
		local ra, rb = defs[a].rarity or 3, defs[b].rarity or 3
		return if ra ~= rb then ra > rb else a < b
	end)
	return l
end
local function equipped(kind: string, id: string): boolean
	local p = State.prof
	if kind == "charm" then
		return table.find(p.charms, id) ~= nil
	end
	return p[kind] == id
end

local function weaponCard(d: Frame, id: string)
	local p = State.prof
	local w = Weapons[id]
	local up = p.weapons[id] or 0
	local pv = new("Frame", { Position = UD(20, 74), Size = UD(420, 190), BackgroundTransparency = 1, Parent = d })
	Kit.preview(pv, "weapon", id)
	local atk = math.floor(Formula.attack(p, id, up))
	local cur = math.floor(Formula.attack(p, p.weapon, p.weapons[p.weapon] or 0))
	label(d, 24, 270, 150, 24, t({ "Puissance", "Power" }), 16, c.dim)
	label(d, 24, 288, 150, 40, tostring(atk), 36, if atk > cur then c.teal elseif atk < cur then c.bad else c.text, Kit.TITLE)
	if atk ~= cur then
		label(d, 100, 300, 100, 24, (if atk > cur then "+" else "-") .. math.abs(atk - cur), 18, if atk > cur then c.teal else c.bad)
	end
	label(d, 190, 270, 120, 24, t({ "Posture", "Stance" }), 16, c.dim)
	label(d, 190, 288, 120, 40, tostring(w.stance), 36, nil, Kit.TITLE)
	label(d, 290, 270, 150, 24, t({ "Garde", "Guard" }), 16, c.dim)
	label(d, 290, 288, 150, 40, math.floor(w.guard * 100) .. "%", 36, nil, Kit.TITLE)
	local a = ""
	for i, s in w.sc do
		if s > 0 then
			local g = if s >= 0.95 then "S" elseif s >= 0.75 then "A" elseif s >= 0.5 then "B" elseif s >= 0.3 then "C" else "D"
			a ..= t(AFF[i]) .. " " .. g .. "    "
		end
	end
	label(d, 24, 334, 420, 22, a, 17, c.bronze)
	local s = Skills[w.skill]
	Icon.new(s.icon, 22, c.teal, { Position = UD(24, 358), Parent = d })
	label(d, 54, 360, 420, 40, t(s.name) .. " — " .. t(s.desc), 16, c.teal)
	if w.status then
		local st = Formula.status[w.status.kind :: any]
		label(d, 24, 398, 420, 20, t(st.name) .. " +" .. w.status.amt, 16, st.color)
	end
end

pages.bag = function(b)
	local p = State.prof
	local def: any
	for i, tb in BAG do
		if tb[1] == bagTab then
			def = tb
		end
		Kit.button({ Position = UD((i - 1) * 138, 0), Size = UD(130, 36), Text = t(tb[2]), TextColor3 = if tb[1] == bagTab then c.teal else c.text, Parent = b }, function()
			bagTab, bagSel = tb[1] :: string, nil
			render()
		end)
	end
	if bagTab == "charm" then
		label(b, 0, 498, 540, 22, t({ "Emplacements : ", "Slots: " }) .. #p.charms .. " / " .. p.slots, 17, c.bronze)
	end
	local ids = sorted(p[def[4]], def[3])
	if not bagSel or not p[def[4]][bagSel] then
		bagSel = if bagTab == "charm" then ids[1] else p[bagTab]
	end
	local s = scroll(b, 0, 48, 560, 444)
	new("UIGridLayout", { CellSize = UD(178, 84), CellPadding = UD(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	for i, id in ids do
		local it = def[3][id]
		local col = Items.rarity[it.rarity or 3].color
		local eq = equipped(bagTab, id)
		local cell = Kit.button({ LayoutOrder = i, BackgroundColor3 = if id == bagSel then c.panel2:Lerp(col, 0.3) else c.panel2, Parent = s }, function()
			bagSel = id
			render()
		end, col)
		new("Frame", { Size = UDim2.new(0, 4, 1, -12), Position = UD(5, 6), BackgroundColor3 = col, Parent = cell }, { Kit.corner(2) })
		local n = label(cell, 18, 10, 154, 44, t(it.name), 18)
		n.TextYAlignment = Enum.TextYAlignment.Top
		local up = if bagTab == "weapon" then p.weapons[id] else 0
		label(cell, 18, 58, 154, 20, if eq then t({ "équipé", "equipped" }) .. (if up > 0 then "  +" .. up else "") else (if up > 0 then "+" .. up else ""), 14, if eq then c.teal else c.bronze)
	end
	-- détail
	local d = panel(b, 580, 0, 500, 516)
	if not bagSel then
		label(d, 24, 24, 440, 60, t({ "Rien ici pour l'instant. Les coffres et les gardiens sont généreux.", "Nothing here yet. Chests and guardians are generous." }), 18, c.dim)
		return
	end
	local id = bagSel :: string
	local it = def[3][id]
	local col = Items.rarity[it.rarity or 3].color
	label(d, 24, 16, 450, 36, t(it.name) .. (if bagTab == "weapon" and p.weapons[id] > 0 then "  +" .. p.weapons[id] else ""), 32, col, Kit.TITLE)
	label(d, 24, 50, 450, 20, t(Items.rarity[it.rarity or 3].name), 15, c.dim)
	if bagTab == "weapon" then
		weaponCard(d, id)
	elseif bagTab == "armor" then
		local pv = new("Frame", { Position = UD(60, 74), Size = UD(380, 320), BackgroundTransparency = 1, Parent = d })
		Kit.preview(pv, "armor", id, p.weapon)
	else
		Icon.new(it.icon or "charm", 170, col, { Position = UD(165, 100), Parent = d })
		if it.fp then
			label(d, 24, 300, 400, 24, t({ "Souffle : ", "Breath: " }) .. it.fp, 18, c.fp)
		end
	end
	label(d, 24, 420, 452, 44, t(it.desc), 16, c.dim)
	local eq = equipped(bagTab, id)
	local btn = Kit.button({ Position = UD(24, 466), Size = UD(452, 40), Text = if eq then (if bagTab == "charm" then t({ "Retirer", "Remove" }) else t({ "Équipé", "Equipped" })) else t({ "Équiper", "Equip" }), TextColor3 = c.teal, Parent = d }, function()
		Net.fire("equip", bagTab, id)
		Audio.play("forge", nil, 0.5)
	end, c.teal)
	if eq and bagTab ~= "charm" then
		Kit.enable(btn, false)
	end
end

-- Statut -----------------------------------------------------------------------------------------------------------------
pages.stats = function(b)
	local p, v = State.prof, State.vit
	local l = panel(b, 0, 0, 400, 516)
	label(l, 24, 18, 350, 40, t({ "Niveau ", "Level " }) .. Formula.level(p.stats), 36, c.teal, Kit.TITLE)
	for i, id in Formula.stats do
		local y = 72 + (i - 1) * 44
		Icon.new(STAT_ICON[id :: any], 24, c.bronze, { Position = UD(24, y - 2), Parent = l })
		label(l, 58, y, 200, 24, t(Formula.statInfo[id :: any].name), 20)
		label(l, 300, y - 4, 76, 30, tostring(p.stats[id]), 28, nil, Kit.TITLE, true)
	end
	label(l, 24, 346, 350, 150, ("%s  %d\n%s  %d\n%s  %d\n%s  %d"):format(t({ "Vie", "Health" }), v.maxHp, t({ "Souffle", "Breath" }), v.maxFp, t({ "Endurance", "Stamina" }), v.maxStam, t({ "Puissance", "Power" }), Formula.attack(p, p.weapon, p.weapons[p.weapon] or 0)), 19, c.dim)
	local m = panel(b, 416, 0, 280, 516)
	Kit.preview(m, "armor", p.armor, p.weapon)
	local r = panel(b, 712, 0, 368, 516)
	label(r, 24, 18, 320, 40, t({ "Parcours", "Journey" }), 30, c.bronze, Kit.TITLE)
	local bosses, chests = 0, 0
	for _ in p.bosses do
		bosses += 1
	end
	for _ in p.chests do
		chests += 1
	end
	local h = math.floor(p.time / 3600)
	local lines: any = {
		{ t({ "Voix rendues au silence", "Voices silenced" }), bosses .. " / " .. #Layout.bosses }, { t({ "Coffres ouverts", "Chests opened" }), chests .. " / " .. #Layout.chests },
		{ t({ "Ennemis vaincus", "Foes felled" }), Kit.num(p.kills) }, { t({ "Morts", "Deaths" }), Kit.num(p.deaths) }, { t({ "Primes", "Bounties" }), Kit.num(p.bounties) }, { t({ "Cycle", "Cycle" }), tostring(p.cycle + 1) },
		{ t({ "Temps", "Time" }), ("%d h %02d"):format(h, (p.time / 60) % 60) },
	}
	for i, x in lines do
		label(r, 24, 64 + (i - 1) * 32, 240, 24, x[1], 18, c.dim)
		label(r, 230, 64 + (i - 1) * 32, 114, 24, x[2], 19, nil, nil, true)
	end
	label(r, 24, 304, 320, 30, t({ "Matériaux", "Materials" }), 26, c.bronze, Kit.TITLE)
	for i, id in { "eclat", "lingot", "coeurB", "larme" } do
		local it = Items.mats[id]
		label(r, 24, 342 + (i - 1) * 32, 240, 24, t(it.name), 18, Items.rarity[it.rarity].color)
		label(r, 230, 342 + (i - 1) * 32, 114, 24, tostring(p.mats[id]), 20, nil, nil, true)
	end
end

pages.map = function(b)
	local f = new("Frame", { Position = UD((W - 516) / 2, 0), Size = UD(516, 516), BackgroundTransparency = 1, Parent = b })
	tick = Map.build(f, 516, nil)
for i, x: any in { { "chime", c.teal, { "carillon éveillé", "awakened chime" } }, { "chime", c.dim, { "carillon endormi", "dormant chime" } }, { "skull", c.coral, { "gardien", "guardian" } }, { "swords", c.bronze, { "épreuve", "trial" } }, { "echo", c.coral, { "Échos perdus", "lost Echoes" } } } do
		Icon.new(x[1], 24, x[2], { Position = UD(0, (i - 1) * 34), Parent = b })
		label(b, 36, 3 + (i - 1) * 34, 220, 24, t(x[3]), 18, c.dim)
	end
	label(b, 0, 180, 250, 80, t({ "Le voyage rapide se fait depuis un carillon.", "Fast travel is done from any chime." }), 17, c.bronze)
end

pages.codex = function(b)
	local p = State.prof
	local s = scroll(b, 0, 0, W, 516)
	new("UIGridLayout", { CellSize = UD(260, 132), CellPadding = UD(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	local ids = {}
	for id, d in Enemies do
		table.insert(ids, { id = id, k = (if d.boss then 10000 else 0) + d.echo })
	end
	table.sort(ids, function(x, y)
		return x.k < y.k
	end)
	for i, e in ids do
		local d = Enemies[e.id]
		local n = p.codex[e.id] or 0
		local f = new("Frame", { LayoutOrder = i, BackgroundColor3 = c.panel, BackgroundTransparency = 0.12, Parent = s }, { Kit.corner(8), Kit.stroke(if d.boss then c.coral else c.line, 1, 0.5) })
		label(f, 14, 10, 232, 28, if n > 0 then t(d.name) else "? ? ?", 23, if d.boss then c.coral else c.text, Kit.TITLE)
		label(f, 14, 40, 232, 62, if n > 0 then t(d.lore) else t({ "Pas encore rencontré.", "Not yet encountered." }), 15, c.dim)
		label(f, 14, 106, 232, 20, if n > 0 then "×" .. n else "", 15, c.teal)
	end
end

pages.settings = function(b)
	local st = State.prof.settings
	local l = panel(b, 0, 0, 520, 516)
	local rows: any = { { "music", { "Musique", "Music" }, 1 }, { "sfx", { "Effets sonores", "Sound effects" }, 1 }, { "sens", { "Sensibilité caméra", "Camera sensitivity" }, 2.5 }, { "shake", { "Secousses", "Screen shake" }, 1.5 } }
	for i, r in rows do
		local y = 24 + (i - 1) * 74
		local key, mx = r[1] :: string, r[3] :: number
		label(l, 24, y, 300, 24, t(r[2]), 20)
		local val = label(l, 400, y, 96, 24, "", 20, c.teal, nil, true)
		local tr = new("TextButton", { Position = UD(24, y + 34), Size = UD(472, 12), BackgroundColor3 = c.night, BackgroundTransparency = 0, Parent = l }, { Kit.corner(6) })
		local fl = new("Frame", { BackgroundColor3 = c.bronze, Size = UDim2.fromScale(st[key] / mx, 1), Parent = tr }, { Kit.corner(6) })
		local function show()
			val.Text = math.floor(st[key] / mx * 100 + 0.5) .. "%"
			fl.Size = UDim2.fromScale(math.clamp(st[key] / mx, 0, 1), 1)
			Audio.volumes()
		end
		show()
		local drag = false
		local function set(x: number)
			st[key] = math.clamp((x - tr.AbsolutePosition.X) / tr.AbsoluteSize.X, 0, 1) * mx
			show()
		end
		tr.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				drag = true
				set(inp.Position.X)
			elseif inp.KeyCode == Enum.KeyCode.ButtonA then
				st[key] = (st[key] + mx * 0.1) % (mx * 1.05)
				show()
				Net.fire("set", key, st[key])
			end
		end)
		tr.InputChanged:Connect(function(inp)
			if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
				set(inp.Position.X)
			end
		end)
		tr.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				drag = false
				Net.fire("set", key, st[key])
			end
		end)
	end
	label(l, 24, 330, 300, 24, t({ "Langue", "Language" }), 20)
	for i, n in { "Auto", "Français", "English" } do
		Kit.button({ Position = UD(24 + (i - 1) * 160, 364), Size = UD(150, 38), Text = n, TextColor3 = if st.lang == i - 1 then c.teal else c.text, Parent = l }, function()
			st.lang = i - 1
			Net.fire("set", "lang", i - 1)
			State.emit("lang")
			render()
		end)
	end
	local r = panel(b, 540, 0, 540, 516)
	label(r, 24, 18, 480, 36, t({ "Commandes", "Controls" }), 30, c.bronze, Kit.TITLE)
	local keys: any = {
		{ "light", { "Attaque légère", "Light attack" } }, { "heavy", { "Attaque lourde (maintenir : charger)", "Heavy attack (hold: charge)" } }, { "guard", { "Garde · parade au bon moment", "Guard · parry with timing" } },
		{ "dodge", { "Esquive", "Dodge" } }, { "jump", { "Saut", "Jump" } }, { "sprint", { "Course", "Sprint" } }, { "skill", { "Compétence d'arme", "Weapon skill" } }, { "chant", { "Chant", "Chant" } }, { "swapChant", { "Changer de chant", "Switch chant" } },
		{ "drink", { "Fiole", "Flask" } }, { "lock", { "Verrouiller", "Lock on" } }, { "mount", { "Appeler Brume", "Call Brume" } }, { "toll", { "Le Glas (Résonance III)", "The Toll (Resonance III)" } }, { "swapWeapon", { "Arme secondaire", "Secondary weapon" } },
	}
	local ICON = { light = "sword", heavy = "hammer", guard = "shield", dodge = "dodge", jump = "jump", skill = "dash", chant = "note", drink = "flask", lock = "lock", mount = "hoof", toll = "chime" }
	for i, k in keys do
		local y = 58 + (i - 1) * 32
		if State.touch then
			local n = ICON[k[1]]
			if n then
				Icon.new(n, 22, c.teal, { Position = UD(24, y), Parent = r })
			end
		else
			label(r, 24, y, 140, 24, Input.label(k[1]), 17, c.teal)
		end
		label(r, 170, y, 350, 24, t(k[2]), 18)
	end
end

-- Carillon ---------------------------------------------------------------------------------------------------------------------
pages.travel = function(b)
	local f = new("Frame", { Position = UD(0, 0), Size = UD(516, 516), BackgroundTransparency = 1, Parent = b })
	local function go(id: string)
		Audio.play("bell")
		Hud.black(true, 0.35)
		M.close()
		task.delay(0.4, function()
			Net.fire("travel", id)
			task.wait(0.7)
			Hud.black(false, 0.7)
		end)
	end
	tick = Map.build(f, 516, go)
	local s = scroll(b, 536, 0, 544, 516)
	Kit.list(8).Parent = s
	for i, sh in Layout.shrines do
		if State.prof.shrines[sh.id] then
			local btn = Kit.button({ LayoutOrder = i, Size = UD(530, 44), Text = t(sh.name), TextXAlignment = Enum.TextXAlignment.Left, Parent = s }, function()
				go(sh.id)
			end, c.teal)
			Kit.pad(16, 0).Parent = btn
		end
	end
end

pages.level = function(b)
	local p, v = State.prof, State.vit
	local lv = Formula.level(p.stats)
	local cost = Formula.levelCost(lv)
	local l = panel(b, 0, 0, 640, 516)
	label(l, 300, 8, 316, 20, t({ "Prochain niveau", "Next level" }), 14, c.dim, nil, true)
	label(l, 24, 16, 300, 40, t({ "Niveau ", "Level " }) .. lv, 36, c.teal, Kit.TITLE)
	label(l, 300, 26, 316, 28, Kit.num(cost), 26, if p.echoes >= cost then c.text else c.bad, Kit.TITLE, true)
	for i, id in Formula.stats do
		local y = 76 + (i - 1) * 70
		local info = Formula.statInfo[id :: any]
		Icon.new(STAT_ICON[id :: any], 34, c.bronze, { Position = UD(24, y + 6), Parent = l })
		label(l, 70, y, 240, 26, t(info.name), 22)
		label(l, 70, y + 27, 300, 20, t(info.desc), 15, c.dim)
		label(l, 360, y + 2, 70, 40, tostring(p.stats[id]), 32, nil, Kit.TITLE, true)
		local ok = p.echoes >= cost and p.stats[id] < Config.MAX_LEVEL_STAT
		Kit.enable(Kit.button({ Position = UD(450, y + 2), Size = UD(80, 42), Text = "+1", TextColor3 = c.teal, Parent = l }, function()
			Net.fire("level", id, 1)
		end, c.teal), ok)
		Kit.enable(Kit.button({ Position = UD(538, y + 2), Size = UD(80, 42), Text = "+5", TextColor3 = c.teal, Parent = l }, function()
			Net.fire("level", id, 5)
		end, c.teal), ok)
	end
	local r = panel(b, 656, 0, 424, 516)
	label(r, 24, 18, 380, 34, t({ "Effet du prochain point", "Effect of the next point" }), 24, c.bronze, Kit.TITLE)
	local mods = State.mods
	local function with(id: string): any
		local q = table.clone(p)
		q.stats = table.clone(p.stats)
		q.stats[id] = math.min(Config.MAX_LEVEL_STAT, q.stats[id] + 1)
		return q
	end
	local atk = Formula.attack(p, p.weapon, p.weapons[p.weapon] or 0)
	local rows: any = { { "vig", { "Vie", "Health" }, v.maxHp, Formula.maxHp(with("vig"), mods) }, { "spr", { "Souffle", "Breath" }, v.maxFp, Formula.maxFp(with("spr"), mods) }, { "endu", { "Endurance", "Stamina" }, v.maxStam, Formula.maxStam(with("endu"), mods) } }
	for _, id in { "str", "dex", "arc" } do
		table.insert(rows, { id, Formula.statInfo[id :: any].name, atk, Formula.attack(with(id), p.weapon, p.weapons[p.weapon] or 0) } :: any)
	end
	for i, x: any in rows do
		label(r, 24, 70 + (i - 1) * 40, 170, 24, t(x[2]), 18, c.dim)
		local d = x[4] - x[3]
		label(r, 190, 70 + (i - 1) * 40, 210, 24, ("%d → %d"):format(x[3], x[4]), 19, if d > 0.4 then c.teal else c.dim, nil, true)
	end
	label(r, 24, 330, 380, 60, t({ "Avec ", "With " }) .. t(Weapons[p.weapon].name), 17, c.bronze)
end

pages.flask = function(b)
	local p = State.prof
	local l = panel(b, 250, 20, 580, 420)
	label(l, 30, 22, 520, 40, t({ "Fioles d'aube", "Dawn Flasks" }), 36, c.coral, Kit.TITLE)
	label(l, 30, 72, 520, 50, t({ "Les larmes de bronze coulent des gardiens et des épreuves.", "Bronze tears flow from guardians and trials." }), 18, c.dim)
	label(l, 30, 120, 520, 30, t({ "Larmes : ", "Tears: " }) .. p.mats.larme, 24, c.teal, Kit.TITLE)
	Kit.enable(Kit.button({ Position = UD(30, 180), Size = UD(520, 60), Text = t({ "Une fiole de plus", "One more flask" }) .. ("   %d → %d"):format(p.flaskMax, math.min(10, p.flaskMax + 1)), Parent = l }, function()
		Net.fire("flask", "n")
		Audio.play("heal")
	end, c.coral), p.mats.larme > 0 and p.flaskMax < 10)
	Kit.enable(Kit.button({ Position = UD(30, 256), Size = UD(520, 60), Text = t({ "Soin plus puissant", "Stronger healing" }) .. ("   %d %% → %d %%"):format(42 + 5 * p.flaskLv, 42 + 5 * math.min(8, p.flaskLv + 1)), Parent = l }, function()
		Net.fire("flask", "lv")
		Audio.play("heal")
	end, c.coral), p.mats.larme > 0 and p.flaskLv < 8)
end

pages.cycle = function(b)
	local l = panel(b, 200, 30, 680, 380)
	label(l, 34, 24, 610, 44, t({ "Sonner un nouveau cycle", "Ring in a new cycle" }), 38, c.teal, Kit.TITLE)
	label(l, 34, 84, 610, 160, t({ "Les gardiens et les coffres reviennent. Tu gardes ton niveau, tes armes et tes tenues. Les ennemis ont +55 % de vie et +35 % de dégâts, mais rendent +65 % d'Échos.", "Guardians and chests return. You keep your level, weapons and outfits. Foes gain +55% health and +35% damage, but yield +65% Echoes." }), 20, c.dim)
	Kit.button({ Position = UD(34, 270), Size = UD(612, 64), Text = t({ "Sonner la cloche — cycle ", "Ring the bell — cycle " }) .. State.prof.cycle + 2, TextSize = 24, TextColor3 = c.teal, Parent = l }, function()
		Net.fire("cycle")
		M.close()
	end, c.teal)
end

-- Personnages ---------------------------------------------------------------------------------------------------------------------
local lineAt: { [string]: number } = {}
pages.forge = function(b)
	local p = State.prof
	local s = scroll(b, 0, 0, 560, 516)
	Kit.list(8).Parent = s
	local ids = sorted(p.weapons, Weapons)
	if not bagSel or not p.weapons[bagSel] then
		bagSel = p.weapon
	end
	for i, id in ids do
		local w = Weapons[id]
		local btn = Kit.button({ LayoutOrder = if id == p.weapon then 0 else i, Size = UD(546, 52), Text = t(w.name) .. "   +" .. p.weapons[id], TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Items.rarity[w.rarity].color, BackgroundColor3 = if id == bagSel then c.panel2:Lerp(c.bronze, 0.3) else c.panel2, Parent = s }, function()
			bagSel = id
			render()
		end, c.bronze)
		Kit.pad(18, 0).Parent = btn
	end
	local id = bagSel :: string
	local lv = p.weapons[id]
	local d = panel(b, 580, 0, 500, 516)
	label(d, 24, 16, 450, 36, t(Weapons[id].name) .. "  +" .. lv, 32, c.bronze, Kit.TITLE)
	Kit.preview(new("Frame", { Position = UD(20, 60), Size = UD(460, 210), BackgroundTransparency = 1, Parent = d }), "weapon", id)
	if lv >= Config.MAX_UPGRADE then
		label(d, 24, 300, 450, 40, t({ "Elle chante déjà à pleine voix.", "It already sings at full voice." }), 22, c.teal)
		return
	end
	local mat, n, echo = Items.upgradeCost(lv)
	local a0, a1 = Formula.attack(p, id, lv), Formula.attack(p, id, lv + 1)
	label(d, 24, 286, 450, 40, ("%s   %d → %d"):format(t({ "Puissance", "Power" }), a0, a1), 28, c.teal, Kit.TITLE)
	label(d, 24, 336, 450, 28, ("%s   %d / %d"):format(t(Items.mats[mat].name), p.mats[mat], n), 20, if p.mats[mat] >= n then c.text else c.bad)
	label(d, 24, 366, 450, 28, ("%s   %s / %s"):format(t({ "Échos", "Echoes" }), Kit.num(p.echoes), Kit.num(echo)), 20, if p.echoes >= echo then c.text else c.bad)
	Kit.enable(Kit.button({ Position = UD(24, 440), Size = UD(452, 56), Text = t({ "Faire chanter la lame", "Make the blade sing" }), TextSize = 22, TextColor3 = c.bronze, Parent = d }, function()
		Net.fire("upgrade", id)
	end, c.bronze), p.mats[mat] >= n and p.echoes >= echo)
end

pages.shop = function(b)
	local p = State.prof
	local s = scroll(b, 0, 0, W, 516)
	new("UIGridLayout", { CellSize = UD(346, 96), CellPadding = UD(14, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	for i, it in Quests.shop do
		local name, col = Hud.itemInfo(it.kind, it.id)
		local owned = (it.kind == "weapon" and p.weapons[it.id]) or (it.kind == "charm" and p.charmsOwned[it.id]) or (it.kind == "armor" and p.armors[it.id]) or (it.kind == "chant" and p.chants[it.id])
		local btn = Kit.button({ LayoutOrder = i, Parent = s }, function()
			Net.fire("buy", i)
			Audio.play("loot")
		end, col)
		label(btn, 16, 12, 310, 28, name, 22, col, Kit.TITLE)
		local desc = if it.kind == "charm" then Items.charms[it.id].desc elseif it.kind == "chant" then Skills[it.id].desc elseif it.kind == "armor" then Items.armors[it.id].desc elseif it.kind == "weapon" then Skills[Weapons[it.id].skill].name else { "Matériau de forge", "Forging material" }
		label(btn, 16, 40, 310, 22, t(desc), 14, c.dim)
		label(btn, 16, 66, 310, 22, if owned then t({ "Déjà acquis", "Already owned" }) else Kit.num(it.cost) .. t({ " Échos", " Echoes" }), 18, if owned then c.dim elseif p.echoes >= it.cost then c.text else c.bad)
		Kit.enable(btn, not owned and p.echoes >= it.cost)
	end
end

function M.npc(id: string)
	local n = Quests.npc[id]
	lineAt[id] = (lineAt[id] or 0) % #n.lines + 1
	local role = n.role
	M.open(role, t(n.name), {}, nil)
	Hud.toast("")
	titleL.Text = t(n.name) .. "   —   « " .. t(n.lines[lineAt[id]]) .. " »"
end

function M.init()
	gui = Kit.screen("Menu", 20)
	gui.Enabled = false
	blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = Lighting
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = c.night, BackgroundTransparency = 0.28, Active = true, Parent = gui })
	holder = Kit.anchor(gui, 0.5, 0.5, W, HH)
	titleL = new("TextLabel", { Position = UD(0, 0), Size = UD(W - 60, 44), Font = Kit.TITLE, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = holder }, { Kit.ink() })
	new("Frame", { Position = UD(0, 88), Size = UD(W, 1), BackgroundColor3 = c.bronze, Parent = holder }, { Kit.fade(0, 0, 0.2, 1, 1) })
	tabsF = new("Frame", { Position = UD(0, 46), Size = UD(W, 42), BackgroundTransparency = 1, Parent = holder }, { Kit.list(10, true) })
	local x = Kit.button({ Position = UD(W - 44, 0), Size = UD(44, 44), Text = "", Parent = holder }, M.close, c.coral)
	Icon.new("cross", 24, c.text, { Position = UD(10, 10), Parent = x })
	State.on("press", function(a)
		if a == "bag" then
			M.toggle("bag")
		elseif a == "map" then
			M.toggle("map")
		elseif (a == "back" or a == "dodge") and State.menu then
			M.close()
		end
	end)
	local queued = false
	State.on("prof", function()
		-- la page ouverte se rafraîchit une fois par image au plus
		if State.menu and not queued and current.page ~= "map" and current.page ~= "travel" and current.page ~= "settings" then
			queued = true
			task.defer(function()
				queued = false
				if State.menu then
					render()
				end
			end)
		end
	end)
	Net.on("forged", function()
		Audio.play("forge")
		Audio.play("level", nil, 0.7)
	end)
	State.on("died", M.close)
end
function M.update(dt: number)
	if tick and State.menu then
		tick(dt)
	end
end

local _ = tabset
return M
