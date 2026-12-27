-- Faux moteur Roblox pour exécuter le vrai code du jeu hors Studio (Lune).
-- Les instances sont celles de Lune : toute propriété inexistante ou mal typée lève une erreur.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local rtask = require("@lune/task")

local Engine = { now = 0, warnings = {}, errors = {}, sounds = 0, bulk = 0, seen = {} }
local Instance = roblox.Instance

-- Signaux --------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ list = {} }, Signal)
end
function Signal:Connect(fn)
	local c = { fn = fn, Connected = true }
	function c.Disconnect(s)
		s.Connected = false
		local i = table.find(self.list, s)
		if i then
			table.remove(self.list, i)
		end
	end
	table.insert(self.list, c)
	local q = self.queue
	if q then
		self.queue = nil
		for _, a in q do
			Engine.spawn(fn, table.unpack(a, 1, a.n))
		end
	end
	return c
end
function Signal:Once(fn)
	local c
	c = self:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end
function Signal:Wait()
	local co = coroutine.running()
	self:Once(function(...)
		Engine.resume(co, ...)
	end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in table.clone(self.list) do
		if c.Connected then
			Engine.spawn(c.fn, ...)
		end
	end
end
Engine.newSignal = newSignal

-- Ordonnanceur à temps virtuel -----------------------------------------
local queue = {}
function Engine.resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		local msg = tostring(err) .. "\n" .. debug.traceback(co)
		-- une même erreur à chaque image ne doit pas noyer les autres
		local seen = Engine.seen
		seen[msg] = (seen[msg] or 0) + 1
		if seen[msg] == 1 then
			table.insert(Engine.errors, msg)
			print("[ERREUR]", msg)
		end
	end
end
function Engine.spawn(fn, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	Engine.resume(co, ...)
	return co
end
local function delay(t, fn, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	table.insert(queue, { at = Engine.now + (t or 0), co = co, args = table.pack(...) })
	return co
end
local dead = setmetatable({}, { __mode = "k" })
Engine.task = {
	spawn = Engine.spawn,
	defer = function(fn, ...)
		return delay(0, fn, ...)
	end,
	delay = delay,
	wait = function(t)
		local co = coroutine.running()
		delay(math.max(t or 0, 1 / 60), co, math.max(t or 0, 1 / 60))
		return coroutine.yield()
	end,
	cancel = function(co)
		dead[co] = true
	end,
	synchronize = function() end,
	desynchronize = function() end,
}

-- Identité par instance -------------------------------------------------
local store = {}
local uid = 0
local function data(inst)
	local id = inst:GetAttribute("__uid")
	if not id then
		uid += 1
		id = uid
		inst:SetAttribute("__uid", id)
	end
	local d = store[id]
	if not d then
		d = {}
		store[id] = d
	end
	return d
end
Engine.data = data
local function sig(class, name)
	roblox.implementProperty(class, name, function(self)
		local d = data(self)
		if not d[name] then
			d[name] = newSignal()
		end
		return d[name]
	end, function() end)
end
for _, s in {
	{ "RunService", "Heartbeat" }, { "RunService", "PreSimulation" }, { "RunService", "PreRender" }, { "RunService", "RenderStepped" }, { "RunService", "Stepped" }, { "RunService", "PostSimulation" },
	{ "Players", "PlayerAdded" }, { "Players", "PlayerRemoving" }, { "Player", "CharacterAdded" }, { "Player", "CharacterRemoving" }, { "Player", "Chatted" },
	{ "RemoteEvent", "OnServerEvent" }, { "RemoteEvent", "OnClientEvent" }, { "UnreliableRemoteEvent", "OnServerEvent" }, { "UnreliableRemoteEvent", "OnClientEvent" },
	{ "UserInputService", "InputBegan" }, { "UserInputService", "InputEnded" }, { "UserInputService", "InputChanged" }, { "UserInputService", "LastInputTypeChanged" }, { "UserInputService", "TouchPan" },
	{ "Humanoid", "Died" }, { "Humanoid", "StateChanged" }, { "BasePart", "Touched" },
	{ "GuiButton", "Activated" }, { "GuiButton", "MouseButton1Click" }, { "GuiButton", "MouseButton1Down" }, { "GuiButton", "MouseButton1Up" },
	{ "GuiObject", "MouseEnter" }, { "GuiObject", "MouseLeave" }, { "GuiObject", "InputBegan" }, { "GuiObject", "InputEnded" }, { "GuiObject", "InputChanged" }, { "GuiObject", "SelectionGained" },
	{ "Instance", "ChildAdded" }, { "Instance", "ChildRemoved" }, { "Instance", "DescendantAdded" }, { "Instance", "Destroying" }, { "Instance", "AncestryChanged" },
	{ "Sound", "Ended" }, { "UserInputService", "WindowFocusReleased" }, { "UserInputService", "WindowFocused" }, { "UserInputService", "TouchStarted" }, { "UserInputService", "TouchMoved" }, { "UserInputService", "TouchEnded" }, { "GuiObject", "SelectionLost" },
} do
	sig(s[1], s[2])
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(self, name)
	local d = data(self)
	d["pc" .. name] = d["pc" .. name] or newSignal()
	return d["pc" .. name]
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(self, name)
	local d = data(self)
	d["ac" .. name] = d["ac" .. name] or newSignal()
	return d["ac" .. name]
end)
roblox.implementMethod("Instance", "WaitForChild", function(self, name)
	local c = self:FindFirstChild(name)
	assert(c, "WaitForChild introuvable : " .. self:GetFullName() .. "." .. tostring(name))
	return c
end)
roblox.implementMethod("Sound", "Play", function()
	Engine.sounds += 1
end)
roblox.implementMethod("Sound", "Stop", function() end)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementMethod("ParticleEmitter", "Clear", function() end)
roblox.implementMethod("Trail", "Clear", function() end)
roblox.implementMethod("PVInstance", "PivotTo", function(self, cf)
	if self:IsA("BasePart") then
		self.CFrame = cf
		return
	end
	local pp = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart", true)
	if pp then
		local inv = pp.CFrame:Inverse()
		for _, p in self:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = cf * (inv * p.CFrame)
			end
		end
	end
end)
roblox.implementMethod("PVInstance", "GetPivot", function(self)
	if self:IsA("BasePart") then
		return self.CFrame
	end
	local pp = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart", true)
	return if pp then pp.CFrame else roblox.CFrame.identity
end)
roblox.implementProperty("BasePart", "AssemblyLinearVelocity", function(self)
	return data(self).vel or roblox.Vector3.zero
end, function(self, v)
	data(self).vel = v
end)
roblox.implementMethod("BasePart", "SetNetworkOwner", function() end)
roblox.implementMethod("Humanoid", "Move", function(self, v)
	data(self).move = v
end)
roblox.implementMethod("Humanoid", "ChangeState", function(self, s)
	data(self).state = s
end)
roblox.implementMethod("Humanoid", "SetStateEnabled", function() end)
roblox.implementMethod("Humanoid", "GetState", function(self)
	return data(self).hstate or roblox.Enum.HumanoidStateType.Running
end)
roblox.implementProperty("Humanoid", "FloorMaterial", function(self)
	return data(self).floor or roblox.Enum.Material.Grass
end, function() end)
roblox.implementProperty("GuiObject", "AbsoluteSize", function()
	return roblox.Vector2.new(400, 400)
end, function() end)
roblox.implementProperty("GuiObject", "AbsolutePosition", function()
	return roblox.Vector2.zero
end, function() end)

-- Random (déterministe, différent de celui de Roblox mais même interface)
local Random = {}
Random.__index = Random
function Random.new(seed)
	return setmetatable({ s = (math.floor(seed or 1) * 48271 + 12345) % 2147483647 }, Random)
end
function Random:raw()
	self.s = (self.s * 48271 + 11) % 2147483647
	return self.s / 2147483647
end
function Random:NextNumber(a, b)
	local r = self:raw()
	return if a then a + (b - a) * r else r
end
function Random:NextInteger(a, b)
	return math.min(b, a + math.floor(self:raw() * (b - a + 1)))
end
function Random:NextUnitVector()
	local v = roblox.Vector3.new(self:NextNumber(-1, 1), self:NextNumber(-1, 1), self:NextNumber(-1, 1))
	return v.Unit
end

-- Arborescence -----------------------------------------------------------
local game = Instance.new("DataModel")
Engine.game = game
local workspace = game:GetService("Workspace")
Engine.workspace = workspace
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local paths, sources = {}, {}
local function mirror(dir, parent, name)
	local has = fs.isFile(dir .. "/init.luau") or fs.isFile(dir .. "/init.server.luau") or fs.isFile(dir .. "/init.client.luau")
	assert(not has, "init non géré")
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	for _, e in fs.readDir(dir) do
		local p = dir .. "/" .. e
		if fs.isDir(p) then
			mirror(p, f, e)
		elseif e:match("%.luau$") then
			local base = e:gsub("%.luau$", "")
			local class = "ModuleScript"
			if base:match("%.server$") then
				class, base = "Script", base:gsub("%.server$", "")
			elseif base:match("%.client$") then
				class, base = "LocalScript", base:gsub("%.client$", "")
			end
			local m = Instance.new(class)
			m.Name = base
			m.Parent = f
			paths[m:GetFullName()] = p
			sources[p] = fs.readFile(p) -- lu ici : fs suspend, et casserait nos coroutines
		end
	end
	return f
end
Engine.shared = mirror("src/shared", RS, "Shared")
Engine.server = mirror("src/server", SSS, "Server")
Engine.client = mirror("src/client", StarterPlayer, "Client")

-- Services simulés ---------------------------------------------------------
roblox.implementMethod("RunService", "IsStudio", function()
	return true
end)
roblox.implementMethod("RunService", "IsRunning", function()
	return true
end)
Engine.binds = {}
roblox.implementMethod("RunService", "BindToRenderStep", function(_, name, prio, fn)
	table.insert(Engine.binds, { name = name, prio = prio, fn = fn })
	table.sort(Engine.binds, function(a, b)
		return a.prio < b.prio
	end)
end)
roblox.implementMethod("RunService", "UnbindFromRenderStep", function(_, name)
	for i = #Engine.binds, 1, -1 do
		if Engine.binds[i].name == name then
			table.remove(Engine.binds, i)
		end
	end
end)
for _, c in { "Part", "WedgePart", "MeshPart" } do
	roblox.implementProperty(c, "Position", function(self)
		return self.CFrame.Position
	end, function(self, v)
		self.CFrame = roblox.CFrame.new(v) * self.CFrame.Rotation
	end)
	roblox.implementProperty(c, "AssemblyLinearVelocity", function(self)
		return data(self).vel or roblox.Vector3.zero
	end, function(self, v)
		data(self).vel = v
	end)
end
for _, c in { "Model" } do
	roblox.implementMethod(c, "PivotTo", function(self, cf)
		local p = self:FindFirstChild("HumanoidRootPart")
		if p then
			p.CFrame = cf
		end
	end)
end
local players = {}
Engine.players = players
roblox.implementMethod("Players", "GetPlayers", function()
	return table.clone(players)
end)
roblox.implementMethod("Players", "GetPlayerFromCharacter", function(_, c)
	for _, p in players do
		if p.Character == c then
			return p
		end
	end
	return nil
end)
roblox.implementMethod("Players", "GetPlayerByUserId", function(_, id)
	for _, p in players do
		if p.UserId == id then
			return p
		end
	end
	return nil
end)
roblox.implementProperty("Players", "LocalPlayer", function()
	return players[1]
end, function() end)
roblox.implementProperty("Player", "Character", function(self)
	return data(self).char
end, function(self, c)
	data(self).char = c
	self.CharacterAdded:Fire(c)
end)
roblox.implementMethod("Player", "Kick", function(self, m)
	print("KICK", m)
end)
roblox.implementMethod("Player", "RequestStreamAroundAsync", function() end)
local function remote(class)
	roblox.implementMethod(class, "FireServer", function(self, ...)
		Engine.net = (Engine.net or 0) + 1
		self.OnServerEvent:Fire(players[1], ...)
	end)
	roblox.implementMethod(class, "FireClient", function(self, plr, ...)
		if plr == players[1] then
			local s = self.OnClientEvent
			if #s.list == 0 and class == "RemoteEvent" then
				s.queue = s.queue or {}
				table.insert(s.queue, table.pack(...))
			else
				s:Fire(...)
			end
		end
	end)
	roblox.implementMethod(class, "FireAllClients", function(self, ...)
		self.OnClientEvent:Fire(...)
	end)
end
remote("RemoteEvent")
remote("UnreliableRemoteEvent")

local stores = {}
Engine.stores = stores
roblox.implementMethod("DataStoreService", "GetDataStore", function(_, name)
	stores[name] = stores[name] or {}
	local s = stores[name]
	return {
		GetAsync = function(_, k)
			return s[k]
		end,
		SetAsync = function(_, k, v)
			s[k] = v
		end,
		UpdateAsync = function(_, k, fn)
			local v = fn(s[k])
			if v ~= nil then
				s[k] = v
			end
			return v
		end,
	}
end)
roblox.implementMethod("DataModel", "BindToClose", function(_, fn)
	Engine.close = fn
end)
roblox.implementProperty("DataModel", "JobId", function()
	return "job"
end, function() end)
roblox.implementMethod("Debris", "AddItem", function(_, i, t)
	delay(t or 10, function()
		i:Destroy()
	end)
end)
roblox.implementMethod("TweenService", "Create", function(_, inst, info, props)
	for k, v in props do
		local _ = inst[k] -- vérifie que la propriété existe
		_ = v
	end
	local done = newSignal()
	return {
		Play = function(self)
			delay(info.Time, function()
				pcall(function()
					for k, v in props do
						inst[k] = v
					end
				end)
				done:Fire()
			end)
			return self
		end,
		Cancel = function() end,
		Completed = done,
	}
end)
roblox.implementMethod("TweenService", "GetValue", function(_, a)
	return a
end)
Engine.keys = {}
roblox.implementMethod("UserInputService", "IsKeyDown", function(_, k)
	return Engine.keys[k] == true
end)
roblox.implementMethod("UserInputService", "GetStringForKeyCode", function(_, k)
	return k.Name
end)
roblox.implementMethod("UserInputService", "IsGamepadButtonDown", function()
	return false
end)
roblox.implementMethod("UserInputService", "IsMouseButtonPressed", function()
	return false
end)
roblox.implementMethod("UserInputService", "GetMouseDelta", function()
	return Engine.mouse or roblox.Vector2.zero
end)
roblox.implementMethod("UserInputService", "GetLastInputType", function()
	return roblox.Enum.UserInputType.Keyboard
end)
roblox.implementMethod("UserInputService", "GetGamepadState", function()
	return {}
end)
roblox.implementMethod("UserInputService", "GetMouseLocation", function()
	return roblox.Vector2.zero
end)
function Engine.devices(touch)
	local u = game:GetService("UserInputService")
	u.TouchEnabled, u.GamepadEnabled, u.KeyboardEnabled, u.MouseEnabled = touch, false, not touch, not touch
end
Engine.devices(false)
roblox.implementProperty("UserInputService", "MouseBehavior", function()
	return Engine.mb or roblox.Enum.MouseBehavior.Default
end, function(_, v)
	Engine.mb = v
end)
roblox.implementProperty("UserInputService", "MouseIconEnabled", function()
	return true
end, function() end)
roblox.implementMethod("HapticService", "SetMotor", function() end)
roblox.implementMethod("HapticService", "IsVibrationSupported", function()
	return false
end)
roblox.implementMethod("StarterGui", "SetCore", function() end)
roblox.implementMethod("StarterGui", "SetCoreGuiEnabled", function() end)
roblox.implementMethod("ContentProvider", "PreloadAsync", function() end)
roblox.implementMethod("ReplicatedFirst", "RemoveDefaultLoadingScreen", function() end)
roblox.implementMethod("GuiService", "GetGuiInset", function()
	return roblox.Vector2.new(0, 36), roblox.Vector2.zero
end)
roblox.implementProperty("GuiService", "SelectedObject", function()
	return nil
end, function() end)
game:GetService("LocalizationService").RobloxLocaleId = "fr-fr"
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, cfs)
	Engine.bulk += 1
	assert(#parts == #cfs, "BulkMoveTo : tailles différentes")
	if Engine.applyBulk then
		for i, p in parts do
			p.CFrame = cfs[i]
		end
	end
end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return Engine.now
end)
roblox.implementMethod("Workspace", "Raycast", function(_, from, dir)
	if Engine.raycast then
		return Engine.raycast(from, dir)
	end
	return nil
end)
roblox.implementMethod("Workspace", "Spherecast", function(_, from, _, dir)
	if Engine.raycast then
		return Engine.raycast(from, dir)
	end
	return nil
end)
roblox.implementMethod("Camera", "WorldToViewportPoint", function(self, p)
	local l = self.CFrame:PointToObjectSpace(p)
	return roblox.Vector3.new(640 + l.X * 10, 360 - l.Y * 10, -l.Z), l.Z < 0
end)
Engine.voxels = 0
roblox.implementMethod("Terrain", "WriteVoxelChannels", function(_, region, _, ch)
	local s = region.Size / 4
	assert(#ch.SolidMaterial == s.X and #ch.SolidMaterial[1] == s.Y and #ch.SolidMaterial[1][1] == s.Z, "dimensions voxel")
	Engine.voxels += s.X * s.Y * s.Z
end)
roblox.implementMethod("Terrain", "SetMaterialColor", function() end)
roblox.implementProperty("Terrain", "WaterColor", function()
	return roblox.Color3.new()
end, function() end)
roblox.implementProperty("Terrain", "Decoration", function()
	return true
end, function() end)
roblox.implementProperty("Terrain", "GrassLength", function()
	return 0.5
end, function() end)
if not workspace:FindFirstChildOfClass("Terrain") then
	local t = Instance.new("Terrain")
	t.Parent = workspace
end
roblox.implementProperty("Workspace", "Terrain", function(self)
	return self:FindFirstChildOfClass("Terrain")
end, function() end)
local cam = Instance.new("Camera")
cam.Parent = workspace
cam.ViewportSize = roblox.Vector2.new(1920, 1080)
roblox.implementProperty("Workspace", "CurrentCamera", function()
	return cam
end, function() end)

local function strictSeq(lib, kp, name)
	return setmetatable({ new = function(a, b)
		if type(a) == "table" and b == nil then
			assert(#a >= 2 and #a <= 20, name .. " : 2 à 20 points")
			assert(a[1].Time == 0 and math.abs(a[#a].Time - 1) < 1e-4, name .. " : doit aller de 0 à 1")
			for i = 2, #a do
				assert(a[i].Time >= a[i - 1].Time, name .. " : temps décroissant")
			end
		end
		return if b ~= nil then lib.new(a, b) else lib.new(a)
	end }, { __index = lib })
end
local NumSeq, ColSeq = strictSeq(roblox.NumberSequence, nil, "NumberSequence"), strictSeq(roblox.ColorSequence, nil, "ColorSequence")

-- EditableMesh : vérifie les indices et renvoie de vraies MeshPart
Engine.meshes, Engine.tris = 0, 0
Engine.Content = { fromObject = function(o)
	return { Object = o }
end }
roblox.implementMethod("AssetService", "CreateEditableMesh", function()
	assert(not Engine.noMesh, "Mesh APIs disabled")
	local em = { v = 0, c = 0, f = 0 }
	function em:AddVertex(p)
		assert(p.X == p.X and p.Magnitude < 2048)
		self.v += 1
		return self.v
	end
	function em:AddColor()
		self.c += 1
		return self.c
	end
	function em:AddTriangle(a, b, c)
		assert(a <= self.v and b <= self.v and c <= self.v and a ~= b and b ~= c and a ~= c, "triangle invalide")
		self.f += 1
		return self.f
	end
	function em:SetFaceColors(f, ids)
		assert(f <= self.f and #ids == 3)
		for _, i in ids do
			assert(i >= 1 and i <= self.c, "couleur invalide")
		end
	end
	return em
end)
roblox.implementMethod("AssetService", "CreateMeshPartAsync", function(_, content)
	Engine.meshes += 1
	Engine.tris += content.Object.f
	assert(content.Object.f > 0 and content.Object.f <= 20000)
	return Instance.new("MeshPart")
end)

roblox.implementMethod("CollectionService", "GetTagged", function(_, t)
	local o = {}
	for _, d in workspace:GetDescendants() do
		if d:HasTag(t) then
			table.insert(o, d)
		end
	end
	return o
end)
roblox.implementMethod("CollectionService", "GetInstanceAddedSignal", newSignal)
roblox.implementMethod("CollectionService", "GetInstanceRemovedSignal", newSignal)

-- Environnements isolés serveur / client ------------------------------------
function Engine.context(name)
	local cache = {}
	local ctx = {}
	local function load(inst)
		local full = inst:GetFullName()
		if cache[full] ~= nil then
			return cache[full]
		end
		local path = paths[full]
		assert(path, "module inconnu : " .. full)
		local env
		env = setmetatable({
			game = game, workspace = workspace, script = inst, Instance = Instance, Enum = roblox.Enum, Random = Random,
			Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, CFrame = roblox.CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
			ColorSequence = ColSeq, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, NumberSequence = NumSeq, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			NumberRange = roblox.NumberRange, Rect = roblox.Rect, Region3 = roblox.Region3, PhysicalProperties = roblox.PhysicalProperties, Font = roblox.Font, Ray = roblox.Ray, BrickColor = roblox.BrickColor,
			TweenInfo = { new = function(t, s, d, r, rev, del)
				return { Time = t or 1, EasingStyle = s, EasingDirection = d, RepeatCount = r or 0, Reverses = rev, DelayTime = del or 0 }
			end },
			RaycastParams = { new = function()
				return {}
			end },
			OverlapParams = { new = function()
				return {}
			end },
			task = Engine.task,
			os = { clock = function()
				return Engine.now
			end, time = function()
				return 1700000000 + math.floor(Engine.now)
			end, date = os.date },
			time = function()
				return Engine.now
			end,
			tick = function()
				return Engine.now
			end,
			wait = false,
			warn = function(...)
				local o = {}
				for _, v in { ... } do
					table.insert(o, tostring(v))
				end
				table.insert(Engine.warnings, table.concat(o, " "))
			end,
			settings = false,
			require = load,
			_G = {},
			Content = Engine.Content,
		}, { __index = getfenv and _G or _G })
		local src = sources[path]
		local fn = luau.load(src, { debugName = path, environment = env })
		local result = fn()
		cache[full] = if result == nil then false else result
		return cache[full]
	end
	ctx.load = load
	ctx.cache = cache
	return ctx
end

-- Boucle ----------------------------------------------------------------------
function Engine.step(dt)
	Engine.now += dt
	local run = game:GetService("RunService")
	local ready = {}
	for i = #queue, 1, -1 do
		if queue[i].at <= Engine.now then
			table.insert(ready, table.remove(queue, i))
		end
	end
	table.sort(ready, function(a, b)
		return a.at < b.at
	end)
	for _, r in ready do
		if not dead[r.co] then
			Engine.resume(r.co, table.unpack(r.args, 1, r.args.n))
		end
	end
	for _, b in table.clone(Engine.binds) do
		Engine.spawn(b.fn, dt)
	end
	run.PreRender:Fire(dt)
	run.RenderStepped:Fire(dt)
	run.Stepped:Fire(Engine.now, dt)
	run.PreSimulation:Fire(dt)
	if Engine.physics then
		Engine.physics(dt)
	end
	run.Heartbeat:Fire(dt)
	Engine.frames = (Engine.frames or 0) + 1
	if Engine.frames % 600 == 0 then
		rtask.wait()
	end
end
function Engine.run(seconds, dt)
	local n = math.ceil(seconds / (dt or 1 / 60))
	for _ = 1, n do
		Engine.step(dt or 1 / 60)
	end
end

function Engine.join(id)
	local Players = game:GetService("Players")
	local p = Instance.new("Player")
	p.Name = "Joueur" .. id
	pcall(function()
		p.UserId = id
	end)
	p.Parent = Players
	for _, n in { "PlayerGui", "PlayerScripts", "Backpack" } do
		local ok, i = pcall(Instance.new, n)
		if not ok then
			i = Instance.new("Folder")
		end
		i.Name = n
		i.Parent = p
	end
	table.insert(players, p)
	if #players == 1 then
		Players.LocalPlayer = p
	end
	Players.PlayerAdded:Fire(p)
	return p
end

Engine.roblox = roblox
return Engine
