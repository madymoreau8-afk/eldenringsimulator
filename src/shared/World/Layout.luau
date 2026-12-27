--!nonstrict
-- Carte logique de l'île : plateformes aplanies, carillons, routes, camps, boss, coffres, épreuves.
-- +Z = sud (départ), -Z = nord, +X = est.
export type Pad = { x: number, z: number, r: number, h: number?, blend: number? }
export type Shrine = { id: string, x: number, z: number, name: { string }, region: string }
export type Camp = { x: number, z: number, r: number, list: { { any } }, kind: string?, region: string }

local L: any = {}

L.spawn = Vector3.new(0, 0, 868)

L.shrines = {
	{ id = "nef", x = 0, z = 880, region = "lin", name = { "La Nef échouée", "The Stranded Nave" } },
	{ id = "lin", x = 60, z = 640, region = "lin", name = { "Champs de Lin", "Flax Fields" } },
	{ id = "phare", x = 400, z = 780, region = "lin", name = { "Phare de la Veuve", "The Widow's Light" } },
	{ id = "bois", x = -260, z = 720, region = "lin", name = { "Lisière du Vieux-Bois", "Oldwood's Edge" } },
	{ id = "croisee", x = 0, z = 400, region = "lin", name = { "Croisée des Cordes", "Ropes' Crossing" } },
	{ id = "encre", x = -540, z = 270, region = "encre", name = { "Bord d'encre", "Inkside" } },
	{ id = "choeur", x = -790, z = 60, region = "encre", name = { "Chœur englouti", "The Sunken Choir" } },
	{ id = "braise", x = 520, z = 250, region = "braise", name = { "Seuil des Braises", "Ember Threshold" } },
	{ id = "forge", x = 800, z = 70, region = "braise", name = { "Fonderie creuse", "The Hollow Foundry" } },
	{ id = "col", x = -150, z = -440, region = "givre", name = { "Col du Givre", "Rime Pass" } },
	{ id = "cime", x = 40, z = -770, region = "givre", name = { "Cime aux Deux Hivers", "Two-Winter Peak" } },
	{ id = "porte", x = 26, z = 282, region = "cite", name = { "Porte de Glasmorne", "Glasmorne Gate" } },
	{ id = "parvis", x = 0, z = 108, region = "cite", name = { "Parvis du Beffroi", "Belfry Court" } },
} :: { Shrine }

L.bosses = {
	{ id = "odrane", x = 520, z = 850, r = 62 },
	{ id = "vieuxbois", x = -400, z = 780, r = 70 },
	{ id = "sepia", x = -900, z = -40, r = 64 },
	{ id = "ignace", x = 910, z = -50, r = 70 },
	{ id = "halvard", x = 70, z = -900, r = 62 },
	{ id = "morne", x = 0, z = 0, r = 72 },
}

-- Porte scellée : les trois voix doivent se taire.
L.gate = { x = 0, z = 214, need = { "sepia", "ignace", "halvard" }, half = 13 }

L.trials = {
	{ id = "t_lin", x = 270, z = 560, region = "lin", r = 30, waves = { { "noye", 4 }, { "loup", 4 }, { "guetteur", 3 } }, reward = 700 },
	{ id = "t_encre", x = -640, z = -170, region = "encre", r = 32, waves = { { "cloporte", 3 }, { "lancier", 3 }, { "chantre", 3 } }, reward = 2400 },
	{ id = "t_braise", x = 640, z = -260, region = "braise", r = 32, waves = { { "cendreux", 4 }, { "cendreux", 5 }, { "braisier", 2 } }, reward = 4600 },
	{ id = "t_givre", x = -430, z = -690, region = "givre", r = 32, waves = { { "loupblanc", 4 }, { "sentinelle", 3 }, { "sentinelle", 4 } }, reward = 7000 },
}

L.npcs = {
	{ id = "ysolde", x = -9, z = 868, yaw = 250 },
	{ id = "brann", x = 24, z = 884, yaw = 100 },
	{ id = "pell", x = -26, z = 890, yaw = 280 },
}

L.pads = {
	{ x = 0, z = 885, r = 52, h = 9, blend = 40 },
	{ x = 60, z = 640, r = 16 },
	{ x = 400, z = 780, r = 16 },
	{ x = 520, z = 850, r = 70, h = 26, blend = 34 },
	{ x = -260, z = 720, r = 16 },
	{ x = -400, z = 780, r = 78, h = 12, blend = 40 },
	{ x = 0, z = 400, r = 22 },
	{ x = -540, z = 270, r = 16, h = 6 },
	{ x = -790, z = 60, r = 18, h = 5 },
	{ x = -900, z = -40, r = 72, h = 4, blend = 30 },
	{ x = 520, z = 250, r = 18 },
	{ x = 800, z = 70, r = 20, h = 44 },
	{ x = 910, z = -50, r = 78, h = 48, blend = 40 },
	{ x = -150, z = -440, r = 18 },
	{ x = 40, z = -770, r = 18, h = 142 },
	{ x = 70, z = -900, r = 72, h = 150, blend = 44 },
	{ x = 0, z = 0, r = 206, h = 60, blend = 74 },
	{ x = 26, z = 282, r = 16 },
	{ x = 270, z = 560, r = 38 },
	{ x = -640, z = -170, r = 40, h = 5 },
	{ x = 640, z = -260, r = 40 },
	{ x = -430, z = -690, r = 40 },
} :: { Pad }

L.paths = {
	{ { 0, 870 }, { 20, 780 }, { 60, 640 }, { 40, 520 }, { 0, 400 }, { 10, 330 }, { 0, 214 }, { 0, 0 } },
	{ { 60, 640 }, { 190, 690 }, { 300, 760 }, { 400, 780 }, { 520, 850 } },
	{ { 20, 780 }, { -110, 750 }, { -260, 720 }, { -400, 780 } },
	{ { 0, 400 }, { -170, 400 }, { -330, 350 }, { -540, 270 }, { -680, 160 }, { -790, 60 }, { -900, -40 } },
	{ { 0, 400 }, { 170, 390 }, { 340, 330 }, { 520, 250 }, { 650, 150 }, { 800, 70 }, { 910, -50 } },
	{ { -680, 160 }, { -600, 0 }, { -640, -170 }, { -500, -290 }, { -330, -380 }, { -150, -440 } },
	{ { 650, 150 }, { 600, -40 }, { 640, -260 }, { 450, -370 }, { 220, -430 }, { 0, -450 }, { -150, -440 } },
	{ { -150, -440 }, { -230, -560 }, { -120, -660 }, { 40, -770 }, { 70, -900 } },
	{ { 60, 640 }, { 170, 590 }, { 270, 560 } },
	{ { -230, -560 }, { -340, -630 }, { -430, -690 } },
}

L.camps = {
	{ x = 30, z = 740, r = 24, region = "lin", list = { { "noye", 3 } }, kind = "wreck" },
	{ x = -90, z = 620, r = 34, region = "lin", list = { { "noye", 4 }, { "arbaletrier", 1 } }, kind = "camp" },
	{ x = 150, z = 730, r = 26, region = "lin", list = { { "loup", 3 } } },
	{ x = 230, z = 660, r = 32, region = "lin", list = { { "guetteur", 2 }, { "arbaletrier", 2 } }, kind = "ruin" },
	{ x = 90, z = 480, r = 30, region = "lin", list = { { "noye", 3 }, { "guetteur", 1 } }, kind = "ruin" },
	{ x = -190, z = 520, r = 34, region = "lin", list = { { "loup", 4 } } },
	{ x = -330, z = 610, r = 28, region = "lin", list = { { "guetteur", 2 }, { "noye", 2 } }, kind = "camp" },
	{ x = 300, z = 850, r = 30, region = "lin", list = { { "noye", 4 }, { "arbaletrier", 1 } }, kind = "wreck" },
	{ x = 210, z = 440, r = 28, region = "lin", list = { { "guetteur", 3 } }, kind = "camp" },
	{ x = -300, z = 420, r = 30, region = "lin", list = { { "guetteur", 1 }, { "arbaletrier", 2 }, { "loup", 1 } }, kind = "ruin" },

	{ x = -460, z = 340, r = 30, region = "encre", list = { { "lancier", 2 }, { "cloporte", 1 } }, kind = "camp" },
	{ x = -640, z = 230, r = 30, region = "encre", list = { { "cloporte", 3 } } },
	{ x = -740, z = 180, r = 30, region = "encre", list = { { "lancier", 2 }, { "chantre", 1 } }, kind = "arch" },
	{ x = -590, z = 70, r = 34, region = "encre", list = { { "cloporte", 2 }, { "chantre", 1 } }, kind = "arch" },
	{ x = -840, z = 200, r = 34, region = "encre", list = { { "lancier", 3 } }, kind = "arch" },
	{ x = -720, z = -60, r = 32, region = "encre", list = { { "chantre", 2 }, { "lancier", 1 } }, kind = "arch" },
	{ x = -800, z = -200, r = 34, region = "encre", list = { { "cloporte", 3 }, { "lancier", 1 } }, kind = "ruin" },
	{ x = -520, z = -230, r = 28, region = "encre", list = { { "lancier", 2 }, { "chantre", 1 } }, kind = "camp" },

	{ x = 420, z = 330, r = 28, region = "braise", list = { { "cendreux", 3 } } },
	{ x = 590, z = 220, r = 26, region = "braise", list = { { "cendreux", 2 }, { "braisier", 1 } }, kind = "forge" },
	{ x = 700, z = 160, r = 30, region = "braise", list = { { "cendreux", 4 } }, kind = "ruin" },
	{ x = 620, z = 30, r = 30, region = "braise", list = { { "braisier", 1 }, { "cendreux", 2 } }, kind = "forge" },
	{ x = 780, z = 220, r = 32, region = "braise", list = { { "braisier", 2 } }, kind = "forge" },
	{ x = 720, z = -120, r = 32, region = "braise", list = { { "cendreux", 4 }, { "braisier", 1 } }, kind = "camp" },
	{ x = 520, z = -340, r = 28, region = "braise", list = { { "braisier", 1 }, { "cendreux", 3 } }, kind = "ruin" },

	{ x = 200, z = -400, r = 30, region = "givre", list = { { "loupblanc", 3 } } },
	{ x = -270, z = -420, r = 30, region = "givre", list = { { "sentinelle", 2 } }, kind = "ruin" },
	{ x = -190, z = -580, r = 28, region = "givre", list = { { "loupblanc", 2 }, { "sentinelle", 1 } }, kind = "camp" },
	{ x = -60, z = -690, r = 28, region = "givre", list = { { "sentinelle", 3 } }, kind = "ruin" },
	{ x = -330, z = -600, r = 26, region = "givre", list = { { "loupblanc", 4 } } },
	{ x = 180, z = -720, r = 34, region = "givre", list = { { "sentinelle", 2 }, { "loupblanc", 1 } }, kind = "ruin" },
	{ x = 330, z = -500, r = 32, region = "givre", list = { { "sentinelle", 2 }, { "loupblanc", 2 } }, kind = "camp" },

	{ x = 0, z = 165, r = 16, region = "cite", list = { { "clochard", 1 }, { "sonnette", 1 } } },
	{ x = -110, z = 110, r = 24, region = "cite", list = { { "clochard", 1 }, { "sonnette", 2 } } },
	{ x = 110, z = 110, r = 24, region = "cite", list = { { "clochard", 2 } } },
	{ x = -140, z = -30, r = 22, region = "cite", list = { { "clochard", 2 }, { "sonnette", 1 } } },
	{ x = 140, z = -30, r = 22, region = "cite", list = { { "clochard", 1 }, { "sonnette", 2 } } },
	{ x = 0, z = -145, r = 26, region = "cite", list = { { "clochard", 2 }, { "sonnette", 2 } } },
} :: { Camp }

-- Coffres : contenu fixe pour les pièces uniques, table aléatoire sinon.
L.chests = {
	{ id = "c1", x = -96, z = 610, loot = { "weapon", "aiguilles" } },
	{ id = "c2", x = 236, z = 668, loot = { "charm", "corde" } },
	{ id = "c3", x = 306, z = 862, loot = { "weapon", "ancre" } },
	{ id = "c4", x = 98, z = 470, loot = { "charm", "coquille" } },
	{ id = "c5", x = -338, z = 618, loot = { "charm", "sou" } },
	{ id = "c6", x = -306, z = 412, loot = { "weapon", "phare" } },
	{ id = "c7", x = 216, z = 432, loot = { "mat", "eclat", 5 } },
	{ id = "c8", x = -468, z = 350, loot = { "charm", "meche" } },
	{ id = "c9", x = -596, z = 62, loot = { "weapon", "chantre" } },
	{ id = "c10", x = -850, z = 210, loot = { "charm", "ecaille" } },
	{ id = "c11", x = -810, z = -210, loot = { "weapon", "passeur" } },
	{ id = "c12", x = -512, z = -240, loot = { "charm", "partition" } },
	{ id = "c13", x = 596, z = 212, loot = { "mat", "lingot", 3 } },
	{ id = "c14", x = 628, z = 20, loot = { "weapon", "battant" } },
	{ id = "c15", x = 790, z = 228, loot = { "charm", "marteau" } },
	{ id = "c16", x = 512, z = -350, loot = { "charm", "coeur" } },
	{ id = "c17", x = -280, z = -412, loot = { "charm", "epine" } },
	{ id = "c18", x = -52, z = -700, loot = { "weapon", "courbelune" } },
	{ id = "c19", x = 190, z = -730, loot = { "charm", "sablier" } },
	{ id = "c20", x = 340, z = -508, loot = { "armor", "veilleur" } },
	{ id = "c21", x = -116, z = 122, loot = { "mat", "coeurB", 1 } },
	{ id = "c22", x = 150, z = -40, loot = { "charm", "masque" } },
	{ id = "c23", x = 8, z = -158, loot = { "mat", "coeurB", 2 } },
	{ id = "c24", x = -148, z = -40, loot = { "charm", "diapason" } },
}

return L
