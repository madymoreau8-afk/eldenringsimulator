--!nonstrict
-- Breloques (talismans), tenues, matériaux.
local P = require(script.Parent.Parent.Rig.Palette)
local rgb = Color3.fromRGB

local Items = {}

Items.rarity = {
	{ name = { "Commun", "Common" }, color = rgb(196, 200, 210) },
	{ name = { "Rare", "Rare" }, color = rgb(104, 186, 240) },
	{ name = { "Épique", "Epic" }, color = rgb(176, 128, 250) },
	{ name = { "Relique", "Relic" }, color = rgb(255, 150, 90) },
	{ name = { "Légende", "Legend" }, color = rgb(96, 240, 214) },
}

-- mod : clés additives lues par Combat/Formula
Items.charms = {
	coquille = { name = { "Coquille fêlée", "Cracked Shell" }, rarity = 1, mod = { hp = 0.08 }, desc = { "+8 % de vie", "+8% health" } },
	corde = { name = { "Corde de halage", "Tow Rope" }, rarity = 1, mod = { stam = 0.12 }, desc = { "+12 % d'endurance", "+12% stamina" } },
	meche = { name = { "Mèche froide", "Cold Wick" }, rarity = 1, mod = { fp = 0.18 }, desc = { "+18 % de Souffle", "+18% Breath" } },
	dent = { name = { "Dent de loup", "Wolf Tooth" }, rarity = 2, mod = { dmg = 0.07 }, desc = { "+7 % de dégâts", "+7% damage" } },
	diapason = { name = { "Diapason", "Tuning Fork" }, rarity = 2, mod = { res = 0.3 }, desc = { "+30 % de gain de Résonance", "+30% Resonance gain" } },
	sou = { name = { "Sou du passeur", "Ferryman's Coin" }, rarity = 2, mod = { echo = 0.2 }, desc = { "+20 % d'Échos", "+20% Echoes" } },
	ecaille = { name = { "Écaille d'encre", "Ink Scale" }, rarity = 2, mod = { armor = 0.09 }, desc = { "-9 % de dégâts subis", "-9% damage taken" } },
	partition = { name = { "Partition brûlée", "Burnt Score" }, rarity = 2, mod = { chant = 0.18 }, desc = { "+18 % de puissance des Chants", "+18% Chant power" } },
	epine = { name = { "Épine de givre", "Frost Thorn" }, rarity = 3, mod = { status = 0.3 }, desc = { "+30 % d'accumulation d'altérations", "+30% status buildup" } },
	marteau = { name = { "Petit marteau", "Small Hammer" }, rarity = 3, mod = { stance = 0.3 }, desc = { "+30 % de dégâts de posture", "+30% stance damage" } },
	sablier = { name = { "Sablier inversé", "Reversed Hourglass" }, rarity = 3, mod = { iframe = 0.07 }, desc = { "Esquive plus longue (+0,07 s d'invulnérabilité)", "Longer dodge (+0.07s invulnerability)" } },
	coeur = { name = { "Cœur creux", "Hollow Heart" }, rarity = 3, mod = { leech = 0.025 }, desc = { "2,5 % des dégâts rendus en vie", "2.5% of damage returned as health" } },
	masque = { name = { "Masque du sonneur", "Ringer's Mask" }, rarity = 4, mod = { crit = 0.35, dmg = 0.05 }, desc = { "+35 % sur les coups critiques, +5 % de dégâts", "+35% critical damage, +5% damage" } },
	treizieme = { name = { "Treizième heure", "Thirteenth Hour" }, rarity = 5, mod = { dmg = 0.1, echo = 0.15, res = 0.2 }, desc = { "+10 % dégâts, +15 % Échos, +20 % Résonance", "+10% damage, +15% Echoes, +20% Resonance" } },
}

-- Tenues : armor = réduction ; look = apparence du rig.
Items.armors = {
	battant = {
		name = { "Manteau du Battant", "Tollbound Coat" }, rarity = 1, armor = 0.06, mod = {}, desc = { "La tenue de ceux que la cloche a rendus.", "Worn by those the bell gave back." },
		look = { head = "hood", cloth = rgb(44, 58, 78), metal = P.iron, trim = P.bronze, cape = rgb(36, 92, 98), core = true, glow = P.teal, lantern = true },
	},
	veilleur = {
		name = { "Plates du Veilleur", "Watchman's Plate" }, rarity = 2, armor = 0.16, mod = { stam = -0.05 }, desc = { "-16 % de dégâts, un peu moins d'endurance.", "-16% damage, slightly less stamina." },
		look = { head = "helm", cloth = rgb(120, 54, 50), metal = P.steel, trim = P.bronze, cape = rgb(134, 52, 48), plume = P.coral, glow = P.coral, bulk = 1.1, pauldron = 1.2 },
	},
	chantre = {
		name = { "Aube du chantre", "Cantor's Vestment" }, rarity = 2, armor = 0.05, mod = { fp = 0.2, chant = 0.12 }, desc = { "+20 % Souffle, +12 % Chants.", "+20% Breath, +12% Chants." },
		look = { head = "mask", cloth = rgb(62, 44, 96), metal = rgb(78, 66, 110), trim = P.bone, skin = P.bone, cape = rgb(48, 34, 78), core = true, glow = P.violet, skirtLen = 1.7, mm = Enum.Material.Fabric },
	},
	givre = {
		name = { "Mue d'hiver", "Winter Moult" }, rarity = 3, armor = 0.11, mod = { status = 0.15, stam = 0.08 }, desc = { "+15 % altérations, +8 % endurance.", "+15% status, +8% stamina." },
		look = { head = "hood", cloth = rgb(196, 208, 224), metal = rgb(120, 146, 176), trim = P.frost, cape = rgb(222, 230, 242), core = true, glow = P.frost, back = "shards" },
	},
	fondeur = {
		name = { "Cuirasse du fondeur", "Founder's Cuirass" }, rarity = 3, armor = 0.2, mod = { stance = 0.12, stam = -0.06 }, desc = { "-20 % de dégâts, +12 % posture.", "-20% damage, +12% stance." },
		look = { head = "helm", cloth = rgb(50, 40, 40), metal = P.ironDark, trim = P.ember, glow = P.ember, core = true, bulk = 1.22, pauldron = 1.35, back = "pipes" },
	},
	sonneur = {
		name = { "Dépouille du Sonneur", "Ringer's Remains" }, rarity = 5, armor = 0.17, mod = { dmg = 0.06, res = 0.15 }, desc = { "-17 % dégâts subis, +6 % dégâts, +15 % Résonance.", "-17% damage taken, +6% damage, +15% Resonance." },
		look = { head = "bell", cloth = rgb(30, 40, 54), metal = P.bronzeDark, trim = P.bronze, cape = rgb(24, 60, 66), glow = P.teal, core = true, bulk = 1.1, pauldron = 1.2 },
	},
}

-- Matériaux d'amélioration. Le palier dépend du niveau visé.
Items.mats = {
	eclat = { name = { "Éclat de bronze", "Bronze Shard" }, rarity = 1, color = P.bronze },
	lingot = { name = { "Lingot chantant", "Singing Ingot" }, rarity = 2, color = P.coral },
	coeurB = { name = { "Cœur de cloche", "Bell Heart" }, rarity = 4, color = P.teal },
	larme = { name = { "Larme de bronze", "Bronze Tear" }, rarity = 3, color = P.teal },
}

function Items.upgradeCost(level: number): (string, number, number)
	-- niveau actuel -> matériau, quantité, Échos
	if level < 4 then
		return "eclat", 2 + level, 120 + level * 160
	elseif level < 8 then
		return "lingot", 1 + (level - 4), 900 + (level - 4) * 700
	end
	return "coeurB", level - 7, 4500 + (level - 8) * 3500
end

return Items
