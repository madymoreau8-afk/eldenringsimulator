--!strict
-- Un canal fiable et un canal rapide, multiplexés par nom.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}
local handlers: { [string]: (...any) -> () } = {}
local R: RemoteEvent, U: UnreliableRemoteEvent

local LIMIT = 90 -- messages/s tolérés par joueur
local budget: { [Player]: { t: number, n: number } } = {}

function Net.server()
	local f = Instance.new("Folder")
	f.Name = "Net"
	R = Instance.new("RemoteEvent")
	R.Name = "R"
	R.Parent = f
	U = Instance.new("UnreliableRemoteEvent")
	U.Name = "U"
	U.Parent = f
	f.Parent = ReplicatedStorage
	R.OnServerEvent:Connect(function(plr: Player, name: any, ...: any)
		if type(name) ~= "string" then
			return
		end
		local b = budget[plr]
		local now = os.clock()
		if not b then
			b = { t = now, n = 0 }
			budget[plr] = b
		end
		if now - b.t > 1 then
			b.t, b.n = now, 0
		end
		b.n += 1
		if b.n > LIMIT then
			return
		end
		local h = handlers[name]
		if h then
			h(plr, ...)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		budget[p] = nil
	end)
end

function Net.client()
	local f = ReplicatedStorage:WaitForChild("Net")
	R = f:WaitForChild("R") :: RemoteEvent
	U = f:WaitForChild("U") :: UnreliableRemoteEvent
	local function recv(name: string, ...: any)
		local h = handlers[name]
		if h then
			h(...)
		end
	end
	R.OnClientEvent:Connect(recv)
	U.OnClientEvent:Connect(recv)
end

function Net.on(name: string, fn: (...any) -> ())
	handlers[name] = fn
end
function Net.fire(name: string, ...: any)
	R:FireServer(name, ...)
end
function Net.to(plr: Player, name: string, ...: any)
	R:FireClient(plr, name, ...)
end
function Net.fast(plr: Player, name: string, ...: any)
	U:FireClient(plr, name, ...)
end
function Net.all(name: string, ...: any)
	R:FireAllClients(name, ...)
end

return Net
