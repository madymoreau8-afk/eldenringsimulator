--!strict
-- Facultatif : « cuit » l'île dans le fichier pour la voir et l'éditer dans Studio, et pour un démarrage instantané.
-- Dans la barre de commandes de Studio (jeu arrêté) :
--     require(game.ServerScriptService.Server.Bake)()
-- Pour revenir à la génération automatique : supprimer workspace.Island et effacer le terrain.
return function()
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Build = require(Shared.World.Build)
	local TerrainGen = require(Shared.World.TerrainGen)
	local World = require(script.Parent.Services.World)
	local old = workspace:FindFirstChild("Island")
	if old then
		old:Destroy()
	end
	workspace.Terrain:Clear()
	World.lighting()
	local root = Instance.new("Folder")
	root.Name = "Island"
	root.Parent = workspace
	Build.all(root, 900, function()
		task.wait()
	end)
	TerrainGen.run(workspace.Terrain, function(p: number)
		if math.floor(p * 100) % 10 == 0 then
			print(("Île : %d %%"):format(p * 100))
		end
	end)
	root:SetAttribute("Baked", true)
	print("Île prête. Pense à enregistrer la place.")
end
