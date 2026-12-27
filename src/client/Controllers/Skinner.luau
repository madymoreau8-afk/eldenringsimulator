--!nonstrict
-- Remplace localement le décor en pièces par les maillages three.js. Les pièces d'origine restent pour les collisions.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Mesh = require(Shared.Rig.Mesh)
local Skins = require(Shared.Rig.Skins)

local Skinner = {}
local queue: { Instance } = {}
local live: { [Instance]: { BasePart } } = {}
local links: { [Instance]: RBXScriptConnection } = {}
local folder: Folder

local function hide(d: Instance)
	if d:IsA("BasePart") then
		d.Transparency = 1
		d.CastShadow = false
	end
end

local function dress(m: Instance)
	local at, size = m:GetAttribute("At"), m:GetAttribute("Size")
	local entries = Mesh.get(tostring(m:GetAttribute("Mesh")))
	if live[m] or not entries or not at or not size or m.Parent == nil then
		return
	end
	local list = {}
	for _, e in entries do
		local p = e.part:Clone()
		p.Size = e.size * size
		p.CFrame = at * CFrame.new(e.center * size)
		p.Color, p.Material = Skins.prop(e.slot, m:GetAttribute("C1") :: any, m:GetAttribute("C2") :: any)
		p.CastShadow = p.Material ~= Enum.Material.Neon
		p.Parent = folder
		table.insert(list, p)
	end
	live[m] = list
	for _, d in m:GetDescendants() do
		hide(d)
	end
	links[m] = m.DescendantAdded:Connect(hide)
end

function Skinner.init()
	folder = Instance.new("Folder")
	folder.Name = "Decor"
	folder.Parent = workspace
	-- noms : corps et armes d'abord, le décor ensuite
	local names = {}
	local src = Shared:FindFirstChild("Meshes")
	if not src then
		return
	end
	for _, s in src:GetChildren() do
		table.insert(names, s.Name)
		if s.Name:match("^rig_(%a+)$") and ({ arm = 1, hand = 1, fist = 1, leg = 1, shin = 1, boot = 1, pauldron = 1 })[s.Name:sub(5)] or s.Name:match("^rig_bug_leg") or s.Name:match("^rig_bug_shin") then
			table.insert(names, s.Name .. "~")
		end
	end
	table.sort(names, function(a, b)
		local pa, pb = a:sub(1, 4) == "prop", b:sub(1, 4) == "prop"
		if pa ~= pb then
			return pb
		end
		return a < b
	end)
	Mesh.preload(names)
	if Mesh.failed then
		return
	end
	CollectionService:GetInstanceAddedSignal("Skin"):Connect(function(m)
		table.insert(queue, m)
	end)
	CollectionService:GetInstanceRemovedSignal("Skin"):Connect(function(m)
		for _, p in (live[m] or {}) :: { BasePart } do
			p:Destroy()
		end
		if links[m] then
			links[m]:Disconnect()
		end
		live[m], links[m] = nil, nil
	end)
	for _, m in CollectionService:GetTagged("Skin") do
		table.insert(queue, m)
	end
	-- au plus 1,5 ms par image
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		while #queue > 0 and os.clock() - t < 0.0015 do
			dress(table.remove(queue) :: Instance)
		end
	end)
end
return Skinner
