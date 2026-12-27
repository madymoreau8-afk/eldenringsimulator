--!nonstrict
-- Quêtes en chaîne : guident le joueur, une ligne à la fois, toujours visibles à l'écran.
local Quests: any = {
	main = {
		{ id = "rest", t = { "Touche le carillon de la Nef", "Touch the Nave chime" }, echo = 80 },
		{ id = "kill", n = 5, t = { "Rends 5 Noyés au silence", "Return 5 Drowned to silence" }, echo = 260, item = { "eclat", 3 } },
		{ id = "level", t = { "Monte d'un niveau auprès d'Ysolde", "Level up with Ysolde" }, echo = 150 },
		{ id = "upgrade", t = { "Fais renforcer une arme par Brann", "Have Brann reinforce a weapon" }, echo = 300, item = { "eclat", 4 } },
		{ id = "boss:odrane", t = { "Phare de l'est : affronte la Veuve Odrane", "Eastern lighthouse: face the Widow Odrane" }, echo = 1500, item = { "larme", 1 } },
		{ id = "boss:sepia", t = { "Marais de l'ouest : fais taire Sépia", "Western marsh: silence Sepia" }, echo = 3500, item = { "larme", 1 } },
		{ id = "boss:ignace", t = { "Friches de l'est : éteins Ignace", "Eastern wastes: put out Ignace" }, echo = 6000, item = { "larme", 1 } },
		{ id = "boss:halvard", t = { "Crêtes du nord : fais fondre Halvard", "Northern heights: thaw Halvard" }, echo = 8000, item = { "coeurB", 1 } },
		{ id = "boss:morne", t = { "Glasmorne : arrête la main qui sonne", "Glasmorne: stop the hand that tolls" }, echo = 20000, item = { "coeurB", 2 } },
		{ id = "cycle", t = { "Au carillon : fais sonner un nouveau cycle", "At a chime: ring in a new cycle" }, echo = 0 },
	},
	-- Primes répétables, tirées au sort à chaque repos.
	bounty = {
		{ id = "kill", n = 12, t = { "Prime : 12 ennemis", "Bounty: 12 foes" }, echo = 1.0 },
		{ id = "parry", n = 4, t = { "Prime : 4 parades parfaites", "Bounty: 4 perfect parries" }, echo = 1.1 },
		{ id = "dodge", n = 5, t = { "Prime : 5 esquives parfaites", "Bounty: 5 perfect dodges" }, echo = 1.1 },
		{ id = "crit", n = 3, t = { "Prime : 3 exécutions", "Bounty: 3 executions" }, echo = 1.2 },
		{ id = "chest", n = 2, t = { "Prime : 2 coffres", "Bounty: 2 chests" }, echo = 1.0 },
		{ id = "trial", n = 1, t = { "Prime : 1 Épreuve du Glas", "Bounty: 1 Trial of the Toll" }, echo = 1.8 },
	},
	npc = {
		ysolde = {
			name = { "Ysolde, la Veilleuse", "Ysolde, the Vigil" }, look = { head = "hood", cloth = Color3.fromRGB(206, 192, 160), metal = Color3.fromRGB(176, 160, 130), trim = Color3.fromRGB(92, 232, 212), glow = Color3.fromRGB(92, 232, 212), skirtLen = 1.9, pauldron = false, mm = Enum.Material.Fabric, core = true, lantern = true },
			lines = {
				{ "Tu respires. C'est déjà plus que la plupart.", "You breathe. That is already more than most." },
				{ "Donne-moi tes Échos, je les coudrai à ton nom.", "Give me your Echoes, and I will sew them to your name." },
				{ "Trois voix tiennent la porte de Glasmorne : l'encre, la braise et le givre.", "Three voices hold Glasmorne's gate: ink, ember and rime." },
			},
			role = "level",
		},
		brann = {
			name = { "Brann, la Fondeuse", "Brann, the Smelter" }, look = { head = "helm", cloth = Color3.fromRGB(92, 60, 44), metal = Color3.fromRGB(80, 74, 78), trim = Color3.fromRGB(255, 126, 44), glow = Color3.fromRGB(255, 126, 44), bulk = 1.2, pauldron = 1.2 },
			lines = {
				{ "Le bronze a une mémoire. Les gens, moins.", "Bronze has a memory. People, less so." },
				{ "Rapporte-moi des éclats. Je ferai chanter ta lame.", "Bring me shards. I will make your blade sing." },
			},
			role = "forge",
		},
		pell = {
			name = { "Pell, le Colporteur", "Pell, the Peddler" }, look = { head = "mask", skin = Color3.fromRGB(240, 112, 92), cloth = Color3.fromRGB(70, 82, 116), metal = Color3.fromRGB(110, 92, 70), trim = Color3.fromRGB(176, 122, 70), glow = Color3.fromRGB(255, 220, 150), pauldron = false, cape = Color3.fromRGB(52, 60, 92) },
			lines = {
				{ "Tout est à vendre, sauf mon nom. Je l'ai déjà vendu.", "Everything is for sale but my name. I already sold it." },
				{ "Tu mourras. Autant mourir bien équipé !", "You will die. Might as well die well equipped!" },
			},
			role = "shop",
		},
	},
	shop = {
		{ kind = "mat", id = "eclat", n = 1, cost = 180 },
		{ kind = "mat", id = "lingot", n = 1, cost = 1400 },
		{ kind = "weapon", id = "aiguilles", cost = 900 },
		{ kind = "weapon", id = "phare", cost = 1200 },
		{ kind = "weapon", id = "chantre", cost = 1200 },
		{ kind = "charm", id = "coquille", cost = 700 },
		{ kind = "charm", id = "corde", cost = 700 },
		{ kind = "charm", id = "meche", cost = 700 },
		{ kind = "armor", id = "veilleur", cost = 2600 },
		{ kind = "chant", id = "c_onde", cost = 1600 },
		{ kind = "chant", id = "c_seve", cost = 2400 },
		{ kind = "chant", id = "c_nuee", cost = 4200 },
		{ kind = "chant", id = "c_fervor", cost = 5200 },
	},
}

return Quests
