-- Relit le .rbxl produit : structure, scripts attendus, compilation de chaque source.
local fs, luau, R, process = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/process")
local g = R.deserializePlace(fs.readFile(process.args[1] or "dist/Glasmorne.rbxl"))
local n, bad, bytes = 0, 0, 0
for _, d in g:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		n += 1
		bytes += #d.Source
		local ok, err = pcall(luau.compile, d.Source)
		if not ok then
			bad += 1
			print("ne compile pas :", d:GetFullName(), err)
		end
	end
end
local function has(path)
	local cur = g
	for _, p in path:split(".") do
		cur = if cur == g then g:GetService(p) else cur and cur:FindFirstChild(p)
	end
	if not cur then
		bad += 1
	end
	print(if cur then "  ok  " else "  MANQUE", path, if cur then cur.ClassName else "")
end
for _, p in {
	"ReplicatedStorage.Shared.Net", "ServerScriptService.Server.Main", "ReplicatedFirst.Boot.Loading", "StarterPlayer.StarterPlayerScripts.Client.Main",
	"StarterPlayer.StarterPlayerScripts.PlayerModule", "StarterPlayer.StarterPlayerScripts.PlayerScriptsLoader", "StarterPlayer.StarterPlayerScripts.RbxCharacterSounds",
} do
	has(p)
end
local sp, pl, w = g:GetService("StarterPlayer"), g:GetService("Players"), g:GetService("Workspace")
print("  info", n .. " scripts,", bytes // 1024 .. " Ko, CharacterAutoLoads", pl.CharacterAutoLoads, "Streaming", w.StreamingEnabled, sp.DevComputerMovementMode, "Sons", g:GetService("SoundService").ClassName, "Lumière", g:GetService("Lighting").Technology)
print(if bad == 0 then "PLACE OK" else "ÉCHEC " .. bad)
